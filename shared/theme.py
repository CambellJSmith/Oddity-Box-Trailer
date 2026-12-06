"""The Oddity Box theme: the one song every trailer plays.

Each cut's make_music.py is a cover of THIS song: the same melody over the same
chords, in the same order, played in the cut's own style (instruments, tempo,
groove, sound). A cover may change the feel (swing it, hold notes, add 7ths to
the chords, push a note a 16th early) but not the tune. Don't write a new tune
for a cut. Everything is MIDI in C major; cuts lift the key by LIFT semitones
once, near their montage.
"""

# One bar per chord, 4 bars per loop: C  G  Am  F  (I - V - vi - IV).
# (bass root, triad) per bar.
PROG = [(48, [60, 64, 67]), (43, [59, 62, 67]), (45, [57, 60, 64]), (41, [57, 60, 65])]

# The 7th a cover may add to colour each chord, in semitones above its root:
# Cmaj7, G7, Am7, Fmaj7.
SEVENTHS = [11, 10, 10, 11]

# The melody: three 4-bar sections on an eighth-note grid (None = rest).
#   0  the hook          1  its answer          2  the soaring B line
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

# The song's form: which section plays in each 8-bar phrase.
BANK_ORDER = [0, 1, 0, 2, 1, 0, 2, 1, 0, 2]
PHRASE_BARS = 8

# The "what's in the box?" music-box motif (eighth notes) that opens the song,
# and its answer over the end card (played in the lifted key: add LIFT).
BOX_MOTIF = [84, 88, 91, 96, 91, 88, 93, 91]
END_MOTIF = [84, 88, 91, 96]

LIFT = 2  # the one key change, C -> D


def chord(bar, tr=0, seventh=False):
    """(bass root, chord tones) for groove bar `bar`, transposed by tr."""
    i = bar % 4
    root, triad = PROG[i]
    tones = list(triad) + ([root + 12 + SEVENTHS[i]] if seventh else [])
    return root + tr, [n + tr for n in tones]


def lead_bar(bank, bar, tr=0):
    """The melody's eighth-note slots for this bar (None = rest)."""
    return [None if n is None else n + tr for n in LEADS[bank][bar % 4]]


def bank_for_phrase(ph):
    return BANK_ORDER[ph % len(BANK_ORDER)]
