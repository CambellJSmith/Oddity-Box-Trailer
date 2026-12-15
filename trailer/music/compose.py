#!/usr/bin/env python3
"""Original trailer music for Cambell's Oddity Box: "Pocketful of Oddities".

128 BPM toy-pop. Every instrument is synthesised here (no samples, no soundfont), so the track is entirely
original. Long cut = 80 bars = 150.000 s, short cut = 16 bars = 30.000 s. The bar layout mirrors the trailer
timeline (see SECTIONS comments), so drops and stabs land on picture cuts.

usage: python3 compose.py OUTPUT_DIR
"""
import sys, wave
import numpy as np
from scipy import signal

SR = 48000
BPM = 128.0
BEAT = 60.0 / BPM
BAR = 4 * BEAT
rng = np.random.default_rng(7)

# ---------------------------------------------------------------- helpers
def t_(d): return np.arange(int(d * SR)) / SR
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
NAMES = {'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5, 'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11}
def N(s): return 12 * (int(s[-1]) + 1) + NAMES[s[:-1]]
def filt(x, kind, f, order=2):
    sos = signal.butter(order, f, kind, fs=SR, output='sos')
    return signal.sosfilt(sos, x)
def noise(d): return rng.uniform(-1, 1, int(d * SR))
def fade(x, a=0.002, r=0.01):
    a, r = int(a * SR), int(r * SR)
    x[:a] *= np.linspace(0, 1, a)
    x[-r:] *= np.linspace(1, 0, r)
    return x
def saw(f, t, ph=0.0):
    # band-limited-enough sawtooth: additive up to Nyquist, capped for speed
    out = np.zeros_like(t)
    for k in range(1, int(min(40, 14000 / f)) + 1):
        out += np.sin(2 * np.pi * k * (f * t + ph)) / k
    return out * 0.6

_cache = {}
def cached(fn):
    def w(*a):
        key = (fn.__name__,) + a
        if key not in _cache:
            _cache[key] = fn(*a)
        return _cache[key]
    return w

# ---------------------------------------------------------------- drums
@cached
def kick():
    t = t_(0.42)
    f = 46 + 130 * np.exp(-t * 34)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7.5)
    click = filt(noise(0.42), 'highpass', 2500) * np.exp(-t * 400) * 0.35
    return fade(np.tanh((body + click) * 1.6) * 0.95)

@cached
def clap(seed):
    t = t_(0.3)
    env = np.zeros_like(t)
    for o in (0.0, 0.011, 0.023):
        env += (t >= o) * np.exp(-np.maximum(t - o, 0) * 130)
    env += (t >= 0.03) * np.exp(-np.maximum(t - 0.03, 0) * 17) * 0.55
    return fade(filt(noise(0.3), 'bandpass', [900, 3600]) * env * 0.9)

@cached
def snare(vel):
    t = t_(0.22)
    tone = np.sin(2 * np.pi * 195 * t) * np.exp(-t * 30) * 0.6
    n = filt(noise(0.22), 'highpass', 1500) * np.exp(-t * 22)
    return fade((tone + n * 0.7) * vel)

@cached
def hat(openness):
    d = 0.06 + openness * 0.25
    t = t_(d)
    metal = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (317, 465, 540, 800, 1111, 1533))
    x = filt(metal * 0.25 + noise(d), 'highpass', 8000, 4)
    return fade(x * np.exp(-t * (70 - 55 * openness)) * 0.5)

@cached
def shaker(acc):
    t = t_(0.11)
    env = np.minimum(t / 0.025, 1) * np.exp(-np.maximum(t - 0.025, 0) * 50)
    return fade(filt(noise(0.11), 'bandpass', [4500, 11000]) * env * acc)

@cached
def woodblock(m):
    t = t_(0.12)
    f = hz(m)
    return fade((np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 2.4 * t)) * np.exp(-t * 55) * 0.6)

@cached
def crash():
    t = t_(2.6)
    x = filt(noise(2.6), 'highpass', 3500)
    metal = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) for f in (3150, 4420, 5630, 7010, 8900))
    return fade((x * 0.8 + metal * 0.08) * np.exp(-t * 2.0) * 0.55, 0.001, 0.2)

@cached
def impact():
    t = t_(1.6)
    f = 38 + 60 * np.exp(-t * 8)
    boom = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 2.8)
    thud = filt(noise(1.6), 'lowpass', 500) * np.exp(-t * 9)
    return fade(np.tanh((boom + thud) * 1.4) * 0.9, 0.001, 0.1)

