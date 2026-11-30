#!/usr/bin/env python3
"""Synthesises the placeholder trailer track (audio/beat.wav) from edl.json.

Original chiptune at the EDL tempo: a music-box tease under the cold open,
a noise riser into the first logo slam, then a full groove (square lead,
triangle bass, noise drums) over a C-G-Am-F loop. Section cards get a fill
and a pop, the rapid-fire montage gets double-time hats, and the end card
gets a final chord hit that rings out. Swap the file for real music later;
the picture is cut to the same beat grid.
"""
import json
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
edl = json.loads((HERE / "edl.json").read_text())
SR = 44100
BEAT = 60.0 / edl["bpm"]
TOTAL_BEATS = edl["total_beats"]
LEN = int((TOTAL_BEATS * BEAT + 2.5) * SR)
mix = np.zeros((LEN, 2), dtype=np.float64)
rng = np.random.default_rng(7)


def at(beat):
    return int(beat * BEAT * SR)


def put(sig, beat, gain=1.0, pan=0.0):
    i = at(beat)
    if i >= LEN:
        return
    sig = sig[: LEN - i] * gain
    l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
    mix[i:i + len(sig), 0] += sig * l * 1.414
    mix[i:i + len(sig), 1] += sig * r * 1.414


def env(n, a=0.002, d=0.08, s=0.0, sl=0.0, r=0.03):
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-6), 1.0)
    dec = np.exp(-(t - a) / max(d, 1e-6)) * (1 - s) + s
    e = np.where(t >= a, dec, e)
    if sl:
        rel = np.clip(1 - (t - sl) / r, 0, 1)
        e = np.where(t > sl, e * rel, e)
    return e


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def square(f, dur, duty=0.5, vib=0.0):
    t = np.arange(int(dur * SR)) / SR
    ph = (f * t + vib * np.sin(2 * np.pi * 5.5 * t) / 5.5) % 1.0
    return np.where(ph < duty, 1.0, -1.0)


def tri(f, dur):
    t = np.arange(int(dur * SR)) / SR
    return 2 * np.abs(2 * ((f * t) % 1.0) - 1) - 1


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def kick():
    d = 0.32
    t = np.arange(int(d * SR)) / SR
    f = 150 * np.exp(-t * 28) + 45
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)


def snare():
    d = 0.22
    t = np.arange(int(d * SR)) / SR
    body = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)
    return body * 0.6 + noise(d) * np.exp(-t * 16) * 0.8


def hat(open_=False):
    d = 0.18 if open_ else 0.05
    n = noise(d)
    n = n - np.concatenate([[0], n[:-1]])  # crude high-pass
    return n * env(len(n), d=0.06 if open_ else 0.012)


def crash():
    d = 1.8
    n = noise(d)
    n = n - np.concatenate([[0], n[:-1]])
    return n * env(len(n), d=0.7) * 0.6


def blip(f0, f1, dur=0.09):
    t = np.arange(int(dur * SR)) / SR
    f = f0 * (f1 / f0) ** (t / dur)
    return np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * env(len(t), d=dur / 2.5)


# Chords per bar (4 beats): C G Am F ; MIDI roots and triads.
PROG = [(48, [60, 64, 67]), (43, [59, 62, 67]), (45, [57, 60, 64]), (41, [57, 60, 65])]
# Lead motif per bar, eighth-note grid (None = rest), written over the loop.
LEADS = [
    [[72, None, 76, 79, 76, None, 74, 72],
     [71, None, 74, 79, 74, 71, 67, None],
     [69, None, 72, 76, 74, 72, 69, None],
     [69, 72, 77, None, 76, 74, 72, 74]],
    [[79, 79, None, 76, 72, None, 76, None],
     [74, None, 71, 74, 79, None, 78, 79],
     [76, None, 72, 69, 72, 76, 81, None],
     [77, 76, 74, 72, 74, None, 72, None]],
    [[84, None, 79, None, 76, 79, 84, 86],
     [83, None, 79, None, 74, 79, 83, None],
     [81, None, 76, None, 72, 76, 81, 83],
     [81, 79, 77, 76, 77, None, 74, None]],
]

