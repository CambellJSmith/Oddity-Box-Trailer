extends "res://_trailer_bot_base.gd"
# Robo Revenge: pull the lever from the menu, then roam the lab sweeping the
# laser across the nearest hostile robot (mouse aim is steered onto it).
func play() -> void:
	await wait(45)
	scene().call("_launch")
	var t := 0
	var robot: Node3D = null
	var dir := Vector2.RIGHT
	while t < secs(36):
		if not is_instance_valid(robot):
			# Wait for the lab to finish loading and the arrival lift to
			# deliver the robot before the take starts counting.
			robot = _find_player()
			if is_instance_valid(robot):
				var w := 0
				while not scene().get("follow_player") and w < secs(40):
					await wait(5); w += 5
				print("TRAILER_BOT arrival done after %d frames" % w)
				await wait(secs(1.5))
			else:
				await wait(1)
			continue
		# Trailer framing: zoom the orthographic camera in (the same as
		# scrolling the wheel), and keep the robot alive for the whole take.
		var dungeon := scene()
		if "camera" in dungeon and dungeon.camera and dungeon.camera.size > 9.5:
			dungeon.camera.size = 9.0
		robot.health = robot.MAX_HEALTH
		if t % 50 == 0:
			dir = Vector2.from_angle(rng.randf() * TAU)
			for a in ["robot_left", "robot_right", "robot_up", "robot_down"]: release(a)
			if dir.x > 0.3: press("robot_right")
			if dir.x < -0.3: press("robot_left")
			if dir.y > 0.3: press("robot_down")
			if dir.y < -0.3: press("robot_up")
		if t % 120 == 60: tap("robot_dash", 3)
		var cam := get_viewport().get_camera_3d()
		var e := _nearest_enemy(robot)
		if e and cam and not cam.is_position_behind(e.global_position):
			var p := cam.unproject_position(e.global_position + Vector3(0, 0.8, 0))
			Input.warp_mouse(p)
			mouse_move(p, Vector2(1, 0))
			press("robot_fire")
		else:
			release("robot_fire")
		await wait(1); t += 1

func _find_player() -> Node3D:
	for n in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		if n.has_method("fire_laser"): return n
	return null

func _nearest_enemy(from: Node3D) -> Node3D:
	var best: Node3D = null
	var bd := 14.0
	for n in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		if n == from or n.is_in_group("wandering_npc") or not n.is_visible_in_tree(): continue
		if "dead" in n and n.dead: continue
		if "health" in n and float(n.health) <= 0.0: continue
		var d: float = n.global_position.distance_to(from.global_position)
		if d < bd: bd = d; best = n
	return best
