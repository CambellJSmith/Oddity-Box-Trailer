#!/usr/bin/env python3
"""Synthesizes the NEON cut's soundtrack (audio/beat.wav) from edl.json.

An original synthwave track at the edit's 112.5 BPM in A minor over
Am-F-C-G. The cold open is a VHS tape being loaded: clunk, hiss, a warbling
drone, typing ticks, and an arpeggio that swells as the box opens. The drop
lands on the logo. After that it's one continuous song in 8-bar phrases:
gated snares, driving octave bass, supersaw pads ducking under the kick, an
echoing lead and arpeggios. One key lift lands at the fast-forward montage,
and the end card rings out on a big chord. Picture sync stays light: zaps on
chapter cards, ticks on cuts, and a tape squeal under the fast-forward.
"""
import json
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter

HERE = Path(__file__).resolve().parent
edl = json.loads((HERE / "edl.json").read_text())
SR = 44100
BEAT = edl["beat_frames"] / edl["fps"]
TOTAL_BEATS = edl["total_beats"]
LEN = int((TOTAL_BEATS * BEAT + 2.5) * SR)
mix = np.zeros((LEN, 2))
duck_bus = np.zeros((LEN, 2))  # pads and bass: sidechained to the kick
rng = np.random.default_rng(1985)


def at(b):
    return int(round(b * BEAT * SR))


def put(sig, b, gain=1.0, pan=0.0, bus=None):
    bus = mix if bus is None else bus
    i = at(b)
    if i >= LEN or i < 0:
        return
    sig = np.asarray(sig)[: LEN - i] * gain
    l, r = np.cos((pan + 1) * np.pi / 4) * 1.414, np.sin((pan + 1) * np.pi / 4) * 1.414
    bus[i:i + len(sig), 0] += sig * l
    bus[i:i + len(sig), 1] += sig * r


def lp(x, hz, order=2):
    b, a = butter(order, min(hz, SR / 2 - 100) / (SR / 2), "low")
    return lfilter(b, a, x)


def hp(x, hz, order=2):
    b, a = butter(order, hz / (SR / 2), "high")
    return lfilter(b, a, x)


def tvec(dur):
    return np.arange(int(dur * SR)) / SR


def env(n, a=0.003, d=0.2, s=0.0, rel_at=None, r=0.04):
    t = np.arange(n) / SR
    e = np.minimum(t / max(a, 1e-6), 1.0)
    e = np.where(t < a, e, s + (1 - s) * np.exp(-(t - a) / max(d, 1e-6)))
    if rel_at is not None:
        e = e * np.clip(1 - (t - rel_at) / r, 0, 1)
    return e


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def saw(f, dur, detune=0.0, vib=0.0):
    t = tvec(dur)
    ph = f * (2 ** (detune / 1200)) * t + vib * np.sin(2 * np.pi * 5.2 * t) / 5.2 + rng.random()
    return 2 * (ph % 1.0) - 1


def square(f, dur, duty=0.5):
    t = tvec(dur)
    return np.where((f * t) % 1.0 < duty, 1.0, -1.0)


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


# --- instruments ----------------------------------------------------------------
def kick():
    t = tvec(0.42)
    f = 46 + 120 * np.exp(-t * 32)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7.5)
    click = hp(noise(0.42), 2000) * np.exp(-t * 300) * 0.5
    return body + click


def gated_snare():
    t = tvec(0.42)
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 22) * 0.7
    n = lp(hp(noise(0.42), 400), 7000)
    gate = np.where(t < 0.26, 0.55 + 0.45 * np.exp(-t * 14), 0.0) * np.clip(1 - (t - 0.26) / 0.02, 0, 1).clip(0, 1)
    gate = np.where(t < 0.26, gate, np.clip(1 - (t - 0.26) / 0.03, 0, 1) * 0.55)
    return body + n * gate * 0.75


def hat(open_=False):
    d = 0.22 if open_ else 0.05
    n = hp(noise(d), 7000)
    return n * env(len(n), d=0.07 if open_ else 0.014)


def crash(dur=2.2):
    n = hp(noise(dur), 4500)
    return n * env(len(n), a=0.002, d=0.8) * 0.8


def reverse_cymbal(beats=1.0):
    d = beats * BEAT
    n = hp(noise(d), 3000)
    t = tvec(d)
    return n * (t / d) ** 2.2


def zap(f0=1800, f1=120, dur=0.18):
    t = tvec(dur)
    f = f0 * (f1 / f0) ** (t / dur)
    return np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * env(len(t), d=dur / 3)


def tick():
    n = hp(noise(0.012), 3000)
    return n * env(len(n), d=0.003)


def pad_chord(notes, dur):
    out = np.zeros(int(dur * SR))
    for m in notes:
        for dt in (-9, 0, 9):
            out += saw(hz(m), dur, detune=dt)
    out = lp(out, 2200) / (len(notes) * 3)
    return out * env(len(out), a=0.06, d=10.0, s=1.0, rel_at=dur - 0.08, r=0.08)


