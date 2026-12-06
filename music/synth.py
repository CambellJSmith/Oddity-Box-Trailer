"""Small synth toolkit for the theme covers in music/covers.py.

Everything is mono numpy arrays at 44.1 kHz; Song mixes them onto beat-timed
stereo buses. The melody gets its own bus so its level can be checked against
the rest of the arrangement (a cover must keep the tune on top).
"""
import subprocess
import wave
from functools import lru_cache

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
rng = np.random.default_rng(2026)


# --- basics ---------------------------------------------------------------------
def tvec(dur):
    return np.arange(max(1, int(dur * SR))) / SR


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def env(n, a=0.005, d=0.1, s=0.7, r=0.05):
    """Attack, exponential decay to sustain level s, linear release over the last r s."""
    t = np.arange(n) / SR
    dur = n / SR
    e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    return e * np.clip((dur - t) / max(r, 1e-4), 0, 1)


@lru_cache(maxsize=None)
def _sos(kind, lo, hi=None, order=2):
    w = lo if hi is None else (lo, hi)
    return butter(order, w, btype=kind, fs=SR, output="sos")


def lp(x, f, order=2):
    return sosfilt(_sos("lowpass", float(min(f, SR / 2 - 100)), None, order), x)


def hp(x, f, order=2):
    return sosfilt(_sos("highpass", float(f), None, order), x)


def bp(x, lo, hi, order=2):
    return sosfilt(_sos("bandpass", float(lo), float(hi), order), x)


def noise(dur):
    return rng.uniform(-1, 1, len(tvec(dur)))


def phase(f, dur, vib=0.0, vib_hz=5.5, vib_delay=0.2, bend=0.0):
    """Running phase (in cycles) for frequency f with delayed vibrato and an
    optional scoop up into the note from `bend` semitones below."""
    t = tvec(dur)
    fm = 1 + vib * np.sin(2 * np.pi * vib_hz * t) * np.clip((t - vib_delay) / 0.25, 0, 1)
    if bend:
        fm *= 2 ** (-bend * np.exp(-t / 0.04) / 12)
    return np.cumsum(f * fm) / SR


def saw(ph):
    return 2 * (ph % 1.0) - 1


def square(ph, duty=0.5):
    return np.where(ph % 1.0 < duty, 1.0, -1.0)


def sine(ph):
    return np.sin(2 * np.pi * ph)


# --- drums ----------------------------------------------------------------------
def kick(f0=150, f1=45, decay=0.35, click=0.3):
    t = tvec(decay * 1.4)
    f = f1 + (f0 - f1) * np.exp(-t * 30)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay * 3)
    return x + _click(len(t), click)


def _click(n, amt):
    c = np.zeros(n)
    k = min(n, int(0.004 * SR))
    c[:k] = hp(noise(k / SR), 2500) * amt
    return c


def snare(tone=190, decay=0.18, snap=1.0):
    t = tvec(decay * 1.5)
    body = np.sin(2 * np.pi * tone * t) * np.exp(-t * 30)
    rattle = bp(noise(decay * 1.5), 1500, 8000) * np.exp(-t / decay * 3) * snap
    return 0.6 * body + rattle


def hat(open_=False):
    d = 0.32 if open_ else 0.05
    t = tvec(d)
    return hp(noise(d), 7000) * np.exp(-t / d * 4)


def crash(dur=2.2):
    t = tvec(dur)
    return hp(noise(dur), 4500) * np.exp(-t * 2.2)


def rim():
    t = tvec(0.05)
    return (np.sin(2 * np.pi * 1700 * t) + 0.5 * bp(noise(0.05), 2000, 6000)) * np.exp(-t * 90)


def brush(dur=0.25):
    t = tvec(dur)
    return bp(noise(dur), 1500, 7000) * np.sin(np.pi * t / dur) ** 1.5


def shaker():
    t = tvec(0.07)
    return hp(noise(0.07), 5000) * np.sin(np.pi * t / 0.07) ** 2


def timpani(m, dur=1.6):
    t = tvec(dur)
    f = hz(m) * (1 + 0.04 * np.exp(-t * 12))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.3 * np.sin(4 * np.pi * np.cumsum(f) / SR * 1.5)
    return lp(x * np.exp(-t * 2.2) + 0.3 * lp(noise(dur), 400) * np.exp(-t * 25), 1200)


# --- pitched instruments ----------------------------------------------------------
def strings(m, dur, bright=2600):
    ph = phase(hz(m), dur, vib=0.004, vib_hz=5.0, vib_delay=0.3)
    x = sum(saw(ph * (1 + d)) for d in (-0.006, -0.0025, 0, 0.0025, 0.006)) / 5
    return lp(x, bright) * env(len(x), a=0.18, d=0.4, s=0.85, r=0.25)


