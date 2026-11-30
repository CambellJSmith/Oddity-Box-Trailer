extends "res://_trailer_bot_base.gd"
# Skyline Stack: start a new build, then release each swinging apartment
# block when it passes over the top of the tower (with a little human
# timing error so some drops wobble), stacking the skyline upward.
func play() -> void:
	await wait(60)
	var menu := scene()
	menu.call("_new_game")
	await wait(30)
	var game: Node = menu.game
	var t := 0
	var err := 0.0
	var prev_x := -1.0
	while t < secs(36):
		if game.state == 2:
			await wait(20); t += 20
			game.call("_start_game")
			await wait(20); t += 20
			continue
		if game.state == 0 and is_instance_valid(game.preview):
			var top_x: float = 640.0
			if not game.floors.is_empty():
				top_x = game.floors[-1].position.x
			var x: float = game.preview.position.x
			var aim := top_x + err
			if prev_x >= 0.0 and (prev_x - aim) * (x - aim) <= 0.0:
				game.call("_release")
				err = rng.randf_range(-8.0, 8.0)
				await wait(10); t += 10
			prev_x = x
		else:
			prev_x = -1.0
		await wait(1); t += 1
