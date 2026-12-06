extends Node2D
## Cambell's Oddity Box trailer, RETRO cut: poppy retro paper, stickers and
## starbursts.
##
## Reads edl.json (built by build_edl.py) and, one rendered frame at a time,
## builds each event's graphics when it starts and frees them when it ends.
## Everything is counted in frames, so a --write-movie render at 30 fps is
## frame-exact and lines up with the beat grid the music was written on.

const W := 1920.0
const H := 1080.0
const TAIL_FRAMES := 45

const PAL := {
	"pink": Color("ff2e88"), "yellow": Color("ffd23f"), "cyan": Color("2ec4f1"),
	"purple": Color("7b2ff7"), "lime": Color("8ae234"), "orange": Color("ff7a1a"),
	"ink": Color("1b1030"), "cream": Color("fff4e0"), "white": Color("ffffff"),
}
# Partner colour for two-tone backgrounds.
const PAIR := {
	"pink": "yellow", "yellow": "orange", "cyan": "purple", "lime": "cyan",
	"purple": "pink", "orange": "yellow",
}
const SECTION_ORDER := ["adorably_undead", "thumperman", "robo_revenge", "shell_storm", "boxer",
	"fatal_fight", "whizzing_lizards", "blockshift_blitz", "crystal_run", "grind_theory",
	"bohr_builder", "fungophage", "cutpoint", "gem_snap", "flickshift", "goalf", "kwizz",
	"laser_sneks", "punt_a_puck", "sticker_shock", "wyrdlands", "below_the_bones", "city_of_heroes",
	"skyline_stack", "cubaria", "cog_dash", "shard_city"]
const NEW_GAMES := ["skyline_stack", "cubaria", "cog_dash", "shard_city"]

var edl: Dictionary
var bf := 15
var frame := 0
var total_frames := 0
var events: Array = []
var active := {}
var content: Node2D
var stage: Node2D
var crt_mat: ShaderMaterial
var fonts := {}
var logo_variants: Array[Texture2D] = []
var logo_final: Texture2D
var papers: Array[Texture2D] = []
var covers := {}
var rng := RandomNumberGenerator.new()
var flash := 0.0
var split_boost := 0.0
var shake := 0.0
var section_color := "pink"
var groove_start := 0
var groove_end := 0
var wipe: Wipe


func _ready() -> void:
	edl = JSON.parse_string(FileAccess.get_file_as_string("res://edl.json"))
	bf = int(edl.beat_frames)
	events = edl.events
	total_frames = int(edl.total_beats) * bf + TAIL_FRAMES
	for e in events:
		if e.kind == "logo_hold": groove_start = int(e.start) * bf
		if e.kind == "end": groove_end = int(e.start) * bf
	rng.seed = 20261127
	if OS.has_environment("TRAILER_FROM"):
		frame = int(OS.get_environment("TRAILER_FROM"))
	if OS.has_environment("TRAILER_FRAMES"):
		total_frames = frame + int(OS.get_environment("TRAILER_FRAMES"))
	_load_assets()
	# Layers: stage (beat bump + shake), wipe overlay, CRT finish.
	stage = Node2D.new()
	stage.position = Vector2(W, H) / 2
	add_child(stage)
	content = Node2D.new()
	content.position = -Vector2(W, H) / 2
	stage.add_child(content)
	var wl := CanvasLayer.new()
	wl.layer = 5
	add_child(wl)
	wipe = Wipe.new()
	wipe.owner_tl = self
	for i in range(1, events.size()):
		if events[i].kind in ["card", "slam", "stickers", "launcher", "grid", "end", "logo_hold"]:
			wipe.boundaries.append({"f": int(events[i].start) * bf, "color": PAL[events[i].get("color", "ink") if events[i].has("color") else "ink"]})
	wl.add_child(wipe)
	var cl := CanvasLayer.new()
	cl.layer = 10
	add_child(cl)
	var crt := ColorRect.new()
	crt.size = Vector2(W, H)
	crt_mat = ShaderMaterial.new()
	crt_mat.shader = load("res://crt.gdshader")
	crt.material = crt_mat
	cl.add_child(crt)


