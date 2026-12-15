class_name Kit extends Node2D
## Paper-and-felt drawing kit shared by both trailer layouts. Everything is immediate mode and a pure
## function of time, so any frame range can be rendered on its own.

const FPS := 60.0
const BPM := 128.0
const BEAT := 60.0 / BPM

const INK := Color("2a1a14")
const CREAM := Color("fff4dc")
const RED := Color("e8333c")
const ORANGE := Color("ff8a1f")
const YELLOW := Color("ffcb2b")
const GREEN := Color("36b357")
const BLUE := Color("2b78e4")
const PURPLE := Color("9049d0")
const PINK := Color("ff5fa2")
const TEAL := Color("12b3a8")
const FELTS := [RED, BLUE, GREEN, ORANGE, PURPLE, TEAL, PINK]
const CARD := Color("c4925a")
const CARD_DARK := Color("8a5f38")

var W := 1920.0
var H := 1080.0
var tall := false
var now := 0.0 # seconds on the trailer clock

var papers: Array[Texture2D] = []
var display_font: Font
var body_font: FontVariation
var covers := {}
var logo: Texture2D
var qr: Texture2D
var sticker_pack: Texture2D
var official_paper: Texture2D
var manifest := {}
var _clip_cache := {} # path -> [ImageTexture, last_used]
var _free_tex: Array[ImageTexture] = []
var _used := 0
var cur_view := Vector3(0.5, 0.5, 1.0) # focus x, focus y, extra zoom of the clip last fetched


func load_assets() -> void:
	for i in range(1, 13):
		papers.append(load("res://assets/paper/Paper_%04d.png" % i))
	official_paper = load("res://assets/brand/Background.png")
	display_font = load("res://assets/fonts/Bungee-Regular.ttf")
	body_font = FontVariation.new()
	body_font.base_font = load("res://assets/fonts/Fredoka-Variable.ttf")
	body_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	for f in DirAccess.get_files_at("res://assets/covers"):
		if f.ends_with(".png"):
			covers[f.get_basename()] = load("res://assets/covers/" + f)
	logo = load("res://assets/logo/logo.png")
	qr = load("res://assets/qr.png")
	sticker_pack = load("res://assets/brand/sticker_pack.png")
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://frames/manifest.json"))


# ------------------------------------------------------------------ easing / math
static func clamp01(x: float) -> float:
	return clampf(x, 0.0, 1.0)

static func ease_out(x: float, p := 3.0) -> float:
	return 1.0 - pow(1.0 - clamp01(x), p)

static func ease_in(x: float, p := 3.0) -> float:
	return pow(clamp01(x), p)

static func back(x: float, s := 2.2) -> float:
	x = clamp01(x) - 1.0
	return x * x * ((s + 1.0) * x + s) + 1.0

static func elastic(x: float) -> float:
	x = clamp01(x)
	if x <= 0.0 or x >= 1.0:
		return x
	return pow(2.0, -9.0 * x) * sin((x * 8.0 - 0.75) * TAU / 3.0) + 1.0

static func rnd(seed_value: int) -> float:
	return fposmod(sin(float(seed_value) * 12.9898 + 4.1414) * 43758.5453, 1.0)


func xf(center: Vector2, rot := 0.0, scl := Vector2.ONE) -> void:
	draw_set_transform_matrix(_base * Transform2D(rot, scl, 0.0, center))

var _base := Transform2D.IDENTITY

func reset_xf() -> void:
	draw_set_transform_matrix(_base)


