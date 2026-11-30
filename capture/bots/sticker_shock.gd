extends "res://_trailer_bot_base.gd"
# Sticker Shock: open the shop, claim/buy a pack, rip it open, let the five
# stickers fly out and land, admire the haul, then go again.
func play() -> void:
	await wait(60)
	var gc: Node = _find_with("purchase_pack")
	gc.call("show_shop")
	await wait(40)
	var t := 0
	while t < secs(36):
		var ok: bool = gc.purchase_pack(true)
		if not ok:
			ok = gc.purchase_pack(false)
		if not ok:
			print("TRAILER_BOT pack purchase failed")
			break
		await wait(45); t += 45
		gc._shop_world.call("_open_pack")
		await wait(secs(5.5)); t += secs(5.5)
		gc._shop_world.call("dismiss_reward")
		await wait(20); t += 20

func _find_with(method: String) -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_method(method): return n
	return null
