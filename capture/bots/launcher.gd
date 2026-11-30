extends "res://_trailer_bot_base.gd"
# Oddity Launcher: let the title splash play out, then glide through the 3D
# cartridge carousel (single steps, then a couple of five-title jumps), flip
# to the tiled library grid, and finish on the "launch" hop/spin animation
# of one cartridge (the games folder only holds empty placeholder exes, so
# nothing actually launches).
func play() -> void:
	var t := 0
	# Wait for the splash to hand over to the launcher scene.
	while t < secs(14) and not _launcher():
		await wait(5); t += 5
		if t == secs(7.5) or t == secs(10):
			await tap_key(KEY_ENTER, 3)
	await wait(secs(1.5))
	var l := _launcher()
	if l == null:
		print("TRAILER_BOT launcher scene not found")
		await wait(secs(10))
		return
	for i in 8:
		l.call("_change_selection", 1)
		await wait(22)
	for i in 2:
		l.call("_jump_selection", 5)
		await wait(30)
	l.call("_toggle_grid_mode")
	await wait(secs(3))
	for i in 4:
		l.call("_change_selection", 1)
		await wait(18)
	l.call("_toggle_grid_mode")
	await wait(secs(1.5))
	l.call("_start_active_selected_launch_animation")
	await wait(secs(2.5))

func _launcher() -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_method("_toggle_grid_mode"): return n
	return null