# ------------------------------------------------------------------ shapes
## Rectangle (centred on origin) with hand-torn edges.
func jagged_rect(size: Vector2, seed_value: int, rough := 6.0, step := 46.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var h := size / 2.0
	var corners := [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]
	var k := 0
	for c in 4:
		var a: Vector2 = corners[c]
		var b: Vector2 = corners[(c + 1) % 4]
		var n := maxi(1, int(a.distance_to(b) / step))
		var normal := (b - a).normalized().orthogonal()
		for i in n:
			var p := a.lerp(b, float(i) / n)
			pts.append(p + normal * (rnd(seed_value + k) - 0.5) * 2.0 * rough)
			k += 1
	return pts

func rounded_rect(size: Vector2, radius: float, seg := 6) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var h := size / 2.0
	radius = minf(radius, minf(h.x, h.y))
	var centers := [Vector2(h.x - radius, -h.y + radius), Vector2(h.x - radius, h.y - radius),
		Vector2(-h.x + radius, h.y - radius), Vector2(-h.x + radius, -h.y + radius)]
	for c in 4:
		for i in seg + 1:
			var ang := -PI / 2.0 + c * PI / 2.0 + (PI / 2.0) * i / seg
			pts.append(centers[c] + Vector2(cos(ang), sin(ang)) * radius)
	return pts

func poly(points: PackedVector2Array, color: Color) -> void:
	if points.size() >= 3:
		draw_colored_polygon(points, color)

func tex_poly(points: PackedVector2Array, color: Color, uvs: PackedVector2Array, tex: Texture2D) -> void:
	draw_colored_polygon(points, color, uvs, tex)

func offset_points(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = points[i] + by
	return out

## Paper-textured polygon tinted with `color`. The sheet swaps at 8 fps like stop-motion.
func paper_poly(points: PackedVector2Array, color: Color, seed_value := 0, tile := 1100.0) -> void:
	var tex: Texture2D = papers[(int(now * 8.0) * 5 + seed_value) % papers.size()]
	var uvs := PackedVector2Array()
	uvs.resize(points.size())
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	var span := maxf(maxf(hi.x - lo.x, hi.y - lo.y), tile)
	for i in points.size():
		uvs[i] = (points[i] - lo) / span
	draw_colored_polygon(points, color, uvs, tex)

## Dashed thread line round a closed shape.
func stitches(points: PackedVector2Array, color: Color, width := 3.0, dash := 16.0, gap := 11.0, march := 0.0) -> void:
	var carry := fposmod(march, dash + gap)
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var length := a.distance_to(b)
		if length < 0.01:
			continue
		var dir := (b - a) / length
		var d := -carry
		while d < length:
			var s := maxf(d, 0.0)
			var e := minf(d + dash, length)
			if e > s:
				draw_line(a + dir * s, a + dir * e, color, width, true)
			d += dash + gap
		carry = fposmod(length - (d - (dash + gap)), dash + gap)

func button(center: Vector2, r: float, color: Color, rot := 0.0, alpha := 1.0) -> void:
	draw_circle(center + Vector2(r * 0.16, r * 0.22), r, Color(0, 0, 0, 0.22 * alpha))
	draw_circle(center, r, Color(color.darkened(0.25), alpha))
	draw_circle(center, r * 0.82, Color(color, alpha))
	draw_arc(center, r * 0.58, 0, TAU, 24, Color(color.darkened(0.3), alpha), r * 0.09, true)
	for i in 4:
		var p := center + Vector2.from_angle(rot + PI / 4.0 + i * PI / 2.0) * r * 0.27
		draw_circle(p, r * 0.11, Color(INK, alpha))
	draw_line(center + Vector2.from_angle(rot + PI / 4.0) * r * 0.27, center + Vector2.from_angle(rot + PI * 1.25) * r * 0.27, Color(CREAM, alpha), r * 0.07, true)

func star(center: Vector2, r: float, color: Color, rot := 0.0, points := 5, inner := 0.45) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var rr := r if i % 2 == 0 else r * inner
		pts.append(center + Vector2.from_angle(rot - PI / 2.0 + i * PI / points) * rr)
	poly(pts, color)


# ------------------------------------------------------------------ text
func text_size(font: Font, text: String, px: int) -> Vector2:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)

## Text centred on the current transform origin.
func text_c(font: Font, text: String, px: int, color: Color, outline := 0, outline_color := INK, offset := Vector2.ZERO) -> void:
	var sz := text_size(font, text, px)
	var pos := offset + Vector2(-sz.x / 2.0, (font.get_ascent(px) - font.get_descent(px)) / 2.0)
	if outline > 0:
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, outline_color)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