func _load_assets() -> void:
	var font_files := {"black": "NotoSans-Black.ttf", "italic": "NotoSans-BlackItalic.ttf", "cond": "NotoSans-ExtraCondensedBlack.ttf"}
	for k in font_files:
		var f := FontFile.new()
		f.load_dynamic_font("res://assets/fonts/" + font_files[k])
		fonts[k] = f
	var files := Array(DirAccess.get_files_at("res://assets/logos"))
	files.sort()
	for fn in files:
		if not fn.ends_with(".webp"): continue
		var tex := ImageTexture.create_from_image(Image.load_from_file("res://assets/logos/" + fn))
		if fn.contains("Final"): logo_final = tex
		else: logo_variants.append(tex)
	for i in range(1, 13):
		papers.append(ImageTexture.create_from_image(Image.load_from_file("res://assets/paper/Paper_%04d.png" % i)))
	for fn in DirAccess.get_files_at("res://assets/covers"):
		if fn.ends_with(".png"):
			covers[fn.get_basename()] = ImageTexture.create_from_image(Image.load_from_file("res://assets/covers/" + fn))


func _process(_delta: float) -> void:
	for i in events.size():
		var e: Dictionary = events[i]
		var s := int(e.start) * bf
		var en := s + int(e.beats) * bf
		if i == events.size() - 1: en += TAIL_FRAMES
		if frame == s and not active.has(i):
			if e.kind == "card": section_color = e.color
			var built: Dictionary = _build(e)
			content.add_child(built.node)
			active[i] = built
		if frame >= en and active.has(i):
			active[i].node.queue_free()
			active.erase(i)
	for i in active:
		active[i].update.call(frame - int(events[i].start) * bf)
	# Beat bump during the groove, plus decaying shake.
	var bump := 0.0
	if frame >= groove_start and frame < groove_end:
		bump = 0.014 * maxf(0.0, 1.0 - float((frame - groove_start) % bf) / 5.0)
	stage.scale = Vector2.ONE * (1.0 + bump)
	stage.position = Vector2(W, H) / 2 + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	shake *= 0.82
	wipe.frame = frame
	wipe.queue_redraw()
	crt_mat.set_shader_parameter("frame", float(frame))
	crt_mat.set_shader_parameter("flash", clampf(flash, 0.0, 1.0))
	crt_mat.set_shader_parameter("split", 1.6 + split_boost)
	flash *= 0.6
	split_boost *= 0.6
	frame += 1
	if frame >= total_frames:
		get_tree().quit()


func _build(e: Dictionary) -> Dictionary:
	match e.kind:
		"question": return _ev_question(e)
		"logo_flicker": return _ev_logo_flicker(e)
		"logo_hold": return _ev_logo_hold(e)
		"slam": return _ev_slam(e)
		"card": return _ev_card(e)
		"gamecard": return _ev_gamecard(e)
		"clip": return _ev_clip(e)
		"stickers": return _ev_stickers(e)
		"launcher": return _ev_launcher(e)
		"grid": return _ev_grid(e)
		"end": return _ev_end(e)
	return {"node": Node2D.new(), "update": func(_lf): pass}


# ------------------------------------------------------------------ helpers
func _bg(mode: int, a: Color, b: Color, rays := 14.0) -> ColorRect:
	var r := ColorRect.new()
	r.size = Vector2(W, H)
	var m := ShaderMaterial.new()
	m.shader = load("res://bg.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", b)
	m.set_shader_parameter("rays", rays)
	r.material = m
	return r


func _bg_t(r: ColorRect, lf: int) -> void:
	(r.material as ShaderMaterial).set_shader_parameter("t", lf / 30.0)


func _paper() -> TextureRect:
	var p := TextureRect.new()
	p.size = Vector2(W, H)
	p.stretch_mode = TextureRect.STRETCH_TILE
	p.texture = papers[0]
	return p


