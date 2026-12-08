"""Builds the Steam store trailer: records the shots, adds captions and music.

1. Records every shot in SEQUENCE with Godot's movie maker and
   tests/record_trailer.gd (one windowed run per shot, off-screen, about a
   minute each) into build/trailer/clips/. Clips that already exist are kept;
   pass their names to --record to film them again.
2. Cuts each clip to its shot, lays its caption over it (the slanted white
   text and red / yellow stripes of the store banners), and adds a logo card
   at the end.
3. Puts the music under it, timed so the song's own ending lands on the logo,
   with the cars' sound quieter underneath, levelled to -14 LUFS, and writes
   build/trailer/rrs_trailer.mp4: 1920 x 1080, 60 fps, H.264 + AAC, as Steam
   asks for.

The trailer stays in build/ (git-ignored): it carries the licensed music,
which must not go into the public repo. Run from the repo root:

    python tools/make_trailer.py [--record launch night ...] [--godot <exe>]

Needs Godot 4.7, ffmpeg and ffprobe on the PATH (or --godot / --ffmpeg), the
soundtrack MP3s in soundtrack/, and Pillow.
"""
import argparse
import os
import shutil
import subprocess
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_store_art as art  # noqa: E402  (slanted caption text, logo, colours)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "build", "trailer")
CLIPS = os.path.join(OUT, "clips")
SIZE = (1920, 1080)
FPS = 60

# Shots in trailer order, from SHOTS in tests/record_trailer.gd, with the
# caption shown over each ("" for none).
SEQUENCE = [
    ("launch", "FEEL THE WEIGHT."),
    ("chase", "22 CARS."),
    ("gravel", "8 TRACKS. TARMAC AND GRAVEL."),
    ("night", "MORNING TO MIDNIGHT."),
    ("fog", "SUN, HAZE AND FOG."),
    ("looks", "PS1 OR PS2? SWITCH ANY TIME."),
    ("split", "RACE A FRIEND. SPLIT-SCREEN."),
    ("finale", "SIX RACES. RANDOM TRACKS."),
]
END_CARD = 4.0  # seconds of logo at the end
MUSIC = os.path.join(ROOT, "soundtrack", "gr0za-racing-racing-speed-brass-music-610347.mp3")
CAR_SOUND = 0.35  # the cars' sound under the music, 0-1
LOOK_SWITCH = 1.5  # s between PS1 / PS2 switches in the "looks" shot; matches tests/record_trailer.gd


def run(cmd: list) -> None:
    """Runs a command and stops with its output if it fails."""
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        sys.exit(f"failed: {' '.join(cmd[:4])} …\n{result.stdout[-2000:]}\n{result.stderr[-2000:]}")


def record(godot: str, shot: str) -> None:
    """Films one shot into clips/<shot>.avi and saves its cut as clips/<shot>.cut."""
    avi = os.path.join(CLIPS, shot + ".avi")
    override = os.path.join(ROOT, "override.cfg")
    with open(override, "w", encoding="utf-8") as f:
        f.write("[display]\nwindow/size/no_focus=true\n")
    try:
        result = subprocess.run([godot, "--path", ROOT, "--position", "-2500,0", "--resolution", "1920x1080",
                                 "--write-movie", avi, "--fixed-fps", str(FPS), "-s", "res://tests/record_trailer.gd",
                                 "--", f"--shot={shot}"], capture_output=True, text=True, timeout=900)
    finally:
        os.remove(override)
    cut = [line for line in result.stdout.splitlines() if line.startswith("TRAILER_CUT")]
    if not cut or not os.path.isfile(avi):
        sys.exit(f"recording {shot} failed:\n{result.stdout[-2000:]}")
    with open(os.path.join(CLIPS, shot + ".cut"), "w", encoding="utf-8") as f:
        f.write(cut[-1].split(" ", 1)[1])
    print(f"recorded {shot}")


