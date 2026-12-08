"""Builds the Steam store images from in-game shots and the logo.

Takes the shots saved by tests/screenshot_store.gd (Godot's user://
screenshots/store folder), picks the ones named in PICKS below, and writes
every image Steam asks for into store/ at its exact size (the list and the
rules are in docs/design/steam_store_page.md). Capsules show only game art
and the logo, as Steam requires. The shots are scaled with nearest-neighbour
filtering, so the PS1 pixels stay sharp. Run from the repo root:

    python tools/make_store_art.py [--shots <folder with the shots>]

It also builds the banners for the "About this game" text (store/banners/):
a slogan over a shot, and a PS1 / PS2 look comparison cut from two copies of
the same frozen frame (tests/screenshot_store.gd --compare=1). Steam allows
text in description images, but not on capsules or screenshots.

Writes store/*.png, store/community_icon.jpg, store/screenshots/*.png and
store/banners/*.png.
Needs Pillow (pip install pillow).
"""
import argparse
import os
import shutil
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_icon  # noqa: E402  (the app icon tile, reused for the community icon)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "store")
LOGO = os.path.join(ROOT, "assets", "ui", "logo.png")

# Which shot each image is cut from, and where to centre the cut:
# (shot name, focus x 0-1, focus y 0-1). Shot names are the files written by
# tests/screenshot_store.gd, without ".png".
PICKS = {
    "header": ("istanbul_sunset_tv_2", 0.3, 0.55),
    "main": ("spa_night_tv_0", 0.6, 0.5),
    "small": ("spa_night_tv_2", 0.45, 0.55),
    "vertical": ("istanbul_sunset_tv_0", 0.55, 0.55),
    "library_capsule": ("holjes_noon_tv_2", 0.4, 0.55),
    "background": ("silverstone_morning_tv_1", 0.5, 0.5),
    "hero": ("lydden_morning_tv_1", 0.5, 0.6),
}

# Store screenshots, in the order they should appear on the page.
SCREENSHOTS = [
    "istanbul_sunset_chase_0",
    "holjes_noon_chase_2",
    "spa_night_tv_2",
    "monza_noon_tv_1",
    "silverstone_morning_chase_1",
    "holjes_noon_tv_1",
    "lydden_morning_chase_1",
    "istanbul_sunset_tv_0",
    "montalegre_sunset_chase_3",
]


# "About this game" banners: (file name, shot, focus x, focus y, slogan lines).
BANNERS = [
    ("02_feel_the_weight", "spa_night_tv_2", 0.45, 0.5, ["FEEL THE WEIGHT."]),
    ("03_cars_and_tracks", "holjes_noon_tv_1", 0.5, 0.5, ["22 CARS. 8 TRACKS.", "MORNING TO MIDNIGHT."]),
    ("04_tournaments", "monza_noon_tv_1", 0.5, 0.5, ["SIX RACES. RANDOM TRACKS."]),
]

# The look comparison: the PS1 and PS2 copies of one frame (front view, from
# tests/screenshot_store.gd --view=front --compare=1), the focus point, the
# zoom, and where the seam crosses the middle of the banner (0-1).
COMPARE = ("front_silverstone_tv_3", "front_silverstone_tv_ps2_3", 0.5, 0.47, 1.8, 0.5)
COMPARE_SLOGAN = "PS1 OR PS2? SWITCH THE LOOK ANY TIME."

BANNER_SIZE = (1232, 560)
FONTS = ["C:/Windows/Fonts/ariblk.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
         "/Library/Fonts/Arial Black.ttf", "/System/Library/Fonts/Supplemental/Arial Black.ttf"]
RED = (230, 40, 30)
YELLOW = (255, 199, 51)


def default_shots_dir() -> str:
    """Godot's user:// folder for this project, per operating system."""
    app = "RRS - Random Racing Series"
    if sys.platform == "win32":
        base = os.path.join(os.environ.get("APPDATA", ""), "Godot", "app_userdata")
    elif sys.platform == "darwin":
        base = os.path.expanduser("~/Library/Application Support/Godot/app_userdata")
    else:
        base = os.path.expanduser("~/.local/share/godot/app_userdata")
    return os.path.join(base, app, "screenshots", "store")


