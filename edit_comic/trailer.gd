extends Node2D
## Cambell's Oddity Box trailer, COMIC cut.
##
## Same content as the other cuts, told as a Saturday-morning comic book: a
## cover with a rattling box that goes KA-BOOM, then one comic page per genre
## chapter. Each page slides in showing every game's cover art in its panel,
## the camera zooms panel to panel as each comes alive with gameplay, a
## caption box, an SFX burst and a speech bubble, then pulls back to the whole
## page with every panel playing. A comic-strip montage, the launcher, the
## growing library and a back-cover end card with the QR code close it out.
##
## Reads edl.json (built by build_edl.py) and builds/frees each event's nodes
## frame by frame, so a --write-movie render at 30 fps lines up with the music.

const W := 1920.0
const H := 1080.0
const TAIL_FRAMES := 45

const PAL := {
	"red": Color("e63946"), "yellow": Color("ffd60a"), "blue": Color("1d7fd6"),
	"cyan": Color("22b8e8"), "lime": Color("57c84d"), "purple": Color("9b5de5"),
	"orange": Color("ff8c1a"), "pink": Color("ff4fa3"),
	"ink": Color("141414"), "paper": Color("f7eed6"), "white": Color("ffffff"),
}
const CYCLE := ["red", "yellow", "blue", "lime", "pink", "orange", "cyan", "purple"]
const SECTION_ORDER := ["adorably_undead", "thumperman", "robo_revenge", "shell_storm", "boxer",
	"fatal_fight", "whizzing_lizards", "blockshift_blitz", "crystal_run", "grind_theory",
	"bohr_builder", "fungophage", "cutpoint", "gem_snap", "flickshift", "goalf", "kwizz",
	"laser_sneks", "punt_a_puck", "sticker_shock", "wyrdlands", "below_the_bones", "city_of_heroes",
	"skyline_stack", "cubaria", "cog_dash", "shard_city"]
const NEW_GAMES := ["skyline_stack", "cubaria", "cog_dash", "shard_city"]

# Panel layouts on a 1920x1080 page, clockwise corners from top-left.
const LAYOUT_3 := [
	[Vector2(40, 200), Vector2(790, 200), Vector2(750, 1045), Vector2(40, 1045)],
	[Vector2(820, 200), Vector2(1880, 200), Vector2(1880, 595), Vector2(803, 625)],
	[Vector2(801, 655), Vector2(1880, 625), Vector2(1880, 1045), Vector2(780, 1045)],
]
const LAYOUT_4 := [
	[Vector2(40, 200), Vector2(930, 200), Vector2(915, 610), Vector2(40, 630)],
	[Vector2(960, 200), Vector2(1880, 200), Vector2(1880, 600), Vector2(945, 610)],
	[Vector2(40, 660), Vector2(915, 640), Vector2(900, 1045), Vector2(40, 1045)],
	[Vector2(945, 640), Vector2(1880, 630), Vector2(1880, 1045), Vector2(930, 1045)],
]

var edl: Dictionary
var bf := 20
var frame := 0
var total_frames := 0
var events: Array = []
var active := {}
var content: Node2D
var stage: Node2D
var post: ShaderMaterial
var fonts := {}
var logo_final: Texture2D
var covers := {}
var qr_tex: Texture2D
var rng := RandomNumberGenerator.new()
var flash := 0.0
var shake := 0.0
var groove_start := 0
var groove_end := 0


func _ready() -> void:
	edl = JSON.parse_string(FileAccess.get_file_as_string("res://edl.json"))
	bf = int(edl.beat_frames)
	events = edl.events
	total_frames = int(edl.total_beats) * bf + TAIL_FRAMES
	for e in events:
		if e.kind == "boom": groove_start = int(e.start) * bf
		if e.kind == "end": groove_end = int(e.start) * bf
	rng.seed = 19380601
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
	post.shader = load("res://print.gdshader")
	fx.material = post
	cl.add_child(fx)
	# A preview that starts mid-edit builds the event already running and
	# fast-forwards its state to the current frame.
	for i in events.size():
		var s := int(events[i].start) * bf
		var en := s + int(events[i].beats) * bf
		if s < frame and frame < en:
			var built: Dictionary = _build(events[i])
			content.add_child(built.node)
			active[i] = built
			for f in range(s, frame):
				built.update.call(f - s)


func _load_assets() -> void:
	var base := FontFile.new()
	base.load_dynamic_font("res://fonts/Fredoka-Variable.ttf")
	var ts := TextServerManager.get_primary_interface()
	for k in [["fred", 700, 100], ["fredw", 700, 125]]:
		var v := FontVariation.new()
		v.base_font = base
		v.variation_opentype = {ts.name_to_tag("wght"): k[1], ts.name_to_tag("wdth"): k[2]}
		fonts[k[0]] = v
	for k in [["sfx", "NotoSans-BlackItalic.ttf"], ["tall", "NotoSans-ExtraCondensedBlackItalic.ttf"]]:
		var f := FontFile.new()
		f.load_dynamic_font("res://fonts/" + k[1])
		fonts[k[0]] = f
	for fn in DirAccess.get_files_at("res://assets/logos"):
		if fn.ends_with(".webp") and fn.contains("Final"):
			logo_final = ImageTexture.create_from_image(Image.load_from_file("res://assets/logos/" + fn))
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
	for i in active:
		active[i].update.call(frame - int(events[i].start) * bf)
	var bump := 0.0
	if frame >= groove_start and frame < groove_end:
		bump = 0.008 * maxf(0.0, 1.0 - float((frame - groove_start) % bf) / 6.0)
	stage.scale = Vector2.ONE * (1.0 + bump)
	stage.position = Vector2(W, H) / 2 + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	shake *= 0.8
	post.set_shader_parameter("frame", float(frame))
	post.set_shader_parameter("flash", clampf(flash, 0.0, 1.0))
	flash *= 0.6
	frame += 1
	if frame >= total_frames:
		get_tree().quit()


