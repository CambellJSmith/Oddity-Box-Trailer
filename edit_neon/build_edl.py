#!/usr/bin/env python3
"""Builds the NEON cut's edit decision list (edl.json) and cuts its clips.

Same content as the original trailer: the same games, chapters, taglines and
vetted in-points, which are read straight from ../edit/build_edl.py so the
two cuts never drift apart. The presentation is different, and so is the
timing: 112.5 BPM, so 1 beat = 16 frames at 30 fps.

Per game: one 6-beat spotlight (slanted panel intro that blows up to full
frame). Each chapter closes on a 4-beat split-screen mosaic of its games'
second moments. The rapid-fire montage plays as a VHS fast-forward.

Usage:  python3 build_edl.py [--no-cut]
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ORIG = HERE.parent / "edit" / "build_edl.py"
CLIPS_SRC = HERE.parent / "capture" / "clips"
CLIPS_OUT = HERE / "clips"
FPS = 30
BEAT_FRAMES = 16
BPM = 60.0 * FPS / BEAT_FRAMES  # 112.5
BEAT_S = BEAT_FRAMES / FPS

# Shared content (SECTIONS, TITLES, CROPS, RAPID, NEW_GAMES, NO_CROP, SHARD_SHOTS):
# run only the data half of the original script.
_src = ORIG.read_text().split("events = []")[0]
_ns = {"__file__": str(ORIG)}
exec(_src, _ns)
SECTIONS, TITLES, CROPS = _ns["SECTIONS"], _ns["TITLES"], _ns["CROPS"]
RAPID, NEW_GAMES, NO_CROP = _ns["RAPID"], _ns["NEW_GAMES"], _ns["NO_CROP"]
SHARD_SHOTS = HERE.parent / "edit" / _ns["SHARD_SHOTS"]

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


# --- Cold open: a VHS tape, a neon box, the lid comes off -----------------------
add("vhs_box", 4, text="WHAT'S IN THE BOX?")
add("box_open", 4)
add("logo_hold", 4)
add("slam", 2, words=["ONE", "BOX."], color="cyan")
add("slam", 2, words=["ENDLESS", "ODDITIES!"], color="pink")
# --- Chapters: spotlight each game, then a split-screen of the chapter ------------
n = 0
for word, color, games in SECTIONS:
    add("card", 2, text=word, color=color, new=word.startswith("FRESH"))
    tiles = []
    for game, tagline, (ta, sa), (tb, sb) in games:
        add("game", 6, clip=clip(game, ta, 6, sa), game=game, title=TITLES[game],
            tagline=tagline, color=color, new=game in NEW_GAMES, flip=n % 2)
        tiles.append({"clip": clip(game, tb, 4, sb), "game": game, "title": TITLES[game],
                      "new": game in NEW_GAMES})
        n += 1
    add("mosaic", 4, tiles=tiles, color=color)
add("slam", 2, words=["MORE", "ON THE WAY!"], color="yellow")
# --- Ways to play: neon signs ---------------------------------------------------
add("signs", 4, words=["SOLO!", "CO-OP!", "VERSUS!", "PARTY!"])
# --- Fast-forward montage -----------------------------------------------------
for i, (game, t) in enumerate(RAPID):
    add("ff", 1, clip=clip(game, t, 1), game=game, title=TITLES[game], index=i)
# --- Launcher on a CRT, the growing library, end card ---------------------------
cuts["launcher_carousel_x2_8b"] = ("launcher", 9.5, 8 * BEAT_S, 2, False)
add("launcher", 8, clip="launcher_carousel_x2_8b", text="ONE BOX. ALL THE ODDITIES.")
add("grid", 10, text="THE BOX KEEPS GROWING")
add("end", 12, text="ON STEAM")

edl = {"bpm": BPM, "fps": FPS, "beat_frames": BEAT_FRAMES, "total_beats": beat, "events": events}
(HERE / "edl.json").write_text(json.dumps(edl, indent=1))
print(f"{len(events)} events, {beat} beats = {beat * BEAT_S:.1f}s, {len(cuts)} cuts")


def cut(cid, game, t, dur, speed, nocrop=False):
    out = CLIPS_OUT / f"{cid}.ogv"
    if out.exists():
        return
    if isinstance(t, str) and t.startswith("still:"):
        img = (SHARD_SHOTS / (t.split(":", 1)[1] + ".png")).resolve()
        frames = int((dur + 0.3) * FPS)
        vf = (f"scale=3840:2160,zoompan=z='1+0.0015*on':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)'"
              f":d={frames}:s=1920x1080:fps={FPS}")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-loop", "1", "-i", str(img), "-vf", vf,
                        "-frames:v", str(frames), "-c:v", "libtheora", "-q:v", "9", str(out)], check=True)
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
                    "-c:v", "libtheora", "-q:v", "9", str(out)], check=True)
    print("cut", out.name)


if "--no-cut" not in sys.argv:
    CLIPS_OUT.mkdir(exist_ok=True)
    for cid, (game, t, dur, speed, nocrop) in cuts.items():
        cut(cid, game, t, dur, speed, nocrop)