def bass_note(m, dur):
    x = saw(hz(m), dur) * 0.7 + square(hz(m - 12), dur) * 0.3
    x = lp(x, 950)
    return x * env(len(x), a=0.002, d=0.09, s=0.45, rel_at=dur * 0.85, r=0.01)


def pluck(m, dur=0.16, bright=1.0):
    x = square(hz(m), dur, 0.3)
    x = lp(x, 1200 + 5500 * bright)
    return x * env(len(x), a=0.001, d=0.06)


def lead(m, dur):
    x = saw(hz(m), dur, vib=4.0) * 0.6 + square(hz(m), dur) * 0.25 + saw(hz(m + 12), dur, detune=6) * 0.15
    x = lp(x, 3800)
    return x * env(len(x), a=0.01, d=0.5, s=0.55, rel_at=dur * 0.9, r=0.03)


def echo(sig, b, gain, pan, repeats=3, spacing=0.75, fb=0.42):
    for k in range(repeats + 1):
        put(sig, b + k * spacing, gain * fb ** k, pan * (1 if k % 2 == 0 else -1))


# --- song data ------------------------------------------------------------------
PROG = [(45, [57, 60, 64]), (41, [57, 60, 65]), (48, [55, 60, 64]), (43, [55, 59, 62])]
LEADS = [
    [[76, None, 74, 72, 74, None, 69, None], [72, None, 69, 72, 77, None, 76, 74],
     [76, None, 72, 67, 72, None, 76, 79], [79, None, 77, 76, 74, None, 71, 74]],
    [[81, None, 79, 76, 79, None, 76, 74], [77, None, 76, 72, 77, 79, 81, None],
     [79, None, 76, 72, 76, None, 79, 84], [83, None, 81, 79, 76, None, 74, 71]],
    [[69, None, 72, None, 76, None, 81, None], [77, None, None, 76, 72, None, 69, None],
     [72, None, 76, None, 79, None, 84, None], [83, None, None, 81, 79, None, 74, 76]],
]
LEAD_HOLD = [1, 1, 2]  # bank 2 is the anthem: notes held for two 8ths

ev = edl["events"]
drop = next(e["start"] for e in ev if e["kind"] == "logo_hold")
end_start = next(e["start"] for e in ev if e["kind"] == "end")
cards = [e["start"] for e in ev if e["kind"] in ("card", "slam", "signs", "launcher", "grid")]
games = [e["start"] for e in ev if e["kind"] in ("game", "mosaic")]
ffs = [e["start"] for e in ev if e["kind"] == "ff"]
ff_start, ff_end = (ffs[0], ffs[-1] + 1) if ffs else (0, 0)
box_open = next(e["start"] for e in ev if e["kind"] == "box_open")

# --- cold open: tape in, hiss, drone, typing, the box opens ----------------------
put(lp(noise(0.12), 900) * env(int(0.12 * SR), d=0.03), 0, 0.6)  # cassette clunk
put(kick()[: int(0.25 * SR)], 0.02, 0.5)
hiss = hp(noise(box_open * BEAT + 0.5), 3000)
put(hiss * np.linspace(0.0, 1.0, len(hiss)) ** 0.3, 0, 0.035)
dur = drop * BEAT
t = tvec(dur)
wow = np.minimum(t / 0.7, 1.0) * 0.3 + 0.7  # tape spinning up to speed
drone = np.zeros(len(t))
for m in (33, 45, 52):
    drone += 2 * ((np.cumsum(hz(m) * wow * (1 + 0.003 * np.sin(2 * np.pi * 0.9 * t))) / SR) % 1.0) - 1
drone = lp(drone, 320) * np.minimum(t / 0.4, 1.0)
put(drone, 0, 0.12)
for i in range(18):  # typing ticks under "WHAT'S IN THE BOX?"
    put(tick(), (22 + i * 2) / 30 / BEAT, 0.5, 0.3)
