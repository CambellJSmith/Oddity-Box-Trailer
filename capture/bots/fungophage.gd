extends "res://_trailer_bot_base.gd"
# Fungophage: start a run, then keep building immune defenses just ahead of
# the spreading mycelium front, with the camera following that front. The
# game speed is bumped once so the infection and the fight move briskly.
func play() -> void:
	await wait(40)
	var menu := scene()
	menu.call("start_run")
	await wait(30)
	var arena: Node = menu.game
	arena.call("cycle_speed")
	var t := 0
	while t < secs(34):
		if t % 20 == 0:
			arena.call("focus_front")
		if t % 35 == 0:
			var front_y: float = arena.fungus.max_row * arena.fungus.PIXEL
			for attempt in 12:
				var p := Vector2(rng.randf_range(80, 1180), front_y + rng.randf_range(60, 220))
				var kind: int = rng.randi() % arena.TYPES.size()
				if arena.valid_place(p) and arena.place_tower(p, kind):
					arena.call("select_tower", kind)
					break
		await wait(1); t += 1
