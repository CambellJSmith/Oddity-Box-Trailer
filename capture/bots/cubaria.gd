extends "res://_trailer_bot_base.gd"
# Cubaria: enter the world, then wander the voxel wilderness: walk and hop,
# swing the view around, and every so often stop, look down and mine the
# block in front (the same state a held left mouse button sets).
func play() -> void:
	await wait(60)
	press_button("ENTER THE WORLD")
	var t := 0
	var player: Node3D = null
	while t < secs(20) and player == null:
		await wait(10); t += 10
		player = _player()
	await wait(secs(2))
	t = 0
	while t < secs(34):
		# Walk and look around.
		press("forward")
		var turn := rng.randf_range(-0.012, 0.012)
		for i in 70:
			player.rotate_y(turn)
			if i % 25 == 5: await tap("jump", 4)
			await wait(1); t += 1
		release("forward")
		# Mine something.
		var cam: Camera3D = player.camera
		player.pitch = -0.55
		cam.rotation.x = player.pitch
		player._mining_pressed = true
		await wait(50); t += 50
		player._mining_pressed = false
		player.pitch = -0.05
		cam.rotation.x = player.pitch

func _player() -> Node3D:
	for n in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		if n.get_script() and str(n.get_script().resource_path).ends_with("player.gd"): return n
	return null
