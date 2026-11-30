extends "res://_trailer_bot_base.gd"
# Wyrdlands: start a new playthrough (in the sandboxed save folder), skip the
# intro video, then explore the world: sprint forward, look around, hop.
func play() -> void:
	await wait(60)
	var menu := scene()
	menu.call("_new")
	await wait(30)
	# Start the session the way the menu's confirm does, but straight into the
	# world (the intro video is used separately in the edit).
	var folder: String = MenuSaveCatalogue.new_playthrough("Trailer Capture")
	print("TRAILER_BOT wyrd folder='", folder, "' notice='", menu._notice.text, "'")
	GameSessionRequest.folder = folder
	GameSessionRequest.new_game = true
	GameSessionRequest.slot = ""
	var err := get_tree().change_scene_to_file(menu.GAME_SCENE)
	print("TRAILER_BOT wyrd change_scene err=", err)
	await wait(40)
	# Wait for the world scene to be current and settle.
	var t := 0
	while t < secs(40) and not str(scene().scene_file_path).ends_with("game.tscn"):
		await wait(10); t += 10
	await wait(secs(4))
	t = 0
	press("StickLeft_North")
	while t < secs(30):
		if t % 100 == 0:
			release("StickRight_East"); release("StickRight_West")
			press("StickRight_East" if rng.randf() < 0.5 else "StickRight_West", rng.randf_range(0.55, 0.85))
		if t % 100 == 40:
			release("StickRight_East"); release("StickRight_West")
		if t % 75 == 10:
			await tap("StickLeft_Click", 3); t += 3
		if t % 140 == 70:
			await tap("Button_A", 4); t += 4
		await wait(1); t += 1