func _build(e: Dictionary) -> Dictionary:
	match e.kind:
		"cover": return _ev_cover(e)
		"boom": return _ev_boom(e)
		"caption": return _ev_caption(e)
		"page": return _ev_page(e)
		"tbc": return _ev_tbc(e)
		"bursts": return _ev_bursts(e)
		"strip": return _ev_strip(e)
		"launcher": return _ev_launcher(e)
		"grid": return _ev_grid(e)
		"end": return _ev_end(e)
	return {"node": Node2D.new(), "update": func(_lf): pass}


# ------------------------------------------------------------------ helpers
func _bg(mode: int, a: Color, b := Color.BLACK, center := Vector2(0.5, 0.5)) -> ColorRect:
	var r := ColorRect.new()
	r.size = Vector2(W, H)
	var m := ShaderMaterial.new()
	m.shader = load("res://comic.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", b)
	m.set_shader_parameter("center", center)
	r.material = m
	return r


func _bg_t(r: ColorRect, lf: int) -> void:
	(r.material as ShaderMaterial).set_shader_parameter("t", lf / 30.0)


func _label(t: String, font: String, size: int, col: Color, outline := 0, ocol := Color.BLACK) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = fonts[font]
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = outline
	ls.outline_color = ocol
	l.label_settings = ls
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.reset_size()
	return l


## Comic SFX lettering: chunky italic caps, thick ink outline and a 3D
## extrusion stepping down-right. Origin is the text centre.
func _sfx(t: String, size: int, fill: Color, depth := 9) -> Node2D:
	var holder := Node2D.new()
	var step := maxf(1.5, size * 0.012)
	for k in range(depth, 0, -1):
		var e := _label(t, "sfx", size, PAL.ink, int(size * 0.14), PAL.ink)
		e.position = -e.size / 2 + Vector2(k, k) * step
		holder.add_child(e)
	var l := _label(t, "sfx", size, fill, int(size * 0.12), PAL.ink)
	l.position = -l.size / 2
	holder.add_child(l)
	holder.set_meta("w", l.size.x)
	return holder


func _fit(font: String, t: String, size: int, max_w: float) -> int:
	var w: float = fonts[font].get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return size if w <= max_w else int(size * max_w / w)


## Yellow narration caption box with ink border and hard shadow. Origin is
## its top-left corner.
func _caption(t: String, size: int, bg := Color("ffd60a"), fg := Color("141414")) -> Node2D:
	var holder := Node2D.new()
	var l := _label(t, "fred", size, fg)
	var pad := Vector2(size * 0.45, size * 0.18)
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = PAL.ink
	sb.set_border_width_all(6)
	sb.shadow_color = PAL.ink
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(9, 9)
	p.add_theme_stylebox_override("panel", sb)
	p.size = l.size + pad * 2
	l.position = pad
	p.add_child(l)
	holder.add_child(p)
	holder.set_meta("size", p.size)
	return holder


func _sprite(tex: Texture2D, pos: Vector2, width: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	s.scale = Vector2.ONE * (width / tex.get_width())
	return s


func _video(clip: String) -> VideoStreamPlayer:
	var vp := VideoStreamPlayer.new()
	var st := VideoStreamTheora.new()
	st.file = "res://clips/%s.ogv" % clip
	vp.stream = st
	vp.expand = true
	vp.volume_db = -80.0
	return vp


## Size and mask a Control (video or cover art) so it covers `quad` (in its
## parent's space) with the given aspect, cropping anything outside the quad.
func _fill_quad(c: Control, quad: Array, aspect: float) -> void:
	var r := Rect2(quad[0], Vector2.ZERO)
	for p in quad: r = r.expand(p)
	var sz := Vector2(r.size.x, r.size.x / aspect)
	if sz.y < r.size.y: sz = Vector2(r.size.y * aspect, r.size.y)
	c.size = sz
	c.position = r.get_center() - sz / 2
	var m := ShaderMaterial.new()
	m.shader = load("res://quad.gdshader")
	for i in 4:
		m.set_shader_parameter("p%d" % i, ((quad[i] as Vector2) - c.position) / sz)
	c.material = m


func _ink_outline(points: Array, width := 10.0) -> Line2D:
	var l := Line2D.new()
	l.points = PackedVector2Array(points)
	l.closed = true
	l.width = width
	l.default_color = PAL.ink
	l.joint_mode = Line2D.LINE_JOINT_SHARP
	return l


func _burst(r_out: float, col: Color, spikes := 14, seed_ := 1) -> Starburst:
	var s := Starburst.new()
	s.r_out = r_out
	s.r_in = r_out * 0.72
	s.col = col
	s.spikes = spikes
	s.seed_ = seed_
	return s


static func back_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c1 := 2.2
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3) + c1 * pow(x - 1.0, 2)


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3)


