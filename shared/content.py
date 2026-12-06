"""What the trailer shows, shared by every cut: the games, their titles and
taglines, the genre chapters with each game's clip in-points, per-game crops,
and the rapid-fire montage. Each cut's build_edl.py imports this and lays it
out on its own beat grid, so the cuts always show the same games and words.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CLIPS_SRC = ROOT / "capture" / "clips"  # raw 1080p captures (not committed)

# Per-game crop: (zoom, center_x, center_y) in 1920x1080 source pixels, for
# games whose action sits in a small part of the frame.
CROPS = {
    "whizzing_lizards": (1.55, 960, 560),
    "shell_storm": (1.9, 960, 590),
    "gem_snap": (1.25, 760, 560),
    "cutpoint": (1.3, 960, 540),
    "goalf": (1.25, 960, 520),
    "punt_a_puck": (1.1, 960, 560),
}

TITLES = {
    "adorably_undead": "Adorably Undead", "thumperman": "Thumperman",
    "robo_revenge": "Robo Revenge", "shell_storm": "Shell Storm",
    "boxer": "Boxer", "fatal_fight": "Fatal Fight",
    "whizzing_lizards": "Whizzing Lizards", "blockshift_blitz": "BlockShift Blitz",
    "crystal_run": "Crystal Run", "grind_theory": "Grind Theory",
    "bohr_builder": "Bohr Builder", "fungophage": "Fungophage",
    "cutpoint": "Cutpoint", "gem_snap": "Gem Snap", "flickshift": "FlickShift",
    "goalf": "Goalf", "kwizz": "Kwizz", "laser_sneks": "Laser Sneks",
    "punt_a_puck": "Punt A Puck", "sticker_shock": "Sticker Shock",
    "wyrdlands": "Wyrdlands", "below_the_bones": "Below The Bones",
    "city_of_heroes": "City Of Heroes", "skyline_stack": "Skyline Stack",
    "cubaria": "Cubaria", "cog_dash": "Cog Dash", "shard_city": "Shard City",
}
SHARD_SHOTS = ROOT / "repos" / "Oddity-ShardCity" / "SteamScreenshots"

# Genre chapters: (card word, colour, [(game, tagline, (in_a, speed_a), (in_b, speed_b))]).
# Each game gets an 8-beat spotlight: a 2-beat cover-art title card, a 4-beat
# full-frame moment with title + tagline stickers, then a 2-beat second
# moment on a tilted card. A chapter opens with a 2-beat genre slam. The
# last chapter is the newest arrivals, flagged NEW.
SECTIONS = [
    ("SHOOT IT!", "pink", [
        ("adorably_undead", "CUTE MEETS CARNAGE", (12.3, 1), (22.0, 1)),
        ("thumperman", "BLAST THE BOTS. SAVE THE CITY.", (17.0, 1), (6.0, 1)),
        ("robo_revenge", "THE SCRAP FIGHTS BACK", (17.5, 1), (33.5, 1)),
        ("shell_storm", "RICOCHET RAMPAGE", (12.0, 1), (20.0, 1)),
    ]),
    ("PUNCH IT!", "yellow", [
        ("boxer", "KNOCK ITS BLOCK OFF", (3.0, 1), (8.5, 1)),
        ("fatal_fight", "FISTS VS. NIGHTMARES", (26.0, 1), (29.0, 1)),
        ("whizzing_lizards", "LAST LIZARD STANDING", (15.5, 1), (28.5, 1)),
    ]),
    ("RACE IT!", "cyan", [
        ("blockshift_blitz", "BUILD IT. PAINT IT. RACE IT.", (2.0, 1), (5.5, 1)),
        ("crystal_run", "MINE IT. HAUL IT. BANK IT.", (7.5, 1), (11.5, 1)),
        ("grind_theory", "MASTER THE GRIND", (8.0, 1), (20.0, 1)),
    ]),
    ("BUILD IT!", "lime", [
        ("bohr_builder", "BUILD REAL ATOMS", (4.0, 1), (26.0, 1)),
        ("fungophage", "FIGHT THE FUNGUS WITHIN", (4.0, 1), (16.0, 1)),
        ("cutpoint", "CUT THEIR LINES", (14.0, 2), (26.0, 3)),
    ]),
    ("SOLVE IT!", "purple", [
        ("gem_snap", "MATCH. CHAIN. SNAP.", (2.0, 1), (16.0, 1)),
        ("flickshift", "SLIDE TO SOLVE", (2.0, 1), (25.5, 1)),
        ("goalf", "ENDLESS RETRO MINI-GOLF", (4.0, 1), (10.0, 1)),
        ("kwizz", "NAME AS MANY AS YOU CAN", (4.0, 1), (14.0, 1)),
    ]),
    ("PARTY IT!", "orange", [
        ("laser_sneks", "EAT. GROW. TRAP EVERYONE.", (4.0, 1), (20.0, 1)),
        ("punt_a_puck", "AIR HOCKEY, TURBOCHARGED", (4.0, 1), (16.0, 1)),
        ("sticker_shock", "RIP. COLLECT. TRADE.", (5.0, 1), (28.5, 1)),
    ]),
    ("EXPLORE IT!", "cyan", [
        ("wyrdlands", "A WORLD THAT KEEPS UNFOLDING", (22.0, 1), (28.0, 1)),
        ("below_the_bones", "DESCEND. LOOT. SURVIVE.", (2.0, 1), (14.0, 1)),
        ("city_of_heroes", "FIVE HEROES. ONE CITY.", (2.0, 1), (14.0, 1)),
    ]),
    ("FRESH IN THE BOX!", "lime", [
        ("skyline_stack", "STACK THE SKYLINE", (20.0, 1), (30.0, 1)),
        ("cubaria", "MINE. CRAFT. SETTLE IN.", (26.0, 1), (4.0, 1)),
        ("cog_dash", "RUN. JUMP. STOMP. BLAST.", (4.5, 1), (15.0, 1)),
        ("shard_city", "LOSE YOURSELF IN THE FOG", (26.2, 1), ("still:04_crimson_snowfield", 1)),
    ]),
]
NEW_GAMES = {"skyline_stack", "cubaria", "cog_dash", "shard_city"}
# Moments that open on the game's own title/menu screen: don't zoom-crop.
NO_CROP = set()

# Rapid-fire second moments, 1 beat each.
RAPID = [
    ("boxer", 9.5), ("skyline_stack", 24.0), ("bohr_builder", 32.0),
    ("sticker_shock", 15.0), ("cog_dash", 16.5), ("thumperman", 8.5),
    ("blockshift_blitz", 3.6), ("cubaria", 22.0), ("laser_sneks", 12.0),
    ("crystal_run", 14.0), ("shard_city", "still:05_endless_library"), ("whizzing_lizards", 7.0),
    ("fatal_fight", 30.0), ("grind_theory", 28.0), ("wyrdlands", 34.0), ("adorably_undead", 1.0),
]
