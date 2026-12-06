#!/usr/bin/env python3
"""Six more covers of the Oddity Box theme (../shared/theme.py), each the same
melody over the same chords in a different style:

  orchestral  100 BPM    french horns and strings, timpani, glockenspiel
  lofi        81.8 BPM   mellow flute over dusty swung drums, Rhodes, vinyl
  rock        150 BPM    lead guitar over palm-muted power chords
  bossa       128.6 BPM  flute over nylon guitar, upright bass and brushes
  reggae      75 BPM     melodica over a one-drop, off-beat skank and organ
  dnb         180 BPM    supersaw lead at half time over fast breaks and reese bass

Every song has the same form: the box motif opens it, the theme's 8-bar
phrases play in their usual order with the key lift near the end, and it closes
on the home chord with the box motif's answer. The melody is always played
note for note on its own bus, and each render prints how far it sits above the
rest of the arrangement so a style can't bury the tune.

Each style is also the soundtrack of a trailer cut (cuts/<style>/): there the
cut's make_music.py passes Form.from_edl(), so the box motif plays under the
cold open, the theme starts on the logo, lifts key at the montage and ends on
the end card, all on the edit's beat grid.

Usage:  python3 covers.py [style ...]      (writes songs/<style>.wav and .mp3)
"""
import sys
from pathlib import Path
from types import SimpleNamespace

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "shared"))
import theme  # noqa: E402
from synth import (Song, brush, bass_guitar, crash, flute, glock, hat, horn, kick, lead_guitar,  # noqa: E402
                   lp, melodica, noise, nylon, organ, pad, power_chord, reese, rhodes, rim, shaker,
                   skank, snare, strings, sub, supersaw, timpani, tvec, upright, vinyl)

OUT = HERE / "songs"


# --- shared form --------------------------------------------------------------------
# Each style's tempo is a whole number of frames per beat at 30 fps, so a trailer
# cut can put picture on its beats exactly: BPM = 1800 / frames.
FRAMES = {"orchestral": 18, "lofi": 22, "rock": 12, "bossa": 14, "reggae": 24, "dnb": 10}
INTRO = {"orchestral": 8, "lofi": 8, "rock": 8, "bossa": 8, "reggae": 8, "dnb": 16}  # box motif beats
STRETCH = {"dnb": 2}  # beats per theme beat (dnb plays the tune at half time)
PHRASES = {"orchestral": 6, "lofi": 5, "rock": 9, "bossa": 8, "reggae": 5, "dnb": 5}  # standalone length


class Form(SimpleNamespace):
    """Where the song's parts fall, in beats: the box motif from 0 to `start`,
    the theme from `start` to `end` with the key lift from `lift`, then the end."""

    @classmethod
    def standalone(cls, name):
        st = STRETCH.get(name, 1)
        ph = PHRASES[name]
        lift_ph = ph - (2 if ph >= 6 else 1)
        s = INTRO[name]
        return cls(name=name, bpm=1800 / FRAMES[name], stretch=st, start=s,
                   lift=s + lift_ph * 32 * st, end=s + ph * 32 * st, total=s + ph * 32 * st, cut=False)

    @classmethod
    def from_edl(cls, name, edl):
        """The form of a trailer cut: the theme starts on the logo, lifts at the
        montage and ends on the end card."""
        at = {}
        for e in edl["events"]:
            at.setdefault(e["kind"], e["start"])
        return cls(name=name, bpm=edl["bpm"], stretch=STRETCH.get(name, 1), start=at["logo"],
                   lift=at["rapid"], end=at["end"], total=edl["total_beats"], cut=True)


def new_song(f, ring):
    """A standalone song rings on `ring` beats past the end; a cut's song stops
    with its picture (2.5 s after the last beat, the last second faded)."""
    return Song(f.bpm, f.total, tail=2.5) if f.cut else Song(f.bpm, f.end + ring)