cards = [e["start"] for e in edl["events"] if e["kind"] in ("card", "slam", "stickers")]
gamecards = [e["start"] for e in edl["events"] if e["kind"] == "gamecard"]
chapters = [e["start"] for e in edl["events"] if e["kind"] == "card"]


def chapter_at(b):
    """Index of the genre chapter playing at beat b (-1 before the first)."""
    k = -1
    for i, c in enumerate(chapters):
        if b >= c:
            k = i
    return k


def transpose_at(b):
    k = chapter_at(b)
    if b >= (chapters[-1] + 1 if chapters else 0) and k == len(chapters) - 1 and False:
        return 5
    return 0 if k < 3 else (2 if k < 5 else 5)
rapid = [e for e in edl["events"] if e.get("style") == "rapid"]
rapid_start, rapid_end = (rapid[0]["start"], rapid[-1]["start"] + 1) if rapid else (0, 0)
first_drop = next(e["start"] for e in edl["events"] if e["kind"] == "logo_hold")
end_start = next(e["start"] for e in edl["events"] if e["kind"] == "end")
launch_start = next(e["start"] for e in edl["events"] if e["kind"] == "launcher")

# --- Cold open: music-box tease ("what's in the box?") + riser ---------------
for i, n in enumerate([84, 88, 91, 96, 91, 88, 93, 91]):
    put(tri(hz(n), 0.45) * env(int(0.45 * SR), d=0.25), i * 0.5 * (first_drop / 2 / 4) if False else i * 0.5, 0.18, pan=0.3)
riser_len = (first_drop - 4) * BEAT
t = np.arange(int(riser_len * SR)) / SR
sweep = noise(riser_len) * (t / riser_len) ** 2
put(sweep, 4, 0.25)
for b in np.arange(4, first_drop, 0.25):  # snare roll accelerating
    put(snare(), b, 0.15 + 0.35 * (b - 4) / (first_drop - 4))
for b in np.arange(first_drop - 1, first_drop, 0.125):
    put(snare(), b, 0.45)

