extends "res://_trailer_bot_base.gd"
# Below the Bones: start a solo descent, then explore using the player's own
# grid step (the same call the WASD keys make), keeping a heading until it's
# blocked and swinging at whatever is in front now and then. Loot gets
# picked up with E as it's passed.
const DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

func play() -> void:
	await wait(60)
	if not press_button("Descend"):
		var fe := _find_with("_solo")
		if fe: fe.call("_solo")
	await wait(45)
	var t := 0
	var d := rng.randi() % 4
	var steps := 0
	while t < secs(34):
		var p := _find_with("try_step")
		if p == null:
			await wait(5); t += 5
			continue
		if not p.is_moving:
			if not p.try_step(DIRS[d]) or steps > rng.randi_range(4, 9):
				d = (d + [1, 3, 2][rng.randi() % 3]) % 4
				steps = 0
			else:
				steps += 1
			if rng.randf() < 0.18:
				p.facing = DIRS[d]
				p.combat_system.try_attack(p, DIRS[d])
			if rng.randf() < 0.08:
				await tap_key(KEY_E, 2); t += 2
		await wait(1); t += 1

func _find_with(method: String) -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_method(method): return n
	return null