def cover(img: Image.Image, size: tuple, fx: float, fy: float, zoom: float = 1.0) -> Image.Image:
    """Scales `img` to cover `size`, times `zoom` (nearest-neighbour), and crops
    around the focus point (fx, fy, 0-1 of the source)."""
    w, h = size
    scale = max(w / img.width, h / img.height) * zoom
    big = img.resize((max(w, round(img.width * scale)), max(h, round(img.height * scale))), Image.NEAREST)
    left = min(max(0, round(big.width * fx - w / 2)), big.width - w)
    top = min(max(0, round(big.height * fy - h / 2)), big.height - h)
    return big.crop((left, top, left + w, top + h))


def shade(img: Image.Image, top: float, bottom: float) -> Image.Image:
    """Darkens the picture with a vertical gradient (0 none … 1 black), so the logo reads."""
    w, h = img.size
    grad = Image.new("L", (1, h))
    for y in range(h):
        grad.putpixel((0, y), round(255 * (top + (bottom - top) * y / max(1, h - 1))))
    mask = grad.resize((w, h))
    return Image.composite(Image.new("RGB", (w, h), (8, 10, 16)), img.convert("RGB"), mask)


def logo_fit(width: int, height: int) -> Image.Image:
    """The logo scaled to fit inside width × height, keeping its shape."""
    logo = Image.open(LOGO).convert("RGBA")
    scale = min(width / logo.width, height / logo.height)
    return logo.resize((round(logo.width * scale), round(logo.height * scale)), Image.LANCZOS)