# --- Groove: one continuous song --------------------------------------------
# The arrangement follows 8-bar phrases counted from the drop, not the
# picture, so the tune never restarts mid-phrase. Melody banks rotate only on
# phrase boundaries (A, A', B, ...), each phrase is announced by a short fill
# and a crash on its downbeat, and there is exactly one key lift (C -> D) at
# the phrase boundary nearest the rapid-fire montage.
PHRASE_BARS = 8
BANK_ORDER = [0, 1, 0, 2, 1, 0, 2, 1, 0, 2]
groove_bars = (end_start - first_drop) // 4
rapid_bar = max(0, (rapid_start - first_drop) // 4)
lift_phrase = max(1, round(rapid_bar / PHRASE_BARS))
LIFT = 2


def phrase_of(bar):
    return bar // PHRASE_BARS


for b in range(first_drop, end_start):
    bar = (b - first_drop) // 4
    ph = phrase_of(bar)
    bar_in_phrase = bar % PHRASE_BARS
    beat_in_bar = (b - first_drop) % 4
    root, triad = PROG[bar % 4]
    tr = LIFT if ph >= lift_phrase else 0
    root += tr
    triad = [n + tr for n in triad]
    bank = BANK_ORDER[ph % len(BANK_ORDER)]
    in_rapid = rapid_start <= b < rapid_end
    last_bar = bar_in_phrase == PHRASE_BARS - 1 or bar == groove_bars - 1
    # Drums
    put(kick(), b, 0.9)
    if beat_in_bar in (1, 3):
        put(snare(), b, 0.55)
    for sub in (0, 0.5) if not in_rapid else (0, 0.25, 0.5, 0.75):
        put(hat(open_=(sub == 0.5 and not in_rapid)), b + sub, 0.22 if sub else 0.16, pan=-0.3)
    if bar_in_phrase == 0 and b == first_drop + bar * 4 and bar > 0:
        put(crash(), b, 0.4)
    if last_bar and beat_in_bar == 3:
        for sub in (0.25, 0.5, 0.75):  # fill into the next phrase
            put(snare(), b + sub, 0.3 + sub * 0.3)
    # Bass: root eighths with an octave bounce
    for k, sub in enumerate((0, 0.5)):
        note = root if k == 0 else root + 12
        put(tri(hz(note), BEAT * 0.48) * env(int(BEAT * 0.48 * SR), d=0.2, s=0.6, sl=BEAT * 0.4, r=0.02), b + sub, 0.5)
    # Chord stabs (pulse) on the off-beat
    for n in triad:
        stab = square(hz(n), 0.16, duty=0.25) * env(int(0.16 * SR), d=0.07)
        put(stab, b + 0.5, 0.05, pan=0.4)
    # Lead
    motif = LEADS[bank][bar % 4]
    for k in (0, 1):
        n = motif[beat_in_bar * 2 + k]
        if n is None:
            continue
        n += tr
        dur = BEAT * 0.45
        put(square(hz(n), dur, duty=0.5, vib=3.0) * env(int(dur * SR), d=0.18, s=0.35, sl=dur * 0.8, r=0.02), b + k * 0.5, 0.11, pan=-0.15)
    # Arpeggio shimmer layered in on the B phrases and every phrase after the lift
    if bank == 2 or ph >= lift_phrase:
        for k, n in enumerate(triad + [triad[1]]):
            dur = BEAT * 0.24
            put(square(hz(n + 12), dur, duty=0.125) * env(int(dur * SR), d=0.08), b + k * 0.25, 0.045, pan=0.25)

print(f"groove: {groove_bars} bars, {(groove_bars + PHRASE_BARS - 1) // PHRASE_BARS} phrases, key lift at phrase {lift_phrase} (bar {lift_phrase * PHRASE_BARS})")

# Picture sync without interrupting the groove: light pops only.
for c in cards:
    put(blip(300, 1400), c, 0.22)
for g in gamecards:
    put(blip(500, 1800, 0.07), g, 0.14)
for e in rapid:
    put(blip(900, 500, 0.05), e["start"], 0.1, pan=0.5 * (1 if e["start"] % 2 else -1))
# Riser into the end card
for b in np.arange(end_start - 2, end_start, 0.125):
    put(snare(), b, 0.2 + 0.3 * (b - end_start + 2) / 2)

# --- End card: big chord hit, ring out --------------------------------------
put(crash(), end_start, 0.9)
put(kick(), end_start, 1.0)
ring = 5.5
for n in [50, 62, 66, 69, 74, 78]:  # D major: the lifted key
    s = square(hz(n), ring, duty=0.5, vib=4.0) * env(int(ring * SR), d=1.6)
    put(s, end_start, 0.06)
for k, n in enumerate([86, 90, 93, 98]):  # music-box answer
    put(tri(hz(n), 0.6) * env(int(0.6 * SR), d=0.35), end_start + 4 + k * 0.5, 0.2, pan=0.3)
put(tri(hz(98), 1.6) * env(int(1.6 * SR), d=0.8), end_start + 8, 0.25)

# --- Master: soft clip, normalise, fade --------------------------------------
mix = np.tanh(mix * 1.2)
mix /= np.max(np.abs(mix)) + 1e-9
mix *= 0.89
fade = int(0.8 * SR)
mix[-fade:] *= np.linspace(1, 0, fade)[:, None]
(HERE / "audio").mkdir(exist_ok=True)
with wave.open(str(HERE / "audio" / "beat.wav"), "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype(np.int16).tobytes())
print(f"wrote audio/beat.wav {LEN / SR:.1f}s")
