#!/usr/bin/env python3
"""Synthesizes the Orchestral cut's soundtrack (audio/beat.wav) from edl.json.

The orchestral cover of the Oddity Box theme, from ../../music/covers.py, laid on
this edit: the box motif under the cold open, the theme from the logo, the
key lift on the montage's first cut, and the end motif over the end card.
To change the arrangement, change the style in covers.py (the standalone song
in music/songs/ changes with it).
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "music"))
import covers  # noqa: E402

STYLE = "orchestral"
edl = json.loads((HERE / "edl.json").read_text())
(HERE / "audio").mkdir(exist_ok=True)
covers.STYLES[STYLE](covers.Form.from_edl(STYLE, edl), HERE / "audio" / "beat.wav", mp3=False)
