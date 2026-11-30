extends "res://_trailer_bot_base.gd"
# Bohr Builder: choose Guided mode, then sweep the cannon's aim onto atoms and
# fire short bursts, cycling proton -> neutron -> electron so nuclei grow and
# electron shells fill on screen.
func play() -> void:
	await wait(40)
	var c := scene()
	if not c.has_method("_set_game_mode"):
		c = c.find_children("*", "", true, false).filter(func(n): return n.has_method("_set_game_mode"))[0]
	c.call("_set_game_mode", &"guided")
	await wait(30)
	var kinds := [&"proton", &"neutron", &"electron"]
	var k := 0
	var t := 0
	while t < secs(34):
		var atoms: Array = c.state.atoms
		var target := Vector2(ChemistryData.WORLD_SIZE.x * rng.randf_range(0.2, 0.8), ChemistryData.WORLD_SIZE.y * 0.35)
		if not atoms.is_empty():
			target = atoms[rng.randi() % atoms.size()].position
		c.call("set_selected_particle", kinds[k % 3])
		k += 1
		# Glide the aim to the target over ~12 frames, like a stick sweep.
		var start: Vector2 = c.state.pointer_position
		for i in 12:
			c.state.pointer_position = start.lerp(target, float(i + 1) / 12.0)
			await wait(1); t += 1
		c.call("_perform_primary_action", true)
		var burst := rng.randi_range(12, 30)
		await wait(burst); t += burst
		c.call("_release_primary_action")
		await wait(8); t += 8
