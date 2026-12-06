extends Node2D
## Cambell's Oddity Box trailer, @NAME@ cut (@STYLE@ music).
##
## STARTER PICTURE: plain, working placeholders for every event in edl.json
## (open, logo, slam, card, game, rapid, launcher, grid, end) so the cut
## renders end to end, in sync with its song, before it has a look of its own.
## Replace each _ev_* with this cut's style; keep the frame loop.
##
## Reads edl.json (built by build_edl.py) and, one rendered frame at a time,
## builds each event's graphics when it starts and frees them when it ends.
## Everything is counted in frames, so a --write-movie render at 30 fps is
## frame-exact and lines up with the beat grid the music was written on.
## A clip that hasn't been cut yet shows as a labelled placeholder.

const W := 1920.0
const H := 1080.0
const TAIL_FRAMES := 45

const PAL := {
	"pink": Color("ff2e88"), "yellow": Color("ffd23f"), "cyan": Color("2ec4f1"),
	"purple": Color("7b2ff7"), "lime": Color("8ae234"), "orange": Color("ff7a1a"),
	"ink": Color("15121f"), "white": Color("ffffff"),
}

var edl: Dictionary
var bf := 15
var frame := 0
var total_frames := 0
var events: Array = []
var active := {}
var fonts := {}
var logo_final: Texture2D
var box_logo: Texture2D
var qr: Texture2D
var covers := {}


func _ready() -> void:
	edl = JSON.parse_string(FileAccess.get_file_as_string("res://edl.json"))
	bf = int(edl.beat_frames)
	events = edl.events
	total_frames = int(edl.total_beats) * bf + TAIL_FRAMES
	if OS.has_environment("TRAILER_FROM"):
		frame = int(OS.get_environment("TRAILER_FROM"))
	if OS.has_environment("TRAILER_FRAMES"):
		total_frames = frame + int(OS.get_environment("TRAILER_FRAMES"))
	var font_files := {"black": "NotoSans-Black.ttf", "italic": "NotoSans-BlackItalic.ttf", "cond": "NotoSans-ExtraCondensedBlack.ttf"}
	for k in font_files:
		var f := FontFile.new()
		f.load_dynamic_font("res://assets/fonts/" + font_files[k])
		fonts[k] = f
	logo_final = _img("res://assets/logos/Oddity Box Logo Final.webp")
	box_logo = _img("res://assets/box_logo.png")
	qr = _img("res://assets/steam_qr.png")
	for fn in DirAccess.get_files_at("res://assets/covers"):
		if fn.ends_with(".png"):
			covers[fn.get_basename()] = _img("res://assets/covers/" + fn)


func _img(path: String) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(path))


func _process(_delta: float) -> void:
	for i in events.size():
		var e: Dictionary = events[i]
		var s := int(e.start) * bf
		var en := s + int(e.beats) * bf
		if i == events.size() - 1: en += TAIL_FRAMES
		if frame >= s and frame < en and not active.has(i):
			var built: Dictionary = _build(e)
			add_child(built.node)
			active[i] = built
		if frame >= en and active.has(i):
			active[i].node.queue_free()
			active.erase(i)
	for i in active:
		active[i].update.call(frame - int(events[i].start) * bf)
	frame += 1
	if frame >= total_frames:
		get_tree().quit()


func _build(e: Dictionary) -> Dictionary:
	match e.kind:
		"open": return _ev_open(e)
		"logo": return _ev_logo(e)
		"slam": return _ev_slam(e)
		"card": return _ev_card(e)
		"game": return _ev_game(e)
		"rapid": return _ev_rapid(e)
		"launcher": return _ev_launcher(e)
		"grid": return _ev_grid(e)
		"end": return _ev_end(e)
	return {"node": Node2D.new(), "update": func(_lf): pass}


# ------------------------------------------------------------------ helpers
func _rect(col: Color, pos := Vector2.ZERO, size := Vector2(W, H)) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = pos
	r.size = size
	return r


## Centred text on a Node2D pivot.
func _text(t: String, size: int, col: Color, font := "black", outline := 0) -> Node2D:
	var n := Node2D.new()
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", fonts[font])
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", PAL.ink)
	# Measure with the font: a Label outside the tree reports no size yet.
	var f: Font = fonts[font]
	l.size = Vector2(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + outline, f.get_height(size))
	l.position = -l.size / 2
	n.add_child(l)
	return n


