extends "res://_trailer_bot_base.gd"
# FlickShift: play the level's own solution path one flick at a time at a
# brisk human pace, then advance to the next level after each win.
func play() -> void:
	await wait(30)
	var game := scene()
	var t := 0
	while t < secs(32):
		if game.game_won:
			await wait(50); t += 50
			game.call("_advance_level")
			await wait(20); t += 20
			continue
		var move: Dictionary = game.call("_get_next_solution_move")
		if not move.is_empty():
			game.call("_move_piece_by_id", move.piece_id, move.direction, 1.0)
		var w := rng.randi_range(9, 15)
		await wait(w); t += w
