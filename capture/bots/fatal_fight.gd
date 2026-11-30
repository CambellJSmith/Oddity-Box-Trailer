extends "res://_trailer_bot_base.gd"
# Fatal Fight: flick through a couple of fighters on the select screen, lock
# one in, then close distance and throw mixed punch/kick strings.
func play() -> void:
	await wait(40)
	for i in 2:
		await hold("StickLeft_South", 6)
		await wait(30)
	await tap("Button_A", 3)
	await wait(70)
	var t := 0
	var player: Node3D = null
	var enemy: Node3D = null
	while t < secs(34):
		if not is_instance_valid(player) or not is_instance_valid(enemy) or not player.is_inside_tree():
			# A KO sends the game back to fighter select: pick again.
			await wait(40); t += 40
			await tap("Button_A", 3)
			await wait(70); t += 73
			var main := scene()
			player = main.get_node_or_null("Player")
			enemy = main.get_node_or_null("Enemy")
			continue
		var dx := enemy.global_position.x - player.global_position.x
		var dist := absf(dx)
		var toward := "StickLeft_East" if dx > 0 else "StickLeft_West"
		var away := "StickLeft_West" if dx > 0 else "StickLeft_East"
		if dist > 1.7:
			await hold(toward, 8); t += 8
		else:
			var roll := rng.randf()
			if roll < 0.75:
				for i in rng.randi_range(2, 3):
					await tap(["Button_Y", "Button_X", "Button_A"][rng.randi() % 3], 3)
					await wait(14); t += 17
			elif roll < 0.88:
				await hold(away, 10); t += 10
			else:
				await tap("StickLeft_North", 3)
				await wait(10)
				await tap("Button_A", 3)
				await wait(20); t += 36
