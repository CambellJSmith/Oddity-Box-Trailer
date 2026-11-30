extends "res://_trailer_bot_base.gd"
# Cutpoint: open Player Select, add five AI, split them into separate teams,
# and start an AI-only match (shown with the game's spectator camera).
func play() -> void:
	await wait(25)
	scene().call("_start_game")
	await wait(30)
	var lobby := scene()
	if lobby.call("_find_human_by_device", MatchSession.KEYBOARD_DEVICE_ID) != null:
		lobby.handle_lobby_action(&"toggle_keyboard")
	for i in 5:
		lobby.handle_lobby_action(&"add_ai")
		await wait(4)
	lobby.handle_lobby_action(&"ai_separate")
	await wait(20)
	lobby.handle_lobby_action(&"start")
	await wait(secs(34))
