extends Node2D
## The vertical short (1080x1920, for Shorts/Reels/TikTok) of a trailer cut.
##
## Reads short_edl.json (built by shared/short/build_short.py) and builds each
## event frame by frame, like the long cut's trailer.gd, but laid out for a phone.
##
## SAME DESIGN AS THE LONG CUT (shared/formats.py, "ONE DESIGN, TWO LAYOUTS"): each
## _ev_* below mirrors the long cut's event of the same name; only the layout is for
## a phone. When the long cut's look changes, change these to match.
##
## THE RULE (shared/formats.py): the Cambell's Oddity Box logo and the Steam QR
## code are on screen on EVERY frame. They live on the HUD layer, above all the
## content, at a fixed spot clear of the platform UI, and never fade, move or
## get covered. Nothing here may hide them.

const W := 1080.0
const H := 1920.0
const TAIL_FRAMES := 45
const CLIP_Y := 440.0
const CLIP_H := 784.0
const HUD_LAYER := 100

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
var qr: Texture2D
var covers := {}


func _ready() -> void:
	get_window().content_scale_size = Vector2i(int(W), int(H))
	edl = JSON.parse_string(FileAccess.get_file_as_string("res://short_edl.json"))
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
	qr = _img("res://assets/steam_qr.png")
	for fn in DirAccess.get_files_at("res://assets/covers"):
		if fn.ends_with(".png"):
			covers[fn.get_basename()] = _img("res://assets/covers/" + fn)
	# Each event draws its own flat colour background (like the long cut); the HUD is above all.
	add_child(_make_hud())


func _img(path: String) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(path))


## The always-on logo and QR. The logo is drawn straight onto the picture with its own
## transparency: no plate, panel, tint or shadow box behind it. Fixed positions: logo top, QR bottom left, both
## inside the platform-safe area (not in the bottom 250 px or right 140 px).
func _make_hud() -> CanvasLayer:
	var hud := CanvasLayer.new()
	hud.layer = HUD_LAYER
	hud.add_child(_sprite(logo_final, Vector2(W / 2, 275), 940))
	hud.add_child(_rect(PAL.white, Vector2(50, 1390), Vector2(280, 280)))
	var code := _sprite(qr, Vector2(190, 1530), 264)
	code.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud.add_child(code)
	var l1 := _text("SCAN FOR", 62, PAL.white, "cond", 8)
	l1.position = Vector2(645, 1470)
	hud.add_child(l1)
	var l2 := _text("STEAM!", 120, PAL.yellow, "black", 12)
	l2.position = Vector2(645, 1565)
	hud.add_child(l2)
	return hud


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
		"end": return _ev_end(e)
	return {"node": Node2D.new(), "update": func(_lf): pass}


# ------------------------------------------------------------------ helpers
func _rect(col: Color, pos := Vector2.ZERO, size := Vector2(W, H)) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = pos
	r.size = size
	return r


## Centred text on a Node2D pivot, shrunk to fit `max_w` if it is wider.
func _text(t: String, size: int, col: Color, font := "black", outline := 0, max_w := 1000.0) -> Node2D:
	var f: Font = fonts[font]
	while size > 24 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
		size -= 4
	var n := Node2D.new()
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", PAL.ink)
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


## The clip in the phone window, or a labelled placeholder if it isn't cut yet.
func _video(clip: String) -> Control:
	var path := "res://clips/short_%s.ogv" % clip
	if not FileAccess.file_exists(path):
		var ph := _rect(PAL.ink, Vector2(0, CLIP_Y), Vector2(W, CLIP_H))
		var l := Label.new()
		l.text = "clip: " + clip
		l.add_theme_font_override("font", fonts.cond)
		l.add_theme_font_size_override("font_size", 48)
		l.position = Vector2(40, 40)
		ph.add_child(l)
		return ph
	var vp := VideoStreamPlayer.new()
	var st := VideoStreamTheora.new()
	st.file = path
	vp.stream = st
	vp.expand = true
	vp.position = Vector2(0, CLIP_Y)
	vp.size = Vector2(W, CLIP_H)
	vp.volume_db = -80.0
	return vp


func _play(v: Control) -> void:
	if v is VideoStreamPlayer: v.play()


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func slam(lf: int, dur := 6, from := 2.0) -> float:
	return lerpf(from, 1.0, ease_out(lf / float(dur)))


## The clip's frame: a coloured border behind the video window.
func _window(root: Node2D, col: Color) -> void:
	root.add_child(_rect(col, Vector2(0, CLIP_Y - 14), Vector2(W, CLIP_H + 28)))