def riser(d):
    t = t_(d)
    x = noise(d)
    out = np.zeros_like(x)
    n = 40
    for i in range(n):
        a, b = i * len(x) // n, (i + 1) * len(x) // n
        fc = 300 * (28 ** (i / n))
        out[a:b] = filt(x[max(a - 2000, 0):b], 'bandpass', [fc, min(fc * 1.7, 20000)])[-(b - a):]
    tone = np.sin(2 * np.pi * np.cumsum(220 * 4 ** ((t / d) ** 1.5)) / SR) * 0.12
    return fade((out + tone) * (t / d) ** 2 * 0.7, 0.01, 0.01)

# ---------------------------------------------------------------- pitched instruments
@cached
def marimba(m, vel):
    f = hz(m)
    t = t_(0.7)
    x = (np.sin(2 * np.pi * f * t) * np.exp(-t * 6.5)
         + 0.45 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 22)
         + 0.15 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t * 60))
    x += filt(noise(0.7), 'bandpass', [1500, 5000]) * np.exp(-t * 300) * 0.25
    return fade(x * vel * 0.8, 0.001, 0.05)

@cached
def glock(m, vel):
    f = hz(m)
    t = t_(1.6)
    x = (np.sin(2 * np.pi * f * t) * np.exp(-t * 3.2)
         + 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 8)
         + 0.12 * np.sin(2 * np.pi * f * 5.40 * t) * np.exp(-t * 18))
    return fade(x * vel * 0.55, 0.001, 0.2)

@cached
def pluck(m, dur, vel):
    """Karplus-Strong ukulele string."""
    f = hz(m)
    p = SR / f
    n = int(dur * SR)
    L = int(p)
    buf = filt(rng.uniform(-1, 1, L + 64), 'lowpass', 5200)[64:]
    frac = p - L
    # y[n] = g*((1-frac)*avg(y[n-L]) + frac*avg(y[n-L-1]))
    g = 0.994
    a = np.zeros(L + 3)
    a[0] = 1
    a[L] = -g * 0.5 * (1 - frac)
    a[L + 1] = -g * 0.5
    a[L + 2] = -g * 0.5 * frac
    exc = np.zeros(n)
    exc[:L] = buf
    y = signal.lfilter([1.0], a, exc)
    y = filt(y, 'highpass', 120)
    return fade(y * vel, 0.001, 0.04)

@cached
def bass(m, dur, vel):
    f = hz(m)
    t = t_(dur + 0.03)
    raw = saw(f, t) * 0.7 + np.sign(np.sin(2 * np.pi * f * t)) * 0.25
    bright = filt(raw, 'lowpass', 1600)
    dark = filt(raw, 'lowpass', 340)
    k = np.exp(-t * 16)
    x = bright * k + dark * (1 - k) + np.sin(2 * np.pi * f * t) * 0.8
    env = np.minimum(t / 0.004, 1) * (0.65 + 0.35 * np.exp(-t * 8))
    return fade(np.tanh(x * env * 1.3) * vel * 0.7, 0.002, 0.03)

@cached
def whistle(m, dur):
    f = hz(m)
    t = t_(dur + 0.08)
    vib = 1 + 0.008 * np.sin(2 * np.pi * 5.6 * t) * np.minimum(t / 0.25, 1)
    bend = 1 - 0.035 * np.exp(-t * 45)
    ph = 2 * np.pi * np.cumsum(f * vib * bend) / SR
    x = np.sin(ph) + 0.08 * np.sin(2 * ph) + filt(noise(dur + 0.08), 'bandpass', [f * 0.93, f * 1.07]) * 0.35
    env = np.minimum(t / 0.035, 1) * np.minimum((dur + 0.08 - t) / 0.08, 1)
    return x * env * 0.45

@cached
def brass(m, dur, vel):
    f = hz(m)
    t = t_(dur + 0.06)
    raw = sum(saw(f * d, t, o) for d, o in ((0.996, 0.1), (1.0, 0.4), (1.005, 0.7))) / 2.2
    hi = filt(raw, 'lowpass', 4800)
    lo = filt(raw, 'lowpass', 900)
    k = np.minimum(t / 0.025, 1) * (0.45 + 0.55 * np.exp(-t * 7))
    env = np.minimum(t / 0.012, 1) * np.minimum((dur + 0.06 - t) / 0.06, 1)
    return (hi * k + lo * (1 - k)) * env * vel * 0.55

