extends Node2D
## Cambell's Oddity Box trailer, NEON cut.
##
## Same content as the original cut, presented as an 80s arcade / VHS
## synthwave piece: chrome and neon type over a sunset grid, games sliding in
## on slanted panels before blowing up to full frame, split-screen mosaics at
## the end of each chapter, a fast-forward montage, and a tape finish.
##
## Reads edl.json (built by build_edl.py) and, one rendered frame at a time,
## builds each event's graphics when it starts and frees them when it ends,
## so a --write-movie render at 30 fps is frame-exact with the music.

const W := 1920.0
const H := 1080.0
const TAIL_FRAMES := 45

const PAL := {
	"pink": Color("ff2bd6"), "cyan": Color("22e5ff"), "yellow": Color("ffe14d"),
	"purple": Color("a35bff"), "lime": Color("7dff5a"), "orange": Color("ff8a2b"),
	"ink": Color("07030f"), "white": Color("ffffff"),
}
const CYCLE := ["pink", "cyan", "yellow", "lime", "purple", "orange"]
const SECTION_ORDER := ["adorably_undead", "thumperman", "robo_revenge", "shell_storm", "boxer",
	"fatal_fight", "whizzing_lizards", "blockshift_blitz", "crystal_run", "grind_theory",
	"bohr_builder", "fungophage", "cutpoint", "gem_snap", "flickshift", "goalf", "kwizz",
	"laser_sneks", "punt_a_puck", "sticker_shock", "wyrdlands", "below_the_bones", "city_of_heroes",
	"skyline_stack", "cubaria", "cog_dash", "shard_city"]
const NEW_GAMES := ["skyline_stack", "cubaria", "cog_dash", "shard_city"]

var edl: Dictionary
var bf := 16
var frame := 0
var total_frames := 0
var events: Array = []
var active := {}
var content: Node2D
var stage: Node2D
var post: ShaderMaterial
var fonts := {}
var logo_variants: Array[Texture2D] = []
var logo_final: Texture2D
var covers := {}
var qr_tex: Texture2D
var rng := RandomNumberGenerator.new()
var flash := 0.0
var glitch := 0.0
var shake := 0.0
var track := 0.0
var clean := 0.0
var power_frames: Array = []
var groove_start := 0
var groove_end := 0


func _ready() -> void:
	edl = JSON.parse_string(FileAccess.get_file_as_string("res://edl.json"))
	bf = int(edl.beat_frames)
	events = edl.events
	total_frames = int(edl.total_beats) * bf + TAIL_FRAMES
	for e in events:
		if e.kind == "logo_hold": groove_start = int(e.start) * bf
		if e.kind == "end": groove_end = int(e.start) * bf
		if e.kind in ["card", "logo_hold", "launcher", "end"]: power_frames.append(int(e.start) * bf)
	rng.seed = 19850101
	if OS.has_environment("TRAILER_FROM"):
		frame = int(OS.get_environment("TRAILER_FROM"))
	if OS.has_environment("TRAILER_FRAMES"):
		total_frames = frame + int(OS.get_environment("TRAILER_FRAMES"))
	_load_assets()
	stage = Node2D.new()
	stage.position = Vector2(W, H) / 2
	add_child(stage)
	content = Node2D.new()
	content.position = -Vector2(W, H) / 2
	stage.add_child(content)
	var cl := CanvasLayer.new()
	cl.layer = 10
	add_child(cl)
	var fx := ColorRect.new()
	fx.size = Vector2(W, H)
	post = ShaderMaterial.new()
	post.shader = load("res://vhs.gdshader")
	fx.material = post
	cl.add_child(fx)
	# Starting a preview mid-edit: build whatever event is already running.
	for i in events.size():
		var s := int(events[i].start) * bf
		var en := s + int(events[i].beats) * bf
		if s < frame and frame < en:
			var built: Dictionary = _build(events[i])
			content.add_child(built.node)
			active[i] = built


func _load_assets() -> void:
	var font_files := {"chrome": "NotoSans-CondensedBlackItalic.ttf", "neon": "NotoSans-CondensedSemiBoldItalic.ttf",
		"cond": "NotoSans-ExtraCondensedBlack.ttf", "mono": "NotoSansMono-SemiCondensedExtraBold.ttf"}
	for k in font_files:
		var f := FontFile.new()
		f.load_dynamic_font("res://fonts/" + font_files[k])
		fonts[k] = f
	var files := Array(DirAccess.get_files_at("res://assets/logos"))
	files.sort()
	for fn in files:
		if not fn.ends_with(".webp"): continue
		var tex := ImageTexture.create_from_image(Image.load_from_file("res://assets/logos/" + fn))
		if fn.contains("Final"): logo_final = tex
		else: logo_variants.append(tex)
	for fn in DirAccess.get_files_at("res://assets/covers"):
		if fn.ends_with(".png"):
			covers[fn.get_basename()] = ImageTexture.create_from_image(Image.load_from_file("res://assets/covers/" + fn))
	qr_tex = ImageTexture.create_from_image(Image.load_from_file("res://assets/steam_qr.png"))