## A stitched cardboard label with felt face. `p` = entrance progress 0..1.
func label(center: Vector2, text: String, px: int, felt: Color, p := 1.0, rot := 0.0, seed_value := 3, max_w := 0.0) -> void:
	if p <= 0.0:
		return
	var font: Font = body_font
	var sz := text_size(font, text, px)
	var box := Vector2(sz.x + px * 1.5, px * 1.75)
	var fit := 1.0
	if max_w > 0.0 and box.x > max_w:
		fit = max_w / box.x
	var s := back(p, 2.6) * fit
	xf(center, rot, Vector2(s, s))
	var backing := jagged_rect(box + Vector2(26, 24), seed_value, 6.0, 38.0)
	poly(offset_points(backing, Vector2(8, 12)), Color(0, 0, 0, 0.28))
	paper_poly(backing, CARD, seed_value)
	var face := rounded_rect(box, px * 0.45)
	paper_poly(face, felt, seed_value + 3, 700.0)
	stitches(rounded_rect(box - Vector2(18, 18), px * 0.38), Color(CREAM, 0.95), maxf(2.5, px * 0.05), px * 0.24, px * 0.17, now * 24.0)
	var light := felt.get_luminance() > 0.62
	text_c(font, text, px, INK if light else CREAM, 0 if light else int(px * 0.16), felt.darkened(0.55))
	reset_xf()

## Big patchwork headline: every letter is its own stitched felt patch, matching the logo.
## `age` = seconds since the word started; `out` 0..1 flings the letters away.
func patch_word(center: Vector2, text: String, size_px: float, age: float, seed_value := 0, max_w := 0.0, per_letter := 0.055, out := 0.0) -> void:
	if age < 0.0:
		return
	var widths: Array[float] = []
	var total := 0.0
	for ch in text:
		var wd := size_px * 0.45 if ch == " " else maxf(size_px * 0.56, text_size(display_font, ch, int(size_px)).x + size_px * 0.20)
		widths.append(wd)
		total += wd * 0.99
	var fit := 1.0
	if max_w > 0.0 and total > max_w:
		fit = max_w / total
	var x := -total * fit / 2.0
	var n := 0
	for i in text.length():
		var ch := text[i]
		var wd := widths[i] * fit
		var cx := x + wd / 2.0
		x += wd * 0.99
		if ch == " ":
			continue
		var t := (age - n * per_letter) / 0.34
		n += 1
		if t <= 0.0:
			continue
		var h := size_px * fit
		var felt: Color = FELTS[(n * 3 + seed_value) % FELTS.size()]
		if n % 7 == 4:
			felt = YELLOW
		var e := elastic(t)
		var wob := sin(now * 3.0 + n * 1.7) * 0.025
		var rot := (rnd(seed_value * 31 + i) - 0.5) * 0.16 + wob + (1.0 - clamp01(t * 1.6)) * (rnd(i + 5) - 0.5) * 2.2
		var drop := (1.0 - ease_out(t * 1.8)) * -h * 1.2
		var bob := sin(now * 4.0 + n * 0.9) * h * 0.018
		var fly := Vector2((rnd(i + 11) - 0.5) * 900.0, -500.0 - rnd(i + 23) * 500.0) * ease_in(out, 2.0)
		var s := (0.35 + 0.65 * e) * (1.0 - out * 0.3)
		xf(center + Vector2(cx, drop + bob) + fly, rot + out * (rnd(i) - 0.5) * 4.0, Vector2(s, s))
		var patch := Vector2(wd * 1.0, h * 1.22)
		var backing := jagged_rect(patch + Vector2(h * 0.10, h * 0.10), seed_value + i * 13, h * 0.028, h * 0.18)
		poly(offset_points(backing, Vector2(h * 0.07, h * 0.10)), Color(0, 0, 0, 0.30))
		paper_poly(backing, CARD, i)
		var face := rounded_rect(patch - Vector2(h * 0.06, h * 0.06), h * 0.2)
		paper_poly(face, felt, i + 4, 500.0)
		stitches(rounded_rect(patch - Vector2(h * 0.17, h * 0.17), h * 0.15), Color(CREAM, 0.95), maxf(2.0, h * 0.022), h * 0.09, h * 0.065, now * 20.0)
		text_c(display_font, ch, int(h * 0.82), CREAM, int(h * 0.13), INK)
		reset_xf()


# ------------------------------------------------------------------ logo
func logo_size(width: float) -> Vector2:
	return Vector2(width, width * logo.get_height() / logo.get_width())

