extends "res://_trailer_bot_base.gd"
# Punt A Puck: 2v2 all-bot match. Spawn bots on both sides, then run the
# same "everyone held Select" completion that starts a real match.
func play() -> void:
	await wait(20)
	var spawner = scene().get_node("Player_Spawner")
	for side in [0, 1, 0, 1]:
		spawner.call("_spawn_bot_with_side_lock", side)
		await wait(8)
	await wait(20)
	spawner.call("_on_hold_check_completed")
	await wait(secs(32))
