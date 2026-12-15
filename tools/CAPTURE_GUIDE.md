# Gameplay capture guide (trailer for Cambell's Oddity Box)

Root: /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c
Game projects: /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/repos/<Game>  (Godot 4.8 binary: `godot`). These are disposable clones: you may add files under <Game>/_capture/ and patch things for capture. NEVER commit or push, never touch anything outside /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c, never launch games without the isolated HOME (tools do this; for manual runs `source /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/tools/env.sh`). Steam addons were deliberately removed: do not restore them.
A headless weston compositor (socket wl-trailer) is already running; do not stop it, do not open windows on the real desktop. Other agents are recording other games at the same time: run only ONE godot process at a time, and never kill processes by name.

## How to record
1. First import: `source /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/tools/env.sh; cd /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/repos/<Game>; timeout 1200 godot --headless --path . --import`
2. Write a director scene <Game>/_capture/<x>.tscn + .gd (a Node that instantiates / changes to the real game scene, starts gameplay directly, and plays it: a scripted bot, synthetic Input actions, or direct calls into game code). Read the game's code to drive it well. Quit with get_tree().quit() when done. Use a user arg to pick the scenario.
3. `/home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/tools/record.sh <Game> res://_capture/<x>.tscn <clip_name> -- <args>`  -> /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/clips/<Game>/<clip_name>.mp4 (1920x1080 60fps).
   Movie Maker runs at fixed 60fps, so use frame counting / process delta, never wall-clock. Setup/warm-up frames are recorded too: trim them off afterwards with ffmpeg (re-encode with libx264 -crf 15) so the final clip starts on action.
4. Review: `/home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/tools/sheet.sh clip.mp4 sheet.png 0.75` then READ the png. Also read some full-size frames. Be harsh and retry until excellent.

Minimal director pattern (worked for Prismfall):
    extends Node
    func _ready():
        var app = load("res://scenes/app.tscn").instantiate(); add_child(app); _run.call_deferred()
    func _run():
        app.start_campaign(9)   # then drive it every physics_frame, finally get_tree().quit()
If the game uses change_scene_to_file, put your director logic in a node added to get_tree().root so it survives.

## Quality bar (the user asked for "really good and fantastic choices", retry until confident)
- Gameplay only: no title screens, menus, pause, settings, loading, black fades, debug text, tutorial prompts, "press X" overlays. Exception: UI that IS the game (sticker packs/book, shop/build management, etc.).
- Exciting, readable, colourful, lots of motion and feedback: the most spectacular moments (explosions, multiball, bosses, combos, crowds, big reveals). The player should look competent and purposeful: no walking into walls, staring at floors, jittery snap-aiming (smooth camera turns), standing still or dying.
- Bright and well-lit wherever the game allows (pick bright levels; the trailer is bright and poppy). Hide controller-prompt/help panels if easy; keeping normal score/health HUD is fine.
- Cheats are welcome for capture (invincibility, unlimited ammo, spawning enemies/powerups, forcing big events) as long as it looks like genuine gameplay.
- Mute the game's Music audio bus in your director (keep SFX) since the trailer has its own music.
- The game's own SteamScreenshots/ folder shows the developer's idea of its best moments: aim to reproduce and beat them, in motion.

## Deliverables per game
- /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/clips/<Game>/NN_shortname.mp4: 4 to 6 distinct clips, each 3-8 s of solid action, showing different levels/mechanics. Delete rejected takes.
- /home/cambelljsmith/.config/Claude/scratch-workspaces/76909898-087e-4706-84c3-f6fe103eed44/f96a9ee9-a1e0-458c-939a-26113a5a9fa0/scratch-2026-12-15-d21f5c/clips/<Game>/notes.json:
  [{"file":"01_x.mp4","best_in":1.2,"best_out":4.8,"rating":9,"focus_x":0.5,"what":"..."}]
  best_in/best_out = the single strongest 1.5-4 s window inside the clip. focus_x = 0..1 horizontal centre of the action within that window (used to crop the vertical 9:16 version, which keeps only the middle ~56-70% of the width, so prefer action near the centre). Order the list best first.
