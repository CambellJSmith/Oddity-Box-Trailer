extends "res://_trailer_bot_base.gd"
# Crystal Run: orbit the planet on the menu for a beat, start a solo match
# with four rival miners, then hand the player's ship to the game's own rival
# pilot logic so it mines, hauls and dodges on camera.
func play() -> void:
	await wait(50)
	var game := _find_with("start_match")
	game.call("start_match", 1, 600.0, 4)
	await wait(6)
	game.ships[0].player_index = -1
	await wait(secs(34))

func _find_with(method: String) -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_method(method): return n
	return null