func draw_logo(center: Vector2, width: float, scl := 1.0, rot := 0.0, shadow := true) -> void:
	var sz := logo_size(width)
	xf(center, rot, Vector2(scl, scl))
	if shadow:
		draw_texture_rect(logo, Rect2(-sz / 2.0 + Vector2(0, width * 0.018), sz), false, Color(0, 0, 0, 0.35))
	draw_texture_rect(logo, Rect2(-sz / 2.0, sz), false)
	reset_xf()

# ------------------------------------------------------------------ particles
func burst(center: Vector2, age: float, seed_value: int, count := 40, radius := 600.0, size_px := 16.0) -> void:
	if age < 0.0 or age > 1.3:
		return
	for i in count:
		var s := seed_value * 101 + i
		var ang := rnd(s) * TAU
		var dist := radius * (0.35 + 0.65 * rnd(s + 1)) * ease_out(age / 0.7, 3.0)
		var p := center + Vector2.from_angle(ang) * dist + Vector2(0, 520.0 * age * age * (radius / 600.0))
		var a := clamp01((1.1 - age) / 0.45)
		var col: Color = [RED, BLUE, GREEN, ORANGE, PURPLE, YELLOW, PINK, TEAL, CREAM][i % 9]
		var r := size_px * (0.5 + rnd(s + 2))
		match i % 4:
			0: star(p, r * 1.3, Color(col, a), age * 8.0 + i)
			1: button(p, r, col, age * 6.0, a)
			_:
				xf(p, age * 10.0 * (rnd(s + 3) - 0.5) + i, Vector2(1.0, absf(cos(age * 9.0 + i)) + 0.15))
				draw_rect(Rect2(-r, -r * 0.55, r * 2.0, r * 1.1), Color(col, a))
				reset_xf()


# ------------------------------------------------------------------ backgrounds
func background(color: Color, seed_value := 0, rays := true) -> void:
	var full := PackedVector2Array([Vector2(-80, -80), Vector2(W + 80, -80), Vector2(W + 80, H + 80), Vector2(-80, H + 80)])
	paper_poly(full, color, seed_value, maxf(W, H) * 0.75)
	var c := Vector2(W / 2.0, H / 2.0)
	if rays:
		var n := 14
		for i in n:
			var a := now * 0.12 + i * TAU / n
			var far := maxf(W, H)
			poly(PackedVector2Array([c, c + Vector2.from_angle(a) * far, c + Vector2.from_angle(a + TAU / n * 0.5) * far]), Color(1, 1, 1, 0.13))
	for i in 26:
		var s := seed_value * 7 + i
		var p := Vector2(rnd(s) * (W + 200.0) - 100.0, fposmod(rnd(s + 1) * (H + 200.0) - now * (25.0 + 55.0 * rnd(s + 2)), H + 200.0) - 100.0)
		var r := 12.0 + 30.0 * rnd(s + 3)
		var col: Color = [RED, BLUE, GREEN, ORANGE, PURPLE, YELLOW, PINK, TEAL][(i + seed_value) % 8]
		if col.is_equal_approx(color):
			col = CREAM
		match i % 3:
			0: button(p, r, col, now * (rnd(s + 4) - 0.5) * 2.0)
			1: star(p, r * 1.4, CREAM, now * (rnd(s + 5) - 0.5) * 2.5)
			2:
				xf(p, now * (rnd(s + 6) - 0.5) + i)
				stitches(rounded_rect(Vector2(r * 3.0, r * 1.2), r * 0.6), Color(CREAM, 0.9), 4.0, 12.0, 9.0)
				reset_xf()


# ------------------------------------------------------------------ video
func clip_info(game: String, idx: int) -> Dictionary:
	var list: Array = manifest.get(game, [])
	if list.is_empty():
		return {}
	return list[idx % list.size()]

