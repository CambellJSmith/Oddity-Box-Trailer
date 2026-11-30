extends "res://_trailer_bot_base.gd"
# Gem Snap: start the built-in Spectator mode (mode 3), where the game's own
# move evaluator plays, and shorten its think time so the board stays busy.
func play() -> void:
	await wait(20)
	var game := scene()
	game.call("_start_run", 3)
	for i in secs(28):
		if game.spectator_wait > 0.35:
			game.spectator_wait = 0.35
		await wait(1)
