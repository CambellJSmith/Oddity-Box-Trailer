# Cambell's Oddity Box – trailers

Source for the two launch trailers (16:9 2:30 and 9:16 30 s) for [Cambell's Oddity Box](https://store.steampowered.com/app/4281680/).

- `trailer/` – Godot 4.8 motion-graphics project (`main.gd` timeline, `kit.gd` drawing kit), original music synthesiser (`music/compose.py`, `music/sfx.py`), `render.sh` / `finish.sh` / `all.sh`, `curation.json` (chosen clips and framing).
- `tools/` – capture helpers (Godot Movie Maker recording, contact sheets).
- `videos/` – the finished trailers (1080p, each just under 100 MB); also attached to the v1.0 release.

Gameplay clips and the game repositories are not included (they live in the private game repos); `trailer/prep_clips.py` expects them under `clips/<Game>/`.
