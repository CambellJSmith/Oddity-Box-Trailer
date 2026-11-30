extends "res://_trailer_bot_base.gd"
# Cog Dash: start at level 1 from the title screen, then run right holding
# run, hopping on a rhythm and jumping harder whenever forward progress
# stalls (walls, gaps), firing plasma now and then.
func play() -> void:
	await wait(60)
	var title := _find_with("_start")
	if title: title.call("_start", 0)
	await wait(45)
	var t := 0
	var last_x := -INF
	var stall := 0
	press("StickLeft_East")
	press("Button_B")  # B is run while held; a fresh press also fires plasma.
	while t < secs(34):
		var p := _player()
		if p:
			if p.global_position.x <= last_x + 0.5: stall += 1
			else: stall = 0
			last_x = p.global_position.x
		if stall > 6 or t % 50 == 0:
			stall = 0
			await hold("Button_A", rng.randi_range(10, 18)); t += 14
		if t % 35 == 10:
			release("Button_B")
			await wait(2); t += 2
			press("Button_B")
		await wait(1); t += 1

func _player() -> Node2D:
	for n in get_tree().root.find_children("*", "CharacterBody2D", true, false):
		if n.get_script() and str(n.get_script().resource_path).ends_with("player_body.gd"): return n
	return null

func _find_with(method: String) -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_method(method) and n.get_script() and str(n.get_script().resource_path).ends_with("title_screen.gd"): return n
	return null
