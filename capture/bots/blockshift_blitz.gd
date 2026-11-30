extends "res://_trailer_bot_base.gd"
# BlockShift Blitz: let the opening cinematic play (BLITZ_INTRO=1 records it
# whole), then start a race where the player's car is driven through the
# normal inputs by the game's own racer AI, three rivals alongside.
func play() -> void:
	if OS.get_environment("BLITZ_INTRO") == "1":
		await wait(secs(29))
		return
	await wait(20)
	await change_scene("res://main.tscn")
	await wait(30)
	var main := scene()
	main.call("start_race")
	await wait(5)
	var ai = preload("res://driving/racer_ai.gd").new()
	ai.caution = 0.9
	ai.aggression = 1.4
	var t := 0
	while t < secs(36):
		var sim = main.race_sim
		var traffic: Array = [main.player_actor] + main.rivals
		var c: Dictionary = ai.controls(main.player_actor, traffic, sim.path, 1.0 / 30.0)
		_axis("ui_up", float(c.get("throttle", 0.0)))
		_axis("ui_down", float(c.get("brake", 0.0)))
		var s := float(c.get("steer", 0.0))
		_axis("ui_right", maxf(s, 0.0))
		_axis("ui_left", maxf(-s, 0.0))
		await wait(1); t += 1

func _axis(action: String, v: float) -> void:
	if v > 0.02: Input.action_press(action, clampf(v, 0.0, 1.0))
	else: Input.action_release(action)
