"""Builds the app icon from the logo: the checkered flag and the "RRS"
letters on a dark rounded tile, with a red and a yellow stripe.

Writes assets/ui/icon.png (256 px, the window / taskbar icon set in
project.godot) and assets/ui/icon.ico (16-256 px, the Windows .exe icon,
set as the export preset's application/icon). Run from the repo root:
    python tools/make_icon.py
Needs Pillow (pip install pillow).
"""
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI = os.path.join(ROOT, "assets", "ui")
S = 1024  # working size in pixels; scaled down at the end


def build() -> Image.Image:
    logo = Image.open(os.path.join(UI, "logo.png")).convert("RGBA")
    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(icon)
    draw.rounded_rectangle((0, 0, S - 1, S - 1), radius=180, fill=(14, 16, 24, 255))
    # The checkered flag from the top of the logo.
    flag = logo.crop((440, 0, 1548, 280))
    fw = int(S * 0.92)
    flag = flag.resize((fw, int(flag.height * fw / flag.width)), Image.LANCZOS)
    icon.alpha_composite(flag, ((S - fw) // 2, 230))
    # The "RRS" letters.
    letters = logo.crop((50, 295, 1480, 592))
    lw = int(S * 0.96)
    letters = letters.resize((lw, int(letters.height * lw / letters.width)), Image.LANCZOS)
    icon.alpha_composite(letters, ((S - lw) // 2, 410))
    # Red and yellow stripes under the letters, as in the logo.
    draw = ImageDraw.Draw(icon)
    draw.rounded_rectangle((110, 710, S - 110, 742), radius=16, fill=(230, 40, 30, 255))
    draw.rounded_rectangle((110, 760, S - 110, 792), radius=16, fill=(255, 199, 51, 255))
    return icon


def main() -> None:
    icon = build()
    icon.resize((256, 256), Image.LANCZOS).save(os.path.join(UI, "icon.png"))
    icon.save(os.path.join(UI, "icon.ico"), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("wrote assets/ui/icon.png and assets/ui/icon.ico")


if __name__ == "__main__":
    main()