@cached
def lead(m, dur):
    """Bright square-ish synth that doubles the hook in the loud sections."""
    f = hz(m)
    t = t_(dur + 0.05)
    x = sum(np.sin(2 * np.pi * f * k * t) / k for k in (1, 3, 5, 7) if f * k < 16000)
    x += 0.5 * np.sin(2 * np.pi * f * 1.006 * 2 * t)
    env = np.minimum(t / 0.005, 1) * (0.55 + 0.45 * np.exp(-t * 10)) * np.minimum((dur + 0.05 - t) / 0.05, 1)
    return filt(x, 'lowpass', 6500) * env * 0.3

@cached
def pad(m, dur):
    f = hz(m)
    t = t_(dur + 0.3)
    x = sum(saw(f * d, t, o) for d, o in ((0.993, 0.0), (1.007, 0.33)))
    env = np.minimum(t / 0.25, 1) * np.minimum((dur + 0.3 - t) / 0.3, 1)
    return filt(x, 'lowpass', 1500) * env * 0.22

# ---------------------------------------------------------------- mixer
class Song:
    def __init__(self, bars, tail=0.0):
        self.n = int(round(bars * BAR * SR))
        self.bus = {k: np.zeros((self.n + SR * 4, 2)) for k in ('drums', 'bass', 'keys', 'lead', 'fx')}
        self.send = np.zeros((self.n + SR * 4, 2))
        self.kicks = []

    def add(self, bus, x, beat, gain=1.0, pan=0.0, rev=0.0):
        i = int(round(beat * BEAT * SR))
        if i >= self.n or i < 0:
            return
        l, r = np.cos((pan + 1) * np.pi / 4) * 1.414, np.sin((pan + 1) * np.pi / 4) * 1.414
        st = np.stack([x * l, x * r], 1) * gain
        j = min(i + len(st), len(self.bus[bus]))
        self.bus[bus][i:j] += st[:j - i]
        if rev:
            self.send[i:j] += st[:j - i] * rev

    def kick(self, beat, gain=0.9):
        self.kicks.append(beat)
        self.add('drums', kick(), beat, gain)

    def render(self):
        n = len(self.send)
        duck = np.ones(n)
        shape_t = t_(0.26)
        shape = 1 - 0.62 * np.exp(-shape_t * 14)
        for b in self.kicks:
            i = int(round(b * BEAT * SR))
            j = min(i + len(shape), n)
            duck[i:j] = np.minimum(duck[i:j], shape[:j - i])
        duck = duck[:, None]
        # tempo-synced ping-pong delay on the melodic bus
        lead_bus = self.bus['lead']
        d = int(BEAT * 0.75 * SR)
        echo = np.zeros_like(lead_bus)
        src = filt(lead_bus.T, 'bandpass', [500, 5000]).T
        for k, g in enumerate((0.22, 0.11, 0.05), 1):
            echo[d * k:, (k % 2)] += src[:-d * k, 0] * g
        ir_t = t_(1.5)
        ir = np.stack([filt(noise(1.5), 'bandpass', [250, 7000]) * np.exp(-ir_t * 4.2) for _ in range(2)], 1)
        ir[:int(0.012 * SR)] = 0
        ir /= np.sqrt((ir ** 2).sum(0))
        send = self.send + (lead_bus + echo) * 0.12
        wet = np.stack([signal.fftconvolve(send[:, c], ir[:, c])[:n] for c in range(2)], 1)
        mix = (self.bus['drums'] * 0.74
               + self.bus['bass'] * duck * 0.45
               + self.bus['keys'] * (0.35 + 0.65 * duck) * 0.95
               + (lead_bus + echo) * (0.6 + 0.4 * duck) * 1.0
               + self.bus['fx'] * 0.75
               + wet * 0.55)
        mix = mix[:self.n]
        mix = filt(mix.T, 'highpass', 30).T
        # gentle air shelf
        mix += filt(mix.T, 'highpass', 1800, 1).T * 0.9 + filt(mix.T, 'highpass', 5500, 1).T * 0.7
        # fixed gain (not peak normalise) keeps quiet sections quiet; soft knee only catches the peaks
        mix *= 0.60
        knee = 0.6
        over = np.abs(mix) > knee
        mix[over] = np.sign(mix[over]) * (knee + (0.86 - knee) * np.tanh((np.abs(mix[over]) - knee) / (0.86 - knee)))
        mix *= 0.86  # leave true-peak headroom for AAC
        tail = int(0.35 * SR)
        mix[-tail:] *= np.linspace(1, 0, tail)[:, None] ** 1.5
        return mix

