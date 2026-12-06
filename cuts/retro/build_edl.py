#!/usr/bin/env python3
"""Builds the RETRO cut's edit decision list (edl.json) and cuts its clips.

The games, chapters, taglines and in-points come from ../../shared/content.py,
like every cut.

Everything is timed in beats at 120 BPM (1 beat = 0.5 s = 15 frames at 30 fps)
so picture cuts, graphics and the music all land on the same grid. The Godot
timeline (trailer.gd) and the music generator (make_music.py) both read
edl.json.

Usage:  python3 build_edl.py [--no-cut]
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CLIPS_OUT = HERE / "clips"
BPM = 120
FPS = 30
BEAT_S = 60.0 / BPM

# The games, taglines, chapters, crops and montage are shared by every cut.
sys.path.insert(0, str(HERE.parent.parent / "shared"))
from content import (CLIPS_SRC, CROPS, NEW_GAMES, NO_CROP, RAPID,  # noqa: E402
                     SECTIONS, SHARD_SHOTS, TITLES)

events = []
beat = 0


def add(kind, beats, **kw):
    global beat
    ev = {"kind": kind, "start": beat, "beats": beats}
    ev.update(kw)
    events.append(ev)
    beat += beats


def clip_id(game, t):
    if isinstance(t, str):
        return f"{game}_{t.split(':', 1)[1]}"
    return f"{game}_{int(round(t * 10)):04d}"


cuts = {}


def add_clip(game, t, beats, speed=1, label=True, style="full", tagline=""):
    nocrop = (game, t) in NO_CROP
    cid = clip_id(game, t) + (f"_x{speed}" if speed != 1 else "") + ("_nc" if nocrop else "") + f"_{beats}b"
    cuts[cid] = (game, t, beats * BEAT_S, speed, nocrop)
    add("clip", beats, clip=cid, game=game, title=TITLES.get(game, game) if label else "",
        style=style, tagline=tagline)


# --- Cold open -------------------------------------------------------------
add("question", 4, text="WHAT'S IN THE BOX?!")
add("logo_flicker", 4)
add("logo_hold", 4)
add("slam", 2, words=["ONE", "BOX."], color="yellow")
add("slam", 2, words=["ENDLESS", "ODDITIES!"], color="pink")
# --- Genre chapters, one spotlight per game ------------------------------------
n = 0
for word, color, games in SECTIONS:
    add("card", 2, text=word, color=color)
    for game, tagline, (ta, sa), (tb, sb) in games:
        add("gamecard", 2, game=game, title=TITLES[game], color=color, flip=n % 2, new=game in NEW_GAMES)
        add_clip(game, ta, 4, sa, style="full", tagline=tagline)
        add_clip(game, tb, 2, sb, style="card_left" if n % 2 == 0 else "card_right")
        n += 1
add("slam", 2, words=["MORE", "ON THE WAY!"], color="cyan")
# --- Ways to play ------------------------------------------------------------
add("stickers", 4, words=["SOLO!", "CO-OP!", "VERSUS!", "PARTY!"])
# --- Rapid fire --------------------------------------------------------------
for game, t in RAPID:
    add_clip(game, t, 1, label=False, style="rapid")
# --- Launcher + growing grid ----------------------------------------------------
cuts["launcher_carousel_x2"] = ("launcher", 9.5, 8 * BEAT_S, 2, False)
add("launcher", 8, clip="launcher_carousel_x2", text="ONE BOX. ALL THE ODDITIES.")
add("grid", 10, text="THE BOX KEEPS GROWING")
# --- End card ------------------------------------------------------------------
add("end", 12, text="ON STEAM")

total_beats = beat
edl = {
    "bpm": BPM, "fps": FPS, "beat_frames": int(FPS * BEAT_S),
    "total_beats": total_beats, "events": events,
}
(HERE / "edl.json").write_text(json.dumps(edl, indent=1))
print(f"{len(events)} events, {total_beats} beats = {total_beats * BEAT_S:.1f}s, {len(cuts)} cuts")


def cut(cid, game, t, dur, speed, nocrop=False):
    # Theora: the only video format Godot plays. q6 is invisible after the
    # final 100 MB encode and about half the size of q9.
    out = CLIPS_OUT / f"{cid}.ogv"
    if out.exists():
        return
    if isinstance(t, str) and t.startswith("still:"):
        # Slow push-in on one of the game's own Steam screenshots.
        img = (SHARD_SHOTS / (t.split(":", 1)[1] + ".png")).resolve()
        frames = int((dur + 0.3) * FPS)
        cmd = ["ffmpeg", "-loglevel", "error", "-y", "-loop", "1", "-i", str(img), "-vf",
               f"scale=3840:2160,zoompan=z='1+0.0015*on':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d={frames}:s=1920x1080:fps={FPS}",
               "-frames:v", str(frames), "-c:v", "libtheora", "-q:v", "6", str(out)]
        subprocess.run(cmd, check=True)
        print("still", out.name)
        return
    src = CLIPS_SRC / f"{game}.avi"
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
    # A few frames of tail so the player never runs dry on the cut frame.
    cmd = ["ffmpeg", "-loglevel", "error", "-y", "-ss", f"{t:.3f}", "-t", f"{dur * speed + 0.3:.3f}",
           "-i", str(src), "-an", "-vf", ",".join(filters), "-c:v", "libtheora", "-q:v", "6", str(out)]
    subprocess.run(cmd, check=True)
    print("cut", out.name)


if "--no-cut" not in sys.argv:
    CLIPS_OUT.mkdir(exist_ok=True)
    for cid, (game, t, dur, speed, nocrop) in cuts.items():
        cut(cid, game, t, dur, speed, nocrop)
