"""The deliverables every cut must have. One source of truth for the rules;
README.md, shared/starter/ and shared/check_formats.py all follow this.

Every cut (cuts/<style>/) ships TWO versions, made from the same assets,
style, ideas, taglines and song (a cover of the Oddity Box theme):

  LONG   the full trailer      16:9  1920x1080  150-180 s   renders/Oddity_Box_Trailer_<Name>.mp4
  SHORT  the vertical short    9:16  1080x1920   30-45 s    renders/Oddity_Box_Trailer_<Name>_Short.mp4
         (YouTube Shorts / Reels / TikTok)

ONE DESIGN, TWO LAYOUTS. The short is the long cut re-laid-out for a phone, not
a new design. Anyone watching both must see the same trailer. So the short:
  - is a cut-down of the long cut's own sequence: the same kinds of event, in the
    same order, opening and ending the same way, just with fewer of them;
  - uses the long cut's visual language unchanged: its palette, fonts, type
    treatment, backgrounds, finish, and the way it presents a clip;
  - takes every word, colour, clip choice and piece of art from the long cut's
    edit data (edl.json and the shared content), never re-written or re-chosen
    for the short;
  - plays the long cut's own song.
The ONLY allowed differences:
  1. the 9:16 layout (and the platform safe zones it has to respect);
  2. length: fewer events, so it runs 30-45 s;
  3. the always-on HUD: official logo and QR on every frame (below);
  4. events that don't suit a phone may be dropped.
Anything else that differs is a bug. When the long cut's look changes, change the
short the same way; when a cut gets its own look, its short gets it too.
shared/check_formats.py checks the sequence and the words; the look is on you,
so ALWAYS compare a contact sheet of both before calling a cut done.

The LONG version's shape:

  OPENING  starts with a quick flash through many different versions of the
           Oddity Box logo (shared/assets/logos/Oddity Box Logo NNN.webp, at
           least FLASH["min_logos"], each on screen no more than FLASH["max_each_s"],
           the whole flash no longer than FLASH["max_total_s"]), then settles on the
           official logo ("Oddity Box Logo Final.webp"). Only after that does it
           cut to the game clips and the fun animation stuff.
  ENDING   always finishes with at least END["min_s"] seconds on which the
           official logo AND the Steam QR code are on screen together, plus whatever
           other good stuff suits the cut (the store line, a tagline, "more on the
           way", ...: none of it is required). Nothing covers the logo or QR in that time.

THE LOGO IS ALWAYS DRAWN BARE. Every logo file in shared/assets/logos/ is a true
cut-out with a transparent background, and it must be drawn directly onto the
picture: never on a plate, panel, box, tint or blur, and never with a visible
rectangle around it (no semi-transparent "backing" to help it read; the artwork
carries its own edge). This applies to every use: flash, hero, end card, HUD.

The SHORT must show the "Cambell's Oddity Box" logo AND the Steam QR code on
screen on EVERY frame, from the first to the last (no fades-in, no cover-ups
by transitions, wipes, flashes or finish shaders). Draw them on the topmost
layer, above any finish shader, at a fixed position, the QR on a white plate
at least QR_MIN_PX wide so it still scans on a phone, and clear of the
platform UI (keep them out of the bottom SAFE_BOTTOM px and right SAFE_RIGHT px).
The short reuses the cut's look (palette, fonts, backgrounds, finish), its
game clips and taglines from shared/content.py, and its song.
"""

LONG = dict(width=1920, height=1080, min_s=150.0, max_s=180.0)
SHORT = dict(width=1080, height=1920, min_s=30.0, max_s=45.0,
             hud=("shared/assets/logos/Oddity Box Logo Final.webp", "shared/assets/steam_qr.png"),
             QR_MIN_PX=260, SAFE_BOTTOM=250, SAFE_RIGHT=140)
FLASH = dict(min_logos=8, max_each_s=0.15, max_total_s=2.5, settle="Oddity Box Logo Final",
             folder="shared/assets/logos")
END = dict(min_s=4.0)  # official logo + QR on screen together at the very end
TAIL_S = 1.5  # the render holds the last frame this long after the last beat


def render_name(style_name: str, short: bool = False) -> str:
    return f"Oddity_Box_Trailer_{style_name}{'_Short' if short else ''}.mp4"


def flash_logos(n: int = 12, seed: int = 7) -> list:
    """The logo variants for the opening flash: n different numbered ones in a
    fixed shuffled order (same on every build), then the official logo last."""
    import random
    from pathlib import Path
    names = sorted(p.stem for p in (Path(__file__).resolve().parent.parent / FLASH["folder"]).glob(
        "Oddity Box Logo [0-9]*.webp"))
    random.Random(seed).shuffle(names)
    return names[:n] + [FLASH["settle"]]
