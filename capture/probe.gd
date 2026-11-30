extends SceneTree
# Loads a game's main scene, lets it settle, then reports its input actions,
# visible buttons and a screenshot so a per-game bot can be written.
var out_dir := OS.get_environment("PROBE_OUT")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main_path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	print("PROBE main_scene=", main_path, " renderer=", ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	print("PROBE autoloads=", ProjectSettings.get_property_list().filter(func(p): return str(p.name).begins_with("autoload/")).map(func(p): return str(p.name).trim_prefix("autoload/")))
	var scene: PackedScene = load(main_path)
	var main: Node = scene.instantiate()
	root.add_child(main)
	current_scene = main
	for i in 90: await process_frame
	for a in InputMap.get_actions():
		if str(a).begins_with("ui_"): continue
		var evs := []
		for e in InputMap.action_get_events(a): evs.append(e.as_text())
		print("PROBE action ", a, " ", evs)
	_walk(root, 0)
	var img := root.get_texture().get_image()
	img.save_png(out_dir + "/probe.png")
	print("PROBE done")
	quit()

func _walk(n: Node, depth: int) -> void:
	if depth > 9: return
	var info := ""
	if n is BaseButton and n.is_visible_in_tree():
		info = " BUTTON text='%s'" % (n.text if "text" in n else "")
	elif n is Camera3D or n is Camera2D:
		info = " CAMERA"
	elif n is CharacterBody3D or n is CharacterBody2D or n is RigidBody3D or n is RigidBody2D:
		info = " BODY"
	var scr = n.get_script()
	if info != "" or (depth < 4) or (scr and depth < 6):
		print("PROBE node ", "  ".repeat(depth), n.name, " [", n.get_class(), "]", (" " + scr.resource_path.get_file()) if scr else "", info)
	for c in n.get_children(): _walk(c, depth + 1)
