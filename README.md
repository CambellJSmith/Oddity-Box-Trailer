# Cambell's Oddity Box – trailers

Source for the two launch trailers (16:9 2:30 and 9:16 30 s) for [Cambell's Oddity Box](https://store.steampowered.com/app/4281680/).

- `trailer/` – Godot 4.8 motion-graphics project (`main.gd` timeline, `kit.gd` drawing kit), original music synthesiser (`music/compose.py`, `music/sfx.py`), `render.sh` / `finish.sh` / `all.sh`, `curation.json` (chosen clips and framing).
- `tools/` – capture helpers (Godot Movie Maker recording, contact sheets).
- `videos/` – the finished trailers (1080p, each just under 100 MB); also attached to the v1.0 release.

`clips/` holds the recorded gameplay (re-encoded 1080p60 H.264, CRF 24, AAC 128k audio); `trailer/prep_clips.py` reads from there. The game repositories themselves are not included (they are private).
