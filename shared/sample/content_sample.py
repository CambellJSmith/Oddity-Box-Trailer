"""FAKE content for the sample cut: the same shape as shared/content.py, but
every game, title, tagline, cover and clip is a placeholder (made by
make_sample.py). Used to show the framework end to end without real games."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
CLIPS_SRC = ROOT / "capture" / "sample_clips"  # fake "captures" (not committed)
SHARD_SHOTS = CLIPS_SRC
CROPS = {}
NO_CROP = set()

# (game key, title)
_NAMES = ["Lorem Blaster", "Ipsum Brawl", "Dolor Dash", "Sit Amet Smash", "Consectetur Cart", "Elit Escape",
          "Sed Do Slide", "Eiusmod Echo", "Tempor Tumble", "Labore Lasers", "Magna Match", "Aliqua Arena",
          "Ut Enim Orbit", "Minim Maze", "Veniam Vault", "Quis Quest", "Nostrud Nova", "Exercitation Express"]
TITLES = {f"game{i + 1:02d}": n for i, n in enumerate(_NAMES)}
_G = list(TITLES)
_TAG = ["PLACEHOLDER POWER", "TEXT GOES HERE", "FAKE IT TILL YOU MAKE IT", "SAMPLE ACTION, REAL FUN",
        "YOUR TAGLINE HERE", "LOREM IPSUM LEVELS", "NOT A REAL GAME", "DUMMY DRAMA",
        "TEST PATTERN TERROR", "PIXELS PENDING", "STAND-IN SPECTACLE", "BETA BEYOND BELIEF",
        "MOCK-UP MAYHEM", "DRAFT DESTRUCTION", "SKETCHY SPEEDRUN", "TEMPLATE THRILLS",
        "ALL THE WORDS, NONE REAL", "COMING SOON-ISH"]


def _g(i, speed2=1):
    return (_G[i], _TAG[i], (1.0 + (i % 5), 1), (6.0 + (i % 4), 1))


SECTIONS = [
    ("SHOOT IT!", "pink", [_g(0), _g(1), _g(2)]),
    ("RACE IT!", "cyan", [_g(3), _g(4), _g(5)]),
    ("BUILD IT!", "lime", [_g(6), _g(7), _g(8)]),
    ("SOLVE IT!", "purple", [_g(9), _g(10), _g(11)]),
    ("PARTY IT!", "orange", [_g(12), _g(13), _g(14)]),
    ("FRESH IN THE BOX!", "yellow", [_g(15), _g(16), _g(17)]),
]
NEW_GAMES = {_G[15], _G[16], _G[17]}
RAPID = [(_G[(i * 5) % 18], 2.0 + (i % 6)) for i in range(12)]
