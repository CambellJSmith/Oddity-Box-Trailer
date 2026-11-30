extends "res://_trailer_bot_base.gd"
# Laser Sneks: a full foreground match (with HUD) of eight tactical AI sneks.
func play() -> void:
	await wait(20)
	var configs: Array[PlayerConfig] = []
	for i in 8:
		var c := PlayerConfig.new()
		c.control_type = PlayerConfig.ControlType.AI
		c.device_id = -1
		c.display_name = "AI %d" % (i + 1)
		c.color = PlayerSelectScreen.PLAYER_COLORS[i % PlayerSelectScreen.PLAYER_COLORS.size()]
		configs.append(c)
	scene().call("_show_game", configs)
	await wait(secs(32))