for k in range(int((drop - box_open) * 4)):  # arpeggio swells as the lid lifts
    b = box_open + k * 0.25
    root, triad = PROG[(k // 16) % 4]
    seq = [triad[0], triad[1], triad[2], triad[1] + 12]
    prog = k / ((drop - box_open) * 4)
    put(pluck(seq[k % 4] + 12, bright=prog), b, 0.05 + 0.09 * prog, 0.35 * (1 if k % 2 else -1))
rd = (drop - box_open) * BEAT
riser = hp(noise(rd), 1500) * (tvec(rd) / rd) ** 2.5
put(riser, box_open, 0.3)
put(reverse_cymbal(2), drop - 2, 0.35)
for b in np.arange(drop - 2, drop, 0.25):
    put(gated_snare()[: int(0.12 * SR)], b, 0.12 + 0.3 * (b - drop + 2) / 2)
for b in np.arange(drop - 0.5, drop, 0.125):
    put(gated_snare()[: int(0.08 * SR)], b, 0.4)

# --- groove: one song in 8-bar phrases --------------------------------------------
PHRASE_BARS = 8
BANK_ORDER = [0, 1, 2, 0, 1, 2, 0, 2, 1, 2]
bars = (end_start - drop) // 4
ff_bar = max(0, (ff_start - drop) // 4)
lift_phrase = max(1, round(ff_bar / PHRASE_BARS))
LIFT = 2
duck = np.ones(LEN)
k_len = int(0.32 * SR)
k_shape = 1 - 0.75 * np.exp(-np.arange(k_len) / SR / 0.09)

for bar in range(bars):
    ph = bar // PHRASE_BARS
    bip = bar % PHRASE_BARS
    b0 = drop + bar * 4
    tr = LIFT if ph >= lift_phrase else 0
    root, triad = PROG[bar % 4]
    root += tr
    triad = [n + tr for n in triad]
    bank = BANK_ORDER[ph % len(BANK_ORDER)]
    last_bar = bip == PHRASE_BARS - 1 or bar == bars - 1
    in_ff = ff_start <= b0 < ff_end or ff_start <= b0 + 3 < ff_end
    # drums
    for beat_i in range(4):
        b = b0 + beat_i
        put(kick(), b, 0.95)
        i = at(b)
        seg = min(k_len, LEN - i)
        duck[i:i + seg] = np.minimum(duck[i:i + seg], k_shape[:seg])
        if beat_i in (1, 3):
            put(gated_snare(), b, 0.6)
        subs = (0, 0.25, 0.5, 0.75)
        for s in subs:
            open_ = s == 0.5 and bank == 2 and not in_ff
            g = 0.12 if s in (0.25, 0.75) else 0.18
            put(hat(open_), b + s, g * (1.3 if in_ff else 1.0), -0.35)
    if bip == 0 and bar > 0:
        put(crash(), b0, 0.4, 0.2)
    if last_bar:
        for s in np.arange(3.0, 4.0, 0.25):
            put(gated_snare()[: int(0.14 * SR)], b0 + s, 0.25 + 0.25 * (s - 3))
    # pad (ducked)
    put(pad_chord([n - 12 for n in triad] + [triad[0]], 4 * BEAT), b0, 0.5, 0.0, duck_bus)
    # bass: driving 8ths, root then octave (ducked)
    for k in range(8):
        m = root - 12 + (12 if k % 2 else 0)
        put(bass_note(m, BEAT * 0.48), b0 + k * 0.5, 0.42, 0.0, duck_bus)
    # lead
    motif = LEADS[bank][bar % 4]
    hold = LEAD_HOLD[bank]
    for k, m in enumerate(motif):
        if m is None:
            continue
        d = BEAT * 0.5 * hold * 0.95
        echo(lead(m + tr, d), b0 + k * 0.5, 0.1, -0.2, repeats=2, spacing=0.75, fb=0.35)
    # arpeggio on the B phrases, after the lift, and doubled up through the FF
    if bank == 2 or ph >= lift_phrase or in_ff:
        seq = [triad[0], triad[1], triad[2], triad[1] + 12]
        for k in range(16):
            put(pluck(seq[k % 4] + 12 + (12 if in_ff and k % 2 else 0)), b0 + k * 0.25, 0.055, 0.4 * (1 if k % 2 else -1))

mix += duck_bus * duck[:, None]
print(f"groove: {bars} bars, {(bars + PHRASE_BARS - 1) // PHRASE_BARS} phrases, key lift at phrase {lift_phrase} (bar {lift_phrase * PHRASE_BARS})")

# --- picture sync ----------------------------------------------------------------
for c in cards:
    if c > drop:
        put(reverse_cymbal(1), c - 1, 0.18)
        put(zap(), c, 0.12, 0.2)
for g in games:
    put(zap(2400, 900, 0.06), g, 0.07, -0.3)
for f in ffs:
    put(tick(), f, 0.9)
if ffs:
    d = (ff_end - ff_start) * BEAT
    t = tvec(d)
    squeal = np.sin(2 * np.pi * np.cumsum(2600 + 400 * np.sin(2 * np.pi * 7 * t)) / SR)
    put(squeal * np.minimum(t / 0.2, 1) * np.minimum((d - t) / 0.2, 1), ff_start, 0.018, 0.5)
put(reverse_cymbal(2), end_start - 2, 0.3)

# --- end card: big chord, ring out ------------------------------------------------
put(crash(3.0), end_start, 0.8)
put(kick(), end_start, 1.0)
put(gated_snare(), end_start, 0.7)
ring = 6.0
fin = [45 + LIFT, 57 + LIFT, 60 + LIFT, 64 + LIFT, 69 + LIFT, 71 + LIFT]  # tonic minor add9
put(pad_chord(fin, ring) * np.exp(-tvec(ring)[: int(ring * SR)] / 2.2), end_start, 0.9)
for k, m in enumerate([69, 72, 76, 81, 83, 84, 88]):
    echo(pluck(m + LIFT), end_start + 2 + k * 0.5, 0.09, 0.3, repeats=3, spacing=0.75, fb=0.45)

# --- master -------------------------------------------------------------------
mix = np.tanh(mix * 1.15)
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