## Big poppy text: coloured fill, thick ink outline, hard offset shadow.
## Returns a Node2D whose origin is the text centre (so it scales/rotates
## around the middle).
func _text(t: String, size: int, fill: Color, font := "black", outline := -1, shadow := -1) -> Node2D:
	var holder := Node2D.new()
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = fonts[font]
	ls.font_size = size
	ls.font_color = fill
	ls.outline_size = outline if outline >= 0 else int(size * 0.13)
	ls.outline_color = PAL.ink
	ls.shadow_size = 1
	ls.shadow_color = PAL.ink
	var so := shadow if shadow >= 0 else int(size * 0.07)
	ls.shadow_offset = Vector2(so, so)
	l.label_settings = ls
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.reset_size()
	l.position = -l.size / 2
	holder.add_child(l)
	return holder


## Tilted sticker: rounded colour slab, white border, ink shadow, ink text.
func _sticker(t: String, size: int, bg: Color, fg := PAL.ink, font := "black") -> Node2D:
	var holder := Node2D.new()
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = fonts[font]
	ls.font_size = size
	ls.font_color = fg
	l.label_settings = ls
	l.text = t
	l.reset_size()
	var pad := Vector2(size * 0.45, size * 0.12)
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = PAL.white
	sb.set_border_width_all(int(maxf(6, size * 0.08)))
	sb.set_corner_radius_all(int(size * 0.3))
	sb.shadow_color = Color(PAL.ink, 0.85)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(size * 0.09, size * 0.09)
	p.add_theme_stylebox_override("panel", sb)
	p.size = l.size + pad * 2
	p.position = -p.size / 2
	l.position = pad
	p.add_child(l)
	holder.add_child(p)
	return holder


## Font size that keeps `t` within `max_w` pixels (Black/Italic metrics).
func _fit(t: String, size: int, max_w := 1700.0) -> int:
	var w: float = fonts.italic.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if w <= max_w else int(size * max_w / w)


func _sprite(tex: Texture2D, pos: Vector2, width: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	s.scale = Vector2.ONE * (width / tex.get_width())
	return s


static func back_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c1 := 2.2
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3) + c1 * pow(x - 1.0, 2)


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3)


## Scale for a "slam": huge -> 1 with overshoot, starting at frame `at`.
static func slam(lf: int, at := 0, dur := 6, from := 2.4) -> float:
	if lf < at: return 0.0
	return lerpf(from, 1.0, back_out(float(lf - at) / dur))


func _confetti(seed_: int, origin: Vector2) -> Confetti:
	var c := Confetti.new()
	c.seed_ = seed_
	c.origin = origin
	c.cols = [PAL.pink, PAL.yellow, PAL.cyan, PAL.lime, PAL.purple, PAL.orange]
	return c


