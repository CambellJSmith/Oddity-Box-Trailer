extends "res://_trailer_bot_base.gd"
# Whizzing Lizards: an all-AI exhibition (zero humans, eight AI lizards).
func play() -> void:
	await wait(20)
	var setup = scene().get_node("MatchSetup")
	var no_humans: Array[int] = []
	setup.match_requested.emit(no_humans, 8, 3)
	setup.visible = false
	await wait(secs(32))