def caption_png(text: str, path: str) -> None:
    """A transparent 1920 x 1080 layer with the caption in the lower left over a soft dark band."""
    img = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    band = Image.new("L", (1, 300))
    for y in range(300):
        band.putpixel((0, y), round(150 * y / 299))
    img.paste(Image.new("RGBA", (SIZE[0], 300), (8, 10, 16, 255)), (0, SIZE[1] - 300), band.resize((SIZE[0], 300)))
    layer = art.slanted_text(text, 64, (255, 255, 255))
    x, y = 60, SIZE[1] - 110 - layer.height
    img.alpha_composite(layer, (x, y))
    y += layer.height + 2
    end = x + layer.width - 30
    draw = ImageDraw.Draw(img)
    draw.polygon([(x + 30, y + 10), (end + 12, y + 10), (end, y + 20), (x + 18, y + 20)], fill=art.RED)
    end = x + round(layer.width * 0.8) - 30
    draw.polygon([(x + 24, y + 28), (end + 12, y + 28), (end, y + 38), (x + 12, y + 38)], fill=art.YELLOW)
    img.save(path)


def look_label_png(text: str, path: str) -> None:
    """A transparent 1920 x 1080 layer with a big PS1 / PS2 tag in the top right."""
    img = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    layer = art.slanted_text(text, 96, art.YELLOW)
    img.alpha_composite(layer, (SIZE[0] - layer.width - 60, 50))
    img.save(path)


