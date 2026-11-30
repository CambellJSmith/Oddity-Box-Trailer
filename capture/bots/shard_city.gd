extends "res://_trailer_bot_base.gd"
# Shard City: hold on the foggy title for a moment, start a new walk, then
# drift through the city: sprint forward and slowly pan the view.
func play() -> void:
	await wait(secs(3))
	get_tree().change_scene_to_file("res://main.tscn")
	var t := 0
	var player: Node3D = null
	while t < secs(20) and player == null:
		await wait(10); t += 10
		for n in get_tree().root.find_children("*", "CharacterBody3D", true, false):
			if n.get_script() and str(n.get_script().resource_path).ends_with("player.gd"): player = n
	await wait(secs(1.5))
	player.sprinting = true
	press("move_forward")
	t = 0
	var turn := 0.004
	var last := player.global_position
	var stuck := 0
	while t < secs(32):
		if t % 120 == 0: turn = rng.randf_range(-0.006, 0.006)
		player.rotate_y(turn)
		# Walked into a wall: swing round smoothly to a new heading.
		if player.global_position.distance_to(last) < 0.04: stuck += 1
		else: stuck = 0
		last = player.global_position
		if stuck > 8:
			var dir := 1.0 if rng.randf() < 0.5 else -1.0
			for i in 30:
				player.rotate_y(dir * 0.07)
				await wait(1); t += 1
			stuck = 0
		await wait(1); t += 1
