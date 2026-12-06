# Oddity Box Trailer

The trailer for **Cambell's Oddity Box**, a growing collection of mini-games on Steam
([store page](https://store.steampowered.com/app/4281680/)).
It's about 2:30 of retro poppy motion graphics intercut with gameplay from every game in the box.

There are three trailers, all equally the trailer: the same games, clips and taglines told in three styles.

- **Retro** (`cuts/retro/`): poppy retro paper, stickers and starbursts with a chiptune score.
- **Neon** (`cuts/neon/`): 80s arcade / VHS synthwave, with chrome and neon type, a sunset grid, slanted
  panels, split-screen mosaics and a fast-forward montage, over a synthwave score.
- **Comic** (`cuts/comic/`): a Saturday-morning comic book. Each genre is a page whose panels come alive
  one by one, with caption boxes, SFX bursts and speech bubbles, over a funky breakbeat score.

## Layout

```
capture/          gameplay capture: scripted bots that play each game under Godot's movie writer
cuts/
  retro/          one Godot 4 project per cut: its edit, graphics, music and render scripts
  neon/
  comic/
shared/
  assets/         covers, logos, fonts, paper textures and the Steam QR, used by every cut
  content.py      what the trailer shows: games, titles, taglines, chapters, in-points, crops, montage
  encode_100mb.sh encodes a cut's render to a 1080p MP4 just under 100 MB
renders/          the finished trailers
docs/             screenshots
repos/            (not committed) clones of the Oddity-* game repos, for capturing
```

## Rendering

Each cut's `render.sh` builds the edit, synthesizes the music, renders the trailer on the GPU and encodes
it to `renders/`: `Oddity_Box_Trailer_Retro.mp4`, `Oddity_Box_Trailer_Neon.mp4` or `Oddity_Box_Trailer_Comic.mp4`
(1080p, just under 100 MB) straight away, with no separate master. `shared/encode_100mb.sh` sizes the
bitrate to the trailer's length so every render fits GitHub's 100 MB per-file limit and can be committed.
The older 480p `*_10mb.mp4` copies are still in `renders/` until each cut is re-rendered.

`preview.sh <from_frame> <frames>` in each cut renders just a section to `out/preview.avi`; start it at
an event's first frame. Each cut's `out/` folder is scratch space and isn't committed.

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

### `shared/content.py`: what every cut shows
The games, their titles and taglines, the genre chapters with each game's clip in-points, per-game crops
and the rapid-fire montage. Every cut's `build_edl.py` imports it and lays it out on its own beat grid,
so all three cuts always show the same games and words. To change a tagline or in-point, edit it here.

### `shared/theme.py`: the song
All three trailers play the same song, the Oddity Box theme: one melody over one chord progression
(C-G-Am-F), plus the music-box motif that opens it. Each cut's `make_music.py` is a cover of it in the
cut's own style: Retro as chiptune, Neon as a synthwave anthem, Comic as swung funk with 7th chords.
Covers can change the instruments, tempo, groove and feel, but not the tune. A new cut covers the theme
too. `docs/theme_covers.mp3` plays the three covers' openings back to back.

### Inside each cut
Every cut has the same shape:
- `build_edl.py` lays `shared/content.py` out on the cut's beat grid (Retro 120 BPM, Neon 112.5,
  Comic 90), writes `edl.json` and cuts the Theora segments in `clips/` from the raw captures
  in `capture/clips/`. Theora is the only video format Godot plays; the clips are encoded at
  quality 6, which is invisible after the final encode. Clips aren't committed, so rendering a cut
  needs the raw captures first (see `capture/`).
- `trailer.gd` builds the graphics timeline frame by frame from `edl.json`.
- `make_music.py` synthesizes `audio/beat.wav` from the same edit, so music and cuts share one beat grid.
- `assets` is a link to `shared/assets`; fonts only one cut uses live in its own `fonts/`.

**Retro**: `bg.gdshader` draws the backgrounds (starburst, halftone, stripes, checker);
`crt.gdshader` adds the CRT finish. `trailer.gd` does the slams, stickers, game cards, wipes, confetti,
the launcher and library grid, and the end card with a Steam QR code.

**Neon**: `synth.gdshader` draws the sunset grid, warp and panel backgrounds; `chrome.gdshader` does the
chrome lettering; `mask.gdshader` cuts video into slanted panels; `vhs.gdshader` is the tape finish
(tracking, glitches, CRT power-on). The music needs scipy.

**Comic**: `trailer.gd` builds the pages, the panel-to-panel camera, captions, bursts and bubbles.
`comic.gdshader` draws paper, action lines, Ben-Day dots and stripes; `quad.gdshader` clips video and
cover art to slanted panels; `veil.gdshader` hides the rest of the page while the camera is on one panel;
`print.gdshader` is the printed-comic finish. `ink.gd` inks the drawn shapes (bursts, balloons,
captions, the box) with an even mitred outline. Bursts are sized from their lettering so words always
sit inside, and each speech balloon's tail points at the action in its game's clip (`ACTION` in
`trailer.gd`). The music needs scipy. The lettering font is Fredoka (SIL Open Font License,
`cuts/comic/fonts/Fredoka-OFL.txt`).

To change in-points or add games, clone the `Oddity-*` repos into `repos/`, recapture, edit
`shared/content.py`, and rerun each cut's `build_edl.py`.

## Requirements
Godot 4.x, Python 3 with numpy (and scipy for the neon and comic cuts), ffmpeg (with libx264 and libtheora), Weston, and qrencode.
