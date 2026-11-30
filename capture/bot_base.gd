extends Node
## Shared helpers for trailer capture bots. Each game's bot extends this file
## and implements `play()`. The bot is injected as an autoload through
## override.cfg, so the game boots exactly as it normally would while the bot
## presses inputs. Timing is counted in rendered frames, so it stays in sync
## with Godot's --write-movie fixed-fps recording.

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = int(OS.get_environment("BOT_SEED")) if OS.has_environment("BOT_SEED") else 1234
	_run.call_deferred()

func _run() -> void:
	await play()
	print("TRAILER_BOT finished")
	get_tree().quit()

## Override in each game's bot.
func play() -> void:
	await wait(300)

# ---------- timing ----------
func wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame

func secs(s: float) -> int:
	return int(s * 30.0)

# ---------- actions ----------
func press(action: StringName, strength := 1.0) -> void:
	if InputMap.has_action(action):
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = true
		ev.strength = strength
		Input.parse_input_event(ev)
		Input.action_press(action, strength)

func release(action: StringName) -> void:
	if InputMap.has_action(action):
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = false
		Input.parse_input_event(ev)
		Input.action_release(action)

func tap(action: StringName, hold_frames := 3) -> void:
	press(action)
	await wait(hold_frames)
	release(action)

func hold(action: StringName, frames: int) -> void:
	press(action)
	await wait(frames)
	release(action)

# ---------- raw keys / mouse ----------
func key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func tap_key(code: Key, hold_frames := 3) -> void:
	key(code, true)
	await wait(hold_frames)
	key(code, false)

func hold_key(code: Key, frames: int) -> void:
	key(code, true)
	await wait(frames)
	key(code, false)

func mouse_move(pos: Vector2, rel := Vector2.ZERO) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = rel
	Input.parse_input_event(ev)

func mouse_button(pos: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)

func click(pos: Vector2, hold_frames := 2) -> void:
	mouse_move(pos)
	await wait(1)
	mouse_button(pos, true)
	await wait(hold_frames)
	mouse_button(pos, false)

func drag(from: Vector2, to: Vector2, frames := 12) -> void:
	mouse_move(from)
	mouse_button(from, true)
	for i in frames:
		var p := from.lerp(to, float(i + 1) / frames)
		mouse_move(p, (to - from) / frames)
		await wait(1)
	mouse_button(to, false)

# ---------- scene helpers ----------
func scene() -> Node:
	return get_tree().current_scene

func find(pattern: String, from: Node = null) -> Node:
	var base := from if from else get_tree().root
	return base.find_child(pattern, true, false)

func find_all(type_name: String, from: Node = null) -> Array:
	var base := from if from else get_tree().root
	return base.find_children("*", type_name, true, false)

## Presses the first visible button whose text contains `label` (case-insensitive).
func press_button(label: String) -> bool:
	for b in find_all("BaseButton"):
		if b.is_visible_in_tree() and "text" in b and str(b.text).to_lower().contains(label.to_lower()):
			b.grab_focus()
			b.emit_signal("pressed")
			print("TRAILER_BOT pressed button '", b.text, "'")
			return true
	print("TRAILER_BOT no button '", label, "'")
	return false

func change_scene(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await wait(2)
