#!/usr/bin/env python3
"""Synthesizes the COMIC cut's soundtrack (audio/beat.wav) from edl.json.

A funky cartoon breakbeat cover of the Oddity Box theme (../../shared/theme.py)
at the edit's 90 BPM: swung boom-bap drums, a rubbery synth-slap bass and
electric-piano comping on the theme's chords (voiced Cmaj7-G7-Am7-Fmaj7), with
the theme's melody syncopated on brass and the B line on a whistle. The cover
plays the box motif over ticks and a rising hum, a slide whistle shoots up into
the KA-BOOM, and the groove runs in 8-bar phrases with one key lift into the
comic-strip montage.
Picture sync stays musical: page turns get a swish, each panel's SFX burst
gets a brass stab on the nearest 16th, and the end card lands on a big
brass chord and a ta-da.
"""
import json
import sys
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "shared"))
import theme  # noqa: E402
edl = json.loads((HERE / "edl.json").read_text())
SR = 44100
BF = edl["beat_frames"]
BEAT = BF / edl["fps"]
TOTAL_BEATS = edl["total_beats"]
LEN = int((TOTAL_BEATS * BEAT + 2.5) * SR)
mix = np.zeros((LEN, 2))
rng = np.random.default_rng(1938)
SWING = 0.07  # off-16ths pushed late, in beats


def at(b):
    return int(round(b * BEAT * SR))


def put(sig, b, gain=1.0, pan=0.0):
    i = at(b)
    if i >= LEN or i < 0:
        return
    sig = np.asarray(sig)[: LEN - i] * gain
    l, r = np.cos((pan + 1) * np.pi / 4) * 1.414, np.sin((pan + 1) * np.pi / 4) * 1.414
    mix[i:i + len(sig), 0] += sig * l
    mix[i:i + len(sig), 1] += sig * r


def lp(x, hz, order=2):
    b, a = butter(order, min(hz, SR / 2 - 100) / (SR / 2), "low")
    return lfilter(b, a, x)


def hp(x, hz, order=2):
    b, a = butter(order, hz / (SR / 2), "high")
    return lfilter(b, a, x)


def bp(x, lo, hi):
    b, a = butter(2, [lo / (SR / 2), hi / (SR / 2)], "band")
    return lfilter(b, a, x)


def tvec(dur):
    return np.arange(int(dur * SR)) / SR


def env(n, a=0.003, d=0.2, s=0.0, rel_at=None, r=0.04):
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-6), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-6)))
    if rel_at is not None:
        e = e * np.clip(1 - (t - rel_at) / r, 0, 1)
    return e


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def saw(f, dur, detune=0.0):
    t = tvec(dur)
    ph = f * (2 ** (detune / 1200)) * t + rng.random()
    return 2 * (ph % 1.0) - 1


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def sw(pos16):
    """Beat offset of a 16th position within a beat, with swing."""
    return pos16 * 0.25 + (SWING if pos16 % 2 else 0.0)


# --- instruments ----------------------------------------------------------------
def kick():
    t = tvec(0.38)
    f = 50 + 95 * np.exp(-t * 28)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 8) + hp(noise(0.38), 1500) * np.exp(-t * 250) * 0.3


def snare(ghost=False):
    d = 0.1 if ghost else 0.25
    t = tvec(d)
    body = np.sin(2 * np.pi * 210 * t) * np.exp(-t * 30)
    crack = bp(noise(d), 1200, 9000) * np.exp(-t * (40 if ghost else 17))
    return body * 0.5 + crack * 0.9


def hat(open_=False):
    d = 0.3 if open_ else 0.045
    n = hp(noise(d), 7500)
    return n * env(len(n), d=0.11 if open_ else 0.012)


def crash(dur=2.0):
    n = hp(noise(dur), 4000)
    return n * env(len(n), d=0.7) * 0.8


def bass(m, dur):
    t = tvec(dur)
    f = hz(m)
    x = np.sin(2 * np.pi * f * t) * 0.8 + saw(f, dur) * 0.35
    cutoff_env = 300 + 2200 * np.exp(-t * 28)
    # Cheap filter sweep: blend a bright and a dark copy by the envelope.
    bright, dark = lp(x, 2500), lp(x, 300)
    k = (cutoff_env - 300) / 2200
    y = dark + (bright - dark) * k
    return y * env(len(y), a=0.002, d=0.25, s=0.5, rel_at=dur * 0.85, r=0.015)


def epiano(m, dur):
    t = tvec(dur)
    f = hz(m)
    idx = 2.2 * np.exp(-t * 6)
    x = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * t))
    return x * env(len(x), a=0.003, d=0.6, s=0.25, rel_at=dur * 0.9, r=0.05)


def brass(notes, dur=0.32):
    out = np.zeros(int(dur * SR))
    t = tvec(dur)
    for m in notes:
        for dt in (-10, 0, 10):
            out += saw(hz(m), dur, dt)
    out /= len(notes) * 3
    bright, dark = lp(out, 4500), lp(out, 600)
    k = np.exp(-t * 9)
    y = dark + (bright - dark) * np.clip(k + 0.15, 0, 1)
    return y * env(len(y), a=0.008, d=0.18, s=0.35, rel_at=dur * 0.8, r=0.04)