def capsule(shot: Image.Image, pick: tuple, size: tuple, logo_box: tuple, anchor: str,
            top: float = 0.0, bottom: float = 0.0) -> Image.Image:
    """Art cut to `size`, shaded, with the logo fitted into `logo_box` (w, h) at
    `anchor` ("center", "top", "bottom", "left" or "right")."""
    art = shade(cover(shot, size, pick[1], pick[2]), top, bottom).convert("RGBA")
    logo = logo_fit(*logo_box)
    margin = round(size[1] * 0.05)
    x = {"left": margin, "right": size[0] - logo.width - margin}.get(anchor, (size[0] - logo.width) // 2)
    y = {"top": margin, "bottom": size[1] - logo.height - margin}.get(anchor, (size[1] - logo.height) // 2)
    art.alpha_composite(logo, (x, y))
    return art.convert("RGB")


def font(size: int) -> ImageFont.FreeTypeFont:
    """A heavy sans-serif font: Arial Black where installed, else DejaVu Sans Bold."""
    for path in FONTS:
        if os.path.isfile(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size)


def slanted_text(text: str, size: int, fill: tuple) -> Image.Image:
    """White-on-outline text, slanted forwards like the logo, on a transparent layer."""
    f = font(size)
    box = f.getbbox(text, stroke_width=6)
    w, h = box[2] - box[0] + 40, box[3] - box[1] + 20
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((20 - box[0], 10 - box[1]), text, font=f, fill=fill,
                               stroke_width=6, stroke_fill=(10, 10, 14))
    shear = 0.2
    return layer.transform((w + round(h * shear), h), Image.AFFINE, (1, shear, -h * shear, 0, 1, 0),
                           Image.BICUBIC)


def slogan(img: Image.Image, lines: list) -> Image.Image:
    """Puts the slogan in the lower left over a dark band, with the logo's red
    and yellow stripes under it."""
    img = shade(img, 0.0, 0.7).convert("RGBA")
    w, h = img.size
    sizes = [44, 28]
    layers = [slanted_text(t, sizes[min(i, 1)], (255, 255, 255) if i == 0 else YELLOW)
              for i, t in enumerate(lines)]
    y = h - 36 - sum(l.height for l in layers) - 24
    for layer in layers:
        img.alpha_composite(layer, (32, y))
        y += layer.height - 4
    # Stripes as long as the first line, the yellow one a little shorter.
    red_end = 32 + layers[0].width - 20
    draw = ImageDraw.Draw(img)
    draw.polygon([(52, y + 10), (red_end + 9, y + 10), (red_end, y + 17), (43, y + 17)], fill=RED)
    yel_end = 32 + round(layers[0].width * 0.8) - 20
    draw.polygon([(47, y + 23), (yel_end + 9, y + 23), (yel_end, y + 30), (38, y + 30)], fill=YELLOW)
    return img.convert("RGB")


def compare_banner(ps1: Image.Image, ps2: Image.Image) -> Image.Image:
    """PS1 on the left, PS2 on the right, split by a slanted white seam through
    the car, with the slogan across the top and a label at the foot of each side."""
    _, _, fx, fy, zoom, seam = COMPARE
    size = BANNER_SIZE
    a = cover(ps1, size, fx, fy, zoom=zoom)
    b = cover(ps2, size, fx, fy, zoom=zoom)
    w, h = size
    tilt = 24  # px the seam leans over the banner's height
    x0 = w * seam
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).polygon([(x0 + tilt, 0), (w, 0), (w, h), (x0 - tilt, h)], fill=255)
    img = Image.composite(b, a, mask)
    img = shade(img, 0.65, 0.0).convert("RGBA")
    title = slanted_text(COMPARE_SLOGAN, 30, (255, 255, 255))
    img.alpha_composite(title, ((w - title.width) // 2, 18))
    draw = ImageDraw.Draw(img)
    draw.line([(x0 + tilt, 0), (x0 - tilt, h)], fill=(255, 255, 255), width=6)
    for text, x in (("PS1", x0 - tilt - 150), ("PS2", x0 - tilt + 34)):
        img.alpha_composite(slanted_text(text, 44, YELLOW), (round(x), h - 84))
    return img.convert("RGB")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--shots", default=default_shots_dir())
    args = parser.parse_args()

    def shot(name: str) -> Image.Image:
        path = os.path.join(args.shots, name + ".png")
        if not os.path.isfile(path):
            sys.exit(f"missing shot {path}: run tests/screenshot_store.gd first")
        return Image.open(path).convert("RGB")

    os.makedirs(os.path.join(OUT, "screenshots"), exist_ok=True)
    out = {}
    p = PICKS["header"]
    out["header_capsule"] = capsule(shot(p[0]), p, (920, 430), (470, 300), "right", 0.1, 0.3)
    out["library_header"] = out["header_capsule"]
    p = PICKS["main"]
    out["main_capsule"] = capsule(shot(p[0]), p, (1232, 706), (600, 380), "left", 0.1, 0.3)
    p = PICKS["small"]
    out["small_capsule"] = capsule(shot(p[0]), p, (462, 174), (440, 164), "center", 0.45, 0.6)
    p = PICKS["vertical"]
    out["vertical_capsule"] = capsule(shot(p[0]), p, (748, 896), (660, 340), "top", 0.6, 0.0)
    p = PICKS["library_capsule"]
    out["library_capsule"] = capsule(shot(p[0]), p, (600, 900), (540, 280), "top", 0.6, 0.0)
    p = PICKS["background"]
    bg = cover(shot(p[0]), (1438, 810), p[1], p[2]).filter(ImageFilter.GaussianBlur(6))
    out["page_background"] = shade(bg, 0.45, 0.75)
    p = PICKS["hero"]
    out["library_hero"] = cover(shot(p[0]), (3840, 1240), p[1], p[2])
    for name, img in out.items():
        img.save(os.path.join(OUT, name + ".png"))

    logo = Image.open(LOGO).convert("RGBA")
    logo.resize((1280, round(logo.height * 1280 / logo.width)), Image.LANCZOS).save(
        os.path.join(OUT, "library_logo.png"))
    icon = Image.new("RGBA", (make_icon.S, make_icon.S), (8, 10, 16, 255))
    icon.alpha_composite(make_icon.build())
    icon.convert("RGB").resize((184, 184), Image.LANCZOS).save(
        os.path.join(OUT, "community_icon.jpg"), quality=95)

    shots_out = os.path.join(OUT, "screenshots")
    for old in os.listdir(shots_out):
        os.remove(os.path.join(shots_out, old))
    for i, name in enumerate(SCREENSHOTS, 1):
        shutil.copyfile(os.path.join(args.shots, name + ".png"),
                        os.path.join(shots_out, f"{i:02d}_{name}.png"))
    banners = os.path.join(OUT, "banners")
    os.makedirs(banners, exist_ok=True)
    for old in os.listdir(banners):
        os.remove(os.path.join(banners, old))
    compare_banner(shot(COMPARE[0]), shot(COMPARE[1])).save(os.path.join(banners, "01_ps1_or_ps2.png"))
    for name, shot_name, fx, fy, lines in BANNERS:
        slogan(cover(shot(shot_name), BANNER_SIZE, fx, fy), lines).save(os.path.join(banners, name + ".png"))
    print(f"wrote {len(out) + 2} images, {len(SCREENSHOTS)} screenshots and {len(BANNERS) + 1} banners to store/")


if __name__ == "__main__":
    main()