func _process(_delta: float) -> void:
	for i in events.size():
		var e: Dictionary = events[i]
		var s := int(e.start) * bf
		var en := s + int(e.beats) * bf
		if i == events.size() - 1: en += TAIL_FRAMES
		if frame == s and not active.has(i):
			var built: Dictionary = _build(e)
			content.add_child(built.node)
			active[i] = built
		if frame >= en and active.has(i):
			active[i].node.queue_free()
			active.erase(i)
	track = 0.0
	for i in active:
		active[i].update.call(frame - int(events[i].start) * bf)
	var bump := 0.0
	if frame >= groove_start and frame < groove_end:
		bump = 0.01 * maxf(0.0, 1.0 - float((frame - groove_start) % bf) / 5.0)
	stage.scale = Vector2.ONE * (1.0 + bump)
	stage.position = Vector2(W, H) / 2 + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	shake *= 0.8
	# CRT power cut into the big section changes: squash to a line, spring back.
	var sq := 0.0
	for p in power_frames:
		var d: int = frame - p
		if d >= -3 and d < 0: sq = maxf(sq, float(d + 4) / 4.0)
		elif d >= 0 and d < 6: sq = maxf(sq, 1.0 - ease_out(d / 6.0))
	post.set_shader_parameter("frame", float(frame))
	post.set_shader_parameter("flash", clampf(flash, 0.0, 1.0))
	post.set_shader_parameter("glitch", clampf(glitch, 0.0, 1.0))
	post.set_shader_parameter("squash", sq)
	post.set_shader_parameter("track", track)
	post.set_shader_parameter("clean", clean)
	flash *= 0.6
	glitch *= 0.72
	frame += 1
	if frame >= total_frames:
		get_tree().quit()


func _build(e: Dictionary) -> Dictionary:
	match e.kind:
		"vhs_box": return _ev_vhs_box(e)
		"box_open": return _ev_box_open(e)
		"logo_hold": return _ev_logo_hold(e)
		"slam": return _ev_slam(e)
		"card": return _ev_card(e)
		"game": return _ev_game(e)
		"mosaic": return _ev_mosaic(e)
		"signs": return _ev_signs(e)
		"ff": return _ev_ff(e)
		"launcher": return _ev_launcher(e)
		"grid": return _ev_grid(e)
		"end": return _ev_end(e)
	return {"node": Node2D.new(), "update": func(_lf): pass}


# ------------------------------------------------------------------ helpers
func _synth(mode: int, col: String, horizon := 0.58) -> ColorRect:
	var r := ColorRect.new()
	r.size = Vector2(W, H)
	var m := ShaderMaterial.new()
	m.shader = load("res://synth.gdshader")
	var c: Color = PAL[col]
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("grid", c)
	m.set_shader_parameter("sky_top", Color("05010f"))
	m.set_shader_parameter("sky_low", Color("2a0838").lerp(c, 0.35))
	m.set_shader_parameter("sun_top", PAL.yellow)
	m.set_shader_parameter("sun_low", PAL.pink if col != "pink" else PAL.orange)
	m.set_shader_parameter("horizon", horizon)
	r.material = m
	return r


func _st(r: ColorRect, key: String, v) -> void:
	(r.material as ShaderMaterial).set_shader_parameter(key, v)


## Neon tube lettering: two soft glow layers under a bright, near-white core.
## Origin is the text centre; meta "w" holds the text width.
func _neon(t: String, size: int, col: Color, font := "neon") -> Node2D:
	var holder := Node2D.new()
	var w := 0.0
	for layer in [[0.34, 0.12], [0.17, 0.30], [0.06, 1.0]]:
		var l := Label.new()
		var ls := LabelSettings.new()
		ls.font = fonts[font]
		ls.font_size = size
		ls.outline_size = int(size * layer[0])
		if layer[1] < 1.0:
			ls.font_color = Color(col, 0.0)
			ls.outline_color = Color(col, layer[1])
		else:
			ls.font_color = col.lerp(PAL.white, 0.72)
			ls.outline_color = col
		l.label_settings = ls
		l.text = t
		l.reset_size()
		l.position = -l.size / 2
		w = l.size.x
		holder.add_child(l)
	holder.set_meta("w", w)
	return holder


## Chrome lettering (see chrome.gdshader). Meta "mat" drives the shine sweep.
func _chrome(t: String, size: int, glow: Color) -> Node2D:
	var holder := Node2D.new()
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = fonts.chrome
	ls.font_size = size
	ls.font_color = Color(1, 1, 1)
	ls.outline_size = int(size * 0.075)
	ls.outline_color = Color(0.02, 0.02, 0.02)
	ls.shadow_size = int(size * 0.16)
	ls.shadow_color = Color(0, 0, 1)
	ls.shadow_offset = Vector2(0, size * 0.05)
	l.label_settings = ls
	l.text = t
	l.reset_size()
	l.position = -l.size / 2
	var m := ShaderMaterial.new()
	m.shader = load("res://chrome.gdshader")
	m.set_shader_parameter("top", size * 0.36)
	m.set_shader_parameter("bottom", size * 1.08)
	m.set_shader_parameter("glow", glow)
	l.material = m
	holder.add_child(l)
	holder.set_meta("mat", m)
	holder.set_meta("w", l.size.x)
	return holder


func _shine(n: Node2D, k: float) -> void:
	var w: float = n.get_meta("w")
	(n.get_meta("mat") as ShaderMaterial).set_shader_parameter("shine", lerpf(-w * 0.4, w * 0.5, clampf(k, 0.0, 1.0)))


