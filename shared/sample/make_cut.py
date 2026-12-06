#!/usr/bin/env python3
"""Makes cuts/sample/: the starter cut set to the lofi song, reading the FAKE
content in content_sample.py and the fake covers/clips from make_sample.py.

    python3 shared/sample/make_sample.py && python3 shared/sample/make_cut.py
    cuts/sample/render.sh
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
STARTER = ROOT / "shared" / "starter"
sys.path.insert(0, str(ROOT / "music"))
from covers import FRAMES  # noqa: E402

STYLE = "lofi"
LAYOUT = dict(logo=4, slam=2, card=4, game=8, rapid=2, launcher=8, grid=8, end=10)
cut = ROOT / "cuts" / "sample"
cut.mkdir(exist_ok=True)
subs = {"@STYLE@": STYLE, "@NAME@": "Sample", "@FRAMES@": str(FRAMES[STYLE]),
        "@BPM@": f"{1800 / FRAMES[STYLE]:.4g}", "@LAYOUT@": repr(LAYOUT)}
for fn in ["build_edl.py", "make_music.py", "trailer.gd", "render.sh", "preview.sh", "project.godot", "trailer.tscn"]:
    text = (STARTER / fn).read_text()
    for k, v in subs.items():
        text = text.replace(k, v)
    text = text.replace("from content import", f"sys.path.insert(0, str(ROOT / 'shared' / 'sample'))\nfrom content_sample import")
    text = text.replace("Oddity Box Trailer (", "Oddity Box Trailer SAMPLE (")
    (cut / fn).write_text(text)
    shutil.copymode(STARTER / fn, cut / fn)
# assets: the shared ones, except covers (the sample has its own fake ones)
assets = cut / "assets"
assets.mkdir(exist_ok=True)
for item in (ROOT / "shared" / "assets").iterdir():
    if item.name != "covers" and not (assets / item.name).exists():
        os.symlink(os.path.relpath(item, assets), assets / item.name)
(cut / "render.sh").write_text((cut / "render.sh").read_text().replace("Oddity_Box_Trailer_lofi", "Oddity_Box_Trailer_Sample"))
subprocess.run([sys.executable, cut / "build_edl.py"], check=True)
subprocess.run([sys.executable, cut / "make_music.py"], check=True)