# ---------------------------------------------------------------- musical material
CHORDS = {  # root (bass), voicing for uke/pad
    'D': ('D2', ['A3', 'D4', 'F#4', 'A4']), 'Bm': ('B1', ['B3', 'D4', 'F#4', 'B4']),
    'G': ('G1', ['B3', 'D4', 'G4', 'B4']), 'A': ('A1', ['A3', 'C#4', 'E4', 'A4']),
    'F#m': ('F#2', ['A3', 'C#4', 'F#4', 'A4']), 'Em': ('E2', ['B3', 'E4', 'G4', 'B4']),
    'E': ('E2', ['B3', 'E4', 'G#4', 'B4']), 'C#m': ('C#2', ['C#4', 'E4', 'G#4', 'C#5']),
    'B': ('B1', ['B3', 'D#4', 'F#4', 'B4']),
}
MAIN = ['D', 'Bm', 'G', 'A']
VERSE = ['G', 'A', 'F#m', 'Bm']
DREAM = ['Bm', 'G', 'D', 'A']
UP = ['E', 'C#m', 'A', 'B']

# Hook: 8 bars of 8th notes. '.' = rest, '-' = hold.
HOOK = ['F#5 A5 . F#5 D5 . E5 F#5', 'D5 - B4 . D5 E5 F#5 .', 'G5 . G5 B5 A5 . G5 .', 'E5 F#5 G5 . A5 - - .',
        'F#5 A5 . F#5 D5 . E5 F#5', 'D5 - B4 . F#5 . D6 .', 'B5 . A5 G5 . F#5 . E5', 'A5 . C#6 . D6 - - .']
ANSWER = ['B5 . . B5 A5 . G5 .', 'A5 . E5 . C#5 E5 A5 .', 'A5 . . A5 F#5 . C#5 .', 'D5 F#5 B5 . . . . .',
          'B5 . . B5 D6 . B5 .', 'C#6 . A5 . E5 . C#5 .', 'F#5 . A5 . C#6 . A5 F#5', 'B5 - - . . . . .']
FLOAT = ['F#5 - - - D5 - B4 -', 'B4 - D5 - G5 - - -', 'A5 - - - F#5 - D5 -', 'E5 - - - - - . .',
         'F#5 - - - B5 - A5 -', 'G5 - - - D5 - B4 -', 'D5 - F#5 - A5 - - -', 'C#6 - - - - - . .']

def phrase(line):
    """-> list of (eighth_index, midi, length_in_eighths)"""
    out = []
    for i, tok in enumerate(line.split()):
        if tok == '-' and out:
            out[-1][2] += 1
        elif tok not in '.-':
            out.append([i, N(tok), 1])
    return out

def melody(s, bar, lines, inst, transpose=0, gain=1.0, pan=0.0):
    for k, line in enumerate(lines):
        for i, m, ln in phrase(line):
            beat = (bar + k) * 4 + i * 0.5
            m2, dur = m + transpose, ln * BEAT / 2
            if inst == 'marimba':
                s.add('lead', marimba(m2, 0.9), beat, 0.55 * gain, pan, 0.10)
                if ln >= 3:  # roll long notes
                    for r in range(1, int(ln * 2)):
                        s.add('lead', marimba(m2, 0.5), beat + r * 0.25, 0.4 * gain, pan, 0.10)
            elif inst == 'whistle':
                s.add('lead', whistle(m2, round(dur * 0.93, 3)), beat, 0.42 * gain, pan, 0.22)
            elif inst == 'lead':
                s.add('lead', lead(m2, round(dur * 0.85, 3)), beat, 0.55 * gain, pan, 0.08)
            elif inst == 'glock':
                s.add('lead', glock(m2, 0.8), beat, 0.34 * gain, pan, 0.25)

