extends "res://_trailer_bot_base.gd"
# Shell Storm: join one keyboard player, start a run (with the camera intro),
# then drive in sweeping arcs while the turret tracks and fires on the
# nearest enemy tank.
const ROSTER = preload("res://scripts/game/controller_roster.gd")

func play() -> void:
	await wait(30)
	ROSTER.clear(get_tree())
	ROSTER.join_keyboard(get_tree())
	scene().call("begin_match")
	await wait(20)
	var t := 0
	var tank: Node3D = null
	var steer := 0.0
	while t < secs(34):
		if not is_instance_valid(tank):
			tank = _find_player_tank()
		if tank and not tank.is_destroyed:
			if t % 45 == 0:
				steer = rng.randf_range(-0.8, 0.8)
				release("StickLeft_East"); release("StickLeft_West")
				if steer > 0: press("StickLeft_East", steer)
				else: press("StickLeft_West", -steer)
				if rng.randf() < 0.8: release("StickLeft_South"); press("StickLeft_North")
				else: release("StickLeft_North"); press("StickLeft_South")
			var e := _nearest_enemy(tank)
			if e:
				var d: Vector3 = e.global_position - tank.global_position
				var desired := atan2(-d.x, -d.z) - tank.global_rotation.y
				var diff := wrapf(desired - tank.turret_angle, -PI, PI)
				tank.turret_angle += clampf(diff, -0.12, 0.12)
				if absf(diff) < 0.08 and t % 8 == 0:
					tank.fire()
		await wait(1); t += 1

func _find_player_tank() -> Node3D:
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if "keyboard_control" in n and n.keyboard_control:
			return n
	return null

func _nearest_enemy(from: Node3D) -> Node3D:
	var best: Node3D = null
	var bd := 60.0
	for e in get_tree().get_nodes_in_group("enemy_tanks"):
		if "is_destroyed" in e and e.is_destroyed: continue
		var d: float = e.global_position.distance_to(from.global_position)
		if d < bd: bd = d; best = e
	return best
