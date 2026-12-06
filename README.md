# Oddity Box Trailer

The trailer for **Cambell's Oddity Box**, a growing collection of mini-games on Steam
([store page](https://store.steampowered.com/app/4281680/)).
It's about 2:30 of retro poppy motion graphics intercut with gameplay from every game in the box.

There are three finished trailers, all equally the trailer: the same games, clips and taglines told in three styles.

- **Retro** (`cuts/retro/`): poppy retro paper, stickers and starbursts with a chiptune score.
- **Neon** (`cuts/neon/`): 80s arcade / VHS synthwave, with chrome and neon type, a sunset grid, slanted
  panels, split-screen mosaics and a fast-forward montage, over a synthwave score.
- **Comic** (`cuts/comic/`): a Saturday-morning comic book. Each genre is a page whose panels come alive
  one by one, with caption boxes, SFX bursts and speech bubbles, over a funky breakbeat score.

Six more cuts are set up and waiting for their look, one per cover in `music/`: **Orchestral**,
**LoFi**, **Rock**, **Bossa**, **Reggae** and **DnB** (`cuts/orchestral/` ... `cuts/dnb/`). Each has its
edit on its song's beat grid and its soundtrack already, plus a plain starter `trailer.gd` that renders
every event with placeholder graphics (see [Starting a cut](#starting-a-cut)).

## Every cut ships two versions

Each cut is delivered twice, from the same assets, style, taglines and song (rules in
[`shared/formats.py`](shared/formats.py), checked by `python3 shared/check_formats.py`):

| Version | Format | Length | File in `renders/` |
|---|---|---|---|
| **Long** | 16:9, 1920x1080 | 2:30 to 3:00 | `Oddity_Box_Trailer_<Name>.mp4` |
| **Short** | 9:16, 1080x1920, for Shorts/Reels/TikTok | 30 to 45 s | `Oddity_Box_Trailer_<Name>_Short.mp4` |

The short is the **same trailer in a phone layout, not a new design**: a cut-down of the long version's own
sequence, with its look, words, clips and song unchanged. Only the 9:16 layout, the length, the always-on
logo + QR, and dropping events that don't suit a phone may differ. When the look of the long cut changes,
change the short to match, and compare contact sheets of both before calling a cut done
([`shared/formats.py`](shared/formats.py) has the full rule). **The Cambell's Oddity Box logo and the
Steam QR code must be on screen on every frame of the short**, on the topmost layer above any finish
shader, at a fixed spot clear of the platform UI, with the QR on a white plate big enough to scan. The long
version always **opens** with a quick flash through many of the logo variants in `shared/assets/logos/`,
settling on the official one before it cuts to the game clips and animations, and always **ends** with at
least 4 seconds of the official logo and the QR code together, plus whatever other good stuff suits the cut
(none of it required). A new
cut isn't done until both versions exist and `check_formats.py` passes; `build_edl.py` also refuses a
long edit outside 150-180 s.

### Sample cut and the vertical short
`cuts/sample/` is a full example with **fake** content (placeholder games, taglines, covers and test-pattern
"gameplay"; `shared/sample/`), built to show both versions end to end:
`python3 shared/sample/make_sample.py && python3 shared/sample/make_cut.py`, then `cuts/sample/render.sh`
(long) and `cuts/sample/short.sh` (vertical short).

The short is made by the shared engine in `shared/short/`: `build_short.py` makes `short_edl.json`, its
clips and a soundtrack spliced from the cut's own song; `short.gd` draws it at 1080x1920 with the logo and
QR on an always-on HUD layer; `render_short.sh` renders and encodes it. To give another cut its short, run
`shared/short/render_short.sh <cut> <Name>`.

## Layout

```
capture/          gameplay capture: scripted bots that play each game under Godot's movie writer
cuts/
  retro/          one Godot 4 project per cut: its edit, graphics, music and render scripts
  neon/
  comic/
  orchestral/     set up with their music; the graphics are still the starter placeholders
  lofi/  rock/  bossa/  reggae/  dnb/
music/
  covers.py       six more covers of the theme (orchestral, lofi, rock, bossa, reggae, dnb)
  synth.py        the instruments, drums and mixer they're made with
  songs/          (not committed) standalone renders of each cover, from `python3 covers.py`
shared/
  assets/         covers, logos, fonts, paper textures and the Steam QR, used by every cut
  content.py      what the trailer shows: games, titles, taglines, chapters, in-points, crops, montage
  encode_100mb.sh encodes a cut's render to a 1080p MP4 just under 100 MB
  starter/        the template a new cut is made from, and new_cut.py which makes one
renders/          the finished trailers
docs/             screenshots
repos/            (not committed) clones of the Oddity-* game repos, for capturing
```

## Rendering

Each cut's `render.sh` builds the edit, synthesizes the music, renders the trailer on the GPU and encodes
it to `renders/`: `Oddity_Box_Trailer_Retro.mp4`, `Oddity_Box_Trailer_Neon.mp4` or `Oddity_Box_Trailer_Comic.mp4`
(1080p, just under 100 MB) straight away, with no separate master. `shared/encode_100mb.sh` sizes the
bitrate to the trailer's length so every render fits GitHub's 100 MB per-file limit and can be committed.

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

`music/covers.py` holds six more covers on a shared toolkit (`music/synth.py`), each the theme note for
note in its own style: orchestral (horns and strings, 100 BPM), lo-fi (flute over swung drums and
Rhodes, 81.8), rock (lead guitar over power chords, 150), bossa nova (flute over nylon guitar, 128.6),
reggae (melodica over a one-drop, 75) and drum & bass (half-time supersaw over breaks and reese bass, 180).
Every tempo is a whole number of frames per beat at 30 fps, so a cut can use it as its beat grid. Each
render prints how far the melody sits above the rest of the mix, so no style buries the tune.
`python3 music/covers.py [style ...]` writes them to `music/songs/`.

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

### Starting a cut
`python3 shared/starter/new_cut.py <style>` makes `cuts/<style>/` for one of the covers in
`music/covers.py` and builds its `edl.json` and `audio/beat.wav`. (The six above were made this way.)
- `build_edl.py` uses the song's tempo as the beat grid and the same form as the song: the box motif
  under the cold open, the theme starting on the logo, the key lift on the montage's first cut and the
  end motif over the end card. A few spotlights get a beat more so the montage and end card land on
  the song's two-bar grid. `LAYOUT` at the top sets how many beats each kind of event gets.
- `make_music.py` plays the cover on the edit through `covers.Form.from_edl`, so changing the edit
  moves the music with it. To change the arrangement, change the style in `music/covers.py`.
- `trailer.gd` is a STARTER: plain placeholders for every event (open, logo, slam, card, game, rapid,
  launcher, grid, end), so the cut renders end to end in sync before it has a look. A clip that hasn't
  been cut yet shows as a labelled dark frame. Replace its `_ev_*` functions with the cut's own style.
- `render.sh` writes `renders/Oddity_Box_Trailer_<Style>.mp4` like the other cuts.

To change in-points or add games, clone the `Oddity-*` repos into `repos/`, recapture, edit
`shared/content.py`, and rerun each cut's `build_edl.py`.

## Requirements
Godot 4.x, Python 3 with numpy (and scipy for every cut except Retro, and for `music/`), ffmpeg (with libx264 and libtheora), Weston, and qrencode.
