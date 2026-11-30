extends "res://_trailer_bot_base.gd"
# City of Heroes (Thumperman Procedural Cape): crouch-charge a full flight
# launch from the street, rocket up past the rooftops, then fly a sweeping
# path through the skyline with the camera drifting around the hero.
func play() -> void:
	await wait(45)
	await hold("Button_A", 50)
	await wait(secs(2.5))
	var t := 0
	press("StickLeft_North")
	press("Button_Shoulder_Left")
	while t < secs(28):
		if t % 90 == 0:
			release("StickRight_East"); release("StickRight_West")
			press("StickRight_East" if (t / 90) % 2 == 0 else "StickRight_West", 0.4)
		if t % 120 == 60:
			release("StickLeft_West"); release("StickLeft_East")
			press("StickLeft_West" if rng.randf() < 0.5 else "StickLeft_East", 0.5)
		elif t % 120 == 100:
			release("StickLeft_West"); release("StickLeft_East")
		await wait(1); t += 1
