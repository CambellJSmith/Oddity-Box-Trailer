extends "res://_trailer_bot_base.gd"
# Boxer: aim both gloves high at the dummy's head and throw fast
# alternating combos, with the odd lean to dodge.
func play() -> void:
	await wait(45)
	var t := 0
	while t < secs(32):
		var aim_high := rng.randf() < 0.75
		if aim_high:
			press("StickLeft_North", 0.8); press("StickRight_North", 0.8)
		else:
			release("StickLeft_North"); release("StickRight_North")
		var side := "StickLeft_East" if rng.randf() < 0.5 else "StickLeft_West"
		press(side, rng.randf_range(0.0, 0.5))
		for i in rng.randi_range(2, 4):
			await tap("Trigger_Left" if i % 2 == 0 else "Trigger_Right", 2)
			await wait(rng.randi_range(7, 12))
			t += 12
		release(side)
		if rng.randf() < 0.3:
			await hold("Shoulder_Left" if rng.randf() < 0.5 else "Shoulder_Right", 14)
			t += 14
		await wait(6); t += 6