def drums(s, bar, style, fill=False):
    b = bar * 4
    if style == 'four':
        for i in range(4):
            s.kick(b + i)
            s.add('drums', hat(0.6), b + i + 0.5, 0.42, 0.25)
            for q in (0.0, 0.25, 0.75):
                s.add('drums', hat(0.0), b + i + q, 0.20, 0.25)
        for i in (1, 3):
            s.add('drums', clap(i), b + i, 0.62, -0.05, 0.14)
            s.add('drums', snare(0.6), b + i, 0.34)
    elif style == 'bounce':  # syncopated
        for o in (0, 1.5, 2, 3.5):
            s.kick(b + o, 0.82)
        for i in (1, 3):
            s.add('drums', snare(0.9), b + i, 0.46, 0, 0.10)
            s.add('drums', clap(i), b + i, 0.40, 0.05, 0.12)
        for i in range(8):
            s.add('drums', hat(0.0), b + i * 0.5, 0.30 if i % 2 else 0.18, 0.3)
    elif style == 'light':
        s.kick(b, 0.6)
        s.kick(b + 2.5, 0.45)
        s.add('drums', clap(1), b + 2, 0.34, 0, 0.3)
    if style in ('four', 'bounce', 'light', 'shake'):
        for i in range(16):
            s.add('drums', shaker(1.0 if i % 4 == 2 else 0.5), b + i * 0.25, 0.22, -0.35)
    if fill:
        for i in range(8):
            s.add('drums', snare(0.35 + i * 0.08), b + 2 + i * 0.25, 0.42, 0, 0.08)
        for i, m in enumerate((74, 71, 67, 62)):
            s.add('drums', woodblock(m), b + 3 + i * 0.25, 0.4, -0.5 + i * 0.33)

def strum(s, beat, ch, vel, up=False, dur=0.5):
    notes = [N(x) for x in CHORDS[ch][1]]
    if up:
        notes = notes[::-1]
    for i, m in enumerate(notes):
        s.add('keys', pluck(m, dur, vel), beat + i * 0.022, 0.30, -0.3 + i * 0.05, 0.10)

def uke(s, bar, ch, busy=True):
    b = bar * 4
    if busy:
        for o, v, up, d in ((0, 1.0, False, 0.45), (1, 0.8, False, 0.3), (1.5, 0.55, True, 0.3),
                            (2.5, 0.65, True, 0.3), (3, 0.85, False, 0.3), (3.5, 0.55, True, 0.3)):
            strum(s, b + o, ch, v, up, d)
    else:
        strum(s, b, ch, 0.7, False, 1.4)
        strum(s, b + 2, ch, 0.5, True, 1.0)

def bassline(s, bar, ch, style):
    b = bar * 4
    r = N(CHORDS[ch][0])
    if r < 33:
        r += 12
    if style == 'drive':
        pat = [(0, 0, .4), (0.5, 12, .35), (1.5, 0, .35), (2, 0, .4), (2.5, 12, .35), (3, 7, .35), (3.5, 12, .35)]
    elif style == 'bounce':
        pat = [(0, 0, .7), (1.5, 0, .3), (2, 12, .3), (2.75, 10, .2), (3.5, 7, .4)]
    else:
        pat = [(0, 0, 1.8), (2.5, 7, 0.9)]
    for o, iv, ln in pat:
        s.add('bass', bass(r + iv, round(ln * BEAT, 3), 0.9), b + o, 0.9)

def pads(s, bar, ch, gain=1.0):
    for i, x in enumerate(CHORDS[ch][1][:3]):
        s.add('keys', pad(N(x), round(BAR, 3)), bar * 4, 0.34 * gain, (-0.6, 0.0, 0.6)[i], 0.25)

def stabs(s, bar, ch, pattern=((0, .35), (1.5, .2), (3.5, .2))):
    for o, ln in pattern:
        for i, x in enumerate(CHORDS[ch][1][1:]):
            s.add('keys', brass(N(x), round(ln * BEAT, 3), 0.9), bar * 4 + o, 0.30, (-0.4, 0.0, 0.4)[i], 0.14)

def hit(s, bar, big=True):
    s.add('fx', crash(), bar * 4, 0.55, 0.0, 0.1)
    if big:
        s.add('fx', impact(), bar * 4, 0.75)

def build(s, bar, bars):
    """Riser + accelerating snare roll ending on bar+bars."""
    s.add('fx', riser(round(bars * BAR, 3)), bar * 4, 0.45, 0.0, 0.1)
    total = bars * 4
    o = 0.0
    while o < total - 0.01:
        frac = o / total
        step = 1.0 if frac < 0.4 else 0.5 if frac < 0.7 else 0.25 if frac < 0.9 else 0.125
        s.add('drums', snare(0.3 + 0.7 * frac), bar * 4 + o, 0.40, 0, 0.1)
        o += step