static func ease_inout(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func pop(lf: int, at := 0, dur := 7) -> float:
	if lf < at: return 0.0
	return back_out(float(lf - at) / dur)


static func slam(lf: int, at := 0, dur := 6, from := 2.4) -> float:
	if lf < at: return 0.0
	return lerpf(from, 1.0, back_out(float(lf - at) / dur))


# ------------------------------------------------------------------ cover
func _ev_cover(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var lines := _bg(1, PAL.yellow, Color.BLACK, Vector2(0.5, 0.58))
	root.add_child(lines)
	var box := CardBox.new()
	box.position = Vector2(W / 2, 680)
	root.add_child(box)
	var shout := Node2D.new()
	shout.position = Vector2(W / 2, 210)
	var q := _label(e.text, "fredw", 92, PAL.ink)
	q.position = -q.size / 2
	var sb := _burst(q.size.x / 2 + 150, PAL.white, 26, 3)
	sb.squash = (q.size.y / 2 + 95) / (q.size.x / 2 + 150)
	shout.add_child(sb)
	shout.add_child(q)
	shout.scale = Vector2.ZERO
	root.add_child(shout)
	var badge := Node2D.new()
	badge.position = Vector2(250, 820)
	badge.rotation = -0.2
	badge.add_child(_burst(170, PAL.red, 16, 7))
	var bt := _label("SPECIAL\nEDITION!", "fredw", 46, PAL.white, 10, PAL.ink)
	bt.position = -bt.size / 2
	badge.add_child(bt)
	badge.scale = Vector2.ZERO
	root.add_child(badge)
	var inside := _caption("ALL-NEW ODDITIES INSIDE!", 50)
	var isz: Vector2 = inside.get_meta("size")
	inside.position = Vector2(W - isz.x - 90, 900)
	inside.rotation = 0.03
	root.add_child(inside)
	var upd := func(lf: int) -> void:
		_bg_t(lines, lf)
		var hop := absf(sin(lf * PI / bf)) * 26.0
		box.position = Vector2(W / 2 + sin(lf * 1.7) * 6.0, 680 - hop)
		box.rotation = sin(lf * 0.9) * 0.05
		box.open = 0.0
		box.queue_redraw()
		shout.scale = Vector2.ONE * pop(lf, 8, 8)
		shout.rotation = -0.03 + sin(lf * 0.3) * 0.015
		badge.scale = Vector2.ONE * pop(lf, 24, 7)
		inside.position.x = lerpf(W + 50, W - isz.x - 90, ease_out((lf - 34) / 10.0))
		if lf == 8: shake = 8.0
	return {"node": root, "update": upd}


func _ev_boom(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var lines := _bg(1, PAL.red, PAL.ink, Vector2(0.5, 0.62))
	root.add_child(lines)
	var box := CardBox.new()
	box.position = Vector2(W / 2, 700)
	root.add_child(box)
	var puffs := Puffs.new()
	puffs.origin = Vector2(W / 2, 560)
	root.add_child(puffs)
	var logo := _sprite(logo_final, Vector2(W / 2, 430), 1300)
	var base := logo.scale
	logo.scale = Vector2.ZERO
	root.add_child(logo)
	var boom := _sfx("KA-BOOM!", 260, PAL.yellow, 12)
	boom.position = Vector2(W / 2, 470)
	root.add_child(boom)
	flash = 0.9
	shake = 34.0
	var upd := func(lf: int) -> void:
		_bg_t(lines, lf * 2)
		box.open = ease_out(lf / 8.0)
		box.position.y = lerpf(700.0, 880.0, ease_out((lf - 10) / 16.0))
		box.queue_redraw()
		puffs.lf = lf
		puffs.queue_redraw()
		boom.scale = Vector2.ONE * slam(lf, 0, 6, 2.6) * (1.0 - ease_out((lf - 20) / 8.0))
		boom.rotation = -0.08
		boom.visible = lf < 30
		logo.scale = base * pop(lf, 14, 10) * (1.0 + 0.012 * sin(lf * 0.4))
		logo.position.y = lerpf(560.0, 420.0, ease_out((lf - 14) / 14.0))
		logo.rotation = sin(lf * 0.15) * 0.02
		if lf == 14: shake = 14.0
	return {"node": root, "update": upd}


func _ev_caption(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var c: Color = PAL[e.color]
	var dots := _bg(2, c, c.darkened(0.25))
	root.add_child(dots)
	var big := _sfx(e.words[0], _fit("sfx", e.words[0], 330, 1500), PAL.white, 12)
	big.position = Vector2(W / 2, H / 2 - 90)
	root.add_child(big)
	var cap := _caption(e.words[1], 120, PAL.white if e.color == "yellow" else PAL.yellow)
	var csz: Vector2 = cap.get_meta("size")
	var cap_home := Vector2(W / 2 - csz.x / 2, H / 2 + 150)
	cap.position = cap_home
	cap.rotation = -0.02
	root.add_child(cap)
	shake = 16.0
	var upd := func(lf: int) -> void:
		_bg_t(dots, lf)
		big.scale = Vector2.ONE * slam(lf, 0, 6, 2.4)
		big.rotation = -0.05
		cap.position = cap_home + Vector2(lerpf(-W, 0, ease_out((lf - 8) / 8.0)), 0)
		if lf == 8: shake = 8.0
	return {"node": root, "update": upd}


# ------------------------------------------------------------------ pages
func _ev_page(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var desk := _bg(2, PAL.blue, Color("1565b0"))
	desk.material.set_shader_parameter("dot_scale", 28.0)
	root.add_child(desk)
	var c: Color = PAL[e.color]
	var panels: Array = e.panels
	var n := panels.size()
	var layout: Array = LAYOUT_4 if n == 4 else LAYOUT_3
	var page := Node2D.new()
	root.add_child(page)
	var shadow := ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.45)
	shadow.size = Vector2(W, H)
	shadow.position = Vector2(26, 26)
	page.add_child(shadow)
	var paper := _bg(0, c)
	page.add_child(paper)
	# Chapter title banner across the top of the page.
	var banner := Node2D.new()
	var band := Polygon2D.new()
	band.polygon = PackedVector2Array([Vector2(40, 40), Vector2(1880, 30), Vector2(1880, 165), Vector2(40, 175)])
	band.color = c
	banner.add_child(band)
	banner.add_child(_ink_outline([Vector2(40, 40), Vector2(1880, 30), Vector2(1880, 165), Vector2(40, 175)], 9.0))
	var title := _sfx(e.text, _fit("sfx", e.text, 104, 1500), PAL.white, 7)
	title.position = Vector2(W / 2, 100)
	title.rotation = -0.012
	banner.add_child(title)
	page.add_child(banner)
	var added: Node2D = null
	if e.get("new", false):
		added = Node2D.new()
		added.position = Vector2(1690, 150)
		added.rotation = 0.18
		added.add_child(_burst(130, PAL.yellow, 14, 11))
		var at := _label("JUST\nADDED!", "fredw", 40, PAL.red, 8, PAL.ink)
		at.position = -at.size / 2
		added.add_child(at)
		page.add_child(added)
	var slots: Array = []
	for i in n:
		var quad: Array = layout[i]
		var holder := Node2D.new()
		page.add_child(holder)
		var cov := TextureRect.new()
		cov.texture = covers[panels[i].game]
		cov.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cov.stretch_mode = TextureRect.STRETCH_SCALE
		_fill_quad(cov, quad, 1.0)
		holder.add_child(cov)
		page.add_child(_ink_outline(quad, 11.0))
		var r := Rect2(quad[0], Vector2.ZERO)
		for p in quad: r = r.expand(p)
		slots.append({"quad": quad, "holder": holder, "cover": cov, "rect": r, "a": null, "b": null})
	# Screen-space overlays for each game's moment.
	var overlays: Array = []
	for i in n:
		var p: Dictionary = panels[i]
		var ov := Node2D.new()
		var cap := _caption(str(p.title).to_upper(), 66)
		cap.position = Vector2(70, 60)
		cap.rotation = -0.015
		ov.add_child(cap)
		var csz: Vector2 = cap.get_meta("size")
		var newb: Node2D = null
		if p.get("new", false):
			newb = Node2D.new()
			newb.position = Vector2(70 + csz.x + 90, 95)
			newb.rotation = 0.2
			newb.add_child(_burst(85, PAL.red, 12, 5 + i))
			var nt := _label("NEW!", "fredw", 44, PAL.white, 8, PAL.ink)
			nt.position = -nt.size / 2
			newb.add_child(nt)
			ov.add_child(newb)
		var sfx := Node2D.new()
		sfx.position = Vector2(W - 300, 250)
		sfx.rotation = 0.14
		var sb := _burst(215, PAL[CYCLE[(i + 1) % CYCLE.size()]] if CYCLE[(i + 1) % CYCLE.size()] != e.color else PAL.yellow, 16, 21 + i)
		sfx.add_child(sb)
		var word := _sfx(p.sfx, _fit("sfx", p.sfx, 100, 330), PAL.white, 6)
		sfx.add_child(word)
		ov.add_child(sfx)
		var bubble := Bubble.new()
		var txt := _label(p.tagline, "fred", 52, PAL.ink)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var tw: float = minf(txt.size.x, 700.0)
		txt.custom_minimum_size = Vector2(tw, 0)
		txt.size = Vector2(tw, 0)
		txt.reset_size()
		var right := i % 2 == 0
		bubble.position = Vector2(W - 520 if right else 520, H - 190)
		bubble.rx = txt.size.x / 2 + 70
		bubble.ry = txt.size.y / 2 + 46
		bubble.tail = Vector2(-140 if right else 140, -bubble.ry - 90)
		txt.position = -txt.size / 2
		bubble.add_child(txt)
		ov.add_child(bubble)
		ov.visible = false
		root.add_child(ov)
		overlays.append({"node": ov, "cap": cap, "sfx": sfx, "bubble": bubble, "newb": newb})
	var meanwhile: Node2D = null
	if not e.get("first", false):
		meanwhile = _caption("MEANWHILE...", 54, PAL.white)
		meanwhile.position = Vector2(60, 980)
		meanwhile.rotation = -0.02
		root.add_child(meanwhile)
	var header := int(e.header) * bf
	var per := int(e.per_game) * bf
	var rs := header + n * per
	var overview := Transform2D(0.0, Vector2(0.94, 0.94), 0.0, Vector2(W, H) * 0.03)
	var focus := func(i: int) -> Transform2D:
		var r: Rect2 = slots[i].rect
		var s: float = minf(W / r.size.x, H / r.size.y) * 1.02
		return Transform2D(0.0, Vector2(s, s), 0.0, Vector2(W, H) / 2 - r.get_center() * s)
	var blend := func(a: Transform2D, b: Transform2D, k: float) -> Transform2D:
		return Transform2D(0.0, a.get_scale().lerp(b.get_scale(), k), 0.0, a.origin.lerp(b.origin, k))
	shake = 6.0
	var upd := func(lf: int) -> void:
		_bg_t(desk, lf)
		# Camera.
		var xf: Transform2D = overview
		if lf < header:
			var k := ease_out(lf / 12.0)
			xf = overview
			xf.origin += Vector2((1.0 - k) * W * 1.1, 0)
			page.rotation = (1.0 - k) * 0.08
		else:
			page.rotation = 0.0
			if lf < rs:
				var i := (lf - header) / per
				var gs := header + i * per
				var from: Transform2D = overview if i == 0 else focus.call(i - 1)
				xf = blend.call(from, focus.call(i), ease_inout((lf - gs) / 14.0))
			else:
				xf = blend.call(focus.call(n - 1), overview, ease_inout((lf - rs) / 16.0))
		page.scale = xf.get_scale()
		page.position = xf.origin
		title.scale = Vector2.ONE * slam(lf, 4, 6, 2.0)
		if added: added.scale = Vector2.ONE * pop(lf, 12, 7) * (1.0 + 0.05 * sin(lf * 0.5))
		if meanwhile:
			meanwhile.visible = lf < header + 6
			meanwhile.position.x = lerpf(-700.0, 60.0, ease_out((lf - 2) / 8.0))
		# Panels come alive one by one, then all switch to their second moment.
		for i in n:
			var sl: Dictionary = slots[i]
			var gs := header + i * per
			if lf == gs:
				var vp := _video(panels[i].clip_a)
				_fill_quad(vp, sl.quad, 16.0 / 9.0)
				vp.visible = false
				sl.holder.add_child(vp)
				vp.play()
				sl.a = vp
			if lf == gs + 1 and sl.a:
				sl.a.visible = true
				sl.cover.visible = false
			if lf == rs:
				var vb := _video(panels[i].clip_b)
				_fill_quad(vb, sl.quad, 16.0 / 9.0)
				vb.visible = false
				sl.holder.add_child(vb)
				vb.play()
				sl.b = vb
			if lf == rs + 1 and sl.b:
				sl.b.visible = true
				if sl.a: sl.a.visible = false
			# Overlays.
			var ov: Dictionary = overlays[i]
			var on := lf >= gs + 6 and lf < gs + per
			ov.node.visible = on
			if on:
				var out := 1.0 - ease_out((lf - (gs + per - 6)) / 6.0)
				ov.cap.position = Vector2(70, lerpf(-160.0, 60.0, ease_out((lf - gs - 6) / 8.0)))
				ov.sfx.scale = Vector2.ONE * slam(lf, gs + 10, 6, 2.2) * out
				ov.bubble.scale = Vector2.ONE * pop(lf, gs + 28, 8) * out
				if ov.newb: ov.newb.scale = Vector2.ONE * pop(lf, gs + 18, 7) * out * (1.0 + 0.06 * sin(lf * 0.6))
				if lf == gs + 10: shake = maxf(shake, 9.0)
	return {"node": root, "update": upd}


# ------------------------------------------------------------------ the rest
func _ev_tbc(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var dots := _bg(2, PAL.cyan, Color("0f8fbf"))
	root.add_child(dots)
	var big := _sfx(e.words[0], 300, PAL.yellow, 12)
	big.position = Vector2(W / 2, H / 2 - 150)
	root.add_child(big)
	var small := _sfx(e.words[1], 150, PAL.white, 8)
	small.position = Vector2(W / 2, H / 2 + 100)
	root.add_child(small)
	var tbc := _caption("TO BE CONTINUED...", 58)
	var tsz: Vector2 = tbc.get_meta("size")
	tbc.position = Vector2(W - tsz.x - 80, H - tsz.y - 70)
	root.add_child(tbc)
	shake = 18.0
	var upd := func(lf: int) -> void:
		_bg_t(dots, lf)
		big.scale = Vector2.ONE * slam(lf, 0, 6, 2.4)
		big.rotation = -0.05
		small.scale = Vector2.ONE * slam(lf, 7, 6, 2.0)
		small.rotation = 0.03
		tbc.scale = Vector2.ONE * pop(lf, 16, 7)
	return {"node": root, "update": upd}


func _ev_bursts(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var lines := _bg(1, PAL.white, PAL.ink)
	root.add_child(lines)
	var spots := [Vector2(520, 300), Vector2(1400, 330), Vector2(600, 760), Vector2(1380, 780)]
	var cols := [PAL.red, PAL.blue, PAL.yellow, PAL.lime]
	var nodes: Array = []
	for i in e.words.size():
		var n := Node2D.new()
		n.position = spots[i]
		n.rotation = [-0.14, 0.1, 0.08, -0.1][i]
		n.add_child(_burst(250, cols[i], 16, 40 + i))
		n.add_child(_sfx(e.words[i], _fit("sfx", e.words[i], 120, 380), PAL.white, 7))
		n.scale = Vector2.ZERO
		root.add_child(n)
		nodes.append(n)
	var upd := func(lf: int) -> void:
		_bg_t(lines, lf)
		for i in nodes.size():
			nodes[i].scale = Vector2.ONE * slam(lf, i * bf, 6, 2.0)
			if lf == i * bf: shake = 14.0
	return {"node": root, "update": upd}


func _ev_strip(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var col: Color = PAL[CYCLE[int(e.index) % CYCLE.size()]]
	var dots := _bg(2, col, col.darkened(0.3))
	root.add_child(dots)
	var left := int(e.index) % 2 == 0
	var holder := Node2D.new()
	holder.position = Vector2(W / 2 + (-50 if left else 50), H / 2 + 10)
	holder.rotation = -0.035 if left else 0.035
	var border := ColorRect.new()
	border.color = PAL.white
	border.size = Vector2(W * 0.8 + 36, H * 0.8 + 36)
	border.position = -border.size / 2
	holder.add_child(border)
	var hb := W * 0.4
	var vb := H * 0.4
	# Cover art fills the panel for the one frame before the video decodes.
	var cov := TextureRect.new()
	cov.texture = covers[e.game]
	cov.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cov.stretch_mode = TextureRect.STRETCH_SCALE
	_fill_quad(cov, [Vector2(-hb, -vb), Vector2(hb, -vb), Vector2(hb, vb), Vector2(-hb, vb)], 1.0)
	holder.add_child(cov)
	var vp := _video(e.clip)
	vp.size = Vector2(W, H) * 0.8
	vp.position = -vp.size / 2
	vp.visible = false
	holder.add_child(vp)
	holder.add_child(_ink_outline([Vector2(-hb, -vb), Vector2(hb, -vb), Vector2(hb, vb), Vector2(-hb, vb)], 10.0))
	root.add_child(holder)
	var s := Node2D.new()
	s.position = Vector2(W - 260 if left else 260, 200)
	s.rotation = 0.15 if left else -0.15
	s.add_child(_burst(175, PAL.yellow if col != PAL.yellow else PAL.red, 14, 60 + int(e.index)))
	s.add_child(_sfx(e.sfx, _fit("sfx", e.sfx, 90, 270), PAL.white, 5))
	root.add_child(s)
	var cap := _caption(str(e.title).to_upper(), 46, PAL.white)
	var csz: Vector2 = cap.get_meta("size")
	cap.position = Vector2(150 if left else W - csz.x - 150, H - 150)
	root.add_child(cap)
	var upd := func(lf: int) -> void:
		if lf == 0: vp.play()
		vp.visible = lf >= 1
		_bg_t(dots, lf)
		holder.scale = Vector2.ONE * lerpf(1.08, 1.0, ease_out(lf / 6.0))
		s.scale = Vector2.ONE * slam(lf, 2, 5, 2.0)
		if lf == 0: shake = 8.0
	return {"node": root, "update": upd}


func _ev_launcher(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var stripes := _bg(3, PAL.yellow, Color("ffc300"))
	root.add_child(stripes)
	var holder := Node2D.new()
	holder.position = Vector2(W / 2, H / 2 + 60)
	var sz := Vector2(W, H) * 0.74
	var border := ColorRect.new()
	border.color = PAL.white
	border.size = sz + Vector2(36, 36)
	border.position = -border.size / 2
	holder.add_child(border)
	var dark := ColorRect.new()
	dark.color = PAL.ink
	dark.size = sz
	dark.position = -sz / 2
	holder.add_child(dark)
	var vp := _video(e.clip)
	vp.size = sz
	vp.position = -sz / 2
	vp.visible = false
	holder.add_child(vp)
	holder.add_child(_ink_outline([-sz / 2, Vector2(sz.x / 2, -sz.y / 2), sz / 2, Vector2(-sz.x / 2, sz.y / 2)], 10.0))
	root.add_child(holder)
	var cap := _caption(e.text, 72)
	var csz: Vector2 = cap.get_meta("size")
	cap.position = Vector2(W / 2 - csz.x / 2, 34)
	cap.rotation = -0.012
	root.add_child(cap)
	var upd := func(lf: int) -> void:
		if lf == 0: vp.play()
		vp.visible = lf >= 1
		_bg_t(stripes, lf)
		holder.scale = Vector2.ONE * pop(lf, 0, 9) * lerpf(1.0, 1.04, lf / float(int(e.beats) * bf))
		holder.rotation = -0.02
		cap.scale = Vector2.ONE * pop(lf, 6, 7)
	return {"node": root, "update": upd}


func _ev_grid(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var lines := _bg(1, PAL.yellow, PAL.ink, Vector2(0.5, 0.6))
	root.add_child(lines)
	var games: Array = SECTION_ORDER.duplicate()
	var cells := games.size() + 9
	var cols := 9
	var rows := int(ceil(cells / float(cols)))
	var tile := 168.0
	var gap := 26.0
	var grid := Node2D.new()
	grid.position = Vector2(W / 2, 640)
	root.add_child(grid)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var order: Array = []
	var qi := 0
	for i in cells:
		# Mystery cards sprinkled through the grid, not just at the end.
		if i % 4 == 3 and qi < 9: order.append("?"); qi += 1
		elif games.size() > 0: order.append(games.pop_front())
		else: order.append("?")
	var tiles: Array = []
	for i in order.size():
		var g: String = order[i]
		var t := Node2D.new()
		t.position = Vector2((i % cols - (cols - 1) / 2.0) * (tile + gap), (i / cols - (rows - 1) / 2.0) * (tile + gap))
		t.rotation = r.randf_range(-0.08, 0.08)
		var card := ColorRect.new()
		card.color = PAL.white
		card.size = Vector2(tile + 16, tile + 16)
		card.position = -card.size / 2
		t.add_child(card)
		if g == "?":
			var dark := ColorRect.new()
			dark.color = PAL.ink
			dark.size = Vector2(tile, tile)
			dark.position = -dark.size / 2
			t.add_child(dark)
			var qm := _sfx("?", 130, PAL.yellow, 5)
			qm.set_meta("q", true)
			t.add_child(qm)
		else:
			t.add_child(_sprite(covers[g], Vector2.ZERO, tile))
			if g in NEW_GAMES:
				var nb := Node2D.new()
				nb.position = Vector2(tile * 0.36, -tile * 0.42)
				nb.rotation = 0.25
				nb.add_child(_burst(48, PAL.red, 10, i))
				var nt := _label("NEW!", "fredw", 26, PAL.white, 6, PAL.ink)
				nt.position = -nt.size / 2
				nb.add_child(nt)
				t.add_child(nb)
		t.add_child(_ink_outline([Vector2(-tile / 2 - 8, -tile / 2 - 8), Vector2(tile / 2 + 8, -tile / 2 - 8), Vector2(tile / 2 + 8, tile / 2 + 8), Vector2(-tile / 2 - 8, tile / 2 + 8)], 5.0))
		t.scale = Vector2.ZERO
		grid.add_child(t)
		tiles.append(t)
	var title := _sfx(e.text, _fit("sfx", e.text, 110, 1700), PAL.white, 8)
	title.position = Vector2(W / 2, 110)
	root.add_child(title)
	var upd := func(lf: int) -> void:
		_bg_t(lines, lf)
		for i in tiles.size():
			var at := int(i * 2.6)
			tiles[i].scale = Vector2.ONE * pop(lf, at, 7)
			for ch in tiles[i].get_children():
				if ch.has_meta("q"):
					ch.rotation = sin(lf * 0.3 + i) * 0.15
		title.scale = Vector2.ONE * slam(lf, 2, 6, 2.0)
		title.rotation = -0.02
	return {"node": root, "update": upd}


func _ev_end(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var paper := _bg(0, PAL.red)
	root.add_child(paper)
	var lines := _bg(1, Color(0, 0, 0, 0), PAL.ink, Vector2(0.42, 0.3))
	lines.modulate.a = 0.0
	root.add_child(lines)
	var logo := _sprite(logo_final, Vector2(800, 300), 1150)
	var base := logo.scale
	root.add_child(logo)
	var steam := Node2D.new()
	steam.position = Vector2(800, 690)
	steam.rotation = -0.04
	var sb := _burst(330, PAL.red, 20, 99)
	sb.squash = 0.48
	steam.add_child(sb)
	steam.add_child(_sfx(e.text, 150, PAL.yellow, 9))
	steam.scale = Vector2.ZERO
	root.add_child(steam)
	var keep := _caption("NEW GAMES KEEP COMING!", 58)
	var ksz: Vector2 = keep.get_meta("size")
	keep.position = Vector2(800 - ksz.x / 2, 880)
	keep.rotation = 0.015
	keep.scale = Vector2.ZERO
	root.add_child(keep)
	var modes := _label("SOLO • CO-OP • VERSUS • PARTY", "fredw", 40, PAL.ink)
	modes.position = Vector2(800 - modes.size.x / 2, 1000)
	root.add_child(modes)
	# Back-cover "barcode" box holding the QR: square-on and crisp.
	var qr := Node2D.new()
	qr.position = Vector2(W - 260, 640)
	var card := ColorRect.new()
	card.color = PAL.white
	card.size = Vector2(320, 320)
	card.position = -card.size / 2
	qr.add_child(card)
	qr.add_child(_ink_outline([Vector2(-160, -160), Vector2(160, -160), Vector2(160, 160), Vector2(-160, 160)], 8.0))
	var qi := _sprite(qr_tex, Vector2.ZERO, 280)
	qi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	qr.add_child(qi)
	var bub := Bubble.new()
	bub.position = Vector2(-20, -300)
	bub.rx = 165
	bub.ry = 70
	bub.tail = Vector2(40, 130)
	var bt := _label("SCAN ME!", "fredw", 52, PAL.ink)
	bt.position = -bt.size / 2
	bub.add_child(bt)
	qr.add_child(bub)
	qr.scale = Vector2.ZERO
	root.add_child(qr)
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.size = Vector2(W, H)
	root.add_child(fade)
	flash = 0.7
	shake = 20.0
	var frames := int(e.beats) * bf + TAIL_FRAMES
	var upd := func(lf: int) -> void:
		_bg_t(lines, lf)
		logo.scale = base * pop(lf, 0, 9) * (1.0 + 0.008 * sin(lf * 0.3))
		steam.scale = Vector2.ONE * slam(lf, 2 * bf, 6, 2.2)
		if lf == 2 * bf: shake = 14.0
		keep.scale = Vector2.ONE * pop(lf, 3 * bf, 7)
		qr.scale = Vector2.ONE * pop(lf, 4 * bf, 8)
		bub.scale = Vector2.ONE * pop(lf, 4 * bf + 8, 7)
		fade.color.a = clampf(float(lf - (frames - 30)) / 26.0, 0.0, 1.0)
	return {"node": root, "update": upd}


# ------------------------------------------------------------------ drawables
## Jagged comic starburst with an ink outline.
class Starburst extends Node2D:
	var r_out := 200.0
	var r_in := 150.0
	var spikes := 14
	var col := Color.YELLOW
	var seed_ := 1
	var squash := 1.0

	func _draw() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = seed_
		var pts := PackedVector2Array()
		var aspect := Vector2(1.0, squash)
		for i in spikes * 2:
			var a := TAU * i / (spikes * 2) + r.randf_range(-0.06, 0.06)
			var rad := (r_out * r.randf_range(0.9, 1.08)) if i % 2 == 0 else (r_in * r.randf_range(0.92, 1.05))
			pts.append(Vector2(cos(a), sin(a)) * rad * aspect * Vector2(1.0, 1.0 / maxf(squash, 0.01)) * Vector2(1.0, squash))
		var shadow := PackedVector2Array()
		for p in pts: shadow.append(p + Vector2(12, 12))
		draw_colored_polygon(shadow, Color("141414"))
		draw_colored_polygon(pts, col)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color("141414"), 8.0, true)


## Speech bubble: an ellipse with a pointed tail, white with an ink outline.
class Bubble extends Node2D:
	var rx := 200.0
	var ry := 90.0
	var tail := Vector2(-120, 140)

	func _draw() -> void:
		var ta := atan2(tail.y / ry, tail.x / rx)
		var pts := PackedVector2Array()
		var inserted := false
		var steps := 72
		for i in steps:
			var a := -PI + TAU * i / steps
			if absf(angle_difference(a, ta)) < 0.22:
				if not inserted:
					pts.append(tail)
					inserted = true
				continue
			pts.append(Vector2(cos(a) * rx, sin(a) * ry))
		var shadow := PackedVector2Array()
		for p in pts: shadow.append(p + Vector2(10, 10))
		draw_colored_polygon(shadow, Color("141414"))
		draw_colored_polygon(pts, Color.WHITE)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color("141414"), 7.0, true)


## A cartoon cardboard box; `open` swings the lid flaps out.
class CardBox extends Node2D:
	var open := 0.0

	func _draw() -> void:
		var ink := Color("141414")
		var card := Color("d9a066")
		var dark := Color("b87d45")
		var front := PackedVector2Array([Vector2(-260, -150), Vector2(170, -150), Vector2(170, 210), Vector2(-260, 210)])
		var side := PackedVector2Array([Vector2(170, -150), Vector2(290, -230), Vector2(290, 120), Vector2(170, 210)])
		var top := PackedVector2Array([Vector2(-260, -150), Vector2(-140, -230), Vector2(290, -230), Vector2(170, -150)])
		for poly in [[side, dark], [front, card]]:
			draw_colored_polygon(poly[0], poly[1])
		# Lid: closed top, or two flaps swung out.
		if open < 0.05:
			draw_colored_polygon(top, Color("e8b57e"))
			draw_polyline(_closed(top), ink, 8.0, true)
			draw_rect(Rect2(-70, -232, 70, 84), Color("c9a27a"))
		else:
			var hole := top
			draw_colored_polygon(hole, Color("3a2412"))
			draw_polyline(_closed(hole), ink, 8.0, true)
			var a := open * 2.2
			var l1 := Vector2(-260, -150)
			var l2 := Vector2(-140, -230)
			var lf := PackedVector2Array([l1, l2, l2 + Vector2(-210, -40).rotated(-a), l1 + Vector2(-210, -40).rotated(-a)])
			draw_colored_polygon(lf, Color("e8b57e"))
			draw_polyline(_closed(lf), ink, 8.0, true)
			var r1 := Vector2(170, -150)
			var r2 := Vector2(290, -230)
			var rf := PackedVector2Array([r1, r2, r2 + Vector2(210, -40).rotated(a), r1 + Vector2(210, -40).rotated(a)])
			draw_colored_polygon(rf, Color("e8b57e"))
			draw_polyline(_closed(rf), ink, 8.0, true)
		draw_polyline(_closed(side), ink, 8.0, true)
		draw_polyline(_closed(front), ink, 8.0, true)
		# Big question marks on the front.
		var font := ThemeDB.fallback_font
		draw_string_outline(font, Vector2(-170, 120), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 220, 16, ink)
		draw_string(font, Vector2(-170, 120), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 220, Color("e63946"))
		draw_string_outline(font, Vector2(10, 90), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 150, 14, ink)
		draw_string(font, Vector2(10, 90), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 150, Color("ffd60a"))

	func _closed(p: PackedVector2Array) -> PackedVector2Array:
		var o := p.duplicate()
		o.append(p[0])
		return o


## Cartoon smoke puffs blasting out of the box.
class Puffs extends Node2D:
	var origin := Vector2.ZERO
	var lf := 0

	func _draw() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 4
		var t := lf / 30.0
		for i in 26:
			var ang := r.randf_range(-PI * 0.95, -PI * 0.05)
			var spd := r.randf_range(500.0, 1300.0)
			var p := origin + Vector2(cos(ang), sin(ang)) * spd * (1.0 - exp(-t * 2.6)) / 2.6
			var rad := r.randf_range(50.0, 110.0) * (0.4 + t * 1.2) * clampf(1.6 - t * 1.3, 0.0, 1.0)
			if rad <= 1.0: continue
			draw_circle(p + Vector2(8, 8), rad + 6, Color(0.08, 0.08, 0.08))
			draw_circle(p, rad + 6, Color("141414"))
			draw_circle(p, rad, Color(0.95, 0.95, 0.95) if i % 3 else Color(1.0, 0.85, 0.4))
