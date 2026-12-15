# Cambell's Oddity Box – trailers

Source for the two launch trailers (16:9 2:30 and 9:16 30 s) for [Cambell's Oddity Box](https://store.steampowered.com/app/4281680/).

- `trailer/` – Godot 4.8 motion-graphics project (`main.gd` timeline, `kit.gd` drawing kit), original music synthesiser (`music/compose.py`, `music/sfx.py`), `render.sh` / `finish.sh` / `all.sh`, `curation.json` (chosen clips and framing).
- `tools/` – capture helpers (Godot Movie Maker recording, contact sheets).
- `videos/` – the finished trailers (1080p, each just under 100 MB); also attached to the v1.0 release.

`clips/` holds the recorded gameplay (re-encoded 1080p60 H.264, CRF 24, AAC 128k audio); `trailer/prep_clips.py` reads from there. The game repositories themselves are not included (they are private).

## Rebuilding the trailers
Needs Godot 4.8, ffmpeg, python3 (numpy, scipy, PIL) and weston.
```bash
weston --backend=headless --width=1920 --height=1080 --socket=wl-trailer &
python3 -I trailer/prep_clips.py      # clips/ -> trailer/frames/
bash trailer/render.sh short && bash trailer/finish.sh short
bash trailer/render.sh long  && bash trailer/finish.sh long   # outputs land in final/
```
`render.sh` can stall at the very end (Godot hangs on exit); `finish.sh` adds the music and sound effects to rendered chunks. Output will not be byte-identical to the released videos because the clips here are re-encoded.
