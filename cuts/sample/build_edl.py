#!/usr/bin/env python3
"""Builds the Sample cut's edit decision list (edl.json) and cuts its clips.

This cut is set to the lofi cover of the Oddity Box theme
(../../music/covers.py), so its beat grid is that song's tempo: 81.82 BPM,
1 beat = 22 frames at 30 fps. The edit and the song share one form:

  cold open   the box motif plays under "WHAT'S IN THE BOX?"
  logo        the theme starts here
  chapters    a genre card, then one spotlight per game
  montage     the key lift lands on its first cut
  launcher, grid
  end card    the theme ends; the end motif plays over it

The montage and the end card land on the song's two-bar grid (a few
spotlights, the launcher and the grid get a beat more to make it fit), so the
lift and the ending land on a chord change. The games, chapters, taglines and in-points come from
../../shared/content.py, like every cut. Change LAYOUT to change the pacing;
the music follows the edit.

Opening and ending rules (shared/formats.py): the open event carries a `flash`
of many logo variants that settles on the official logo; the end event shows
the official logo and the QR together for at least 4 s.

Usage:  python3 build_edl.py [--no-cut]
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
CLIPS_OUT = HERE / "clips"
STYLE = "lofi"

sys.path.insert(0, str(ROOT / "shared"))
sys.path.insert(0, str(ROOT / "music"))
sys.path.insert(0, str(ROOT / 'shared' / 'sample'))
from content_sample import (CLIPS_SRC, CROPS, NEW_GAMES, NO_CROP, RAPID,  # noqa: E402
                     SECTIONS, SHARD_SHOTS, TITLES)
from formats import END, FLASH, flash_logos  # noqa: E402
from covers import FRAMES, INTRO, STRETCH  # noqa: E402

FPS = 30
TAIL_FRAMES_S = 1.5  # the render holds the last frame this long
BEAT_FRAMES = FRAMES[STYLE]
BPM = 60.0 * FPS / BEAT_FRAMES
BEAT_S = BEAT_FRAMES / FPS
# Lift and end card land on a multiple of this many beats after the logo:
# two bars of the theme (twice that when the song plays the tune at half time).
GRID = 8 * STRETCH.get(STYLE, 1)

# Beats per event. Tuned so the LONG cut runs 150-180 s (shared/formats.py).
LAYOUT = {'logo': 4, 'slam': 2, 'card': 4, 'game': 8, 'rapid': 2, 'launcher': 8, 'grid': 8, 'end': 10}

events = []
beat = 0
cuts = {}


def add(kind, beats, **kw):
    global beat
    ev = {"kind": kind, "start": beat, "beats": beats}
    ev.update(kw)
    events.append(ev)
    beat += beats


def spread(extra, n):
    """`extra` beats shared out as evenly as possible over n events."""
    return [(i + 1) * extra // n - i * extra // n for i in range(n)]


def clip(game, t, beats, speed=1):
    nocrop = (game, t) in NO_CROP
    base = f"{game}_{t.split(':', 1)[1]}" if isinstance(t, str) else f"{game}_{int(round(t * 10)):04d}"
    cid = base + (f"_x{speed}" if speed != 1 else "") + f"_{beats}b"
    cuts[cid] = (game, t, beats * BEAT_S, speed, nocrop)
    return cid


L = LAYOUT
games = [g for _, _, gs in SECTIONS for g in gs]
# Pad the edit onto the song's grid by giving a few game spotlights (and the
# launcher and grid) a beat more, so the montage and the end card land on it.
before_lift = L["logo"] + 3 * L["slam"] + len(SECTIONS) * L["card"] + len(games) * L["game"]
game_beats = [L["game"] + x for x in spread(-before_lift % GRID, len(games))]
after_lift = len(RAPID) * L["rapid"] + L["launcher"] + L["grid"]
launcher_pad, grid_pad = spread(-after_lift % GRID, 2)
# --- Cold open over the box motif, then the theme starts on the logo -------------
# Opens with a quick flash through many logo variants, settling on the official
# logo (shared/formats.py); only then does the cut go to the games.
FLASH_EACH_S = 2 / FPS
add("open", INTRO[STYLE], text="WHAT'S IN THE BOX?",
    flash={"logos": flash_logos(), "each_s": FLASH_EACH_S})
theme_start = beat
add("logo", L["logo"])
add("slam", L["slam"], words=["ONE", "BOX."], color="cyan")
add("slam", L["slam"], words=["ENDLESS", "ODDITIES!"], color="pink")
# --- Chapters: a genre card, then a spotlight per game ---------------------------
n = 0
for word, color, gs in SECTIONS:
    add("card", L["card"], text=word, color=color, new=word.startswith("FRESH"))
    for game, tagline, (ta, sa), _ in gs:
        b = game_beats[n]
        add("game", b, clip=clip(game, ta, b, sa), game=game, title=TITLES[game],
            tagline=tagline, color=color, new=game in NEW_GAMES)
        n += 1
add("slam", L["slam"], words=["MORE", "ON THE WAY!"], color="yellow")
assert (beat - theme_start) % GRID == 0
# --- Montage (the key lift) -------------------------------------------------------
for i, (game, t) in enumerate(RAPID):
    add("rapid", L["rapid"], clip=clip(game, t, L["rapid"]), game=game, title=TITLES[game], index=i)
# --- Launcher, the growing library, end card -------------------------------------
lb = L["launcher"] + launcher_pad
cuts[f"launcher_carousel_x2_{lb}b"] = ("launcher", 9.5, lb * BEAT_S, 2, False)
add("launcher", lb, clip=f"launcher_carousel_x2_{lb}b", text="ONE BOX. ALL THE ODDITIES.")
add("grid", L["grid"] + grid_pad, text="THE BOX KEEPS GROWING")
assert (beat - theme_start) % GRID == 0
# Ends with the official logo and the QR together for at least END["min_s"].
QR_IN_S = 0.5
add("end", L["end"], text="ON STEAM", logo_qr_from_s=QR_IN_S)
assert L["end"] * BEAT_S + TAIL_FRAMES_S - QR_IN_S >= END["min_s"], "end card too short for the logo + QR"

edl = {"bpm": BPM, "fps": FPS, "beat_frames": BEAT_FRAMES, "total_beats": beat, "events": events}
(HERE / "edl.json").write_text(json.dumps(edl, indent=1))
LONG_S = beat * BEAT_S + TAIL_FRAMES_S
assert 150 <= LONG_S <= 180, f"long cut is {LONG_S:.1f}s; shared/formats.py needs 150-180s: change LAYOUT"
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
