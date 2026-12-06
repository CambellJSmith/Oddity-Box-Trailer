#!/usr/bin/env python3
"""Sets up a trailer cut for one of the covers in music/covers.py.

    python3 shared/starter/new_cut.py <style> [<style> ...]

makes cuts/<style>/ from the files beside this script: build_edl.py on the
song's beat grid, make_music.py that plays the song on the edit,
render.sh / preview.sh, the Godot project and a STARTER trailer.gd (plain
placeholders for every event, to be replaced with the cut's own look). It then
builds edl.json and audio/beat.wav. Every cut must ALSO get its vertical
short (30-45 s, 1080x1920, logo + QR always on screen): see shared/formats.py,
which `python3 shared/check_formats.py` enforces. An existing cut folder is never touched.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "music"))
from covers import FRAMES  # noqa: E402

NAMES = {"orchestral": "Orchestral", "lofi": "LoFi", "rock": "Rock", "bossa": "Bossa",
         "reggae": "Reggae", "dnb": "DnB"}
# Beats per event, picked per tempo so each long cut runs 150-180 s.
LAYOUTS = {
    "orchestral": dict(logo=4, slam=2, card=2, game=6, rapid=1, launcher=8, grid=8, end=10),
    "lofi": dict(logo=4, slam=2, card=2, game=5, rapid=1, launcher=6, grid=6, end=8),
    "rock": dict(logo=8, slam=4, card=4, game=8, rapid=2, launcher=12, grid=12, end=16),
    "bossa": dict(logo=8, slam=4, card=4, game=7, rapid=2, launcher=12, grid=12, end=16),
    "reggae": dict(logo=4, slam=2, card=2, game=4, rapid=1, launcher=6, grid=6, end=8),
    "dnb": dict(logo=8, slam=4, card=4, game=10, rapid=2, launcher=16, grid=16, end=24),
}
FILES = ["build_edl.py", "make_music.py", "trailer.gd", "render.sh", "preview.sh", "project.godot",
         "trailer.tscn"]


def make(style):
    cut = ROOT / "cuts" / style
    if cut.exists():
        print(f"cuts/{style} already exists; left alone")
        return
    cut.mkdir()
    subs = {"@STYLE@": style, "@NAME@": NAMES[style], "@FRAMES@": str(FRAMES[style]),
            "@BPM@": f"{1800 / FRAMES[style]:.4g}", "@LAYOUT@": repr(LAYOUTS[style])}
    for fn in FILES:
        text = (HERE / fn).read_text()
        for k, v in subs.items():
            text = text.replace(k, v)
        (cut / fn).write_text(text)
        shutil.copymode(HERE / fn, cut / fn)
    os.symlink("../../shared/assets", cut / "assets")
    subprocess.run([sys.executable, cut / "build_edl.py", "--no-cut"], check=True)
    subprocess.run([sys.executable, cut / "make_music.py"], check=True)


if __name__ == "__main__":
    for s in sys.argv[1:] or sys.exit(__doc__):
        make(s)