# ------------------------------------------------------------------ events
func _ev_question(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var paper := _paper()
	root.add_child(paper)
	var letters: Array = []
	var text: String = e.text
	var cols := [PAL.pink, PAL.yellow, PAL.cyan, PAL.lime, PAL.orange, PAL.purple]
	var size := 150
	# Lay letters out using measured widths so it reads as one line.
	var widths: Array = []
	var total := 0.0
	for ch in text:
		var w: float = fonts.black.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		widths.append(w)
		total += w
	var x := (W - total) / 2.0
	for i in text.length():
		var node := _text(text[i], size, cols[i % cols.size()])
		node.position = Vector2(x + widths[i] / 2.0, H / 2)
		x += widths[i]
		node.scale = Vector2.ZERO
		root.add_child(node)
		letters.append(node)
	var upd := func(lf: int) -> void:
		paper.texture = papers[(lf / 3) % papers.size()]
		for i in letters.size():
			var n: Node2D = letters[i]
			var at := 4 + i * 2
			n.scale = Vector2.ONE * (0.0 if lf < at else lerpf(0.0, 1.0, back_out(float(lf - at) / 7.0)))
			n.position.y = H / 2 + sin((lf + i * 4) * 0.25) * 14.0
			n.rotation = sin((lf + i * 7) * 0.2) * 0.08
	return {"node": root, "update": upd}


func _ev_logo_flicker(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var paper := _paper()
	root.add_child(paper)
	var logo := Sprite2D.new()
	logo.position = Vector2(W / 2, H / 2)
	root.add_child(logo)
	var order := range(logo_variants.size())
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var frames := int(e.beats) * bf
	var upd := func(lf: int) -> void:
		paper.texture = papers[(lf / 2) % papers.size()]
		# Swap every 3 frames, every 2 frames in the last beat.
		var step := 3 if lf < frames - bf else 2
		if lf % step == 0:
			logo.texture = logo_variants[r.randi() % logo_variants.size()]
			logo.scale = Vector2.ONE * (1250.0 / logo.texture.get_width()) * r.randf_range(0.92, 1.08)
			logo.rotation = r.randf_range(-0.06, 0.06)
		if lf > frames - 5:
			flash = maxf(flash, float(lf - (frames - 5)) / 5.0)
	return {"node": root, "update": upd}


func _ev_logo_hold(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var burst := _bg(1, PAL.cream, Color("ffe7a3"), 18.0)
	root.add_child(burst)
	var conf := _confetti(5, Vector2(W / 2, H / 2))
	root.add_child(conf)
	var logo := _sprite(logo_final, Vector2(W / 2, H / 2), 1400)
	var base := logo.scale
	root.add_child(logo)
	flash = 0.9
	shake = 26.0
	var upd := func(lf: int) -> void:
		_bg_t(burst, lf)
		conf.lf = lf
		conf.queue_redraw()
		logo.scale = base * slam(lf, 0, 8, 1.9) * (1.0 + 0.015 * sin(lf * 0.5))
		logo.rotation = sin(lf * 0.18) * 0.025
	return {"node": root, "update": upd}


func _ev_slam(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var c: String = e.color
	var burst := _bg(1, PAL[c], PAL[PAIR[c]], 16.0)
	root.add_child(burst)
	var big := _text(e.words[0], _fit(e.words[0], 420), PAL.white, "italic")
	big.position = Vector2(W / 2, H / 2 - 90)
	var small := _text(e.words[1], _fit(e.words[1], 190), PAL.white if c != "yellow" else PAL.cream, "black")
	small.position = Vector2(W / 2, H / 2 + 210)
	root.add_child(big)
	root.add_child(small)
	shake = 22.0
	flash = 0.4
	var upd := func(lf: int) -> void:
		_bg_t(burst, lf * 2)
		big.scale = Vector2.ONE * slam(lf, 0, 6, 2.6)
		big.rotation = -0.06 + sin(lf * 0.3) * 0.02
		small.scale = Vector2.ONE * slam(lf, 7, 6, 2.2)
		small.rotation = 0.04
		if lf == 7: shake = 16.0
	return {"node": root, "update": upd}


func _ev_card(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var c: String = e.color
	var burst := _bg(1, PAL[c], PAL[PAIR[c]], 20.0)
	root.add_child(burst)
	var dots := _bg(2, Color(0, 0, 0, 0), Color(PAL.ink, 0.18))
	root.add_child(dots)
	var word := _text(e.text, _fit(e.text, 230), PAL.white, "italic")
	word.position = Vector2(W / 2, H / 2)
	root.add_child(word)
	shake = 24.0
	flash = 0.5
	split_boost = 6.0
	var upd := func(lf: int) -> void:
		_bg_t(burst, lf * 3)
		_bg_t(dots, lf)
		word.scale = Vector2.ONE * slam(lf, 0, 5, 2.8) * (1.0 + lf * 0.006)
		word.rotation = -0.05
	return {"node": root, "update": upd}


func _video(clip: String) -> VideoStreamPlayer:
	var vp := VideoStreamPlayer.new()
	var st := VideoStreamTheora.new()
	st.file = "res://clips/%s.ogv" % clip
	vp.stream = st
	vp.expand = true
	vp.size = Vector2(W, H)
	vp.position = -Vector2(W, H) / 2
	vp.volume_db = -80.0
	return vp


func _ev_clip(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var style: String = e.style
	var col: Color = PAL[section_color]
	var holder := Node2D.new()
	holder.position = Vector2(W / 2, H / 2)
	var base := 1.0
	var tilt := 0.0
	var bgr: ColorRect = null
	if style == "card_left" or style == "card_right":
		bgr = _bg(3, col, col.darkened(0.25))
		root.add_child(bgr)
		base = 0.74
		tilt = -0.045 if style == "card_left" else 0.045
		holder.position.x += 110.0 if style == "card_left" else -110.0
		var shadow := ColorRect.new()
		shadow.color = Color(PAL.ink, 0.9)
		shadow.size = Vector2(W + 60, H + 60)
		shadow.position = -shadow.size / 2 + Vector2(40, 40)
		holder.add_child(shadow)
		var border := ColorRect.new()
		border.color = PAL.white
		border.size = Vector2(W + 60, H + 60)
		border.position = -border.size / 2
		holder.add_child(border)
	var vp := _video(e.clip)
	holder.add_child(vp)
	root.add_child(holder)
	if style == "full":
		for r in [Rect2(0, 0, W, 18), Rect2(0, H - 18, W, 18), Rect2(0, 0, 18, H), Rect2(W - 18, 0, 18, H)]:
			var b := ColorRect.new()
			b.color = col
			b.position = r.position
			b.size = r.size
			root.add_child(b)
	var sticker: Node2D = null
	var sticker_home := Vector2.ZERO
	if e.title != "":
		sticker = _sticker(e.title.to_upper(), 80, col)
		var sw: float = sticker.get_child(0).size.x
		if style == "card_left": sticker_home = Vector2(70 + sw / 2, 140)
		elif style == "card_right": sticker_home = Vector2(W - 70 - sw / 2, H - 140)
		else: sticker_home = Vector2(80 + sw / 2, H - 130)
		sticker.rotation = -0.06 if style != "card_right" else 0.05
		root.add_child(sticker)
	# Tagline: a second, white sticker that drops in under the title.
	var tag: Node2D = null
	var tag_home := Vector2.ZERO
	if e.get("tagline", "") != "":
		tag = _sticker(e.tagline, 58, PAL.white)
		tag_home = sticker_home + Vector2(-sticker.get_child(0).size.x / 2 + tag.get_child(0).size.x / 2 + 30, -118)
		tag.rotation = 0.03
		tag.scale = Vector2.ZERO
		tag.position = tag_home
		root.add_child(tag)
	flash = maxf(flash, 0.35 if style != "rapid" else 0.5)
	if style == "rapid": split_boost = 8.0
	var upd := func(lf: int) -> void:
		if lf == 0: vp.play()  # Only once the player is inside the tree.
		var punch := lerpf(1.09, 1.0, ease_out(lf / 8.0))
		holder.scale = Vector2.ONE * base * punch
		holder.rotation = tilt
		if bgr: _bg_t(bgr, lf)
		if sticker:
			var x := sticker_home.x
			var from := -700.0 if sticker_home.x < W / 2 else W + 700.0
			sticker.position = Vector2(lerpf(from, x, back_out((lf - 2) / 8.0)) if lf >= 2 else from, sticker_home.y)
		if tag:
			tag.scale = Vector2.ONE * slam(lf, 12, 6, 1.8)
	return {"node": root, "update": upd}


## Per-game title card: the game's cover art spins in on a starburst with
## its name slammed beside it. `flip` mirrors the layout game to game.
func _ev_gamecard(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var c: String = e.color
	var burst := _bg(1, PAL[c], PAL[PAIR[c]], 24.0)
	var left := int(e.flip) == 0
	burst.material.set_shader_parameter("center", Vector2(0.3 if left else 0.7, 0.5))
	root.add_child(burst)
	var dots := _bg(2, Color(0, 0, 0, 0), Color(PAL.ink, 0.15))
	root.add_child(dots)
	var cover := Node2D.new()
	cover.position = Vector2(560 if left else W - 560, H / 2)
	var sh := ColorRect.new()
	sh.color = Color(PAL.ink, 0.9)
	sh.size = Vector2(620, 620)
	sh.position = -sh.size / 2 + Vector2(26, 26)
	cover.add_child(sh)
	var wb := ColorRect.new()
	wb.color = PAL.white
	wb.size = Vector2(620, 620)
	wb.position = -wb.size / 2
	cover.add_child(wb)
	cover.add_child(_sprite(covers[e.game], Vector2.ZERO, 580))
	root.add_child(cover)
	var badge: Node2D = null
	if e.get("new", false):
		badge = _sticker("NEW!", 110, PAL.yellow, PAL.ink, "italic")
		badge.position = cover.position + Vector2(250, -270)
		badge.scale = Vector2.ZERO
		root.add_child(badge)
	var words: PackedStringArray = e.title.to_upper().split(" ")
	# Two lines max: split long names roughly in half.
	var lines: Array = [e.title.to_upper()]
	if words.size() > 1 and e.title.length() > 10:
		var mid := int(ceil(words.size() / 2.0))
		lines = [" ".join(words.slice(0, mid)), " ".join(words.slice(mid))]
	var name_nodes: Array = []
	var longest := 0
	for l in lines: longest = maxi(longest, l.length())
	var size := clampi(int(1500.0 / maxf(longest, 5)), 110, 200)
	for i in lines.size():
		var t := _text(lines[i], size, PAL.white, "italic")
		t.position = Vector2(W - 560 if left else 560, H / 2 + (i - (lines.size() - 1) / 2.0) * size * 1.05)
		t.scale = Vector2.ZERO
		root.add_child(t)
		name_nodes.append(t)
	shake = 14.0
	flash = 0.3
	var spin := 1.0 if left else -1.0
	var upd := func(lf: int) -> void:
		_bg_t(burst, lf * 2)
		_bg_t(dots, lf)
		var k := back_out(lf / 9.0)
		cover.scale = Vector2.ONE * maxf(k, 0.0) * 0.95
		cover.rotation = spin * (lerpf(-PI, 0.0, ease_out(lf / 9.0)) - 0.06)
		for i in name_nodes.size():
			name_nodes[i].scale = Vector2.ONE * slam(lf, 4 + i * 3, 6, 2.2)
			name_nodes[i].rotation = -0.04
		if badge:
			badge.scale = Vector2.ONE * slam(lf, 8, 5, 2.4) * (1.0 + 0.06 * sin(lf * 0.9))
			badge.rotation = 0.22 + sin(lf * 0.5) * 0.08
			if lf == 8:
				shake = 14.0
				flash = 0.25
	return {"node": root, "update": upd}


func _ev_stickers(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var bgr := _bg(4, PAL.purple, PAL.pink)
	root.add_child(bgr)
	var spots := [Vector2(560, 300), Vector2(1380, 430), Vector2(700, 690), Vector2(1350, 830)]
	var rots := [-0.12, 0.09, -0.05, 0.11]
	var cols := [PAL.yellow, PAL.cyan, PAL.lime, PAL.orange]
	var nodes: Array = []
	for i in e.words.size():
		var s := _sticker(e.words[i], 150, cols[i % 4])
		s.position = spots[i % 4]
		s.rotation = rots[i % 4]
		s.scale = Vector2.ZERO
		root.add_child(s)
		nodes.append(s)
	shake = 18.0
	var upd := func(lf: int) -> void:
		_bg_t(bgr, lf)
		for i in nodes.size():
			var at: int = i * bf
			nodes[i].scale = Vector2.ONE * slam(lf, at, 5, 2.0)
			if lf == at and i > 0:
				shake = 18.0
				flash = 0.3
	return {"node": root, "update": upd}


func _ev_launcher(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var holder := Node2D.new()
	holder.position = Vector2(W / 2, H / 2)
	var vp := _video(e.clip)
	holder.add_child(vp)
	root.add_child(holder)
	var banner := _sticker(e.text, 84, PAL.yellow)
	banner.position = Vector2(W / 2, 120)
	banner.rotation = -0.03
	root.add_child(banner)
	flash = 0.4
	var upd := func(lf: int) -> void:
		if lf == 0: vp.play()
		holder.scale = Vector2.ONE * lerpf(1.0, 1.08, lf / float(int(e.beats) * bf))
		banner.scale = Vector2.ONE * slam(lf, 4, 6, 2.0)
	return {"node": root, "update": upd}


func _ev_grid(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var bgr := _bg(2, PAL.pink, Color("ff7ab8"))
	bgr.material.set_shader_parameter("dot_scale", 34.0)
	root.add_child(bgr)
	var games: Array = SECTION_ORDER.duplicate()
	var mystery := 9  # empty "?" slots still filling in: the box keeps growing
	var cells := games.size() + mystery
	var rows := 4
	var cols := int(ceil(cells / float(rows)))
	var tile := minf(1740.0 / cols - 22.0, 200.0)
	var gap := 22.0
	var grid := Node2D.new()
	grid.position = Vector2(W / 2, 625)
	root.add_child(grid)
	var tiles: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 31
	for i in cells:
		var cx := (i % cols - (cols - 1) / 2.0) * (tile + gap)
		var cy := (i / cols - (rows - 1) / 2.0) * (tile + gap)
		var t := Node2D.new()
		t.position = Vector2(cx, cy)
		t.rotation = r.randf_range(-0.07, 0.07)
		var border := ColorRect.new()
		border.color = PAL.white
		border.size = Vector2(tile + 12, tile + 12)
		border.position = -border.size / 2 + Vector2(8, 8)
		border.color = Color(PAL.ink, 0.9)
		t.add_child(border)
		var white := ColorRect.new()
		white.color = PAL.white
		white.size = Vector2(tile + 12, tile + 12)
		white.position = -white.size / 2
		t.add_child(white)
		if i < games.size():
			var s := _sprite(covers[games[i]], Vector2.ZERO, tile)
			t.add_child(s)
			if games[i] in NEW_GAMES:
				var nb := _sticker("NEW", int(tile * 0.17), PAL.yellow)
				nb.position = Vector2(tile * 0.32, -tile * 0.42)
				nb.rotation = 0.2
				t.add_child(nb)
		else:
			var q := ColorRect.new()
			q.color = PAL.ink
			q.size = Vector2(tile, tile)
			q.position = -q.size / 2
			t.add_child(q)
			var qt := _text("?", int(tile * 0.7), PAL.yellow)
			t.add_child(qt)
		t.scale = Vector2.ZERO
		grid.add_child(t)
		tiles.append(t)
	var banner := _text(e.text, 104, PAL.yellow, "italic")
	banner.position = Vector2(W / 2, 120)
	banner.rotation = -0.03
	root.add_child(banner)
	var frames := int(e.beats) * bf
	var upd := func(lf: int) -> void:
		_bg_t(bgr, lf)
		for i in tiles.size():
			# Covers pop in fast; the "?" slots keep arriving one by one after.
			var at := int(i * 1.1) if i < games.size() else int(games.size() * 1.1) + (i - games.size()) * 9
			tiles[i].scale = Vector2.ONE * (0.0 if lf < at else back_out((lf - at) / 7.0))
			if i >= games.size() and lf > at + 7:
				tiles[i].rotation = sin(lf * 0.5 + i) * 0.1
				tiles[i].scale *= 1.0 + 0.05 * sin(lf * 0.8 + i)
		grid.scale = Vector2.ONE * lerpf(1.05, 0.98, ease_out(lf / float(frames)))
		banner.scale = Vector2.ONE * slam(lf, 2, 6, 2.2)
	return {"node": root, "update": upd}


func _ev_end(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var paper := _paper()
	root.add_child(paper)
	var burst := _bg(1, Color(1, 1, 1, 0.0), Color(PAL.yellow, 0.35), 22.0)
	burst.material.set_shader_parameter("center", Vector2(0.5, 0.36))
	root.add_child(burst)
	var conf := _confetti(9, Vector2(W / 2, 380))
	root.add_child(conf)
	var logo := _sprite(logo_final, Vector2(W / 2, 380), 1250)
	var base := logo.scale
	root.add_child(logo)
	var pill := _sticker(e.text, 120, PAL.ink, PAL.yellow)
	pill.position = Vector2(W / 2, 770)
	pill.rotation = -0.03
	root.add_child(pill)
	var s1 := _sticker("NEW GAMES KEEP COMING!", 54, PAL.pink, PAL.white)
	s1.position = Vector2(470, 640)
	s1.rotation = -0.18
	root.add_child(s1)
	var s2 := _sticker("SOLO • CO-OP • VERSUS", 52, PAL.cyan)
	s2.position = Vector2(1150, 975)
	s2.rotation = 0.08
	root.add_child(s2)
	# Scan-to-store QR: kept square-on and crisp so phones can read it.
	var qr := Node2D.new()
	qr.position = Vector2(W - 240, 830)
	var qr_card := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAL.white
	sb.border_color = PAL.ink
	sb.set_border_width_all(8)
	sb.set_corner_radius_all(18)
	sb.shadow_color = Color(PAL.ink, 0.9)
	sb.shadow_offset = Vector2(10, 10)
	qr_card.add_theme_stylebox_override("panel", sb)
	qr_card.size = Vector2(300, 300)
	qr_card.position = -qr_card.size / 2
	qr.add_child(qr_card)
	var qr_tex := ImageTexture.create_from_image(Image.load_from_file("res://assets/steam_qr.png"))
	var qr_img := _sprite(qr_tex, Vector2.ZERO, 268)
	qr_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	qr.add_child(qr_img)
	var qr_tag := _sticker("SCAN ME!", 40, PAL.pink, PAL.white)
	qr_tag.position = Vector2(-40, -175)
	qr_tag.rotation = -0.1
	qr.add_child(qr_tag)
	qr.scale = Vector2.ZERO
	root.add_child(qr)
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.size = Vector2(W, H)
	root.add_child(fade)
	flash = 1.0
	shake = 30.0
	var frames := int(e.beats) * bf + TAIL_FRAMES
	var upd := func(lf: int) -> void:
		paper.texture = papers[(lf / 4) % papers.size()]
		_bg_t(burst, lf * 0.5)
		conf.lf = lf
		conf.queue_redraw()
		logo.scale = base * slam(lf, 0, 9, 1.8) * (1.0 + 0.01 * sin(lf * 0.4))
		pill.scale = Vector2.ONE * slam(lf, 2 * bf, 6, 2.2)
		if lf == 2 * bf: shake = 16.0
		s1.scale = Vector2.ONE * slam(lf, 3 * bf, 6, 2.0)
		s2.scale = Vector2.ONE * slam(lf, 4 * bf, 6, 2.0)
		qr.scale = Vector2.ONE * slam(lf, 5 * bf, 7, 1.8)
		fade.color.a = clampf(float(lf - (frames - 30)) / 26.0, 0.0, 1.0)
	return {"node": root, "update": upd}


# ------------------------------------------------------------------ drawables
class Confetti extends Node2D:
	var seed_ := 1
	var origin := Vector2.ZERO
	var lf := 0
	var cols: Array = []

	func _draw() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = seed_
		var t := lf / 30.0
		for i in 120:
			var ang := r.randf_range(-PI, 0.0) + r.randf_range(-0.4, 0.4)
			var spd := r.randf_range(500.0, 1500.0)
			var v := Vector2(cos(ang), sin(ang)) * spd
			var p := origin + v * t + Vector2(0, 900.0) * t * t * 0.5
			var c: Color = cols[i % cols.size()]
			var rot := r.randf_range(-6.0, 6.0) * t + r.randf()
			var sz := Vector2(r.randf_range(14, 26), r.randf_range(8, 14))
			draw_set_transform(p, rot, Vector2.ONE)
			draw_rect(Rect2(-sz / 2, sz), c)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class Wipe extends Node2D:
	## Checkerboard block wipe centred on section boundaries.
	var owner_tl: Node
	var frame := 0
	var boundaries: Array = []

	func _draw() -> void:
		for b in boundaries:
			var d: int = frame - int(b.f)
			if d < -5 or d > 4: continue
			var cell := 160.0
			for gx in 13:
				for gy in 7:
					var delay := (gx + gy) * 0.35
					var k := 0.0
					if d < 0: k = clampf((d + 5 - delay * 0.3) / 4.0, 0.0, 1.0)
					else: k = clampf(1.0 - (d - delay * 0.25) / 4.0, 0.0, 1.0)
					if (gx + gy) % 2 == 1: k *= 0.85
					var s := cell * k
					var c := Vector2(gx * cell + cell / 2, gy * cell + cell / 2)
					draw_rect(Rect2(c - Vector2(s, s) / 2, Vector2(s, s)), Color("1b1030") if (gx + gy) % 2 == 0 else b.color)
