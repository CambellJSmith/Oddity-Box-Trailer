extends "res://_trailer_bot_base.gd"
# Grind Theory: push up to speed, carve left and right through the park, and
# pop charged ollies with air spins between pushes.
func play() -> void:
	await wait(40)
	var t := 0
	while t < secs(34):
		# Push a few strides.
		for i in 3:
			await hold("Button_X", 14); t += 14
			await wait(6); t += 6
		# Carve.
		var carve := "StickLeft_East" if rng.randf() < 0.5 else "StickLeft_West"
		press(carve, rng.randf_range(0.35, 0.7))
		await wait(22); t += 22
		release(carve)
		# Charged ollie, with a yaw spin in the air sometimes.
		await hold("Button_A", rng.randi_range(14, 24)); t += 20
		if rng.randf() < 0.6:
			var spin := "StickLeft_East" if rng.randf() < 0.5 else "StickLeft_West"
			await hold(spin, 22); t += 22
		await wait(18); t += 18
