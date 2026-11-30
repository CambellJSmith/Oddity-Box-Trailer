#!/usr/bin/env python3
"""Builds the trailer edit decision list (edl.json) and cuts the clip segments.

Everything is timed in beats at 120 BPM (1 beat = 0.5 s = 15 frames at 30 fps)
so picture cuts, graphics and the music all land on the same grid. The Godot
timeline (trailer.gd) and the music generator (make_music.py) both read
edl.json.

Usage:  python3 build_edl.py [--no-cut]
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CLIPS_SRC = HERE.parent / "capture" / "clips"
CLIPS_OUT = HERE / "clips"
BPM = 120
FPS = 30
BEAT_S = 60.0 / BPM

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
SHARD_SHOTS = "../repos/Oddity-ShardCity/SteamScreenshots/"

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

events = []
beat = 0


def add(kind, beats, **kw):
    global beat
    ev = {"kind": kind, "start": beat, "beats": beats}
    ev.update(kw)
    events.append(ev)
    beat += beats


def clip_id(game, t):
    if isinstance(t, str):
        return f"{game}_{t.split(':', 1)[1]}"
    return f"{game}_{int(round(t * 10)):04d}"


cuts = {}


def add_clip(game, t, beats, speed=1, label=True, style="full", tagline=""):
    nocrop = (game, t) in NO_CROP
    cid = clip_id(game, t) + (f"_x{speed}" if speed != 1 else "") + ("_nc" if nocrop else "") + f"_{beats}b"
    cuts[cid] = (game, t, beats * BEAT_S, speed, nocrop)
    add("clip", beats, clip=cid, game=game, title=TITLES.get(game, game) if label else "",
        style=style, tagline=tagline)


# --- Cold open -------------------------------------------------------------
add("question", 4, text="WHAT'S IN THE BOX?!")
add("logo_flicker", 4)
add("logo_hold", 4)
add("slam", 2, words=["ONE", "BOX."], color="yellow")
add("slam", 2, words=["ENDLESS", "ODDITIES!"], color="pink")
# --- Genre chapters, one spotlight per game ------------------------------------
n = 0
for word, color, games in SECTIONS:
    add("card", 2, text=word, color=color)
    for game, tagline, (ta, sa), (tb, sb) in games:
        add("gamecard", 2, game=game, title=TITLES[game], color=color, flip=n % 2, new=game in NEW_GAMES)
        add_clip(game, ta, 4, sa, style="full", tagline=tagline)
        add_clip(game, tb, 2, sb, style="card_left" if n % 2 == 0 else "card_right")
        n += 1
add("slam", 2, words=["MORE", "ON THE WAY!"], color="cyan")
# --- Ways to play ------------------------------------------------------------
add("stickers", 4, words=["SOLO!", "CO-OP!", "VERSUS!", "PARTY!"])
# --- Rapid fire --------------------------------------------------------------
for game, t in RAPID:
    add_clip(game, t, 1, label=False, style="rapid")
# --- Launcher + growing grid ----------------------------------------------------
cuts["launcher_carousel_x2"] = ("launcher", 9.5, 8 * BEAT_S, 2, False)
add("launcher", 8, clip="launcher_carousel_x2", text="ONE BOX. ALL THE ODDITIES.")
add("grid", 10, text="THE BOX KEEPS GROWING")
# --- End card ------------------------------------------------------------------
add("end", 12, text="ON STEAM")

total_beats = beat
edl = {
    "bpm": BPM, "fps": FPS, "beat_frames": int(FPS * BEAT_S),
    "total_beats": total_beats, "events": events,
}
(HERE / "edl.json").write_text(json.dumps(edl, indent=1))
print(f"{len(events)} events, {total_beats} beats = {total_beats * BEAT_S:.1f}s, {len(cuts)} cuts")


def cut(cid, game, t, dur, speed, nocrop=False):
    out = CLIPS_OUT / f"{cid}.ogv"
    if out.exists():
        return
    if isinstance(t, str) and t.startswith("still:"):
        # Slow push-in on one of the game's own Steam screenshots.
        img = (HERE / SHARD_SHOTS / (t.split(":", 1)[1] + ".png")).resolve()
        frames = int((dur + 0.3) * FPS)
        cmd = ["ffmpeg", "-loglevel", "error", "-y", "-loop", "1", "-i", str(img), "-vf",
               f"scale=3840:2160,zoompan=z='1+0.0015*on':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d={frames}:s=1920x1080:fps={FPS}",
               "-frames:v", str(frames), "-c:v", "libtheora", "-q:v", "9", str(out)]
        subprocess.run(cmd, check=True)
        print("still", out.name)
        return
    src = CLIPS_SRC / f"{game}.avi"
    filters = []
    if game in CROPS and not nocrop:
        z, cx, cy = CROPS[game]
        w, h = int(1920 / z) // 2 * 2, int(1080 / z) // 2 * 2
        x = max(0, min(1920 - w, int(cx - w / 2)))
        y = max(0, min(1080 - h, int(cy - h / 2)))
        filters.append(f"crop={w}:{h}:{x}:{y}")
    if speed != 1:
        filters.append(f"setpts=PTS/{speed}")
    filters += ["scale=1920:1080:flags=lanczos", f"fps={FPS}"]
    # A few frames of tail so the player never runs dry on the cut frame.
    cmd = ["ffmpeg", "-loglevel", "error", "-y", "-ss", f"{t:.3f}", "-t", f"{dur * speed + 0.3:.3f}",
           "-i", str(src), "-an", "-vf", ",".join(filters), "-c:v", "libtheora", "-q:v", "9", str(out)]
    subprocess.run(cmd, check=True)
    print("cut", out.name)


if "--no-cut" not in sys.argv:
    CLIPS_OUT.mkdir(exist_ok=True)
    for cid, (game, t, dur, speed, nocrop) in cuts.items():
        cut(cid, game, t, dur, speed, nocrop)