def whistle(m, dur):
    t = tvec(dur)
    f = hz(m) * (1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(t / 0.15, 1))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.08 * bp(noise(dur), 2000, 6000)
    return x * env(len(x), a=0.03, d=0.6, s=0.7, rel_at=dur * 0.88, r=0.04)


def woodblock(f=900):
    t = tvec(0.08)
    return np.sin(2 * np.pi * f * t) * np.exp(-t * 60)


def swish(dur=0.45):
    t = tvec(dur)
    n = noise(dur)
    lo = 400 + 3000 * (t / dur)
    out = bp(n, 500, 5000) * np.sin(np.pi * t / dur) ** 2
    return out


def slide_whistle(f0, f1, dur):
    t = tvec(dur)
    f = f0 * (f1 / f0) ** (t / dur) * (1 + 0.01 * np.sin(2 * np.pi * 6 * t))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.minimum(t / 0.05, 1)


# --- song data ------------------------------------------------------------------
# The song is the Oddity Box theme (../../shared/theme.py); this is its funk
# cover: the theme's C-G-Am-F voiced as Cmaj7-G7-Am7-Fmaj7, and its melody
# swung and syncopated on brass (hook and answer) and a whistle (the B line).
PROG = theme.PROG
SEVENTHS = theme.SEVENTHS
LEADS = theme.LEADS
BANK_ORDER = theme.BANK_ORDER
BOX_MOTIF = theme.BOX_MOTIF
END_MOTIF = theme.END_MOTIF


def chord_of(bar, tr=0, seventh=False):
    return theme.chord(bar, tr, seventh)


# Bass rhythm: (16th position, interval, length in 16ths); "7" = the chord's 7th.
BASS_RIFF = [(0, 0, 2), (3, 12, 1), (6, "7", 1), (7, 0, 2), (10, 7, 1), (11, "7", 1), (12, 12, 2), (14, "7", 1), (15, 7, 1)]
KEYS_HITS = [2, 6, 10, 13]


def melody_notes(bank, bar, tr, funk):
    """(16th position, note, length in 16ths) for one bar of the melody.
    funk=True anticipates off-beat eighths by a 16th, the funk re-phrasing."""
    slots = [None if n is None else n + tr for n in LEADS[bank][bar % 4]]
    out = []
    for k, m in enumerate(slots):
        if m is None:
            continue
        nxt = next((j for j in range(k + 1, 8) if slots[j] is not None), 8)
        pos = k * 2 - (1 if funk and k % 2 == 1 else 0)
        out.append((pos, m, (nxt - k) * 2))
    return out

ev = edl["events"]
drop = next(e["start"] for e in ev if e["kind"] == "boom")
end_start = next(e["start"] for e in ev if e["kind"] == "end")
strips = [e["start"] for e in ev if e["kind"] == "strip"]
strip_start = strips[0] if strips else 10 ** 9
pages = [e for e in ev if e["kind"] == "page"]

# --- cover: ticking, rattling, a hum rising, slide whistle into the boom -----------
for k in range(drop * 2):
    put(woodblock(1100 if k % 2 == 0 else 800), k * 0.5, 0.35, 0.3)
for k in range(drop):  # the box hops on every beat
    put(lp(noise(0.12), 600) * env(int(0.12 * SR), d=0.03), k + 0.02, 0.5, -0.2)
dur = drop * BEAT
t = tvec(dur)
hum = lp(saw(hz(28), dur) + saw(hz(40), dur, 5), 250) * (t / dur) ** 1.5
put(hum, 0, 0.3)
for b in np.arange(drop - 1, drop, 0.125):
    put(snare(ghost=True), b, 0.25 + 0.4 * (b - drop + 1))
put(slide_whistle(500, 2200, BEAT * 1.0), drop - 1, 0.12, 0.2)
for i, m in enumerate(BOX_MOTIF):  # the theme's box motif
    put(epiano(m, 0.5 * BEAT), i * 0.5, 0.16, 0.2)
# KA-BOOM
boom = lp(noise(1.6), 900) * np.exp(-tvec(1.6) * 3.0)
put(boom, drop, 0.9)
put(kick(), drop, 1.0)
put(crash(2.6), drop, 0.8)
put(brass([48, 55, 60, 64, 67, 71]), drop, 0.7)  # Cmaj7: home