def bars(f):
    """Every groove bar of the theme: its beat, chord (triad and with 7th),
    section and key."""
    st = f.stretch
    for n in range(int(f.end - f.start) // 4):
        b0 = f.start + n * 4
        tbar = n // st
        ph, bip = tbar // 8, n % (8 * st)
        tr = theme.LIFT if b0 >= f.lift else 0
        root, tones = theme.chord(tbar, tr)
        _, t7 = theme.chord(tbar, tr, seventh=True)
        yield SimpleNamespace(ph=ph, bip=bip, b0=b0, root=root, tones=tones, t7=t7, tr=tr,
                              bank=theme.bank_for_phrase(ph), first=bip == 0, last=bip == 8 * st - 1,
                              new_chord=n % st == 0, n=n)


def melody(song, f, play):
    """Call play(m, seconds, beat, bank) for every note of the theme melody,
    note for note, each held until the next note."""
    st = f.stretch
    for tbar in range(int(f.end - f.start) // (4 * st)):
        b0 = f.start + tbar * 4 * st
        bank = theme.bank_for_phrase(tbar // 8)
        tr = theme.LIFT if b0 >= f.lift else 0
        slots = theme.lead_bar(bank, tbar, tr)
        for k, m in enumerate(slots):
            if m is None:
                continue
            nxt = next((j for j in range(k + 1, 8) if slots[j] is not None), 8)
            play(m, (nxt - k) * 0.5 * st * song.beat * 0.95, b0 + k * 0.5 * st, bank)


def box_motif(song, play, at=0.0, step=0.5):
    for i, m in enumerate(theme.BOX_MOTIF):
        play(m, step * song.beat * 1.6, at + i * step)


def end_motif(song, play, at, step=0.5):
    for i, m in enumerate(theme.END_MOTIF):
        play(m + theme.LIFT, (step if i < 3 else 3.0) * song.beat * 1.2, at + i * step)


HOME = [n + theme.LIFT for n in (48, 55, 60, 64, 67)]  # the home chord in the lifted key


def finish(song, f, wav=None, mp3=True):
    """Render to `wav` (default songs/<name>.wav, plus an .mp3 beside it) and
    print how far the melody sits above everything else."""
    OUT.mkdir(exist_ok=True)
    wav = Path(wav) if wav else OUT / f"{f.name}.wav"
    song.render(wav, wav.with_suffix(".mp3") if mp3 else None)
    db, top = song.balance(f.start, f.end)
    print(f"{f.name:11s} {song.n / 44100:5.0f}s at {f.bpm:.1f} BPM   melody {db:+5.1f} dB over the rest "
          f"in its range, on top in {top:3.0f}% of its beats")


# --- 1. orchestral -------------------------------------------------------------------
def orchestral(f=None, wav=None, mp3=True):
    f = f or Form.standalone("orchestral")
    S, end = f.start, f.end
    song = new_song(f, 10)
    box_motif(song, lambda m, d, b: song.put(glock(m, 1.4), b, 0.35, 0.2, verb=0.6))
    for k in range(16):  # timpani roll swelling into the theme
        song.put(timpani(43, 0.5), 4 + k * 0.25, 0.08 + 0.22 * k / 15, -0.2, verb=0.3)
    song.put(strings(43, 4 * song.beat), 4, 0.25, 0.0, verb=0.5)
    for x in bars(f):
        big = x.bank == 2 or x.tr
        for m in x.tones:  # string section chord
            song.put(strings(m - 12, 4 * song.beat * 1.02, 2000), x.b0, 0.07, 0.25, verb=0.5)
        song.put(strings(x.root - 12, 4 * song.beat * 1.02, 900), x.b0, 0.22, -0.2, verb=0.3)  # basses
        if big:
            for k in range(8):  # driving ostinato on the B line and after the lift
                song.put(strings(x.tones[k % 3], 0.22 * song.beat * 2, 2200), x.b0 + k * 0.5, 0.05, 0.4, verb=0.3)
            song.put(kick(90, 40, 0.6, 0.0), x.b0, 0.5, verb=0.3)
            song.put(kick(90, 40, 0.6, 0.0), x.b0 + 2, 0.35, verb=0.3)
        if x.bip % 2 == 0:
            song.put(timpani(x.root, 1.4), x.b0, 0.35, -0.2, verb=0.3)
        if x.first and x.n:
            song.put(crash(3.0), x.b0, 0.25, 0.3, verb=0.6)

    def play(m, d, b, bank):
        if bank == 2:
            song.put(strings(m, d, 3800), b, 0.5, 0.1, True, verb=0.45)
            song.put(horn(m - 12, d), b, 0.18, -0.1, True, verb=0.3)
        else:
            song.put(horn(m, d), b, 0.55, -0.1, True, verb=0.4)
    melody(song, f, play)
    for m in HOME:
        song.put(strings(m - 12, 7 * song.beat), end, 0.12, 0.2, verb=0.6)
        song.put(horn(m, 3 * song.beat), end, 0.1, -0.1, verb=0.5)
    for k in range(12):
        song.put(timpani(theme.PROG[0][0] - 12 + theme.LIFT, 0.4), end + k * 0.25, 0.25, verb=0.4)
    song.put(crash(4.0), end, 0.35, verb=0.6)
    end_motif(song, lambda m, d, b: song.put(glock(m, 2.0), b, 0.4, 0.2, True, verb=0.7), end + 2)
    finish(song, f, wav, mp3)


# --- 2. lo-fi hip hop --------------------------------------------------------------
def lofi(f=None, wav=None, mp3=True):
    f = f or Form.standalone("lofi")
    S, end = f.start, f.end
    swing = 0.08
    song = new_song(f, 8)
    sw = lambda p: p * 0.25 + (swing if p % 2 else 0)  # noqa: E731
    song.put(vinyl(song.n / 44100), 0, 0.35)
    box_motif(song, lambda m, d, b: song.put(lp(rhodes(m - 12, 1.2), 2500), b, 0.4, 0.1, verb=0.4))
    for m in theme.chord(0, 0, True)[1]:
        song.put(lp(rhodes(m - 12, 3.0), 2200), 4, 0.12, 0.2, verb=0.4)
    dk = lp(kick(110, 48, 0.4, 0.1), 3000)
    ds = lp(snare(200, 0.16, 0.7), 3800)
    for x in bars(f):
        for beat_i in range(4):
            for p in range(4):
                pos = beat_i * 4 + p
                b = x.b0 + beat_i + sw(p)
                if pos in (0, 10) or (pos == 7 and x.bip % 2):
                    song.put(dk, b, 0.8)
                if pos in (4, 12):
                    song.put(ds, b, 0.4, 0.05)
                if p % 2 == 0:
                    song.put(lp(hat(), 6000), b, 0.12 if p else 0.16, -0.3)
        for m in x.t7:  # Rhodes chords with 7ths, laid back
            song.put(lp(rhodes(m - 12, 1.6 * song.beat), 2200), x.b0, 0.07, 0.25, verb=0.35)
            song.put(lp(rhodes(m - 12, 1.2 * song.beat), 2200), x.b0 + 2 + sw(2), 0.05, 0.25, verb=0.35)
        song.put(sub(x.root - 12, 1.4 * song.beat), x.b0, 0.45)
        song.put(sub(x.root - 12, 0.9 * song.beat), x.b0 + 2 + sw(2), 0.35)

    def play(m, d, b, bank):
        song.put(lp(flute(m, d, 0.08), 4500), b, 0.42, -0.05, True, verb=0.35)
    melody(song, f, play)
    for m in [n - 12 for n in HOME]:
        song.put(lp(rhodes(m, 6.0), 2200), end, 0.12, 0.2, verb=0.5)
    end_motif(song, lambda m, d, b: song.put(lp(flute(m, d), 4500), b, 0.4, 0.0, True, verb=0.5), end + 1)
    finish(song, f, wav, mp3)


# --- 3. rock -----------------------------------------------------------------------
def rock(f=None, wav=None, mp3=True):
    f = f or Form.standalone("rock")
    S, end = f.start, f.end
    song = new_song(f, 10)
    box_motif(song, lambda m, d, b: song.put(glock(m, 1.0), b, 0.35, 0.2, verb=0.4))
    for k in range(8):  # tom-ish fill into the riff
        song.put(snare(140 - k * 8, 0.2, 0.5), 4 + k * 0.5, 0.3 + 0.05 * k, -0.4 + 0.1 * k)
    for x in bars(f):
        big = x.bank == 2 or x.tr
        for beat_i in range(4):
            b = x.b0 + beat_i
            song.put(kick(130, 50, 0.3, 0.4), b, 0.8 if beat_i in (0, 2) else 0.0)
            if beat_i == 1 and x.bip % 2:
                song.put(kick(130, 50, 0.3, 0.4), b + 0.5, 0.6)
            if beat_i in (1, 3):
                song.put(snare(200, 0.2, 1.0), b, 0.55, 0.05, verb=0.2)
            for h in (0, 0.5):
                song.put(hat(open_=big and h == 0.5 and beat_i == 3), b + h, 0.14, -0.3)
        if x.first and x.n:
            song.put(crash(2.0), x.b0, 0.35, 0.3)
        g = x.root if x.root >= 40 else x.root + 12
        if big:  # big open chords on the B line and after the lift
            song.put(power_chord(g, 3.9 * song.beat), x.b0, 0.22, -0.6)
            song.put(power_chord(g, 3.9 * song.beat), x.b0 + 0.01, 0.2, 0.6)
        else:  # palm-muted eighths
            for k in range(8):
                song.put(power_chord(g, 0.45 * song.beat, mute=True), x.b0 + k * 0.5, 0.2, -0.6 if k % 2 else 0.6)
        for k in range(8):
            song.put(bass_guitar(x.root - 12, 0.48 * song.beat), x.b0 + k * 0.5, 0.35)

    def play(m, d, b, bank):
        song.put(lead_guitar(m, d), b, 0.5, 0.0, True, verb=0.25)
    melody(song, f, play)
    g = HOME[0] - 12 if HOME[0] - 12 >= 40 else HOME[0]
    song.put(power_chord(g, 6.0), end, 0.3, -0.6)
    song.put(power_chord(g, 6.0), end + 0.01, 0.28, 0.6)
    song.put(crash(4.0), end, 0.5)
    for k in range(16):
        song.put(snare(200, 0.2, 1.0), end + k * 0.125, 0.15 + 0.02 * k)
    end_motif(song, lambda m, d, b: song.put(lead_guitar(m, d), b, 0.45, 0.0, True, verb=0.4), end + 2)
    finish(song, f, wav, mp3)


# --- 4. bossa nova -----------------------------------------------------------------
def bossa(f=None, wav=None, mp3=True):
    f = f or Form.standalone("bossa")
    S, end = f.start, f.end
    song = new_song(f, 8)
    box_motif(song, lambda m, d, b: song.put(nylon(m - 12, 1.2), b, 0.4, 0.1, verb=0.4))
    for m in theme.chord(0, 0, True)[1]:
        song.put(nylon(m - 12, 2.0), 4, 0.12, 0.2, verb=0.4)
    clave = [0, 3, 6, 10, 13]  # eighths across two bars
    comp = [[0, 3, 5], [1, 4, 6]]  # guitar chord eighths, alternating bars
    for x in bars(f):
        for e in range(8):
            b = x.b0 + e * 0.5
            song.put(shaker(), b, 0.1, -0.4)
            if (x.bip % 2) * 8 + e in clave:
                song.put(rim(), b, 0.22, 0.3)
        for beat_i in range(4):
            song.put(brush(0.5 * song.beat), x.b0 + beat_i, 0.08, 0.2)
        song.put(kick(100, 45, 0.3, 0.0), x.b0, 0.45)
        song.put(kick(100, 45, 0.3, 0.0), x.b0 + 2, 0.35)
        for e in comp[x.bip % 2]:
            for m in x.t7[1:]:
                song.put(nylon(m - 12, 0.8), x.b0 + e * 0.5, 0.1, 0.25, verb=0.25)
        fifth = x.root + 7
        song.put(upright(x.root - 12, 1.4 * song.beat), x.b0, 0.5)
        song.put(upright(fifth - 12, 0.4 * song.beat), x.b0 + 1.5, 0.3)
        song.put(upright(fifth - 12, 1.4 * song.beat), x.b0 + 2, 0.4)

    def play(m, d, b, bank):
        song.put(flute(m, d), b, 0.42, -0.1, True, verb=0.35)
        if bank == 2:
            song.put(glock(m, 0.9), b, 0.06, 0.2, True, verb=0.3)
    melody(song, f, play)
    _, fin = theme.chord(0, theme.LIFT, True)
    for k, m in enumerate([HOME[0] - 12] + fin):
        song.put(nylon(m - 12, 4.0), end + k * 0.25, 0.18, 0.2, verb=0.5)
    end_motif(song, lambda m, d, b: song.put(flute(m, d), b, 0.4, 0.0, True, verb=0.5), end + 2)
    finish(song, f, wav, mp3)


# --- 5. reggae ----------------------------------------------------------------------
def reggae(f=None, wav=None, mp3=True):
    f = f or Form.standalone("reggae")
    S, end = f.start, f.end
    song = new_song(f, 10)
    box_motif(song, lambda m, d, b: song.put(organ(m - 12, d), b, 0.3, 0.2, verb=0.3))
    for k in range(6):  # tom roll into the riddim
        song.put(snare(130 - k * 10, 0.25, 0.3), 5 + k * 0.5, 0.35, 0.3 - 0.12 * k, verb=0.3)
    for x in bars(f):
        song.put(kick(110, 45, 0.45, 0.1), x.b0 + 2, 0.85)  # the one drop
        song.put(rim(), x.b0 + 2, 0.35, 0.1, verb=0.4)
        for e in range(8):
            song.put(hat(open_=e == 7 and x.bip % 4 == 3), x.b0 + e * 0.5 + (0.04 if e % 2 else 0), 0.1, -0.3)
        for beat_i in range(4):  # the skank on every off-beat
            song.put(skank(x.tones), x.b0 + beat_i + 0.5, 0.18, 0.35, verb=0.25)
            song.put(organ(x.tones[0] - 12, 0.12 * song.beat), x.b0 + beat_i + 0.75, 0.07, -0.35)  # bubble
        r = x.root - 12
        for b, m, d in ((0, r, 1.0), (1.5, r, 0.45), (2.5, r + 7, 0.45), (3.0, r + 12, 0.45), (3.5, r + 10 if x.t7[-1] - x.root - 12 == 10 else r + 11, 0.45)):
            song.put(bass_guitar(m, d * song.beat, 1.0), x.b0 + b, 0.5)

    def play(m, d, b, bank):
        song.put(melodica(m, d), b, 0.42, -0.1, True, verb=0.25)
        song.put(lp(melodica(m, d), 2000), b + 0.75, 0.08, 0.5)  # dub echo, kept off the melody bus
    melody(song, f, play)
    for m in HOME[1:]:
        song.put(skank([m]), end + 0.5, 0.25, 0.3)
    for k in range(6):  # dub echo-out on the last chord
        song.put(skank(HOME[2:]), end + 0.5 + k * 0.75, 0.2 * 0.6 ** k, 0.4 * (1 if k % 2 else -1), verb=0.5)
    song.put(bass_guitar(HOME[0] - 24, 3 * song.beat, 1.0), end, 0.5)
    end_motif(song, lambda m, d, b: song.put(melodica(m, d), b, 0.4, 0.0, True, verb=0.4), end + 2)
    finish(song, f, wav, mp3)


# --- 6. drum & bass ----------------------------------------------------------------
def dnb(f=None, wav=None, mp3=True):
    f = f or Form.standalone("dnb")
    S, end = f.start, f.end
    song = new_song(f, 12)
    box_motif(song, lambda m, d, b: song.put(supersaw(m - 12, d * 2, pluck=True), b, 0.3, 0.2, verb=0.5), step=1.0)
    t = tvec(8 * song.beat)
    song.put(lp(noise(8 * song.beat), 6000) * (t / t[-1]) ** 2, 8, 0.25, verb=0.3)  # riser
    for k in range(16):
        song.put(snare(220, 0.12, 1.0), 12 + k * 0.25, 0.1 + 0.3 * k / 15)
    for x in bars(f):
        for p in range(16):
            b = x.b0 + p * 0.25
            if p in (0, 10) or (p == 7 and x.bip % 2):
                song.put(kick(160, 50, 0.25, 0.5), b, 0.85)
            if p in (4, 12):
                song.put(snare(230, 0.16, 1.2), b, 0.6, 0.05, verb=0.15)
            elif p in (14,) or (p == 9 and x.bip % 2):
                song.put(snare(230, 0.1, 0.8), b, 0.15, 0.05)
            if p % 2 == 0:
                song.put(hat(), b, 0.13 if p % 4 else 0.09, -0.35)
            elif p in (3, 11):
                song.put(shaker(), b, 0.08, 0.35)
        if x.first and x.n:
            song.put(crash(2.0), x.b0, 0.3, 0.3)
        if x.new_chord:
            song.put(reese(x.root - 12, 8 * song.beat * 0.98), x.b0, 0.32)
            song.put(sub(x.root - 24, 8 * song.beat * 0.98), x.b0, 0.35)
            song.put(pad([m - 12 for m in x.t7], 8 * song.beat), x.b0, 0.12, 0.2, verb=0.5)

    def play(m, d, b, bank):  # the melody at half time over the double-time drums
        song.put(supersaw(m, d), b, 0.42, -0.05, True, verb=0.35)
        if bank == 2 or m >= 84:
            song.put(supersaw(m + 12, d, pluck=True), b, 0.06, 0.3, True, verb=0.3)
    melody(song, f, play)
    song.put(pad([m - 12 for m in HOME], 8 * song.beat), end, 0.25, verb=0.6)
    song.put(sub(HOME[0] - 24, 4 * song.beat), end, 0.4)
    song.put(crash(4.0), end, 0.45)
    end_motif(song, lambda m, d, b: song.put(supersaw(m, d), b, 0.4, 0.0, True, verb=0.5), end + 2, step=1.0)
    finish(song, f, wav, mp3)


STYLES = {"orchestral": orchestral, "lofi": lofi, "rock": rock, "bossa": bossa, "reggae": reggae, "dnb": dnb}

if __name__ == "__main__":
    for name in sys.argv[1:] or list(STYLES):
        STYLES[name]()
