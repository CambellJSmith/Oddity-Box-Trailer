#!/usr/bin/env python3
"""Builds the COMIC cut's edit decision list (edl.json) and cuts its clips.

The shared trailer content (games, chapters, taglines and vetted
in-points are read from ../../shared/content.py), told as a comic book at
90 BPM: 1 beat = 20 frames at 30 fps.

Each genre chapter is one comic PAGE: the page slides in showing every
game's cover art in its panel, the camera zooms panel to panel as each one
comes alive (5 beats per game), then pulls back to the whole page with every
panel playing its second moment.

Usage:  python3 build_edl.py [--no-cut]
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CLIPS_OUT = HERE / "clips"
FPS = 30
BEAT_FRAMES = 20
BPM = 60.0 * FPS / BEAT_FRAMES  # 90
BEAT_S = BEAT_FRAMES / FPS

# The games, taglines, chapters, crops and montage are shared by every cut.
sys.path.insert(0, str(HERE.parent.parent / "shared"))
from content import (CLIPS_SRC, CROPS, NEW_GAMES, NO_CROP, RAPID,  # noqa: E402
                     SECTIONS, SHARD_SHOTS, TITLES)

# A comic sound effect for every game, in chapter order.
SFX = {
    "SHOOT IT!": ["BLAM!", "ZAP!", "KRAK!", "BOOM!"],
    "PUNCH IT!": ["POW!", "WHAM!", "THWACK!"],
    "RACE IT!": ["VROOM!", "ZOOOM!", "SKRRT!"],
    "BUILD IT!": ["CLANK!", "SPLORT!", "SNIP!"],
    "SOLVE IT!": ["CLICK!", "DING!", "PLINK!", "HMM?"],
    "PARTY IT!": ["WHOOO!", "SLAP!", "RIIIP!"],
    "EXPLORE IT!": ["WHOOSH!", "CREAK!", "FWOOSH!"],
    "FRESH IN THE BOX!": ["STACK!", "CRUNCH!", "BOING!", "WHOA!"],
}
RAPID_SFX = ["POW!", "ZING!", "BAM!", "WHAM!", "ZAP!", "KAPOW!", "BOOM!", "ZOOM!", "SPLAT!", "BONK!", "CRASH!", "YEAH!"]
GAME_BEATS = 5
REVEAL_BEATS = 3
HEADER_BEATS = 2

events = []
beat = 0
cuts = {}


def add(kind, beats, **kw):
    global beat
    ev = {"kind": kind, "start": beat, "beats": beats}
    ev.update(kw)
    events.append(ev)
    beat += beats


def clip(game, t, beats, speed=1):
    nocrop = (game, t) in NO_CROP
    base = f"{game}_{t.split(':', 1)[1]}" if isinstance(t, str) else f"{game}_{int(round(t * 10)):04d}"
    cid = base + (f"_x{speed}" if speed != 1 else "") + f"_{beats}b"
    cuts[cid] = (game, t, beats * BEAT_S, speed, nocrop)
    return cid


# --- Cover: a rattling box, then KA-BOOM ----------------------------------------
add("cover", 4, text="WHAT'S IN THE BOX?!")
add("boom", 4)
add("caption", 2, words=["ONE", "BOX."], color="yellow")
add("caption", 2, words=["ENDLESS", "ODDITIES!"], color="red")
# --- One comic page per chapter ------------------------------------------------
for ci, (word, color, games) in enumerate(SECTIONS):
    panels = []
    for gi, (game, tagline, (ta, sa), (tb, sb)) in enumerate(games):
        panels.append({
            "game": game, "title": TITLES[game], "tagline": tagline, "new": game in NEW_GAMES,
            "sfx": SFX[word][gi % len(SFX[word])],
            "clip_a": clip(game, ta, GAME_BEATS, sa), "clip_b": clip(game, tb, REVEAL_BEATS, sb),
        })
    add("page", HEADER_BEATS + GAME_BEATS * len(panels) + REVEAL_BEATS, text=word, color=color,
        panels=panels, first=ci == 0, new=word.startswith("FRESH"),
        header=HEADER_BEATS, per_game=GAME_BEATS, reveal=REVEAL_BEATS)
add("tbc", 2, words=["MORE", "ON THE WAY!"])
add("bursts", 4, words=["SOLO!", "CO-OP!", "VERSUS!", "PARTY!"])
for i, (game, t) in enumerate(RAPID[:12]):
    add("strip", 1, clip=clip(game, t, 1), game=game, title=TITLES[game], index=i, sfx=RAPID_SFX[i])
cuts["launcher_carousel_x2_6b"] = ("launcher", 9.5, 6 * BEAT_S, 2, False)
add("launcher", 6, clip="launcher_carousel_x2_6b", text="ONE BOX. ALL THE ODDITIES.")
add("grid", 8, text="THE BOX KEEPS GROWING!")
add("end", 10, text="ON STEAM")

edl = {"bpm": BPM, "fps": FPS, "beat_frames": BEAT_FRAMES, "total_beats": beat, "events": events}
(HERE / "edl.json").write_text(json.dumps(edl, indent=1))
print(f"{len(events)} events, {beat} beats = {beat * BEAT_S:.1f}s, {len(cuts)} cuts")


def cut(cid, game, t, dur, speed, nocrop=False):
    # Theora: the only video format Godot plays. q6 is invisible after the
    # final 100 MB encode and about half the size of q9.
    out = CLIPS_OUT / f"{cid}.ogv"
    if out.exists():
        return
    if isinstance(t, str) and t.startswith("still:"):
        img = (SHARD_SHOTS / (t.split(":", 1)[1] + ".png")).resolve()
        frames = int((dur + 0.3) * FPS)
        vf = (f"scale=3840:2160,zoompan=z='1+0.0015*on':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)'"
              f":d={frames}:s=1920x1080:fps={FPS}")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-loop", "1", "-i", str(img), "-vf", vf,
                        "-frames:v", str(frames), "-c:v", "libtheora", "-q:v", "6", str(out)], check=True)
        print("still", out.name)
        return
    filters = []
    if game in CROPS and not nocrop:
        z, cx, cy = CROPS[game]
        w, h = int(1920 / z) // 2 * 2, int(1080 / z) // 2 * 2
        x = max(0, min(1920 - w, int(cx - w / 2)))
        y = max(0, min(1080 - h, int(cy - h / 2)))
        filters.append(f"crop={w}:{h}:{x}:{y}")
    if speed != 1:
        filters.append(f"setpts=PTS/{speed}")
    filters += ["scale=1920:1080:flags=lanczos", f"fps={FPS}"]
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-ss", f"{t:.3f}", "-t", f"{dur * speed + 0.3:.3f}",
                    "-i", str(CLIPS_SRC / f"{game}.avi"), "-an", "-vf", ",".join(filters),
                    "-c:v", "libtheora", "-q:v", "6", str(out)], check=True)
    print("cut", out.name)


if "--no-cut" not in sys.argv:
    CLIPS_OUT.mkdir(exist_ok=True)
    for cid, (game, t, dur, speed, nocrop) in cuts.items():
        cut(cid, game, t, dur, speed, nocrop)