## Texture of `game` clip `idx`, `age` seconds after the start of its best window.
func clip_frame(game: String, idx: int, age: float, speed := 1.0, lead := 0.0) -> Texture2D:
	var info := clip_info(game, idx)
	if info.is_empty():
		cur_view = Vector3(0.5, 0.5, 1.0)
		return covers.get(game, official_paper)
	cur_view = Vector3(info.get("focus_x", 0.5), info.get("fy", 0.5), info.get("zoom", 1.0))
	var n := int(info.n)
	var f := int(round((float(info.best_in) + lead + age * speed) * FPS))
	# ping-pong past the end rather than freezing
	if f >= n:
		f = maxi(0, n - 2 - (f - n))
	f = clampi(f, 0, n - 1)
	var path := "res://frames/%s/%04d.jpg" % [info.dir, f + 1]
	if _clip_cache.has(path):
		_clip_cache[path][1] = _used
		return _clip_cache[path][0]
	var img := Image.new()
	if img.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return covers.get(game, official_paper)
	var tex: ImageTexture
	if not _free_tex.is_empty():
		tex = _free_tex.pop_back()
		tex.update(img)
	else:
		tex = ImageTexture.create_from_image(img)
	_clip_cache[path] = [tex, _used]
	return tex

## Recycle textures not drawn in the last frame.
func recycle() -> void:
	for path in _clip_cache.keys():
		if _clip_cache[path][1] < _used - 1:
			_free_tex.append(_clip_cache[path][0])
			_clip_cache.erase(path)
	_used += 1

## Map a polygon onto `tex` so the texture covers `rect` (cover-fit), looking at focus point.
func cover_uvs(points: PackedVector2Array, rect: Rect2, tex: Texture2D, focus: Vector2, zoom := 1.0) -> PackedVector2Array:
	var ts := tex.get_size()
	var scl := maxf(rect.size.x / ts.x, rect.size.y / ts.y) * zoom
	var view := rect.size / scl # texels visible
	var top_left := Vector2(
		clampf(focus.x * ts.x - view.x / 2.0, 0.0, ts.x - view.x),
		clampf(focus.y * ts.y - view.y / 2.0, 0.0, ts.y - view.y))
	var uvs := PackedVector2Array()
	uvs.resize(points.size())
	for i in points.size():
		var uv := (top_left + (points[i] - rect.position) / scl) / ts
		uvs[i] = uv.clamp(Vector2.ZERO, Vector2.ONE)
	return uvs

## A framed video card: drop shadow, torn cardboard, cream mount, stitching, clip.
func video_card(center: Vector2, size: Vector2, tex: Texture2D, focus_x: float, rot := 0.0, scl := 1.0, zoom := 1.0, seed_value := 0, frame_color := CARD) -> void:
	xf(center, rot, Vector2(scl, scl))
	var border := maxf(14.0, size.x * 0.018)
	var outer := jagged_rect(size + Vector2.ONE * border * 3.2, seed_value, 7.0, 52.0)
	poly(offset_points(outer, Vector2(14, 22)), Color(0, 0, 0, 0.32))
	paper_poly(outer, frame_color, seed_value)
	var mount := rounded_rect(size + Vector2.ONE * border * 1.2, 26.0)
	poly(mount, CREAM)
	var inner := rounded_rect(size, 20.0)
	var rect := Rect2(-size / 2.0, size)
	tex_poly(inner, Color.WHITE, cover_uvs(inner, rect, tex, Vector2(cur_view.x, cur_view.y), zoom * cur_view.z), tex)
	stitches(rounded_rect(size + Vector2.ONE * border * 2.2, 36.0), Color(CREAM, 0.95), 4.0, 18.0, 12.0, now * 30.0)
	reset_xf()

## Sticker-like cover art tile.
func cover_tile(center: Vector2, side: float, game: String, rot := 0.0, scl := 1.0, seed_value := 0) -> void:
	if scl <= 0.001:
		return
	xf(center, rot, Vector2(scl, scl))
	var outer := jagged_rect(Vector2(side, side) * 1.09, seed_value, side * 0.012, side * 0.12)
	poly(offset_points(outer, Vector2(side * 0.03, side * 0.05)), Color(0, 0, 0, 0.30))
	paper_poly(outer, CARD, seed_value)
	var h := side / 2.0
	if game == "?":
		var q := rounded_rect(Vector2(side, side), side * 0.07)
		paper_poly(q, FELTS[seed_value % FELTS.size()], seed_value, side)
		stitches(rounded_rect(Vector2(side, side) * 0.88, side * 0.06), CREAM, side * 0.014, side * 0.05, side * 0.035, now * 30.0)
		text_c(display_font, "?", int(side * 0.62), CREAM, int(side * 0.09), INK)
	else:
		draw_texture_rect(covers[game], Rect2(-h, -h, side, side), false)
	reset_xf()
