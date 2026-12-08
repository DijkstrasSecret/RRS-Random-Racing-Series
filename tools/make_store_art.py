"""Builds the Steam store images from in-game shots and the logo.

Takes the shots saved by tests/screenshot_store.gd (Godot's user://
screenshots/store folder), picks the ones named in PICKS below, and writes
every image Steam asks for into store/ at its exact size (the list and the
rules are in docs/design/steam_store_page.md). Capsules show only game art
and the logo, as Steam requires. The shots are scaled with nearest-neighbour
filtering, so the PS1 pixels stay sharp. Run from the repo root:

    python tools/make_store_art.py [--shots <folder with the shots>]

Writes store/*.png, store/community_icon.jpg and store/screenshots/*.png.
Needs Pillow (pip install pillow).
"""
import argparse
import os
import shutil
import sys

from PIL import Image, ImageFilter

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


def cover(img: Image.Image, size: tuple, fx: float, fy: float) -> Image.Image:
    """Scales `img` to cover `size` (nearest-neighbour) and crops around the focus point."""
    w, h = size
    scale = max(w / img.width, h / img.height)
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
    print(f"wrote {len(out) + 2} images and {len(SCREENSHOTS)} screenshots to store/")


if __name__ == "__main__":
    main()
