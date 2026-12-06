#!/usr/bin/env python3
"""Builds a cut's vertical short (1080x1920, 30-45 s): its edit (short_edl.json),
its clips (cuts/<cut>/clips/short_*.ogv) and its soundtrack (audio/short.wav).

    python3 shared/short/build_short.py <cut> [--content sample] [--no-cut]

The short is the same song, games, taglines and look as the long cut, re-cut for a
phone: the cold open, a few game spotlights, a quick montage, the end card. The
music is spliced from the cut's own beat.wav on the long edit's beat grid
(open + theme body + the key-lift montage + the end), so it is the same song.
Every frame also carries the logo and QR (drawn by short.gd); the edit says so
with "hud_always_on" (shared/formats.py).
"""
import json
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "shared"))
from formats import SHORT, TAIL_S  # noqa: E402

args = [a for a in sys.argv[1:] if not a.startswith("--")]
cut_name = args[0]
if "--content" in sys.argv and sys.argv[sys.argv.index("--content") + 1] == "sample":
    sys.path.insert(0, str(ROOT / "shared" / "sample"))
    import content_sample as content  # noqa: E402
else:
    import content  # noqa: E402

CUT = ROOT / "cuts" / cut_name
FPS = 30
SR = 44100
long_edl = json.loads((CUT / "edl.json").read_text())
bf = long_edl["beat_frames"]
BEAT_S = bf / FPS
ev = long_edl["events"]

open_b = ev[0]["beats"]
theme_start = ev[1]["start"]
lift_start = next(e["start"] for e in ev if e["kind"] == "rapid")
end_ev = ev[-1]

# ---- the short's layout, in beats of the song ----------------------------------
# The same sequence as the long cut, shortened: open, logo, two slams, then a
# genre card + game spotlight per chapter, the "more" slam, the montage, the end.
NSEC = 4
rapid_b = max(1, round(0.7 / BEAT_S))
NRAPID = 6
logo_b = max(2, round(1.4 / BEAT_S))
slam_b = max(1, round(1.2 / BEAT_S))
card_b = max(1, round(0.8 / BEAT_S))
game_b0 = max(2, round(3.4 / BEAT_S))
body = logo_b + 3 * slam_b + NSEC * (card_b + game_b0)
BODY_B = -(-body // 8) * 8            # the theme body is a whole number of two-bar phrases
extra = BODY_B - body
game_bs = [game_b0 + (i + 1) * extra // NSEC - i * extra // NSEC for i in range(NSEC)]
total_b = open_b + BODY_B + NRAPID * rapid_b + end_ev["beats"]
secs = total_b * BEAT_S + TAIL_S
assert SHORT["min_s"] <= secs <= SHORT["max_s"], f"short would be {secs:.1f}s"

cuts = {}


def clip(game, t, beats, speed=1):
    cid = f"short_{game}_{int(round(t * 10)):04d}" + (f"_x{speed}" if speed != 1 else "") + f"_{beats}b"
    cuts[cid] = (game, t, beats * BEAT_S, speed)
    return cid[len("short_"):]


events, beat = [], 0


def add(kind, beats, **kw):
    global beat
    events.append({"kind": kind, "start": beat, "beats": beats, **kw})
    beat += beats


slams = [e for e in ev if e["kind"] == "slam"]
add("open", open_b, text=ev[0]["text"], flash=ev[0]["flash"])
add("logo", logo_b)
for sl in slams[:2]:
    add("slam", slam_b, words=sl["words"], color=sl["color"])
for (word, color, gs), gb in zip(content.SECTIONS[:NSEC], game_bs):
    add("card", card_b, text=word, color=color)
    game, tagline, (ta, sa), _ = gs[0]
    add("game", gb, clip=clip(game, ta, gb, sa), game=game, title=content.TITLES[game],
        tagline=tagline, color=color, new=game in content.NEW_GAMES)
add("slam", slam_b, words=slams[-1]["words"], color=slams[-1]["color"])
for i, (game, t) in enumerate(content.RAPID[:NRAPID]):
    add("rapid", rapid_b, clip=clip(game, t, rapid_b), game=game, title=content.TITLES[game], index=i)
add("end", end_ev["beats"], text=end_ev["text"])
assert beat == total_b

short = {"bpm": long_edl["bpm"], "fps": FPS, "beat_frames": bf, "total_beats": beat,
         "width": SHORT["width"], "height": SHORT["height"], "hud_always_on": True, "events": events}
(CUT / "short_edl.json").write_text(json.dumps(short, indent=1))
print(f"short: {len(events)} events, {beat} beats = {secs:.1f}s incl. tail, {len(cuts)} clips")

# ---- clips: a 1080x784 window cut from the middle of the 16:9 capture -------------
WIN_W, WIN_H, SRC_W = 1080, 784, 1488


def cut_clip(cid, game, t, dur, speed):
    out = CUT / "clips" / f"{cid}.ogv"
    if out.exists():
        return
    if isinstance(t, str):
        raise SystemExit("stills are not supported in the short yet")
    z, cx, cy = content.CROPS.get(game, (1.0, 960, 540))
    w, h = int(SRC_W / z) // 2 * 2, int(1080 / z) // 2 * 2
    x = max(0, min(1920 - w, int(cx - w / 2)))
    y = max(0, min(1080 - h, int(cy - h / 2)))
    vf = [f"crop={w}:{h}:{x}:{y}"]
    if speed != 1:
        vf.append(f"setpts=PTS/{speed}")
    vf += [f"scale={WIN_W}:{WIN_H}:flags=lanczos", f"fps={FPS}"]
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-ss", f"{t:.3f}", "-t", f"{dur * speed + 0.3:.3f}",
                    "-i", str(content.CLIPS_SRC / f"{game}.avi"), "-an", "-vf", ",".join(vf),
                    "-c:v", "libtheora", "-q:v", "6", str(out)], check=True)
    print("cut", out.name)


if "--no-cut" not in sys.argv:
    (CUT / "clips").mkdir(exist_ok=True)
    for cid, (game, t, dur, speed) in cuts.items():
        cut_clip(cid, game, t, dur, speed)

# ---- music: splice the cut's own song on its beat grid -----------------------------
with wave.open(str(CUT / "audio" / "beat.wav")) as w:
    assert w.getsampwidth() == 2 and w.getframerate() == SR
    ch = w.getnchannels()
    song = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").reshape(-1, ch).astype(np.float64)


def s(b):
    return int(round(b * BEAT_S * SR))


parts = [song[s(0):s(open_b)],
         song[s(theme_start):s(theme_start + BODY_B)],
         song[s(lift_start):s(lift_start + NRAPID * rapid_b)],
         song[s(end_ev["start"]):]]
XF = int(0.03 * SR)
out = parts[0].copy()
for p in parts[1:]:
    ramp = np.linspace(0, 1, XF)[:, None]
    out[-XF:] = out[-XF:] * (1 - ramp) + p[:XF] * ramp   # crossfade the join
    out = np.concatenate([out, p[XF:]])
out = out[: int(secs * SR)]
fade = int(0.6 * SR)
out[-fade:] *= np.linspace(1, 0, fade)[:, None]
with wave.open(str(CUT / "audio" / "short.wav"), "wb") as w:
    w.setnchannels(ch)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(np.clip(out, -32768, 32767).astype("<i2").tobytes())
print(f"audio/short.wav {len(out) / SR:.1f}s")
