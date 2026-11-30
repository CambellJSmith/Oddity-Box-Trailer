extends "res://_trailer_bot_base.gd"
# Adorably Undead (night-carnival update): smooth-track the nearest zombie, or
# the flying Thumperman, and fire when lined up while strafing to kite the
# horde. The take cycles the arsenal - pistol, shotgun, then the minigun held
# down - and keeps the player topped up so the zombies never end it early.
var cam: Camera3D
var player: Node3D
var weapon: Node
var health: Node

const GUN_PLAN := [[0, 10.0], [1, 10.0], [2, 12.0]] # [gun index, seconds]

func play() -> void:
	await wait(30)
	player = get_tree().get_first_node_in_group("Player")
	cam = player.get_node("Camera3D")
	for n in player.find_children("*", "", true, false):
		if n.has_method("select_gun"): weapon = n
		if n.has_method("is_depleted"): health = n
	var strafe := "StickLeft_East"
	var t := 0
	var shot_cd := 0
	var plan_i := -1
	var plan_end := 0
	var gun := 0
	while plan_i < GUN_PLAN.size():
		if t >= plan_end:
			plan_i += 1
			if plan_i >= GUN_PLAN.size(): break
			gun = GUN_PLAN[plan_i][0]
			if weapon: weapon.select_gun(gun)
			release("Trigger_Right")
			plan_end = t + secs(GUN_PLAN[plan_i][1])
		if health and "_health" in health:
			health._health = health._max_health
		var z := _nearest()
		if z:
			var target: Vector3 = z.global_position + Vector3(0, 0.55 if z.is_in_group("Zombie") else 0.0, 0)
			var d: Vector3 = target - cam.global_position
			var want_yaw := atan2(-d.x, -d.z)
			var want_pitch := atan2(d.y, Vector2(d.x, d.z).length())
			cam._yaw = lerp_angle(cam._yaw, want_yaw, 0.18)
			cam._pitch = lerpf(cam._pitch, want_pitch, 0.18)
			cam._apply_rotation()
			var lined_up := absf(angle_difference(cam._yaw, want_yaw)) < 0.08
			if gun == 2:
				# Minigun: hold the trigger so the barrels spin up and stream.
				if lined_up or Input.is_action_pressed("Trigger_Right"): press("Trigger_Right")
			else:
				shot_cd -= 1
				if lined_up and shot_cd <= 0:
					tap("Trigger_Right", 2)
					shot_cd = 7 if gun == 0 else 16
			if d.length() < 3.5: press("StickLeft_South")
			else: release("StickLeft_South")
		else:
			release("Trigger_Right")
			cam._yaw += 0.03
			cam._apply_rotation()
		if t % 75 == 0:
			release(strafe)
			strafe = "StickLeft_West" if strafe == "StickLeft_East" else "StickLeft_East"
			press(strafe, 0.6)
		await wait(1)
		t += 1
	release("Trigger_Right")

func _nearest() -> Node3D:
	var best: Node3D = null
	var bd := INF
	for z in get_tree().get_nodes_in_group("Zombie") + get_tree().get_nodes_in_group("Flyer"):
		if not is_instance_valid(z) or not z.is_inside_tree(): continue
		if z.has_method("is_dead") and z.is_dead(): continue
		var dd: float = z.global_position.distance_to(player.global_position)
		if dd < bd and dd < 25.0:
			bd = dd; best = z
	return best