func _sprite(tex: Texture2D, pos: Vector2, width: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	s.scale = Vector2.ONE * width / tex.get_width()
	return s


## The clip full frame, or a labelled placeholder if it hasn't been cut yet.
func _video(clip: String) -> Control:
	var path := "res://clips/%s.ogv" % clip
	if not FileAccess.file_exists(path):
		var ph := _rect(PAL.ink)
		var l := Label.new()
		l.text = "clip: " + clip
		l.add_theme_font_override("font", fonts.cond)
		l.add_theme_font_size_override("font_size", 48)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
		l.position = Vector2(60, 40)
		ph.add_child(l)
		return ph
	var vp := VideoStreamPlayer.new()
	var st := VideoStreamTheora.new()
	st.file = path
	vp.stream = st
	vp.expand = true
	vp.size = Vector2(W, H)
	vp.volume_db = -80.0
	return vp


func _play(v: Control) -> void:
	if v is VideoStreamPlayer: v.play()


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


## Scale for a word that slams in from `from` to 1 over `dur` frames.
static func slam(lf: int, dur := 6, from := 2.0) -> float:
	return lerpf(from, 1.0, ease_out(lf / float(dur)))


# ------------------------------------------------------------------ events
func _ev_open(e: Dictionary) -> Dictionary:
	# A quick flash through many logo variants, then it settles on the official
	# logo and the question (shared/formats.py: the long cut always opens this way).
	var root := Node2D.new()
	root.add_child(_rect(PAL.ink))
	var names: Array = e.flash.logos
	var per := maxi(1, int(round(float(e.flash.each_s) * 30.0)))
	var flash_frames: int = per * (names.size() - 1)
	var sprites: Array = []
	for n in names:
		var sp := _sprite(_img("res://assets/logos/%s.webp" % n), Vector2(W / 2, H / 2 - 60), 1300)
		sp.visible = false
		root.add_child(sp)
		sprites.append(sp)
	var final_sp: Sprite2D = sprites[sprites.size() - 1]
	var base: Vector2 = final_sp.scale
	var q := _text(e.text, 96, PAL.white, "italic")
	q.position = Vector2(W / 2, H - 170)
	root.add_child(q)
	var upd := func(lf: int) -> void:
		var idx := mini(lf / per, names.size() - 1)
		for i in sprites.size():
			sprites[i].visible = i == idx
		var settled := maxi(0, lf - flash_frames)
		var pulse := maxf(0.0, 1.0 - float(settled % bf) / 6.0)
		final_sp.scale = base * (1.0 + 0.05 * pulse)
		q.visible = lf >= flash_frames
		q.modulate.a = clampf(settled / 10.0, 0.0, 1.0)
	return {"node": root, "update": upd}


func _ev_logo(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	root.add_child(_rect(PAL.purple))
	var logo := _sprite(logo_final, Vector2(W / 2, H / 2), 1300)
	var base := logo.scale
	root.add_child(logo)
	var upd := func(lf: int) -> void:
		logo.scale = base * slam(lf, 8, 1.6) * (1.0 + lf * 0.0008)
	return {"node": root, "update": upd}


func _ev_slam(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	root.add_child(_rect(PAL[e.color]))
	var words: Array = []
	for i in e.words.size():
		var w := _text(e.words[i], 190, PAL.white, "black", 18)
		w.position = Vector2(W / 2, H / 2 + (i - (e.words.size() - 1) / 2.0) * 210)
		root.add_child(w)
		words.append(w)
	var half := int(e.beats) * bf / 2
	var upd := func(lf: int) -> void:
		for i in words.size():
			var at := i * half / 2
			words[i].visible = lf >= at
			words[i].scale = Vector2.ONE * slam(lf - at)
	return {"node": root, "update": upd}


func _ev_card(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	root.add_child(_rect(PAL[e.color]))
	var w := _text(e.text, 230, PAL.white, "italic", 22)
	w.position = Vector2(W / 2, H / 2)
	root.add_child(w)
	var upd := func(lf: int) -> void:
		w.scale = Vector2.ONE * slam(lf, 6, 2.4)
	return {"node": root, "update": upd}


func _ev_game(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var v := _video(e.clip)
	root.add_child(v)
	root.add_child(_rect(Color(PAL.ink, 0.75), Vector2(0, H - 220), Vector2(W, 220)))
	root.add_child(_rect(PAL[e.color], Vector2(0, H - 226), Vector2(W, 6)))
	var title := _text(e.title.to_upper(), 92, PAL.white, "black")
	title.position = Vector2(80 + title.get_child(0).size.x / 2, H - 150)
	root.add_child(title)
	var tag := _text(e.tagline, 50, PAL[e.color], "cond")
	tag.position = Vector2(84 + tag.get_child(0).size.x / 2, H - 62)
	root.add_child(tag)
	if e.get("new", false):
		var nb := _text("NEW!", 70, PAL.ink, "black")
		nb.add_child(_rect(PAL.yellow, Vector2(-110, -55), Vector2(220, 110)))
		nb.move_child(nb.get_child(1), 0)
		nb.position = Vector2(W - 170, 130)
		nb.rotation = 0.12
		root.add_child(nb)
	var upd := func(lf: int) -> void:
		if lf == 0: _play(v)
		title.modulate.a = clampf(lf / 6.0, 0.0, 1.0)
		tag.modulate.a = clampf((lf - 6) / 6.0, 0.0, 1.0)
	return {"node": root, "update": upd}


func _ev_rapid(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var v := _video(e.clip)
	root.add_child(v)
	var t := _text(e.title.to_upper(), 64, PAL.white, "black", 12)
	t.position = Vector2(60 + t.get_child(0).size.x / 2, 80)
	root.add_child(t)
	var upd := func(lf: int) -> void:
		if lf == 0: _play(v)
	return {"node": root, "update": upd}


func _ev_launcher(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	var v := _video(e.clip)
	root.add_child(v)
	var banner := _text(e.text, 90, PAL.white, "black", 16)
	banner.position = Vector2(W / 2, 120)
	root.add_child(banner)
	var upd := func(lf: int) -> void:
		if lf == 0: _play(v)
		banner.scale = Vector2.ONE * slam(lf - 4)
	return {"node": root, "update": upd}


func _ev_grid(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	root.add_child(_rect(PAL.ink))
	var names: Array = covers.keys()
	names.sort()
	var cols := 9
	var tile := 170.0
	var gap := 18.0
	var tiles: Array = []
	for i in names.size():
		var p := Vector2((i % cols - (cols - 1) / 2.0) * (tile + gap) + W / 2,
			(i / cols - 1.0) * (tile + gap) + 640)
		var s := _sprite(covers[names[i]], p, tile)
		s.visible = false
		root.add_child(s)
		tiles.append(s)
	var banner := _text(e.text, 100, PAL.yellow, "italic")
	banner.position = Vector2(W / 2, 150)
	root.add_child(banner)
	var upd := func(lf: int) -> void:
		for i in tiles.size():
			tiles[i].visible = lf >= i
		banner.scale = Vector2.ONE * slam(lf)
	return {"node": root, "update": upd}


func _ev_end(e: Dictionary) -> Dictionary:
	# The long cut always finishes on the official logo AND the QR together for
	# at least 4 s (shared/formats.py), with the store line, a strip of covers
	# and "more on the way". Nothing may cover the logo or QR here.
	var root := Node2D.new()
	root.add_child(_rect(PAL.ink))
	var logo := _sprite(logo_final, Vector2(W / 2 - 260, 330), 1000)
	var base := logo.scale
	root.add_child(logo)
	var pill := _text(e.text, 120, PAL.yellow, "black")
	pill.position = Vector2(W / 2 - 260, 600)
	root.add_child(pill)
	var more := _text("MORE ODDITIES ON THE WAY!", 56, PAL.white, "italic")
	more.position = Vector2(W / 2 - 260, 730)
	root.add_child(more)
	var code := _sprite(qr, Vector2(W - 330, 400), 380)
	root.add_child(code)
	var strip := Node2D.new()
	root.add_child(strip)
	var keys: Array = covers.keys()
	keys.sort()
	var n := mini(keys.size(), 10)
	for i in n:
		var c := _sprite(covers[keys[i * keys.size() / n]], Vector2(110 + i * 190, H - 130), 170)
		strip.add_child(c)
	var qr_in := int(float(e.logo_qr_from_s) * 30.0)
	var upd := func(lf: int) -> void:
		logo.scale = base * slam(lf, 10, 1.4)
		pill.scale = Vector2.ONE * slam(lf - bf, 6, 2.0)
		pill.visible = lf >= bf
		more.visible = lf >= 2 * bf
		code.visible = lf >= qr_in
		strip.position.y = lerpf(220.0, 0.0, clampf((lf - bf) / 12.0, 0.0, 1.0))
	return {"node": root, "update": upd}