def horn(m, dur):
    ph = phase(hz(m), dur, vib=0.003, vib_delay=0.35, bend=0.4)
    x = saw(ph) + 0.6 * saw(ph * 1.004)
    t = tvec(dur)
    bright = lp(x, 2400)
    dark = lp(x, 700)
    k = np.clip(0.35 + 0.65 * (1 - np.exp(-t * 6)), 0, 1)
    return (dark + (bright - dark) * k) * env(len(x), a=0.05, d=0.3, s=0.85, r=0.12) * 0.8


def glock(m, dur=1.2):
    t = tvec(dur)
    f = hz(m)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 6)
    return x * np.exp(-t * 3.2)


def rhodes(m, dur):
    t = tvec(dur)
    f = hz(m)
    idx = 1.4 * np.exp(-t * 4)
    x = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * t))
    x *= 1 + 0.15 * np.sin(2 * np.pi * 4.5 * t)
    return x * env(len(x), a=0.004, d=0.9, s=0.35, r=0.12)


def flute(m, dur, breath=0.06):
    ph = phase(hz(m), dur, vib=0.006, vib_hz=5.2, vib_delay=0.18)
    x = sine(ph) + 0.18 * sine(2 * ph) + 0.06 * sine(3 * ph)
    x += breath * bp(noise(dur), 1500, 5000)
    return x * env(len(x), a=0.04, d=0.3, s=0.85, r=0.08)


def nylon(m, dur):
    t = tvec(min(dur, 2.5))
    f = hz(m)
    x = sum((0.8 ** k) * np.sin(2 * np.pi * f * (k + 1) * t) * np.exp(-t * (2.5 + 2.2 * k)) for k in range(7))
    return x * np.minimum(t / 0.003, 1) * env(len(t), a=0.002, d=10, s=1, r=0.04)


def upright(m, dur):
    t = tvec(dur)
    f = hz(m)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) * np.exp(-t * 8)
    return x * env(len(x), a=0.004, d=0.35, s=0.45, r=0.05)


def bass_guitar(m, dur, drive=1.5):
    ph = phase(hz(m), dur)
    x = np.tanh((sine(ph) + 0.4 * saw(ph)) * drive)
    return lp(x, 1400) * env(len(x), a=0.003, d=0.3, s=0.7, r=0.04)


def power_chord(m, dur, mute=False):
    """Distorted guitar root + fifth + octave; palm-muted when mute."""
    x = np.zeros(len(tvec(dur)))
    for iv, g in ((0, 1.0), (7, 0.8), (12, 0.5)):
        ph = phase(hz(m + iv), dur)
        x += g * (saw(ph) + saw(ph * 1.003))
    x = np.tanh(x * 6)
    x = lp(x, 1500 if mute else 3200, 4)
    return x * env(len(x), a=0.003, d=0.12 if mute else 0.6, s=0.1 if mute else 0.7, r=0.03) * 0.5


def lead_guitar(m, dur):
    ph = phase(hz(m), dur, vib=0.012, vib_hz=5.8, vib_delay=0.22, bend=1.0)
    x = np.tanh((saw(ph) + 0.5 * square(ph, 0.3)) * 5)
    return lp(hp(x, 250), 3600, 4) * env(len(x), a=0.004, d=0.4, s=0.8, r=0.06) * 0.7


def melodica(m, dur):
    ph = phase(hz(m), dur, vib=0.005, vib_hz=5.0, vib_delay=0.25)
    x = 0.6 * square(ph, 0.32) + 0.5 * saw(ph)
    x = lp(x, 2800) + 0.04 * bp(noise(dur), 2000, 6000)
    return x * env(len(x), a=0.03, d=0.3, s=0.9, r=0.06)


def organ(m, dur):
    ph = phase(hz(m), dur)
    x = sine(ph) + 0.5 * sine(2 * ph) + 0.3 * sine(3 * ph) + 0.15 * sine(4 * ph)
    return x * env(len(x), a=0.004, d=0.05, s=0.9, r=0.02) / 2


def skank(notes, dur=0.13):
    x = np.zeros(len(tvec(dur)))
    for m in notes:
        ph = phase(hz(m), dur)
        x += square(ph, 0.4) + saw(ph * 1.002)
    x = bp(x / len(notes), 600, 3500)
    return x * env(len(x), a=0.002, d=0.04, s=0.2, r=0.02)