def section(s, start, bars, prog, kind, transpose=0):
    for k in range(bars):
        bar = start + k
        ch = prog[k % len(prog)]
        last = k == bars - 1
        if kind == 'full':
            drums(s, bar, 'four', fill=last)
            uke(s, bar, ch)
            bassline(s, bar, ch, 'drive')
            pads(s, bar, ch, 0.6)
        elif kind == 'bounce':
            drums(s, bar, 'bounce', fill=last)
            uke(s, bar, ch)
            bassline(s, bar, ch, 'bounce')
        elif kind == 'power':
            drums(s, bar, 'four', fill=last)
            stabs(s, bar, ch)
            bassline(s, bar, ch, 'drive')
            pads(s, bar, ch, 0.8)
            uke(s, bar, ch)
        elif kind == 'dream':
            drums(s, bar, 'light' if k < bars - 2 else 'bounce', fill=last)
            pads(s, bar, ch, 1.5)
            bassline(s, bar, ch, 'long')
            tones = [N(x) + 12 for x in CHORDS[ch][1]]
            for i in range(8):
                s.add('keys', glock(tones[(0, 1, 2, 3, 2, 1, 2, 3)[i]], 0.45), bar * 4 + i * 0.5, 0.22,
                      np.sin(i) * 0.6, 0.35)

def finale(s, bar, key_chords):
    """Sustained ending under the end card: two quiet-ish bars of hook, a button stab, ringing tail."""
    last = key_chords[0]
    for i, x in enumerate(CHORDS[last][1]):
        s.add('keys', brass(N(x), round(BEAT * 1.6, 3), 1.0), bar * 4, 0.34, -0.5 + i * 0.33, 0.35)
        s.add('keys', pluck(N(x), 3.0, 0.9), bar * 4 + i * 0.06, 0.34, -0.3 + i * 0.2, 0.3)
    s.add('bass', bass(N(CHORDS[last][0]), round(BAR * 0.9, 3), 0.9), bar * 4, 0.9)
    s.kick(bar * 4, 1.0)
    hit(s, bar)
    for i, m in enumerate(('E5', 'G#5', 'B5', 'E6', 'G#6')):
        s.add('lead', glock(N(m), 0.8), bar * 4 + 1 + i * 0.25, 0.4, -0.5 + i * 0.25, 0.4)