# --- groove ---------------------------------------------------------------------
PHRASE = theme.PHRASE_BARS
bars = (end_start - drop) // 4
lift_phrase = max(1, round(((strip_start - drop) // 4) / PHRASE))
LIFT = theme.LIFT
for bar in range(bars):
    ph = bar // PHRASE
    bip = bar % PHRASE
    b0 = drop + bar * 4
    bank = BANK_ORDER[ph % len(BANK_ORDER)]
    sec = "B" if bank == 2 else "A"
    tr = LIFT if ph >= lift_phrase else 0
    root, chord = chord_of(bar, tr, seventh=True)
    seventh = SEVENTHS[bar % 4]
    last = bip == PHRASE - 1 or bar == bars - 1
    in_strip = strip_start <= b0 < strip_start + 12
    for beat_i in range(4):
        bb = b0 + beat_i
        # 16ths across the bar, indexed 0..15
        for p in range(4):
            pos = beat_i * 4 + p
            b = bb + sw(p)
            if pos in (0, 7, 10) or (pos == 15 and bar % 2 == 1):
                put(kick(), b, 0.9)
            if pos in (4, 12):
                put(snare(), b, 0.6, 0.05)
            elif pos in (6, 9, 15) and not last:
                put(snare(ghost=True), b, 0.12, 0.05)
            if p % 2 == 0 or in_strip:
                op = pos == 14 and sec == "B"
                put(hat(op), b, 0.13 if p % 2 == 0 else 0.07, -0.35)
    if bip == 0 and bar > 0:
        put(crash(), b0, 0.35, 0.25)
    if last:
        for k, s in enumerate(np.arange(3.0, 4.0, 0.25)):
            put(snare(), b0 + s, 0.3 + 0.1 * k)
    # bass
    for pos, iv, ln in BASS_RIFF:
        b = b0 + (pos // 4) + sw(pos % 4)
        iv = seventh if iv == "7" else iv
        put(bass(root - 12 + iv + (12 if root < 43 else 0), ln * 0.25 * BEAT * 0.9), b, 0.42)
    # keys comping
    for pos in KEYS_HITS:
        b = b0 + (pos // 4) + sw(pos % 4)
        for m in chord:
            put(epiano(m, 0.22 * BEAT * 2), b, 0.06, 0.25)
    # The melody: punchy brass on A phrases, whistle on the B line.
    for pos, m, ln in melody_notes(bank, bar, tr, funk=True):
        b = b0 + pos // 4 + sw(pos % 4)
        if sec == "A":
            put(brass([m, m - 12], min(ln, 2) * 0.25 * BEAT * 0.9), b, 0.16, -0.15)
        else:
            put(whistle(m, ln * 0.25 * BEAT * 0.95), b, 0.15, -0.1)

print(f"groove: {bars} bars, {(bars + PHRASE - 1) // PHRASE} phrases, key lift at phrase {lift_phrase} (bar {lift_phrase * PHRASE})")

# --- picture sync ---------------------------------------------------------------
def chord_at(b):
    bar = int((b - drop) // 4)
    tr = LIFT if bar // PHRASE >= lift_phrase else 0
    _, ch = chord_of(bar, tr)
    return [n + 12 for n in ch]


def q16(b):
    return round(b * 4) / 4


for pg in pages:
    s = pg["start"]
    put(swish(), s - 0.35, 0.35, 0.4)
    head, per = pg["header"], pg["per_game"]
    for i in range(len(pg["panels"])):
        gs = s + head + i * per
        b = q16(gs + 10 / BF)  # the SFX burst slams 10 frames into the panel
        put(brass(chord_at(b)), b, 0.32, 0.15 * (1 if i % 2 else -1))
        put(swish(0.3), gs - 0.2, 0.18, -0.3)
for k, s in enumerate(strips):
    put(brass(chord_at(s), 0.18), s, 0.18, 0.3 * (1 if k % 2 else -1))
tbc = next((e["start"] for e in ev if e["kind"] == "tbc"), None)
if tbc is not None:
    for k, off in enumerate((0.0, 0.5, 1.0)):
        put(brass([n - (3 if k == 2 else 0) for n in chord_at(tbc + off)], 0.25 if k < 2 else 0.6), tbc + off, 0.3)
put(swish(0.6), end_start - 0.5, 0.3)

# --- end card: big brass chord and a ta-da ---------------------------------------
put(crash(3.0), end_start, 0.8)
put(kick(), end_start, 1.0)
fin = [n + LIFT for n in (48, 55, 62, 64, 67, 71)]  # Cmaj9, the home chord, in the lifted key
put(brass(fin, 2.6), end_start, 0.6)
for m in fin[1:]:
    put(epiano(m + 12, 3.0), end_start, 0.07)
for k, m in enumerate(END_MOTIF):  # the box motif answers on whistle
    put(whistle(m + LIFT, 0.45 * BEAT), end_start + 3 + k * 0.5, 0.14, 0.2)
put(brass([n + 12 for n in (55 + LIFT, 59 + LIFT, 62 + LIFT)], 0.18), end_start + 6, 0.3)
put(brass([n + 12 for n in (60 + LIFT, 64 + LIFT, 67 + LIFT, 72 + LIFT)], 1.4), end_start + 6.5, 0.35)
put(crash(2.0), end_start + 6.5, 0.4)

# --- master -------------------------------------------------------------------
mix = np.tanh(mix * 1.1)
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
