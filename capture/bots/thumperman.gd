extends "res://_trailer_bot_base.gd"
# Thumperman: hold on the title for a beat, press A to run the launch/camera
# intro, then fly around the city lasering the nearest robot and dashing.
const DIRS := {"StickRight_East": Vector2.RIGHT, "StickRight_West": Vector2.LEFT, "StickRight_North": Vector2.UP, "StickRight_South": Vector2.DOWN}

func play() -> void:
	await wait(45)
	await tap("Button_A", 3)
	await wait(secs(4.3))
	var player: Node2D = get_tree().get_first_node_in_group("Player")
	var move := Vector2.ZERO
	var t := 0
	while t < secs(28):
		if t % 40 == 0:
			move = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.5, 1.0)
			_stick("StickLeft", move)
		if t % 110 == 55:
			# Dash via polled input only: the pause menu also reacts to a B
			# button event, so we skip the event to keep the run unpaused.
			Input.action_press("Button_B")
		elif t % 110 == 58:
			Input.action_release("Button_B")
		var target := _nearest_robot(player)
		if target:
			_stick("StickRight", (target.global_position - player.global_position).normalized())
		else:
			_stick("StickRight", Vector2.ZERO)
		await wait(1); t += 1
	_stick("StickRight", Vector2.ZERO)

func _stick(prefix: String, v: Vector2) -> void:
	for pair in [["_East", v.x], ["_West", -v.x], ["_South", v.y], ["_North", -v.y]]:
		var a: String = prefix + pair[0]
		if pair[1] > 0.05: press(a, minf(pair[1], 1.0))
		else: release(a)

func _nearest_robot(player: Node2D) -> Node2D:
	var best: Node2D = null
	var bd := 900.0
	for r in get_tree().get_nodes_in_group("RobotEnemies"):
		var d: float = r.global_position.distance_to(player.global_position)
		if d < bd: bd = d; best = r
	return best
