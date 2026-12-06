#!/usr/bin/env python3
"""Makes the FAKE inputs for the sample cut: placeholder covers and placeholder
gameplay "captures" (ffmpeg test patterns labelled FAKE GAMEPLAY). Nothing real.

    python3 shared/sample/make_sample.py
Writes cuts/sample/assets/covers/*.png and capture/sample_clips/*.avi (not committed).
"""
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))
from content_sample import CLIPS_SRC, TITLES  # noqa: E402

FONT = str(ROOT / "shared/assets/fonts/NotoSans-Black.ttf")
CUT = ROOT / "cuts" / "sample"
SOURCES = ["testsrc2", "mandelbrot", "rgbtestsrc", "life=s=480x270:mold=10:r=30:ratio=0.1:death_color=#C83232:life_color=#00ff00",
           "gradients=s=1920x1080:r=30:speed=0.02", "cellauto=s=480x270:r=30:rule=110"]


def covers():
    d = CUT / "assets" / "covers"
    d.mkdir(parents=True, exist_ok=True)
    big = ImageFont.truetype(FONT, 120)
    for i, (k, title) in enumerate(TITLES.items()):
        im = Image.new("RGB", (1080, 1080))
        px = im.load()
        h = (i * 20) % 360
        c = Image.new("HSV", (1, 1), (int(h / 360 * 255), 200, 230)).convert("RGB").getpixel((0, 0))
        for y in range(1080):
            for x in range(0, 1080):
                t = (x + y) / 2160
                px[x, y] = tuple(int(v * (1 - 0.55 * t)) for v in c)
        dr = ImageDraw.Draw(im)
        dr.ellipse((190, 120, 890, 820), outline="white", width=18)
        dr.text((540, 470), "?", font=ImageFont.truetype(FONT, 420), fill="white", anchor="mm")
        words = title.upper().split()
        dr.multiline_text((540, 930), "\n".join([" ".join(words[:2]), " ".join(words[2:])]).strip(), font=big,
                          fill="white", anchor="mm", align="center") if len(words) > 2 else \
            dr.text((540, 940), title.upper(), font=big, fill="white", anchor="mm")
        dr.text((60, 30), "FAKE COVER", font=ImageFont.truetype(FONT, 48), fill="white")
        im.save(d / f"{k}.png")


def clip(name, i, secs):
    out = CLIPS_SRC / f"{name}.avi"
    if out.exists():
        return
    src = SOURCES[i % len(SOURCES)]
    vf = (f"scale=1920:1080,hue=h={(i * 40) % 360},"
          f"drawbox=x='mod(t*300+{i * 97},1700)':y='540+300*sin(t*3+{i})':w=220:h=220:color=white@0.85:t=fill,"
          f"drawtext=fontfile={FONT}:text='FAKE GAMEPLAY - {name.upper()}':fontcolor=white:fontsize=64:"
          f"box=1:boxcolor=black@0.5:x=60:y=60,"
          f"drawtext=fontfile={FONT}:text='%{{n}}':fontcolor=yellow:fontsize=96:x=w-tw-60:y=h-th-60")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "lavfi", "-i", src + ("=r=30" if "=" not in src else ""),
                    "-t", str(secs), "-vf", vf, "-r", "30", "-pix_fmt", "yuvj420p", "-c:v", "mjpeg", "-q:v", "4",
                    str(out)], check=True)
    print("fake clip", out.name)


if __name__ == "__main__":
    CLIPS_SRC.mkdir(parents=True, exist_ok=True)
    covers()
    for i, k in enumerate(TITLES):
        clip(k, i, 14)
    clip("launcher", 3, 45)
