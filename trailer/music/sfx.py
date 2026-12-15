#!/usr/bin/env python3
"""Synthesised motion-graphics sound effects, placed from the trailer's own event list, mixed over the music.
usage: sfx.py events.json music.wav out.wav"""
import json, sys, wave
import numpy as np
sys.path.insert(0, sys.path[0] or '.')
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from compose import SR, t_, filt, noise, fade, write

rng = np.random.default_rng(11)

def whoosh(d=0.5, lo=300, hi=5000):
    x = noise(d); out = np.zeros_like(x); n = 24
    for i in range(n):
        a, b = i * len(x) // n, (i + 1) * len(x) // n
        f = lo * (hi / lo) ** np.sin(np.pi * (i + 0.5) / n)
        out[a:b] = filt(x[max(a - 1500, 0):b], 'bandpass', [f * 0.7, f * 1.4])[-(b - a):]
    t = t_(d)
    return fade(out * np.sin(np.pi * t[:len(out)] / d) ** 2, 0.005, 0.02)

def pop(f=520):
    t = t_(0.09)
    ph = 2 * np.pi * np.cumsum(f * (1 + 1.6 * np.minimum(t / 0.03, 1))) / SR
    return fade(np.sin(ph) * np.exp(-t * 42), 0.001, 0.01)

def thud():
    t = t_(0.35)
    f = 60 + 110 * np.exp(-t * 30)
    return fade(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 14) + filt(noise(0.35), 'lowpass', 900) * np.exp(-t * 30) * 0.5)

def sparkle():
    t = t_(1.1); out = np.zeros_like(t)
    for i, f in enumerate((2093, 2637, 3136, 4186, 5274, 6272)):
        o = int(i * 0.055 * SR)
        tt = t[:len(t) - o]
        out[o:] += np.sin(2 * np.pi * f * tt) * np.exp(-tt * 7)
    return fade(out * 0.25, 0.001, 0.1)

def main(events_path, music_path, out_path):
    ev = json.load(open(events_path))
    beat = ev['beat']
    w = wave.open(music_path)
    music = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, 2).astype(np.float64) / 32767
    bus = np.zeros_like(music)

    def put(x, at, gain, pan=0.0):
        i = int(at * SR)
        if i < 0:
            x, i = x[-i:], 0
        j = min(i + len(x), len(bus))
        if j <= i:
            return
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        bus[i:j, 0] += x[:j - i] * gain * l * 1.414
        bus[i:j, 1] += x[:j - i] * gain * r * 1.414

    for b in ev['wipes']:
        put(whoosh(0.56), float(b) * beat - 0.30, 0.55)
    for sh in ev['shots']:
        at, kind = sh['b'] * beat, sh['t']
        if kind == 'intro':
            put(whoosh(0.5, 300, 4000), at, 0.4)
            put(thud(), at + beat * (1.0 if sh['n'] > 4 else 0.0), 0.6)
        elif kind == 'title':
            put(thud(), at + 0.05, 0.45)
            for i in range(sh['letters']):
                put(pop(420 * 2 ** (i / 12 * 1.6)), at + 0.06 + i * 0.04, 0.20, -0.6 + 1.2 * i / max(sh['letters'] - 1, 1))
        elif kind == 'card':
            put(whoosh(0.34, 500, 6000), at - 0.08, 0.30, -0.3)
            put(thud(), at + 0.20, 0.28)
        elif kind == 'split':
            for k in range(2):
                put(whoosh(0.3, 500, 5000), at + k * beat * 0.5 - 0.05, 0.26, -0.6 + 1.2 * k)
                put(pop(600 + 160 * k), at + k * beat * 0.5 + 0.22, 0.25, -0.6 + 1.2 * k)
        elif kind == 'trio':
            for k in range(3):
                put(pop(520 + 170 * k), at + k * beat * 0.75 + 0.05, 0.34, -0.6 + 0.6 * k)
        elif kind == 'show':
            put(whoosh(0.4, 400, 6000), at - 0.1, 0.30)
            put(pop(700), at + 0.2, 0.3)
        elif kind == 'wall':
            for k in range(9):
                put(pop(380 + 90 * k), at + 0.04 + k * 0.05, 0.18, rng.uniform(-0.7, 0.7))
        elif kind == 'conveyor':
            put(sparkle(), at + beat * 4 if sh['n'] >= 8 else at + beat, 0.35)
        elif kind == 'end':
            put(sparkle(), at + 0.5, 0.45)
            put(pop(640), at + 0.9, 0.3, 0.3)
            put(pop(760), at + 1.6, 0.25, 0.3)
            put(pop(900), at + 2.4, 0.25, 0.3)
    mix = music + bus * 0.55
    over = np.abs(mix) > 0.75
    mix[over] = np.sign(mix[over]) * (0.75 + 0.15 * np.tanh((np.abs(mix[over]) - 0.75) / 0.15))
    write(out_path, mix)

if __name__ == '__main__':
    main(*sys.argv[1:4])