def end_card_png(path: str) -> None:
    """The logo, centred on black."""
    img = Image.new("RGBA", SIZE, (0, 0, 0, 255))
    logo = art.logo_fit(1000, 520)
    img.alpha_composite(logo, ((SIZE[0] - logo.width) // 2, (SIZE[1] - logo.height) // 2))
    img.convert("RGB").save(path)


def segment(ffmpeg: str, shot: str, text: str, path: str) -> float:
    """Cuts one clip to its shot, overlays its caption, and returns its length (s)."""
    with open(os.path.join(CLIPS, shot + ".cut"), encoding="utf-8") as f:
        first, last = (int(v) for v in f.read().split())
    start, length = first / FPS, (last - first) / FPS
    fade = 0.2
    vf = (f"[0:v]trim=start={start}:duration={length},setpts=PTS-STARTPTS,fps={FPS},"
          f"scale={SIZE[0]}:{SIZE[1]},fade=in:st=0:d={fade},fade=out:st={length - fade}:d={fade}[v0]")
    af = (f"[0:a]atrim=start={start}:duration={length},asetpts=PTS-STARTPTS,"
          f"aresample=48000,afade=in:st=0:d={fade},afade=out:st={length - fade}:d={fade}[a]")
    inputs = ["-i", os.path.join(CLIPS, shot + ".avi")]
    if text:
        png = os.path.join(OUT, f"caption_{shot}.png")
        caption_png(text, png)
        inputs += ["-loop", "1", "-t", str(length), "-i", png]
        vf += (f";[1:v]format=rgba,fade=in:st=0.35:d=0.35:alpha=1,"
               f"fade=out:st={length - 0.7}:d=0.35:alpha=1[c];[v0][c]overlay=0:0[v]")
    else:
        vf += ";[v0]null[v]"
    if shot == "looks":
        # Tag which look is on screen, flipping on the same beat as the game.
        n = inputs.count("-i")  # input index of the PS1 tag; the PS2 tag follows
        for look in ("PS1", "PS2"):
            png = os.path.join(OUT, f"look_{look}.png")
            look_label_png(look, png)
            inputs += ["-loop", "1", "-t", str(length), "-i", png]
        on = f"lt(mod(t,{2 * LOOK_SWITCH}),{LOOK_SWITCH})"
        vf = vf[:-len("[v]")] + "[vc]"
        vf += (f";[vc][{n}:v]overlay=0:0:enable='{on}'[vp];"
               f"[vp][{n + 1}:v]overlay=0:0:enable='not({on})'[v]")
    run([ffmpeg, "-v", "error", "-y", *inputs, "-filter_complex", vf + ";" + af, "-map", "[v]", "-map", "[a]",
         "-c:v", "libx264", "-crf", "12", "-preset", "fast", "-pix_fmt", "yuv420p",
         "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "2", path])
    return length


def end_segment(ffmpeg: str, path: str) -> None:
    """The logo card with silent audio, fading in."""
    png = os.path.join(OUT, "end_card.png")
    end_card_png(png)
    run([ffmpeg, "-v", "error", "-y", "-loop", "1", "-t", str(END_CARD), "-framerate", str(FPS), "-i", png,
         "-f", "lavfi", "-t", str(END_CARD), "-i", "anullsrc=r=48000:cl=stereo",
         "-vf", "fade=in:st=0:d=0.6,format=yuv420p", "-c:v", "libx264", "-crf", "12", "-preset", "fast",
         "-c:a", "pcm_s16le", "-shortest", path])


def duration(ffprobe: str, path: str) -> float:
    """Length of a media file in seconds."""
    out = subprocess.run([ffprobe, "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                         capture_output=True, text=True).stdout
    return float(out.strip())


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--record", nargs="*", default=[], help="shots to film again")
    parser.add_argument("--godot", default=shutil.which("godot") or "")
    parser.add_argument("--ffmpeg", default=shutil.which("ffmpeg") or "ffmpeg")
    parser.add_argument("--ffprobe", default=shutil.which("ffprobe") or "ffprobe")
    args = parser.parse_args()
    if not os.path.isfile(MUSIC):
        sys.exit(f"missing music {MUSIC}: the soundtrack MP3s are kept off the repo")
    os.makedirs(CLIPS, exist_ok=True)

    for shot, _ in SEQUENCE:
        have = os.path.isfile(os.path.join(CLIPS, shot + ".avi")) and os.path.isfile(os.path.join(CLIPS, shot + ".cut"))
        if shot in args.record or not have:
            if not args.godot:
                sys.exit("Godot not found: pass --godot <path to Godot_console.exe>")
            record(args.godot, shot)

    parts, total = [], 0.0
    for i, (shot, text) in enumerate(SEQUENCE):
        path = os.path.join(OUT, f"part_{i:02d}.mkv")
        total += segment(args.ffmpeg, shot, text, path)
        parts.append(path)
    end = os.path.join(OUT, "part_end.mkv")
    end_segment(args.ffmpeg, end)
    parts.append(end)
    total += END_CARD
    listing = os.path.join(OUT, "parts.txt")
    with open(listing, "w", encoding="utf-8") as f:
        f.writelines(f"file '{p.replace(os.sep, '/')}'\n" for p in parts)
    joined = os.path.join(OUT, "joined.mkv")
    run([args.ffmpeg, "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", listing, "-c", "copy", joined])

    # The music starts early enough that its ending lands on the logo card.
    music_start = max(0.0, duration(args.ffprobe, MUSIC) - total - 1.0)
    trailer = os.path.join(OUT, "rrs_trailer.mp4")
    mix = (f"[1:a]atrim=start={music_start}:duration={total},asetpts=PTS-STARTPTS,aresample=48000,"
           f"afade=in:st=0:d=0.4,afade=out:st={total - 2.0}:d=2.0[m];"
           f"[0:a]volume={CAR_SOUND}[g];[m][g]amix=inputs=2:duration=first:normalize=0,"
           f"loudnorm=I=-14:TP=-1.5:LRA=11,aresample=48000[a]")  # -14 LUFS, peaks under -1.5 dB
    run([args.ffmpeg, "-v", "error", "-y", "-i", joined, "-i", MUSIC, "-filter_complex", mix,
         "-map", "0:v", "-map", "[a]", "-c:v", "libx264", "-crf", "18", "-preset", "slow", "-pix_fmt", "yuv420p",
         "-r", str(FPS), "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", trailer])
    print(f"wrote build/trailer/rrs_trailer.mp4 ({total:.1f} s)")


if __name__ == "__main__":
    main()