def reese(m, dur):
    ph = phase(hz(m), dur)
    x = saw(ph * 1.007) + saw(ph * 0.993) + 0.6 * sine(ph)
    x = np.tanh(lp(x, 520, 4) * 2.5)
    return x * env(len(x), a=0.01, d=0.3, s=0.9, r=0.05)


def supersaw(m, dur, pluck=False):
    ph = phase(hz(m), dur, vib=0.003, vib_delay=0.25)
    x = sum(saw(ph * (1 + d)) for d in (-0.012, -0.005, 0, 0.005, 0.012)) / 3
    x = lp(x, 5200)
    if pluck:
        return x * env(len(x), a=0.003, d=0.12, s=0.15, r=0.05)
    return x * env(len(x), a=0.008, d=0.25, s=0.8, r=0.08)


def sub(m, dur):
    ph = phase(hz(m), dur)
    return sine(ph) * env(len(ph), a=0.005, d=0.3, s=0.9, r=0.04)


def pad(notes, dur, bright=1800):
    x = np.zeros(len(tvec(dur)))
    for m in notes:
        ph = phase(hz(m), dur)
        x += saw(ph * 1.004) + saw(ph * 0.996)
    return lp(x / (2 * len(notes)), bright) * env(len(x), a=0.4, d=0.5, s=0.9, r=0.5)


def vinyl(dur):
    t = tvec(dur)
    hiss = lp(hp(noise(dur), 2000), 7000) * 0.05
    clicks = np.zeros(len(t))
    idx = rng.integers(0, len(t), int(dur * 9))
    clicks[idx] = rng.uniform(-1, 1, len(idx))
    return hiss + lp(clicks, 3000) * 0.6


# --- the song ---------------------------------------------------------------------
class Song:
    """Beat-timed stereo buses: `mix` (accompaniment), `mel` (the melody) and a
    reverb send."""

    def __init__(self, bpm, beats, tail=5.0):
        self.beat = 60.0 / bpm
        self.n = int((beats * self.beat + tail) * SR)
        self.mix = np.zeros((self.n, 2))
        self.mel = np.zeros((self.n, 2))
        self.send = np.zeros((self.n, 2))

    def put(self, sig, b, gain=1.0, pan=0.0, melody=False, verb=0.0):
        i = int(round(b * self.beat * SR))
        if i >= self.n or i < 0:
            return
        sig = np.asarray(sig)[: self.n - i] * gain
        l, r = np.cos((pan + 1) * np.pi / 4) * 1.414, np.sin((pan + 1) * np.pi / 4) * 1.414
        bus = self.mel if melody else self.mix
        bus[i:i + len(sig), 0] += sig * l
        bus[i:i + len(sig), 1] += sig * r
        if verb:
            self.send[i:i + len(sig), 0] += sig * l * verb
            self.send[i:i + len(sig), 1] += sig * r * verb

    def render(self, path_wav, path_mp3, room=1.8, drive=1.1):
        t = tvec(room)
        ir = noise(room) * np.exp(-t / room * 5)
        ir = lp(ir, 5000)
        wet = np.stack([fftconvolve(self.send[:, c], ir * (1 if c else 0.97))[: self.n] for c in (0, 1)], 1)
        wet *= 0.25 / (np.max(np.abs(wet)) + 1e-9) * (np.max(np.abs(self.send)) + 1e-9)
        out = np.tanh((self.mix + self.mel + wet) * drive)
        out /= np.max(np.abs(out)) + 1e-9
        out *= 0.89
        fade = int(1.0 * SR)
        out[-fade:] *= np.linspace(1, 0, fade)[:, None]
        with wave.open(str(path_wav), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((out * 32767).astype(np.int16).tobytes())
        if path_mp3:
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(path_wav), "-c:a", "libmp3lame",
                            "-b:a", "256k", str(path_mp3)], check=True)
        return out

    def balance(self, start_b, end_b):
        """(melody vs rest in the melody's 400-4000 Hz range in dB, % of melody
        beats where the melody is the loudest thing in that range)."""
        a, b = int(start_b * self.beat * SR), int(end_b * self.beat * SR)
        m = bp(self.mel[a:b].mean(1), 400, 4000, 4)
        r = bp(self.mix[a:b].mean(1), 400, 4000, 4)
        db = 10 * np.log10((np.mean(m ** 2) + 1e-12) / (np.mean(r ** 2) + 1e-12))
        n = int(self.beat * SR)
        k = len(m) // n
        mm = np.array([np.mean(m[i * n:(i + 1) * n] ** 2) for i in range(k)])
        rr = np.array([np.mean(r[i * n:(i + 1) * n] ** 2) for i in range(k)])
        on = mm > 1e-7
        return db, 100 * float(np.mean(mm[on] > rr[on])) if on.any() else 0.0