func _mono(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = fonts.mono
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = int(size * 0.12)
	ls.outline_color = Color(0, 0, 0, 0.75)
	l.label_settings = ls
	l.text = t
	return l


func _fit(font: String, t: String, size: int, max_w := 1700.0) -> int:
	var w: float = fonts[font].get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if w <= max_w else int(size * max_w / w)


func _sprite(tex: Texture2D, pos: Vector2, width: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	s.scale = Vector2.ONE * (width / tex.get_width())
	return s


## Glowing neon outline along a closed polyline.
func _tube(points: PackedVector2Array, col: Color, width := 5.0) -> Node2D:
	var n := Node2D.new()
	for layer in [[width * 4.5, 0.16], [width * 2.2, 0.35], [width, 1.0]]:
		var l := Line2D.new()
		l.points = points
		l.closed = true
		l.width = layer[0]
		l.default_color = col.lerp(PAL.white, 0.6) if layer[1] >= 1.0 else Color(col, layer[1])
		l.joint_mode = Line2D.LINE_JOINT_SHARP
		n.add_child(l)
	return n


func _set_tube(n: Node2D, points: PackedVector2Array) -> void:
	for l in n.get_children():
		(l as Line2D).points = points


func _para(center: Vector2, size: Vector2, slant: float) -> PackedVector2Array:
	var hx := size.x / 2
	var hy := size.y / 2
	return PackedVector2Array([center + Vector2(-hx + slant, -hy), center + Vector2(hx, -hy),
		center + Vector2(hx - slant, hy), center + Vector2(-hx, hy)])


func _video(clip: String, size := Vector2(W, H)) -> VideoStreamPlayer:
	var vp := VideoStreamPlayer.new()
	var st := VideoStreamTheora.new()
	st.file = "res://clips/%s.ogv" % clip
	vp.stream = st
	vp.expand = true
	vp.size = size
	vp.position = -size / 2
	vp.volume_db = -80.0
	return vp


func _mask(vp: VideoStreamPlayer, rect := Vector4(0, 0, 1, 1), slant := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://mask.gdshader")
	m.set_shader_parameter("rect", rect)
	m.set_shader_parameter("slant", slant)
	vp.material = m
	return m


static func back_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c1 := 2.0
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3) + c1 * pow(x - 1.0, 2)


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3)


static func slam(lf: int, at := 0, dur := 6, from := 2.4) -> float:
	if lf < at: return 0.0
	return lerpf(from, 1.0, back_out(float(lf - at) / dur))


## Neon tube striking: stutters on over ~12 frames, then holds steady.
static func flick(x: int) -> float:
	if x < 0: return 0.0
	var p := [0.9, 0.0, 0.0, 1.0, 0.2, 0.0, 1.0, 1.0, 0.0, 0.6, 1.0, 0.7, 1.0]
	return p[x] if x < p.size() else 1.0


func _timecode(f: int) -> String:
	var s := f / 30
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


func _osd_play(text: String) -> Node2D:
	var n := Node2D.new()
	var l := _mono(text, 52, PAL.white)
	l.position = Vector2(80, 56)
	n.add_child(l)
	return n


# ------------------------------------------------------------------ cold open
func _ev_vhs_box(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var bk := ColorRect.new()
	bk.color = Color("030108")
	bk.size = Vector2(W, H)
	root.add_child(bk)
	var cube := Cube.new()
	cube.center = Vector2(W / 2, 470)
	cube.size = 270.0
	cube.col = PAL.cyan
	root.add_child(cube)
	var osd := _osd_play("PLAY ▶")
	root.add_child(osd)
	var ctr := _mono("", 44, PAL.white)
	ctr.position = Vector2(W - 440, H - 120)
	root.add_child(ctr)
	var full: String = e.text
	var q := _mono(full + "_", 80, PAL.pink)
	q.reset_size()
	q.position = Vector2((W - q.size.x) / 2, 790)
	root.add_child(q)
	var upd := func(lf: int) -> void:
		track = maxf(track, 1.2 * maxf(0.0, 1.0 - lf / 14.0))
		if lf < 10: post.set_shader_parameter("noise_amt", 0.35 * (1.0 - lf / 10.0) + 0.04)
		else: post.set_shader_parameter("noise_amt", 0.04)
		cube.yaw = 0.5 + lf * 0.035
		cube.pitch = 0.42
		cube.progress = clampf((lf - 4) / 22.0, 0.0, 1.0)
		cube.queue_redraw()
		osd.visible = lf > 24 or (lf / 6) % 2 == 0
		ctr.text = "SP  " + _timecode(lf)
		var n := clampi((lf - 22) / 2, 0, full.length())
		var cur := "_" if (lf / 6) % 2 == 0 else " "
		q.text = full.substr(0, n) + cur
	return {"node": root, "update": upd}


func _ev_box_open(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var bk := ColorRect.new()
	bk.color = Color("030108")
	bk.size = Vector2(W, H)
	root.add_child(bk)
	var sky := _synth(0, "pink")
	sky.modulate.a = 0.0
	root.add_child(sky)
	var cube := Cube.new()
	cube.center = Vector2(W / 2, 560)
	cube.size = 270.0
	cube.col = PAL.cyan
	root.add_child(cube)
	var logo := Sprite2D.new()
	logo.position = Vector2(W / 2, 300)
	root.add_child(logo)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var frames := int(e.beats) * bf
	var start_yaw := 0.5 + 4 * bf * 0.035
	var upd := func(lf: int) -> void:
		var k := ease_out(lf / 28.0)
		sky.modulate.a = k
		_st(sky, "t", lf / 30.0)
		_st(sky, "sun_rise", k)
		cube.center = Vector2(W / 2, lerpf(470, 640, ease_out(lf / 20.0)))
		cube.yaw = start_yaw + lf * lerpf(0.035, 0.004, ease_out(lf / 30.0))
		cube.pitch = lerpf(0.42, 0.32, k)
		cube.progress = 1.0
		cube.lid = ease_out((lf - 6) / 16.0) * 1.9
		cube.beam = clampf((lf - 12) / 14.0, 0.0, 1.0)
		cube.queue_redraw()
		if lf >= 16:
			if lf % 3 == 0:
				logo.texture = logo_variants[r.randi() % logo_variants.size()]
			if logo.texture:
				var wv := lerpf(260.0, 1100.0, ease_out((lf - 16) / 46.0))
				logo.scale = Vector2.ONE * (wv / logo.texture.get_width()) * r.randf_range(0.95, 1.05)
				logo.position.y = lerpf(470.0, 330.0, ease_out((lf - 16) / 40.0))
				logo.modulate.a = cube.beam
		if lf > frames - 6:
			flash = maxf(flash, float(lf - (frames - 6)) / 6.0)
		if lf == 14: glitch = 0.6
	return {"node": root, "update": upd}


func _ev_logo_hold(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var sky := _synth(0, "pink")
	root.add_child(sky)
	var logo := _sprite(logo_final, Vector2(W / 2, 360), 1350)
	var base := logo.scale
	root.add_child(logo)
	var tag := _neon("OPEN UP. PLAY ANYTHING.", 64, PAL.cyan)
	tag.position = Vector2(W / 2, 760)
	root.add_child(tag)
	flash = 0.9
	glitch = 1.0
	shake = 20.0
	var upd := func(lf: int) -> void:
		_st(sky, "t", lf / 30.0 + 2.0)
		logo.scale = base * slam(lf, 0, 8, 1.8) * (1.0 + 0.012 * sin(lf * 0.5))
		logo.position.y = 360 + sin(lf * 0.12) * 8.0
		tag.modulate.a = flick(lf - 18)
	return {"node": root, "update": upd}


func _ev_slam(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var c: Color = PAL[e.color]
	var warp := _synth(1, e.color)
	root.add_child(warp)
	var big := _chrome(e.words[0], _fit("chrome", e.words[0], 380, 1500), c)
	big.position = Vector2(W / 2, H / 2 - 120)
	root.add_child(big)
	var small := _neon(e.words[1], _fit("neon", e.words[1], 160, 1500), c)
	small.position = Vector2(W / 2, H / 2 + 230)
	root.add_child(small)
	shake = 18.0
	glitch = 0.8
	flash = 0.3
	var upd := func(lf: int) -> void:
		_st(warp, "t", lf / 30.0)
		big.scale = Vector2.ONE * slam(lf, 0, 6, 2.4)
		big.rotation = -0.03
		_shine(big, (lf - 4) / 18.0)
		small.modulate.a = flick(lf - 7)
		if lf == 7: glitch = 0.5
	return {"node": root, "update": upd}


# ------------------------------------------------------------------ chapters
func _ev_card(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var c: Color = PAL[e.color]
	var sky := _synth(0, e.color)
	root.add_child(sky)
	var word := _chrome(e.text, _fit("chrome", e.text, 290, 1650), c)
	root.add_child(word)
	var bar := Node2D.new()
	bar.position = Vector2(W / 2, H / 2 + 120)
	for layer in [[34.0, 0.25], [14.0, 0.5], [5.0, 1.0]]:
		var r := ColorRect.new()
		r.color = Color(c, layer[1]) if layer[1] < 1.0 else c.lerp(PAL.white, 0.6)
		r.size = Vector2(1500, layer[0])
		r.position = -r.size / 2
		bar.add_child(r)
	root.add_child(bar)
	var sub: Node2D = null
	if e.get("new", false):
		sub = _neon("JUST ADDED", 96, PAL.yellow)
		sub.position = Vector2(W / 2, H / 2 + 250)
		root.add_child(sub)
	glitch = 0.7
	flash = 0.25
	var upd := func(lf: int) -> void:
		_st(sky, "t", lf / 30.0 + 1.0)
		_st(sky, "speed", 2.5)
		word.position = Vector2(W / 2, lerpf(-220.0, H / 2 - 60, back_out(lf / 9.0)))
		_shine(word, (lf - 8) / 16.0)
		bar.scale = Vector2(ease_out((lf - 5) / 9.0), 1.0)
		if sub:
			sub.modulate.a = flick(lf - 10) * (1.0 if lf < 22 or (lf / 4) % 2 == 0 else 0.35)
	return {"node": root, "update": upd}


## One game's spotlight: cover art spins in beside the clip on a slanted
## panel, the name strikes up in neon, then the panel blows up to full frame
## with a lower third that types out the tagline.
func _ev_game(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var c: Color = PAL[e.color]
	var left := int(e.flip) == 0
	var bgr := _synth(2, e.color)
	root.add_child(bgr)
	var holder := Node2D.new()
	var intro_pos := Vector2(1200 if left else 720, 560)
	var intro_scale := 0.6
	var intro_slant := 120.0
	var vp := _video(e.clip)
	var mm := _mask(vp)
	holder.add_child(vp)
	root.add_child(holder)
	var edge := _tube(PackedVector2Array(), c, 5.0)
	root.add_child(edge)
	# Cover art in a neon frame on the other side.
	var cover := Node2D.new()
	var cover_home := Vector2(390 if left else W - 390, 420)
	cover.position = cover_home
	var half := 200.0
	cover.add_child(_tube(PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]), c, 5.0))
	cover.add_child(_sprite(covers[e.game], Vector2.ZERO, 380))
	root.add_child(cover)
	var tsize := mini(_fit("neon", e.title.to_upper(), 112, 640), 112)
	var title := _neon(e.title.to_upper(), tsize, c)
	title.position = cover_home + Vector2(0, 330)
	root.add_child(title)
	var badge: Node2D = null
	if e.get("new", false):
		badge = _neon("NEW!", 96, PAL.yellow, "chrome")
		badge.position = cover_home + Vector2(185, -235)
		badge.rotation = 0.14
		root.add_child(badge)
	# Lower third for the full-frame half.
	var lt := Node2D.new()
	var plate := Polygon2D.new()
	plate.polygon = PackedVector2Array([Vector2(0, H - 250), Vector2(1180, H - 250), Vector2(1110, H - 60), Vector2(0, H - 60)])
	plate.color = Color(0.02, 0.0, 0.06, 0.82)
	lt.add_child(plate)
	lt.add_child(_tube(PackedVector2Array([Vector2(-40, H - 250), Vector2(1180, H - 250), Vector2(1110, H - 60), Vector2(-40, H - 60)]), c, 3.0))
	var lsize := mini(_fit("neon", e.title.to_upper(), 84, 900), 84)
	var lt_title := _neon(e.title.to_upper(), lsize, c)
	lt_title.position = Vector2(80 + float(lt_title.get_meta("w")) / 2, H - 190)
	lt.add_child(lt_title)
	if e.get("new", false):
		var nb := _neon("NEW!", 60, PAL.yellow, "chrome")
		nb.position = Vector2(130 + float(lt_title.get_meta("w")) + 70, H - 196)
		lt.add_child(nb)
	var tagline: String = e.tagline
	var tl := _mono("", 44, PAL.white)
	tl.position = Vector2(84, H - 136)
	lt.add_child(tl)
	lt.position.x = -1300
	root.add_child(lt)
	# Corner brackets once the clip is full frame.
	var brackets := Node2D.new()
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var o: Vector2 = Vector2(W / 2, H / 2) - corner * Vector2(W / 2 - 44, H / 2 - 44)
		var l := Line2D.new()
		l.points = PackedVector2Array([o + Vector2(0, corner.y * 90), o, o + Vector2(corner.x * 90, 0)])
		l.width = 6.0
		l.default_color = c.lerp(PAL.white, 0.4)
		brackets.add_child(l)
	brackets.modulate.a = 0.0
	root.add_child(brackets)
	glitch = maxf(glitch, 0.55)
	flash = maxf(flash, 0.15)
	var spin := 1.0 if left else -1.0
	var upd := func(lf: int) -> void:
		if lf == 0: vp.play()
		vp.visible = lf >= 1  # the player shows grey until its first frame decodes
		_st(bgr, "t", lf / 30.0)
		var p := ease_out((lf - 32) / 10.0)
		var pos := intro_pos.lerp(Vector2(W / 2, H / 2), p)
		var sc := lerpf(intro_scale, 1.0, p)
		var enter := ease_out(lf / 10.0)
		pos.x += (1.0 - enter) * (1400.0 if left else -1400.0)
		holder.position = pos
		holder.scale = Vector2.ONE * sc * lerpf(1.0, 1.04, p * (1.0 - ease_out((lf - 42) / 10.0)))
		var slant_px := intro_slant * (1.0 - p)
		mm.set_shader_parameter("slant", slant_px / (W * sc))
		_set_tube(edge, _para(pos, Vector2(W, H) * sc, slant_px))
		edge.modulate.a = 1.0 - p
		# Cover: a flip-in spin, then a gentle sway; leaves as the clip grows.
		var ang := lerpf(-PI, 0.0, ease_out(lf / 14.0)) * spin
		cover.scale = Vector2(absf(cos(ang)) * (1.0 if lf > 0 else 0.0), 1.0) * back_out(lf / 10.0)
		cover.rotation = sin(lf * 0.08) * 0.03
		cover.position = cover_home + Vector2((-700.0 if left else 700.0) * p, 0)
		cover.modulate.a = 1.0 - p
		title.modulate.a = flick(lf - 6) * (1.0 - p)
		title.position = cover_home + Vector2((-700.0 if left else 700.0) * p, 330)
		if badge:
			badge.modulate.a = flick(lf - 12) * (1.0 - p) * (1.0 if (lf / 5) % 2 == 0 or lf < 20 else 0.4)
			badge.position = cover_home + Vector2(185 + (-700.0 if left else 700.0) * p, -235)
		if lf == 32:
			glitch = 0.9
			flash = 0.2
			shake = 10.0
		lt.position.x = lerpf(-1300.0, 0.0, ease_out((lf - 40) / 9.0))
		var n := clampi((lf - 48), 0, tagline.length())
		var cur := "█" if (lf / 5) % 2 == 0 else " "
		tl.text = tagline.substr(0, n) + (cur if lf >= 46 else "")
		brackets.modulate.a = ease_out((lf - 40) / 8.0)
	return {"node": root, "update": upd}


## The chapter's second moments side by side: three slanted strips, or a
## 2x2 of slanted panels for four.
func _ev_mosaic(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var c: Color = PAL[e.color]
	var bgr := _synth(2, e.color)
	root.add_child(bgr)
	var tiles: Array = e.tiles
	var n := tiles.size()
	var items: Array = []
	var cols := [c]
	for k in CYCLE:
		if PAL[k] != c: cols.append(PAL[k])
	for i in n:
		var t: Dictionary = tiles[i]
		var col: Color = cols[i % cols.size()]
		var vp: VideoStreamPlayer
		var holder := Node2D.new()
		var center: Vector2
		var psize: Vector2
		var slant: float
		if n == 3:
			center = Vector2(W / 2 + (i - 1) * 610, H / 2)
			psize = Vector2(530, 960)
			slant = 130.0
			var vh := 960.0
			var vw := vh * 16.0 / 9.0
			vp = _video(t.clip, Vector2(vw, vh))
			var x0 := (center.x - psize.x / 2 - slant / 2 - (center.x - vw / 2)) / vw
			var x1 := (center.x + psize.x / 2 + slant / 2 - (center.x - vw / 2)) / vw
			_mask(vp, Vector4(x0, 0, x1, 1), slant / vw)
			psize.x += slant
		else:
			center = Vector2(W / 2 + (i % 2 - 0.5) * 920, H / 2 + (i / 2 - 0.5) * 515)
			psize = Vector2(880, 495)
			slant = 50.0
			vp = _video(t.clip, psize)
			_mask(vp, Vector4(0, 0, 1, 1), slant / psize.x)
		holder.add_child(vp)
		holder.add_child(_tube(_para(Vector2.ZERO, psize, slant), col, 4.0))
		var label := _neon(t.title.to_upper(), mini(_fit("neon", t.title.to_upper(), 54, psize.x - slant - 80), 54), col)
		label.position = Vector2(-slant * 0.25, psize.y / 2 - 52)
		holder.add_child(label)
		if t.get("new", false):
			var nb := _neon("NEW!", 50, PAL.yellow, "chrome")
			nb.position = Vector2(psize.x / 2 - 110, -psize.y / 2 + 50)
			holder.add_child(nb)
		holder.position = center
		root.add_child(holder)
		items.append({"node": holder, "vp": vp, "home": center, "label": label})
	glitch = 0.6
	var upd := func(lf: int) -> void:
		_st(bgr, "t", lf / 30.0)
		for i in items.size():
			var it: Dictionary = items[i]
			if lf == 0: it.vp.play()
			it.vp.visible = lf >= 1
			var at := i * 3
			var k := ease_out((lf - at) / 9.0)
			var from: Vector2
			if n == 3: from = Vector2(0, (1300.0 if i % 2 == 0 else -1300.0))
			else: from = Vector2((-1500.0 if i % 2 == 0 else 1500.0), 0)
			it.node.position = it.home + from * (1.0 - k)
			it.label.modulate.a = flick(lf - at - 8)
			if lf == at and i > 0: glitch = maxf(glitch, 0.35)
		root.scale = Vector2.ONE
	return {"node": root, "update": upd}


# ------------------------------------------------------------------ the rest
func _ev_signs(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var bgr := _synth(2, "purple")
	root.add_child(bgr)
	var spots := [Vector2(560, 300), Vector2(1370, 420), Vector2(620, 700), Vector2(1330, 820)]
	var rots := [-0.06, 0.05, 0.04, -0.05]
	var cols := [PAL.pink, PAL.cyan, PAL.yellow, PAL.lime]
	var nodes: Array = []
	for i in e.words.size():
		var s := _neon(e.words[i], 190, cols[i % 4], "chrome")
		s.position = spots[i % 4]
		s.rotation = rots[i % 4]
		s.modulate.a = 0.0
		root.add_child(s)
		nodes.append(s)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var upd := func(lf: int) -> void:
		_st(bgr, "t", lf / 30.0)
		for i in nodes.size():
			var at: int = i * bf
			var a := flick(lf - at)
			if lf - at > 14 and r.randf() < 0.03: a = 0.45
			nodes[i].modulate.a = a
			nodes[i].scale = Vector2.ONE * (1.0 + 0.12 * maxf(0.0, 1.0 - (lf - at) / 6.0) if lf >= at else 1.0)
			if lf == at:
				glitch = maxf(glitch, 0.4)
				shake = 10.0
	return {"node": root, "update": upd}


func _ev_ff(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var bk := ColorRect.new()
	bk.color = Color("030108")
	bk.size = Vector2(W, H)
	root.add_child(bk)
	var holder := Node2D.new()
	holder.position = Vector2(W / 2, H / 2)
	var vp := _video(e.clip)
	holder.add_child(vp)
	root.add_child(holder)
	var osd := _osd_play("▶▶ FF")
	root.add_child(osd)
	var col: Color = PAL[CYCLE[int(e.index) % CYCLE.size()]]
	var name := _mono("> " + str(e.title).to_upper(), 46, col)
	name.position = Vector2(80, H - 130)
	root.add_child(name)
	var ctr := _mono("", 44, PAL.white)
	ctr.position = Vector2(W - 440, H - 120)
	root.add_child(ctr)
	var base_f := frame
	glitch = maxf(glitch, 0.7)
	var upd := func(lf: int) -> void:
		if lf == 0: vp.play()
		vp.visible = lf >= 1  # the player shows grey until its first frame decodes
		track = maxf(track, 1.4)
		holder.scale = Vector2.ONE * lerpf(1.06, 1.0, ease_out(lf / 6.0))
		osd.visible = (lf / 4) % 2 == 0
		ctr.text = "SP  " + _timecode(base_f * 6 + lf * 6)
	return {"node": root, "update": upd}


func _ev_launcher(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var sky := _synth(0, "cyan", 0.72)
	root.add_child(sky)
	var tv := Node2D.new()
	var body := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2a2433")
	sb.border_color = Color("4d4560")
	sb.set_border_width_all(10)
	sb.set_corner_radius_all(56)
	sb.shadow_color = Color(PAL.cyan, 0.35)
	sb.shadow_size = 40
	body.add_theme_stylebox_override("panel", sb)
	body.size = Vector2(1300, 820)
	body.position = -body.size / 2
	tv.add_child(body)
	var screen_size := Vector2(1080, 608)
	var bezel := Panel.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("050308")
	bs.set_corner_radius_all(34)
	bezel.add_theme_stylebox_override("panel", bs)
	bezel.size = screen_size + Vector2(40, 40)
	bezel.position = Vector2(-90, -50) - bezel.size / 2
	tv.add_child(bezel)
	var scr := Node2D.new()
	scr.position = Vector2(-90, -50)
	var vp := _video(e.clip, screen_size)
	scr.add_child(vp)
	tv.add_child(scr)
	for k in 2:
		var knob := Panel.new()
		var ks := StyleBoxFlat.new()
		ks.bg_color = Color("16121c")
		ks.border_color = PAL.pink if k == 0 else PAL.cyan
		ks.set_border_width_all(5)
		ks.set_corner_radius_all(60)
		knob.add_theme_stylebox_override("panel", ks)
		knob.size = Vector2(90, 90)
		knob.position = Vector2(545, -260 + k * 150) - knob.size / 2
		tv.add_child(knob)
	for k in 6:
		var g := ColorRect.new()
		g.color = Color("16121c")
		g.size = Vector2(110, 8)
		g.position = Vector2(490, 40 + k * 26)
		tv.add_child(g)
	var brand := _mono("ODDITY", 34, PAL.yellow)
	brand.position = Vector2(-150, 300)
	tv.add_child(brand)
	root.add_child(tv)
	var title := _neon(e.text, 84, PAL.yellow)
	title.position = Vector2(W / 2, 100)
	root.add_child(title)
	var upd := func(lf: int) -> void:
		if lf == 0: vp.play()
		vp.visible = lf >= 1  # the player shows grey until its first frame decodes
		_st(sky, "t", lf / 30.0)
		tv.position = Vector2(W / 2, lerpf(1500.0, 630.0, back_out(lf / 12.0)))
		tv.scale = Vector2.ONE * lerpf(1.0, 1.05, lf / float(int(e.beats) * bf))
		scr.scale = Vector2(1.0, clampf((lf - 8) / 5.0, 0.01, 1.0))
		title.modulate.a = flick(lf - 10)
	return {"node": root, "update": upd}


func _ev_grid(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var sky := _synth(0, "purple", 0.9)
	root.add_child(sky)
	var order: Array = SECTION_ORDER.duplicate()
	var row_items := [[], []]
	var q := 0
	for i in order.size():
		row_items[i % 2].append(order[i])
		if i % 4 == 3:
			row_items[(i / 4) % 2].append("?")
			q += 1
	row_items[0].append("?")
	row_items[1].append("?")
	var rows: Array = []
	var pitch := 280.0
	var tile := 230.0
	for ri in 2:
		var row := Node2D.new()
		var items: Array = row_items[ri]
		for i in items.size():
			var g: String = items[i]
			var col: Color = PAL[CYCLE[(i + ri * 3) % CYCLE.size()]]
			var t := Node2D.new()
			t.position = Vector2(i * pitch, 0)
			var h := tile / 2 + 8
			t.add_child(_tube(PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]), col, 4.0))
			if g == "?":
				var dark := ColorRect.new()
				dark.color = Color(0.03, 0.0, 0.08)
				dark.size = Vector2(tile, tile)
				dark.position = -dark.size / 2
				t.add_child(dark)
				var qm := _neon("?", 170, col, "chrome")
				qm.set_meta("q", true)
				t.add_child(qm)
			else:
				t.add_child(_sprite(covers[g], Vector2.ZERO, tile))
				if g in NEW_GAMES:
					var nb := _neon("NEW!", 52, PAL.yellow, "chrome")
					nb.position = Vector2(tile * 0.28, -tile * 0.5 - 6)
					nb.rotation = 0.12
					t.add_child(nb)
			row.add_child(t)
		rows.append({"node": row, "len": items.size() * pitch})
		root.add_child(row)
	var title := _chrome(e.text, _fit("chrome", e.text, 150, 1600), PAL.pink)
	title.position = Vector2(W / 2, 150)
	root.add_child(title)
	var frames := int(e.beats) * bf
	var upd := func(lf: int) -> void:
		_st(sky, "t", lf / 30.0)
		var enter := ease_out(lf / 12.0)
		var r0: Dictionary = rows[0]
		var r1: Dictionary = rows[1]
		r0.node.position = Vector2(lerpf(W + 200, 160, enter) - lf * 7.0, 470)
		r1.node.position = Vector2(lerpf(-r1.len - 200, W - r1.len + 120, enter) + lf * 7.0, 780)
		for r in rows:
			for t in r.node.get_children():
				for ch in t.get_children():
					if ch.has_meta("q"):
						ch.modulate.a = 0.55 + 0.45 * absf(sin(lf * 0.21 + t.position.x * 0.01))
		title.scale = Vector2.ONE * slam(lf, 2, 6, 2.0)
		_shine(title, (lf - 8) / 22.0)
	return {"node": root, "update": upd}


func _ev_end(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var sky := _synth(0, "pink", 0.64)
	root.add_child(sky)
	var logo := _sprite(logo_final, Vector2(850, 300), 1080)
	var base := logo.scale
	root.add_child(logo)
	var steam := _chrome(e.text, 170, PAL.cyan)
	steam.position = Vector2(850, 640)
	steam.scale = Vector2.ZERO
	root.add_child(steam)
	var keep := _neon("NEW GAMES KEEP COMING!", 64, PAL.pink)
	keep.position = Vector2(850, 815)
	keep.modulate.a = 0.0
	root.add_child(keep)
	# QR card: square-on, crisp and calm so phones can scan it.
	var qr := Node2D.new()
	qr.position = Vector2(W - 250, 560)
	var card := ColorRect.new()
	card.color = PAL.white
	card.size = Vector2(300, 300)
	card.position = -card.size / 2
	qr.add_child(card)
	var qi := _sprite(qr_tex, Vector2.ZERO, 272)
	qi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	qr.add_child(qi)
	qr.add_child(_tube(PackedVector2Array([Vector2(-166, -166), Vector2(166, -166), Vector2(166, 166), Vector2(-166, 166)]), PAL.cyan, 4.0))
	var scan := _neon("SCAN ME", 58, PAL.yellow)
	scan.position = Vector2(0, -225)
	qr.add_child(scan)
	qr.modulate.a = 0.0
	root.add_child(qr)
	# Ticker along the bottom.
	var bar := ColorRect.new()
	bar.color = Color(0.02, 0.0, 0.06, 0.9)
	bar.size = Vector2(W, 74)
	bar.position = Vector2(0, H - 92)
	root.add_child(bar)
	var line := ColorRect.new()
	line.color = PAL.pink
	line.size = Vector2(W, 4)
	line.position = Vector2(0, H - 92)
	root.add_child(line)
	var unit := "SOLO • CO-OP • VERSUS • PARTY  ■  NEW GAMES KEEP COMING  ■  "
	var ticker := _mono(unit + unit + unit + unit, 40, PAL.yellow)
	ticker.position = Vector2(0, H - 84)
	root.add_child(ticker)
	var unit_w: float = fonts.mono.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.size = Vector2(W, H)
	root.add_child(fade)
	flash = 0.9
	glitch = 0.8
	shake = 16.0
	var frames := int(e.beats) * bf + TAIL_FRAMES
	var upd := func(lf: int) -> void:
		_st(sky, "t", lf / 30.0 + 3.0)
		clean = ease_out(lf / 40.0)
		logo.scale = base * slam(lf, 0, 9, 1.7) * (1.0 + 0.008 * sin(lf * 0.35))
		steam.scale = Vector2.ONE * slam(lf, 2 * bf, 6, 2.0)
		_shine(steam, (lf - 2 * bf - 4) / 20.0)
		if lf == 2 * bf: shake = 12.0
		keep.modulate.a = flick(lf - 3 * bf)
		qr.modulate.a = clampf((lf - 4 * bf) / 6.0, 0.0, 1.0)
		scan.modulate.a = flick(lf - 4 * bf - 4)
		ticker.position.x = -fmod(lf * 3.0, unit_w)
		fade.color.a = clampf(float(lf - (frames - 30)) / 26.0, 0.0, 1.0)
	return {"node": root, "update": upd}


# ------------------------------------------------------------------ drawables
## Neon wireframe box with a hinged lid and a light beam out of the top.
class Cube extends Node2D:
	var center := Vector2.ZERO
	var size := 260.0
	var yaw := 0.0
	var pitch := 0.4
	var progress := 1.0
	var lid := 0.0
	var beam := 0.0
	var col := Color.CYAN

	func _proj(p: Vector3) -> Vector2:
		var c := cos(yaw)
		var s := sin(yaw)
		var x := p.x * c + p.z * s
		var z := -p.x * s + p.z * c
		var cp := cos(pitch)
		var sp := sin(pitch)
		var y2 := p.y * cp - z * sp
		var z2 := p.y * sp + z * cp
		var f := 4.0 / (4.0 + z2)
		return center + Vector2(x, -y2) * size * f

	func _lid_point(p: Vector3) -> Vector3:
		# Rotate the top face about the back hinge (y = 0.5, z = -0.5).
		var d := Vector3(0, p.y - 0.5, p.z + 0.5)
		var a := -lid
		var ny := d.y * cos(a) - d.z * sin(a)
		var nz := d.y * sin(a) + d.z * cos(a)
		return Vector3(p.x, 0.5 + ny, -0.5 + nz)

	func _draw() -> void:
		var b := [Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5)]
		var t := [Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5)]
		var lt: Array = []
		for p in t: lt.append(_lid_point(p))
		if beam > 0.0:
			var rim: Array = []
			for p in t: rim.append(_proj(p))
			var top_c: Vector2 = (rim[0] + rim[1] + rim[2] + rim[3]) / 4.0
			for layer in [[2.6, 0.10], [1.8, 0.16], [1.2, 0.24]]:
				var pts := PackedVector2Array()
				var spread: float = layer[0]
				pts.append(rim[3]); pts.append(rim[2])
				pts.append(top_c + (rim[2] - top_c) * spread + Vector2(0, -900))
				pts.append(top_c + (rim[3] - top_c) * spread + Vector2(0, -900))
				draw_colored_polygon(pts, Color(1.0, 0.92, 0.65, layer[1] * beam))
		var edges := [[b[0], b[1]], [b[1], b[2]], [b[2], b[3]], [b[3], b[0]],
			[b[0], t[0]], [b[1], t[1]], [b[2], t[2]], [b[3], t[3]],
			[lt[0], lt[1]], [lt[1], lt[2]], [lt[2], lt[3]], [lt[3], lt[0]]]
		var shown := progress * edges.size()
		for i in edges.size():
			if i >= shown: break
			var a := _proj(edges[i][0])
			var e := _proj(edges[i][1])
			var part := clampf(shown - i, 0.0, 1.0)
			e = a.lerp(e, part)
			draw_line(a, e, Color(col, 0.14), 26.0)
			draw_line(a, e, Color(col, 0.4), 11.0)
			draw_line(a, e, col.lerp(Color.WHITE, 0.7), 4.0)
