# Oddity Box Trailer

The trailer for **Cambell's Oddity Box**, a growing collection of mini-games on Steam
([store page](https://store.steampowered.com/app/4281680/)).
It's about 2:30 of retro poppy motion graphics intercut with gameplay from every game in the box.

There are two cuts with the same games, clips and taglines in different styles:

- **Original**: poppy retro paper, stickers and starbursts with a chiptune score (`edit/`).
  Small 480p copy: `Oddity_Box_Trailer_10mb.mp4`.
- **Neon**: 80s arcade / VHS synthwave, with chrome and neon type, a sunset grid, slanted panels,
  split-screen mosaics and a fast-forward montage, over a synthwave score (`edit_neon/`).
  Small 480p copy: `Oddity_Box_Trailer_Neon_10mb.mp4`.
- **Comic**: a Saturday-morning comic book. Each genre is a page whose panels come alive one by one,
  with caption boxes, SFX bursts and speech bubbles, over a funky breakbeat score (`edit_comic/`).
  `Oddity_Box_Trailer_Comic_10mb.mp4`.

Each cut's `render.sh` renders the trailer and encodes it straight to the 10 MB 480p file next to
this README, using `encode_10mb.sh`, which sizes the bitrate to the trailer's length.

## How it's made

Everything is code: gameplay is captured by scripted bots, and the edit, graphics and music are generated.

### `capture/`: gameplay footage
- `record.sh <game> [seconds]` runs one game from its source repo under Godot's movie writer
  (`--write-movie`, 1080p30). It injects `bots/<game>.gd` as an autoload that plays the game.
- `bot_base.gd` holds the shared input helpers the bots use (press/tap/hold, mouse, finding nodes and buttons).
- `games.txt` maps each game key to its `Oddity-*` repo directory under `repos/`.
- Each run uses a sandboxed `HOME`, so a capture can't touch Steam (achievements, leaderboards) or real saves and settings.
- Rendering happens on the GPU inside an invisible headless Weston session (socket `trailer-wl`).
- `clips/*_sheet.png` are contact sheets of each capture. The raw AVIs (several GB) aren't committed.

### `edit/`: the trailer itself (a Godot 4 project)
- `build_edl.py` holds the edit: chapters, games, taglines and clip in-points on a 120 BPM beat grid.
  It writes `edl.json` and cuts the Theora segments in `clips/` from the raw captures.
- `trailer.gd` builds the graphics timeline frame by frame from `edl.json`: slams, stickers, game cards,
  wipes, confetti, the launcher and library grid, and the end card with a Steam QR code.
- `bg.gdshader` draws the backgrounds (starburst, halftone, stripes, checker); `crt.gdshader` adds the CRT finish.
- `make_music.py` synthesizes the chiptune soundtrack (`audio/beat.wav`) from the same edit,
  so the music and the cuts share one beat grid.
- `render.sh` renders the full trailer (about 25 minutes) and encodes it to `../Oddity_Box_Trailer_10mb.mp4`.
  `preview.sh <from_frame> <frames>` renders a section; start it at an event's first frame.

The committed `edit/clips/` segments are enough to re-render without the raw captures.
To change in-points or add games, clone the `Oddity-*` repos into `repos/`, recapture, and rerun `build_edl.py`.

### `edit_neon/`: the neon cut (a second Godot 4 project)
- `build_edl.py` reads the games, taglines and in-points from `edit/build_edl.py`, so both cuts share
  their content, and lays them out on a 112.5 BPM grid (16 frames per beat).
- `trailer.gd` builds the neon timeline. `synth.gdshader` draws the sunset grid, warp and panel
  backgrounds; `chrome.gdshader` does the chrome lettering; `mask.gdshader` cuts video into slanted
  panels; `vhs.gdshader` is the tape finish (tracking, glitches, CRT power-on).
- `make_music.py` synthesizes the synthwave track (needs scipy). `render.sh` writes `../Oddity_Box_Trailer_Neon_10mb.mp4`.
- `assets` is a link to `edit/assets`; the neon fonts are in `edit_neon/fonts`.

### `edit_comic/`: the comic cut (a third Godot 4 project)
- `build_edl.py` reads the shared content from `edit/build_edl.py` and lays it out at 90 BPM
  (20 frames per beat), one `page` event per chapter plus an SFX word for every game.
- `trailer.gd` builds the pages, the panel-to-panel camera, captions, bursts and bubbles.
  `comic.gdshader` draws paper, action lines, Ben-Day dots and stripes; `quad.gdshader` clips video
  and cover art to slanted panels; `print.gdshader` is the printed-comic finish.
- `make_music.py` synthesizes the funky breakbeat (needs scipy).
- The lettering font is Fredoka (SIL Open Font License, `edit_comic/fonts/Fredoka-OFL.txt`).

## Requirements
Godot 4.x, Python 3 with numpy (and scipy for the neon and comic cuts), ffmpeg (with libx264 and libtheora), Weston, and qrencode.