def song_long():
    s = Song(80)
    # 0-3  intro: logo letters land on eighth notes (18 letters = beats 0 .. 8.5), then tagline + build
    scale = [N(x) for x in ('D4', 'E4', 'F#4', 'A4', 'B4', 'D5', 'E5', 'F#5', 'A5', 'B5', 'D5', 'E5', 'F#5', 'A5',
                            'B5', 'D6', 'E6', 'F#6')]
    for i, m in enumerate(scale):
        s.add('lead', marimba(m, 0.9), i * 0.5, 0.5, -0.6 + 1.2 * i / 17, 0.2)
        s.add('drums', woodblock(86 + (i % 3) * 3), i * 0.5, 0.16, -0.6 + 1.2 * i / 17)
    for o in (0, 4):
        s.kick(o, 0.7)
        pads(s, o // 4, 'D' if o == 0 else 'G', 1.2)
    for b in (2, 3):
        drums(s, b, 'shake')
        strum(s, b * 4, 'G' if b == 2 else 'A', 0.9, False, 1.2)
    for i, m in enumerate(('D5', 'F#5', 'A5', 'D6')):
        s.add('lead', glock(N(m), 0.9), 9 + i * 0.25, 0.45, 0, 0.4)
    build(s, 2, 2)
    # 4-7   DROP: rapid montage
    hit(s, 4)
    section(s, 4, 4, MAIN, 'full')
    melody(s, 4, HOOK[:4], 'marimba')
    melody(s, 4, HOOK[:4], 'lead', gain=0.8, pan=0.2)
    # 8-15  chapter 1 SMASH
    hit(s, 8)
    section(s, 8, 8, MAIN, 'full')
    melody(s, 8, HOOK, 'marimba')
    melody(s, 12, HOOK[4:], 'glock', transpose=0, gain=0.7, pan=-0.3)
    # 16-23 chapter 2 BLAST
    hit(s, 16)
    section(s, 16, 8, VERSE, 'power')
    melody(s, 16, ANSWER, 'lead')
    melody(s, 20, ANSWER[4:], 'marimba', gain=0.8)
    # 24-31 chapter 3 EXPLORE (dreamy)
    hit(s, 24, big=False)
    section(s, 24, 8, DREAM, 'dream')
    melody(s, 24, FLOAT, 'whistle')
    build(s, 30, 2)
    # 32-39 chapter 4 FIGHT
    hit(s, 32)
    section(s, 32, 8, MAIN, 'power')
    melody(s, 32, HOOK, 'lead')
    melody(s, 36, HOOK[4:], 'whistle', gain=0.7)
    # 40-47 chapter 5 BUILD (bouncy)
    hit(s, 40, big=False)
    section(s, 40, 8, VERSE, 'bounce')
    melody(s, 40, ANSWER, 'marimba')
    for bar in range(40, 48):
        for o, m in ((0.5, 86), (1.75, 81), (2.5, 86), (3.25, 89)):
            s.add('drums', woodblock(m), bar * 4 + o, 0.2, 0.55)
    # 48-55 chapter 6 COLLECT
    hit(s, 48)
    section(s, 48, 8, MAIN, 'full')
    melody(s, 48, HOOK, 'whistle')
    melody(s, 48, HOOK, 'glock', gain=0.8, pan=0.3)
    # 56-63 "always something new": pull back then build
    hit(s, 56, big=False)
    section(s, 56, 4, DREAM, 'bounce')
    section(s, 60, 4, ['G', 'A', 'G', 'B'], 'full')
    melody(s, 56, FLOAT[:4], 'whistle', gain=0.9)
    melody(s, 60, HOOK[:4], 'marimba', transpose=0, gain=0.7)
    build(s, 60, 4)
    # 64-71 climax, up a tone
    hit(s, 64)
    section(s, 64, 8, UP, 'power')
    for inst, g, p in (('lead', 1.0, 0.0), ('marimba', 0.8, -0.3), ('glock', 0.5, 0.3)):
        melody(s, 64, HOOK, inst, transpose=2, gain=g, pan=p)
    # 72-79 end card
    hit(s, 72)
    section(s, 72, 4, UP, 'full')
    melody(s, 72, HOOK[:4], 'whistle', transpose=2)
    melody(s, 72, HOOK[:4], 'marimba', transpose=2)
    finale(s, 76, UP)
    for k, ch in ((77, 'A'), (78, 'B'), (79, 'E')):
        pads(s, k, ch, 1.4)
        tones = [N(x) + 12 for x in CHORDS[ch][1]]
        for i in range(4 if k < 79 else 1):
            s.add('keys', glock(tones[i], 0.5), k * 4 + i, 0.3, np.sin(i) * 0.5, 0.45)
    return s

def song_short():
    s = Song(16)
    # bar 0: logo slam
    for i, m in enumerate(('D4', 'F#4', 'A4', 'D5', 'F#5', 'A5', 'D6', 'F#6')):
        s.add('lead', marimba(N(m), 0.9), i * 0.25, 0.5, -0.5 + i / 7, 0.2)
    s.kick(0, 1.0)
    s.add('fx', impact(), 0, 0.6)
    build(s, 0, 1)
    # 1-10 montage: hook
    hit(s, 1)
    section(s, 1, 8, MAIN, 'full')
    melody(s, 1, HOOK, 'marimba')
    melody(s, 1, HOOK, 'lead', gain=0.8, pan=0.2)
    hit(s, 5, big=False)
    section(s, 9, 2, ['G', 'A'], 'power')
    melody(s, 9, ANSWER[:2], 'lead')
    # 11: always more coming, build
    section(s, 11, 1, ['B'], 'bounce')
    build(s, 11, 1)
    # 12-15 end card
    hit(s, 12)
    section(s, 12, 2, ['E', 'B'], 'full')
    melody(s, 12, [HOOK[0], HOOK[7]], 'whistle', transpose=2)
    melody(s, 12, [HOOK[0], HOOK[7]], 'marimba', transpose=2)
    finale(s, 14, UP)
    pads(s, 15, 'E', 1.3)
    return s

def write(path, x):
    w = wave.open(path, 'wb')
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
    w.close()
    print(path, len(x) / SR)

if __name__ == '__main__':
    out = sys.argv[1]
    write(out + '/music_long.wav', song_long().render())
    write(out + '/music_short.wav', song_short().render())