# ------------------------------------------------------------------ events
# Same design as the long cut (flat colour cards, white slammed words, a dark
# lower third on the clip, a dark end card), re-laid-out for a phone.
func _ev_open(e: Dictionary) -> Dictionary:
	# A quick flash through many logo variants, then it settles on the official
	# logo and the question.
	var root := Node2D.new()
	root.add_child(_rect(PAL.ink))
	var names: Array = e.flash.logos
	var per := maxi(1, int(round(float(e.flash.each_s) * 30.0)))
	var flash_frames: int = per * (names.size() - 1)
	var sprites: Array = []
	for n in names:
		var sp := _sprite(_img("res://assets/logos/%s.webp" % n), Vector2(W / 2, 760), 1000)
		sp.visible = false
		root.add_child(sp)
		sprites.append(sp)
	var final_sp: Sprite2D = sprites[sprites.size() - 1]
	var base: Vector2 = final_sp.scale
	var q := _text(e.text, 96, PAL.white, "italic")
	q.position = Vector2(W / 2, 1010)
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


func _ev_logo(_e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	root.add_child(_rect(PAL.purple))
	var logo := _sprite(logo_final, Vector2(W / 2, 830), 1000)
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
		var w := _text(e.words[i], 190, PAL.white, "black", 18, 960.0)
		w.position = Vector2(W / 2, 830 + (i - (e.words.size() - 1) / 2.0) * 210)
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
	var w := _text(e.text, 230, PAL.white, "italic", 22, 960.0)
	w.position = Vector2(W / 2, 830)
	root.add_child(w)
	var upd := func(lf: int) -> void:
		w.scale = Vector2.ONE * slam(lf, 6, 2.4)
	return {"node": root, "update": upd}


func _ev_game(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	root.add_child(_rect(PAL.ink))
	var v := _video(e.clip)
	root.add_child(v)
	root.add_child(_rect(PAL[e.color], Vector2(0, CLIP_Y + CLIP_H), Vector2(W, 6)))
	var title := _text(e.title.to_upper(), 92, PAL.white, "black", 0, 960.0)
	title.position = Vector2(60 + title.get_child(0).size.x / 2, CLIP_Y + CLIP_H + 70)
	root.add_child(title)
	var tag := _text(e.tagline, 52, PAL[e.color], "cond", 0, 960.0)
	tag.position = Vector2(64 + tag.get_child(0).size.x / 2, CLIP_Y + CLIP_H + 140)
	root.add_child(tag)
	if e.get("new", false):
		var nb := _text("NEW!", 70, PAL.ink, "black")
		nb.add_child(_rect(PAL.yellow, Vector2(-110, -55), Vector2(220, 110)))
		nb.move_child(nb.get_child(1), 0)
		nb.position = Vector2(W - 160, CLIP_Y + 90)
		nb.rotation = 0.12
		root.add_child(nb)
	var upd := func(lf: int) -> void:
		if lf == 0: _play(v)
		title.modulate.a = clampf(lf / 6.0, 0.0, 1.0)
		tag.modulate.a = clampf((lf - 6) / 6.0, 0.0, 1.0)
	return {"node": root, "update": upd}


func _ev_rapid(e: Dictionary) -> Dictionary:
	var root := Node2D.new()
	root.add_child(_rect(PAL.ink))
	var v := _video(e.clip)
	root.add_child(v)
	var t := _text(e.title.to_upper(), 64, PAL.white, "black", 12, 960.0)
	t.position = Vector2(60 + t.get_child(0).size.x / 2, CLIP_Y + 60)
	root.add_child(t)
	var upd := func(lf: int) -> void:
		if lf == 0: _play(v)
	return {"node": root, "update": upd}


func _ev_end(e: Dictionary) -> Dictionary:
	# The logo and QR are already up on the HUD, as in every frame; this adds the
	# store line and the promise of more. Nothing here may cover the HUD.
	var root := Node2D.new()
	root.add_child(_rect(PAL.ink))
	var pill := _text(e.text, 190, PAL.yellow, "black")
	pill.position = Vector2(W / 2, 760)
	root.add_child(pill)
	var m1 := _text("MORE ODDITIES", 90, PAL.white, "italic")
	m1.position = Vector2(W / 2, 960)
	root.add_child(m1)
	var m2 := _text("ON THE WAY!", 90, PAL.white, "italic")
	m2.position = Vector2(W / 2, 1070)
	root.add_child(m2)
	var upd := func(lf: int) -> void:
		pill.scale = Vector2.ONE * slam(lf - bf, 6, 2.0)
		pill.visible = lf >= bf
		m1.visible = lf >= 2 * bf
		m2.visible = lf >= 2 * bf
	return {"node": root, "update": upd}
