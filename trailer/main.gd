extends Kit
## The trailer timeline. One file drives both cuts:
##   -- --mode=long  (1920x1080, 320 beats = 150 s)
##   -- --mode=short (1080x1920,  64 beats =  30 s)
## Options: --from=<frame> --to=<frame> (render a range), --stills=<dir> --at=1.5,20 (save PNGs),
## --notags (hide the game name labels).
## Beat numbers line up with music/compose.py.

const NAMES := {
	"Prismfall": "Prismfall", "AdorablyUndead": "Adorably Undead", "ShardCity": "Shard City",
	"StickerShock": "Sticker Shock", "Swordstress": "Swordstress", "Boxer": "Boxer",
	"KaijuInMyPocket": "Kaiju In My Pocket", "LalaInCloudLand": "Lala in Cloudland", "Digestion": "Digestion",
	"SpudBall": "Spudball", "Irongrave": "Irongrave", "SkyLineStack": "Skyline Stack", "CogDash": "Cog Dash",
	"NuClear": "NuClear", "FatalFight": "Fatal Fight",
}
const ORDER := ["Prismfall", "AdorablyUndead", "ShardCity", "StickerShock", "Swordstress", "Boxer",
	"KaijuInMyPocket", "LalaInCloudLand", "Digestion", "SpudBall", "Irongrave", "SkyLineStack", "CogDash",
	"NuClear", "FatalFight"]

var mode := "long"
var shots: Array = []
var hits: Array = [] # beats with a flash + shake
var wipes := {} # beat -> colour
var frame := 0
var first := 0
var last := 0
var stills_dir := ""
var still_times: Array = []
var show_tags := true
var events_path := ""
var qr_cells: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="): mode = a.trim_prefix("--mode=")
		elif a.begins_with("--from="): first = int(a.trim_prefix("--from="))
		elif a.begins_with("--to="): last = int(a.trim_prefix("--to="))
		elif a.begins_with("--stills="): stills_dir = a.trim_prefix("--stills=")
		elif a.begins_with("--at="):
			for v in a.trim_prefix("--at=").split(","): still_times.append(float(v))
		elif a == "--notags": show_tags = false
		elif a.begins_with("--events="): events_path = a.trim_prefix("--events=")
	tall = mode == "short"
	W = 1080.0 if tall else 1920.0
	H = 1920.0 if tall else 1080.0
	if tall:
		get_window().size = Vector2i(1080, 1920)
		get_window().content_scale_size = Vector2i(1080, 1920)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	load_assets()
	var img := qr.get_image()
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).get_luminance() < 0.5:
				qr_cells.append(Vector2(x, y))
	if tall:
		_timeline_short()
	else:
		_timeline_long()
	if events_path != "": # picture events for the sound-effects mix
		var f := FileAccess.open(events_path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"beat": BEAT, "hits": hits, "wipes": wipes.keys(),
			"shots": shots.map(func(sh): return {"b": sh.b, "n": sh.n, "t": sh.t, "letters": str(sh.get("word", "")).replace(" ", "").length()})}))
		f.close()
		set_process(false)
		get_tree().quit()
		return
	if last <= 0:
		last = int(round((64 if tall else 320) * BEAT * FPS))
	frame = first
	if stills_dir != "":
		set_process(false)
		_stills.call_deferred()


func _stills() -> void:
	DirAccess.make_dir_recursive_absolute(stills_dir)
	for t in still_times:
		now = t
		queue_redraw()
		await RenderingServer.frame_post_draw
		queue_redraw()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%06.2f.png" % [stills_dir, mode, t])
	get_tree().quit()


func _process(_delta: float) -> void:
	now = frame / FPS
	queue_redraw()
	recycle()
	frame += 1
	if frame >= last:
		get_tree().quit()


# ------------------------------------------------------------------ timeline
func s(start: float, length: float, type: String, data := {}) -> void:
	data.merge({"b": start, "n": length, "t": type})
	shots.append(data)

func _timeline_long() -> void:
	s(0, 16, "intro")
	# drop: quick fire
	var opening := ["Prismfall:1", "AdorablyUndead:1", "Boxer:1", "KaijuInMyPocket:1",
		"FatalFight:1", "Swordstress:1", "StickerShock:1", "LalaInCloudLand:1"]
	for i in opening.size():
		s(16 + i * 2, 2, "full", {"c": opening[i], "notag": true})
	# SMASH
	s(32, 4, "title", {"word": "SMASH!", "color": RED, "games": ["Prismfall", "Boxer", "SpudBall"]})
	s(36, 5, "full", {"c": "Prismfall:0"})
	s(41, 5, "card", {"c": "Prismfall:2", "color": PURPLE})
	s(46, 4, "full", {"c": "Boxer:0"})
	s(50, 6, "split", {"c": ["Boxer:2", "Boxer:3"], "color": BLUE})
	s(56, 4, "full", {"c": "SpudBall:0"})
	s(60, 4, "card", {"c": "SpudBall:2@2.0", "color": GREEN})
	# BLAST
	s(64, 4, "title", {"word": "BLAST!", "color": ORANGE, "games": ["AdorablyUndead", "Irongrave", "Digestion"]})
	s(68, 6, "full", {"c": "AdorablyUndead:0"})
	s(74, 4, "card", {"c": "AdorablyUndead:2", "color": PURPLE})
	s(78, 6, "full", {"c": "Irongrave:0"})
	s(84, 6, "full", {"c": "Digestion:0"})
	s(90, 6, "trio", {"c": ["AdorablyUndead:3", "Irongrave:1", "Digestion:2"], "color": TEAL})
	# EXPLORE
	s(96, 4, "title", {"word": "EXPLORE!", "color": BLUE, "games": ["ShardCity", "LalaInCloudLand", "CogDash"]})
	s(100, 6, "full", {"c": "ShardCity:0", "calm": true})
	s(106, 4, "card", {"c": "ShardCity:1", "color": TEAL})
	s(110, 6, "full", {"c": "LalaInCloudLand:0"})
	s(116, 4, "card", {"c": "LalaInCloudLand:2", "color": PINK})
	s(120, 4, "full", {"c": "CogDash:0"})
	s(124, 4, "split", {"c": ["CogDash:1", "ShardCity:2"], "color": YELLOW})
	# FIGHT
	s(128, 4, "title", {"word": "FIGHT!", "color": PURPLE, "games": ["FatalFight", "Swordstress", "KaijuInMyPocket"]})
	s(132, 6, "full", {"c": "FatalFight:0"})
	s(138, 4, "split", {"c": ["FatalFight:2", "FatalFight:3"], "color": RED})
	s(142, 6, "full", {"c": "Swordstress:0"})
	s(148, 4, "card", {"c": "Swordstress:1", "color": BLUE})
	s(152, 4, "full", {"c": "KaijuInMyPocket:0"})
	s(156, 4, "card", {"c": "KaijuInMyPocket:2", "color": ORANGE})
	# BUILD
	s(160, 4, "title", {"word": "BUILD!", "color": GREEN, "games": ["SkyLineStack", "NuClear", "KaijuInMyPocket"]})
	s(164, 7, "full", {"c": "SkyLineStack:0"})
	s(171, 5, "card", {"c": "SkyLineStack:1", "color": BLUE})
	s(176, 8, "full", {"c": "NuClear:0"})
	s(184, 4, "split", {"c": ["NuClear:1", "SkyLineStack:2"], "color": ORANGE})
	s(188, 4, "trio", {"c": ["KaijuInMyPocket:3", "SkyLineStack:3", "NuClear:2"], "color": PURPLE})
	# COLLECT
	s(192, 4, "title", {"word": "COLLECT!", "color": PINK, "games": ["StickerShock", "LalaInCloudLand", "NuClear"]})
	s(196, 6, "full", {"c": "StickerShock:0"})
	s(202, 4, "card", {"c": "StickerShock:1", "color": YELLOW})
	s(206, 6, "split", {"c": ["StickerShock:2", "StickerShock:3"], "color": TEAL})
	s(212, 12, "wall", {"cols": 3, "rows": 3, "color": RED, "word": "SO MANY ODDITIES!",
		"c": ["Prismfall:3", "CogDash:2", "Swordstress:2", "SpudBall:3", "StickerShock:0", "Digestion:3",
			"LalaInCloudLand:3", "Boxer:1", "Irongrave:2"]})
	# always more
	s(224, 8, "show", {"c": "Launcher:0", "color": BLUE, "word": "PICK A CARTRIDGE!"})
	s(232, 8, "show", {"c": "Launcher:1", "color": GREEN, "word": "BUILD YOUR OWN BOX!"})
	s(240, 16, "conveyor", {"color": PURPLE, "word": "THERE'S ALWAYS", "word2": "MORE COMING!"})
	# climax
	var finale := ["AdorablyUndead:0@3.0", "Prismfall:0@3.5", "FatalFight:0@3.5", "KaijuInMyPocket:0@3.0",
		"Boxer:0@2.2", "Digestion:0@4.0", "Swordstress:0@3.0", "CogDash:1@4.0", "Irongrave:0@3.5",
		"KaijuInMyPocket:2@3.5", "SpudBall:1@2.5", "StickerShock:1@1.5", "SkyLineStack:1@3.0", "ShardCity:0@3.0"]
	var at := 256.0
	for i in finale.size():
		var ln := 2.0 if i < 8 else 1.0
		s(at, ln, "full", {"c": finale[i]})
		at += ln
	# at == 278
	s(278, 10, "wall", {"cols": 4, "rows": 4, "color": ORANGE, "word": "PLAY THEM YOUR WAY!", "zoomout": true, "c": []})
	s(288, 32, "end")
	hits = [16, 32, 64, 96, 128, 160, 192, 224, 240, 256, 288]
	wipes = {32: RED, 64: ORANGE, 96: BLUE, 128: PURPLE, 160: GREEN, 192: PINK, 224: YELLOW, 288: YELLOW}

func _timeline_short() -> void:
	s(0, 4, "intro")
	var games := ["Prismfall", "Boxer", "SpudBall", "CogDash", "AdorablyUndead", "Irongrave", "Digestion",
		"KaijuInMyPocket", "ShardCity", "LalaInCloudLand", "NuClear", "SkyLineStack", "FatalFight",
		"Swordstress", "StickerShock", "StickerShock"]
	for i in games.size():
		var idx := 1 if i == 15 else 0
		s(4 + i * 2, 2, "full", {"c": "%s:%d" % [games[i], idx]})
	s(36, 4, "show", {"c": "Launcher:0", "color": BLUE, "word": "BUILD YOUR OWN BOX!"})
	s(40, 4, "wall", {"cols": 2, "rows": 4, "color": RED, "word": "SO MUCH TO PLAY!",
		"c": ["Prismfall:2", "AdorablyUndead:2", "FatalFight:2", "LalaInCloudLand:2", "Boxer:2",
			"Digestion:2", "CogDash:1", "Swordstress:1"]})
	s(44, 4, "conveyor", {"color": PURPLE, "word": "ALWAYS MORE", "word2": "COMING!"})
	s(48, 16, "end")
	hits = [0, 4, 12, 20, 28, 36, 44, 48]
	wipes = {36: BLUE, 48: YELLOW}


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var beat := now / BEAT
	var shot: Dictionary = shots[-1]
	for sh in shots:
		if beat >= sh.b and beat < sh.b + sh.n:
			shot = sh
			break
	var age: float = now - shot.b * BEAT
	var dur: float = shot.n * BEAT

	_base = Transform2D.IDENTITY
	for h in hits:
		var d: float = now - h * BEAT
		if d >= 0.0 and d < 0.5:
			var a := 22.0 * exp(-d * 9.0)
			_base = Transform2D(0.0, Vector2(sin(d * 83.0) * a, cos(d * 67.0) * a))
	reset_xf()

	match shot.t:
		"intro": _intro(age)
		"full": _full(shot, age, dur)
		"card": _card(shot, age, dur)
		"split": _split(shot, age, dur)
		"trio": _trio(shot, age, dur)
		"title": _title(shot, age, dur)
		"show": _show(shot, age, dur)
		"wall": _wall(shot, age, dur)
		"conveyor": _conveyor(shot, age, dur)
		"end": _end(age)

	if tall:
		_short_words()
	else:
		_long_words()
	_overlays()
	if tall:
		_short_header(shot, age)

func _ref(c: String) -> Array: # "Game:index" or "Game:index@lead_seconds"
	var at := c.split("@")
	var parts := at[0].split(":")
	return [parts[0], int(parts[1]), float(at[1]) if at.size() > 1 else 0.0]

func _tex(c: String, age: float, speed := 1.0) -> Texture2D:
	var r := _ref(c)
	return clip_frame(r[0], r[1], age, speed, r[2])

func _focus(c: String) -> float:
	var r := _ref(c)
	return float(clip_info(r[0], r[1]).get("focus_x", 0.5))

## Name sticker for a clip.
func _tag(c: String, center: Vector2, age: float, px: int, seed_value: int, max_w := 0.0) -> void:
	var game: String = _ref(c)[0]
	if not show_tags or not NAMES.has(game):
		return
	label(center, NAMES[game], px, FELTS[ORDER.find(game) % FELTS.size()], (age - 0.12) / 0.3, -0.035, seed_value, max_w)

# The video window of the vertical cut: everything below the persistent logo.
const TALL_CENTER := Vector2(540, 1040)
const TALL_SIZE := Vector2(984, 1150)

func _full(shot: Dictionary, age: float, dur: float) -> void:
	var c: String = shot.c
	var tex := _tex(c, age, 0.85 if shot.get("calm", false) else 1.0)
	var punch := 1.0 + 0.045 * exp(-age * 9.0) + 0.028 * (age / dur)
	var beat_pulse := 0.006 * exp(-fposmod(now, BEAT) * 10.0)
	var seed_value: int = int(shot.b)
	if tall:
		background(FELTS[seed_value / 2 % FELTS.size()], seed_value / 8)
		var enter := back(age / 0.22, 1.6)
		video_card(TALL_CENTER, TALL_SIZE, tex, _focus(c), (rnd(seed_value) - 0.5) * 0.03, 0.9 + 0.1 * enter, punch + beat_pulse, seed_value)
		if not shot.get("notag", false):
			_tag(c, Vector2(540, 1600), age, 62, seed_value, 900)
	else:
		var full := PackedVector2Array([Vector2(-30, -30), Vector2(W + 30, -30), Vector2(W + 30, H + 30), Vector2(-30, H + 30)])
		var rect := Rect2(-30, -30, W + 60, H + 60)
		tex_poly(full, Color.WHITE, cover_uvs(full, rect, tex, Vector2(cur_view.x, cur_view.y), (punch + beat_pulse) * cur_view.z), tex)
		# stitched felt frame
		var col: Color = FELTS[seed_value % FELTS.size()]
		var inner := rounded_rect(Vector2(W - 34, H - 34), 34)
		xf(Vector2(W, H) / 2.0)
		for i in inner.size():
			draw_line(inner[i], inner[(i + 1) % inner.size()], col, 14.0, true)
		stitches(inner, CREAM, 4.0, 22.0, 14.0, now * 40.0)
		reset_xf()
		if not shot.get("notag", false) and shot.n >= 2.0:
			var game: String = _ref(c)[0]
			var wd := text_size(body_font, NAMES.get(game, ""), 52).x + 90.0
			_tag(c, Vector2(70 + wd / 2.0, H - 110), age, 52, seed_value)

func _card(shot: Dictionary, age: float, dur: float) -> void:
	var seed_value: int = int(shot.b)
	background(shot.color, seed_value)
	var c: String = shot.c
	var tilt := -0.035 if seed_value % 2 == 0 else 0.035
	var e := back(age / 0.34, 1.7)
	var size := TALL_SIZE if tall else Vector2(1500, 844)
	var center := TALL_CENTER if tall else Vector2(W / 2, H / 2 - 16)
	var from := Vector2((-1.0 if seed_value % 2 == 0 else 1.0) * W * 0.9, 120)
	video_card(center + from * (1.0 - ease_out(age / 0.3)), size, _tex(c, age), _focus(c),
		tilt + (1.0 - e) * tilt * 6.0, 1.0 + 0.03 * age / dur, 1.0, seed_value)
	burst(center, age - 0.22, seed_value, 30, size.x * 0.62, 17.0)
	_tag(c, Vector2(W / 2, 1600.0 if tall else H - 86.0), age - 0.1, 62 if tall else 58, seed_value)

func _split(shot: Dictionary, age: float, dur: float) -> void:
	var seed_value: int = int(shot.b)
	background(shot.color, seed_value)
	var clips: Array = shot.c
	for i in clips.size():
		var c: String = clips[i]
		var delay := i * BEAT * 0.5
		var a := age - delay
		if a < 0.0:
			continue
		var dir := -1.0 if i == 0 else 1.0
		var slide := 1.0 - back(a / 0.36, 1.3)
		if tall:
			var center := Vector2(540, 730 + i * 600)
			video_card(center + Vector2(dir * W * slide, 0), Vector2(960, 540), _tex(c, a), _focus(c), dir * 0.02, 1.0, 1.0, seed_value + i)
			_tag(c, center + Vector2(dir * -240, 270), a, 46, seed_value + i)
		else:
			var center := Vector2(485 + i * 950, H / 2 - 20)
			video_card(center + Vector2(0, dir * H * slide), Vector2(874, 700), _tex(c, a), _focus(c), dir * 0.028, 1.0 + 0.02 * age / dur, 1.0, seed_value + i)
			if i == 0 or _ref(clips[0])[0] != _ref(c)[0]:
				_tag(c, center + Vector2(-120, 388), a, 52, seed_value + i)
		burst(Vector2(W / 2, H / 2), a - 0.25, seed_value + i, 16, W * 0.4, 14.0)

func _trio(shot: Dictionary, age: float, _dur: float) -> void:
	var seed_value: int = int(shot.b)
	background(shot.color, seed_value)
	var spots := [Vector2(520, 330), Vector2(1400, 420), Vector2(760, 790)]
	var sizes := [Vector2(850, 478), Vector2(850, 478), Vector2(850, 478)]
	if tall:
		spots = [Vector2(540, 660), Vector2(540, 1110), Vector2(540, 1560)]
		sizes = [Vector2(760, 428), Vector2(760, 428), Vector2(760, 428)]
	for i in shot.c.size():
		var a: float = age - i * BEAT * 0.75
		if a < 0.0:
			continue
		var c: String = shot.c[i]
		var rot := [-0.05, 0.045, -0.02][i] as float
		video_card(spots[i], sizes[i], _tex(c, a), _focus(c), rot + (1.0 - clamp01(a / 0.25)) * 0.3, back(a / 0.33, 3.0), 1.0, seed_value + i)
		_tag(c, spots[i] + Vector2([-200, 200, 220][i], sizes[i].y * 0.5), a, 40, seed_value + i)
		burst(spots[i], a - 0.1, seed_value + i, 14, 520.0, 12.0)

func _title(shot: Dictionary, age: float, dur: float) -> void:
	var seed_value: int = int(shot.b)
	background(shot.color, seed_value)
	var games: Array = shot.games
	var spots := [Vector2(360, 240), Vector2(1560, 250), Vector2(960, 880)]
	for i in games.size():
		var a := age - 0.18 - i * BEAT * 0.5
		var float_y := sin(now * 2.6 + i * 2.0) * 12.0
		cover_tile(spots[i] + Vector2(0, float_y), 360.0, games[i], [-0.14, 0.12, -0.05][i] + (1.0 - clamp01(a / 0.3)) * 1.2, back(a / 0.35, 3.0), seed_value + i)
		burst(spots[i], a - 0.08, seed_value * 3 + i, 16, 300.0, 13.0)
	if shot.word == "COLLECT!":
		var sa := age - 0.35
		if sa > 0.0:
			var tex := sticker_pack
			var h := 440.0 if not tall else 560.0
			var sz := Vector2(h * tex.get_width() / tex.get_height(), h)
			xf(Vector2(W * 0.5, H * 0.80) if tall else Vector2(1660, 845), 0.12 + sin(now * 2.2) * 0.04, Vector2.ONE * back(sa / 0.4, 2.6))
			draw_texture_rect(tex, Rect2(-sz / 2.0 + Vector2(14, 22), sz), false, Color(0, 0, 0, 0.3))
			draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false)
			reset_xf()
	var zoom := 1.0 + 0.08 * ease_in(age / dur, 2.0)
	patch_word(Vector2(W / 2, H / 2 - 40), shot.word, 270.0 * zoom, age - 0.02, seed_value, W * 0.9, 0.04)

func _show(shot: Dictionary, age: float, dur: float) -> void:
	var seed_value: int = int(shot.b)
	background(shot.color, seed_value)
	var c: String = shot.c
	var size := TALL_SIZE if tall else Vector2(1420, 798)
	var center := TALL_CENTER if tall else Vector2(W / 2, 600)
	video_card(center, size, _tex(c, age), _focus(c), 0.014 * sin(now), back(age / 0.34, 1.8), 1.0 + 0.04 * age / dur, seed_value)
	if tall:
		label(Vector2(540, 1590), shot.word, 62, FELTS[seed_value % FELTS.size()], (age - 0.15) / 0.3, -0.03, seed_value, 940)
	else:
		patch_word(Vector2(W / 2, 112), shot.word, 116.0, age - 0.1, seed_value, W * 0.92, 0.025)
	burst(center, age - 0.2, seed_value, 40, size.x * 0.65, 17.0)

func _wall(shot: Dictionary, age: float, dur: float) -> void:
	var seed_value: int = int(shot.b)
	background(shot.color, seed_value)
	var cols: int = shot.cols
	var rows: int = shot.rows
	var zoomout: bool = shot.get("zoomout", false)
	var gap := 26.0
	var area := Rect2(40, 40, W - 80, H - 80)
	if tall:
		area = Rect2(30, 450, W - 60, 1220)
	var cell := Vector2((area.size.x - gap * (cols - 1)) / cols, (area.size.y - gap * (rows - 1)) / rows)
	var z := 1.0
	if zoomout: # start close on the middle of the wall and pull back
		z = lerpf(2.1, 1.0, ease_out(age / (dur * 0.6), 3.0))
	var c := area.get_center()
	for i in cols * rows:
		var p := area.position + Vector2((i % cols) * (cell.x + gap), (i / cols) * (cell.y + gap)) + cell / 2.0
		p = c + (p - c) * z
		var a := age - rnd(seed_value + i) * 0.45
		if a < 0.0:
			continue
		var pop := back(a / 0.3, 2.6) * z
		var rot := (rnd(i + seed_value) - 0.5) * 0.06
		if zoomout:
			# cover art and live footage checkerboard
			if (i + i / cols) % 2 == 0:
				cover_tile(p, minf(cell.x, cell.y) * 0.98, ORDER[(i * 4) % ORDER.size()], rot * 2.0, pop, i)
			else:
				var g: String = ORDER[(i * 2 + 1) % ORDER.size()]
				video_card(p, cell * 0.9, clip_frame(g, 0, a), float(clip_info(g, 0).get("focus_x", 0.5)), rot, pop, 1.0, i, FELTS[i % FELTS.size()])
		else:
			var ref: String = shot.c[i % shot.c.size()]
			video_card(p, cell * 0.92, _tex(ref, a), _focus(ref), rot, pop, 1.0, seed_value + i, FELTS[i % FELTS.size()])
	var wa := age - 0.9
	if wa > 0.0:
		patch_word(Vector2(W / 2, H / 2 if not tall else 1050.0), shot.word, 150.0, wa, seed_value, W * 0.94, 0.03)

func _cover_rows(age: float, rows: int, side: float, top: float, pitch: float, speed: float) -> void:
	for r in rows:
		var dir := 1.0 if r % 2 == 0 else -1.0
		var y := top + r * pitch
		var step := side * 1.2
		var count := int(W / step) + 3
		var travel := now * speed * dir + r * 137.0
		var base_i := int(floor(travel / step))
		for k in count:
			var x := fposmod(travel, step) + (k - 1) * step
			var id := k - base_i + r * 5
			var mystery := posmod(id, 4) == 1
			var game: String = "?" if mystery else ORDER[posmod(id * 7 + r, ORDER.size())]
			var pop := back((age - 0.03 * k - 0.08 * r) / 0.3, 2.4)
			cover_tile(Vector2(x, y + sin(now * 5.0 + id) * 6.0), side, game, (rnd(posmod(id, 97)) - 0.5) * 0.12, pop, posmod(id, 31))
			if posmod(id, 6) == 3 and not mystery:
				label(Vector2(x + side * 0.28, y - side * 0.42), "NEW!", int(side * 0.16), RED, (age - 0.6 - 0.05 * k) / 0.3, 0.22, id)

func _conveyor(shot: Dictionary, age: float, _dur: float) -> void:
	background(shot.color, 5)
	if tall:
		_cover_rows(age, 2, 300.0, 640.0, 920.0, 420.0)
		patch_word(Vector2(W / 2, 980), shot.word, 140.0, age - 0.05, 3, W * 0.94, 0.02)
		patch_word(Vector2(W / 2, 1200), shot.word2, 180.0, age - BEAT, 9, W * 0.94, 0.03)
	else:
		_cover_rows(age, 2, 290.0, 165.0, 750.0, 330.0)
		var out := 0.0
		patch_word(Vector2(W / 2, 440), shot.word, 150.0, age - 0.15, 3, W * 0.9, 0.035, out)
		patch_word(Vector2(W / 2, 660), shot.word2, 200.0, age - BEAT * 4, 9, W * 0.9, 0.05, out)
		if age > BEAT * 4:
			burst(Vector2(W / 2, 640), age - BEAT * 4 - 0.3, 91, 70, 900.0, 20.0)
			burst(Vector2(W / 2, 540), age - BEAT * 10, 17, 60, 1000.0, 20.0)


# ------------------------------------------------------------------ intro
func _intro(age: float) -> void:
	var beat := age / BEAT
	if tall:
		background(YELLOW, 2)
		# the logo is on screen from the very first frame and only moves up into its header spot
		var up := ease_in((beat - 2.4) / 1.4, 2.0)
		var center := Vector2(540, 860).lerp(HEADER_POS, up)
		var width := lerpf(990.0, HEADER_W, up)
		var pop := 1.0 + 0.07 * exp(-age * 9.0) * cos(age * 30.0)
		for i in ORDER.size():
			var a := age - 0.25 - i * 0.035
			if a > 0.0:
				var ang := i * TAU / ORDER.size() + 0.2
				var d := ease_out(a / 0.7)
				var p := Vector2(540, 980) + Vector2(cos(ang) * 470.0, sin(ang) * 720.0) * d
				cover_tile(p, 230.0, ORDER[i], ang * 0.3 + a * 0.4 * (1 if i % 2 else -1), back(a / 0.3), i)
		burst(Vector2(540, 860), age - 0.05, 5, 80, 900.0, 22.0)
		draw_logo(center, width, pop, sin(now * 2.0) * 0.012)
		return
	background(CREAM.lerp(YELLOW, ease_out((beat - 8.0) / 1.0)), 2, beat >= 9.0)
	var center := Vector2(W / 2, H / 2 - 70)
	var width := 1500.0
	var land := 1.0 # beat on which the logo hits
	# a button or star pops on every marimba note around the logo
	for i in 18:
		var a := age - i * BEAT / 2.0
		if a <= 0.0 or beat >= 11.0:
			continue
		var ang := -PI / 2.0 + i * TAU / 18.0
		var p := center + Vector2(cos(ang) * 870.0, sin(ang) * 420.0)
		var pop := back(a / 0.3, 3.0)
		if i % 2 == 0:
			button(p, 44.0 * pop, FELTS[i % FELTS.size()], a * 2.0)
		else:
			star(p, 58.0 * pop, FELTS[i % FELTS.size()], a * 1.5)
	# from beat 11 covers erupt from behind the logo
	if beat >= 11.0:
		for i in 30:
			var a := age - 11.0 * BEAT - i * BEAT / 7.0
			if a <= 0.0:
				continue
			var ang := i * 2.399963
			var d := ease_out(a / 0.55)
			var p := center + Vector2(cos(ang) * (600.0 + 220.0 * rnd(i)), sin(ang) * (360.0 + 120.0 * rnd(i + 1))) * d
			cover_tile(p, 220.0 + 70.0 * rnd(i + 2), ORDER[i % ORDER.size()], (rnd(i + 3) - 0.5) * 0.6, back(a / 0.3, 2.5), i)
	# particles stay behind the logo
	burst(center, age - land * BEAT, 12, 70, 1000.0, 22.0)
	burst(center, age - 9.0 * BEAT, 44, 90, 1100.0, 22.0)
	# the whole logo drops in, squashes on landing, then pushes forward (never past the screen edges)
	var fall := ease_in(beat / land, 2.0)
	var t := age - land * BEAT
	var squash := Vector2.ONE
	if t > 0.0:
		var amp := exp(-t * 6.0) * cos(t * 17.0) * 0.2
		squash = Vector2(1.0 + amp * 0.6, 1.0 - amp)
	var zoom := 1.0 + 0.04 * ease_out(age / 6.0) + 0.17 * ease_in((beat - 14.0) / 2.0, 3.0)
	var thump := 0.04 * exp(-fposmod(age, BEAT) * 9.0) * float(beat > 2.0)
	var pos := center + Vector2(0, -H * (1.0 - fall))
	var sz := logo_size(width)
	xf(pos, sin(age * 2.0) * 0.008, squash * (zoom + thump))
	draw_texture_rect(logo, Rect2(-sz / 2.0 + Vector2(0, 26), sz), false, Color(0, 0, 0, 0.35))
	draw_texture_rect(logo, Rect2(-sz / 2.0, sz), false)
	reset_xf()
	label(Vector2(W / 2, H - 150), "A box full of odd little games", 66, RED, (age - 10.0 * BEAT) / 0.35, -0.02, 8)


# ------------------------------------------------------------------ vertical header / words
const HEADER_POS := Vector2(540, 250)
const HEADER_W := 940.0

func _short_header(shot: Dictionary, age: float) -> void:
	if shot.t == "intro":
		return
	var pulse := 1.0 + 0.045 * exp(-fposmod(now, BEAT) * 9.0)
	var pos := HEADER_POS
	var width := HEADER_W
	if shot.t == "end":
		pos = HEADER_POS.lerp(Vector2(540, 420), back(age / 0.6, 1.4))
		width = lerpf(HEADER_W, 1030.0, ease_out(age / 0.5))
		pulse = 1.0 + 0.03 * exp(-fposmod(now, BEAT * 2.0) * 7.0)
	draw_logo(pos, width, pulse, sin(now * 2.2) * 0.012)

func _short_words() -> void:
	var beat := now / BEAT
	var words := {4.0: "SMASH!", 12.0: "BLAST!", 20.0: "EXPLORE!", 28.0: "FIGHT!"}
	for start in words:
		var a: float = now - float(start) * BEAT
		if beat >= start and beat < start + 3.0:
			patch_word(Vector2(540, 560), words[start], 170.0, a, int(start), 960.0, 0.025, clamp01((beat - start - 2.4) / 0.6))

func _long_words() -> void:
	var beat := now / BEAT
	if beat >= 24.0 and beat < 32.0:
		patch_word(Vector2(W / 2, H - 190), "ALL KINDS OF FUN!", 140.0, now - 24.0 * BEAT, 12, W * 0.9, 0.025)
	if beat >= 272.0 and beat < 278.0:
		patch_word(Vector2(W / 2, H - 170), "NEVER THE SAME!", 140.0, now - 272.0 * BEAT, 21, W * 0.9, 0.02)


# ------------------------------------------------------------------ end card
func _qr_card(center: Vector2, side: float, p: float) -> void:
	if p <= 0.0:
		return
	var e := back(p, 1.9)
	xf(center, 0.0, Vector2(e, e))
	var outer := jagged_rect(Vector2.ONE * (side + 70.0), 71, 7.0, 44.0)
	poly(offset_points(outer, Vector2(14, 22)), Color(0, 0, 0, 0.32))
	paper_poly(outer, CARD, 71)
	poly(rounded_rect(Vector2.ONE * (side + 24.0), 26.0), Color("fffdf6"))
	stitches(rounded_rect(Vector2.ONE * (side + 50.0), 36.0), CREAM, 4.0, 18.0, 12.0, now * 30.0)
	var n := int(qr.get_width())
	var m := floorf(side / (n + 6)) # quiet zone of 3 modules inside the white card, plus the 12px mount
	var origin := Vector2.ONE * (-m * n / 2.0)
	for cell in qr_cells:
		draw_rect(Rect2(origin + cell * m, Vector2(m, m)), Color("1c100b"))
	reset_xf()
	button(center + Vector2(-side / 2 - 30, -side / 2 - 30) * e, 30.0, RED, 0.3)
	button(center + Vector2(side / 2 + 30, side / 2 + 30) * e, 30.0, BLUE, -0.4)

func _end(age: float) -> void:
	background(YELLOW, 3)
	var sheet := official_paper.get_size() * maxf(W / official_paper.get_width(), H / official_paper.get_height()) * 1.04
	draw_texture_rect(official_paper, Rect2((Vector2(W, H) - sheet) / 2.0, sheet), false, Color(1.0, 0.86, 0.34, 0.55))
	# cover art keeps peeking in from the edges
	var spots := []
	if tall:
		spots = [Vector2(70, 720), Vector2(1015, 780), Vector2(55, 1020), Vector2(1030, 1090), Vector2(90, 1330), Vector2(990, 1360),
			Vector2(130, 1790), Vector2(410, 1830), Vector2(690, 1800), Vector2(960, 1830), Vector2(80, 80), Vector2(1000, 90)]
	else:
		spots = [Vector2(110, 150), Vector2(90, 420), Vector2(150, 690), Vector2(110, 960), Vector2(370, 1010), Vector2(1550, 1010),
			Vector2(1840, 930), Vector2(1845, 660), Vector2(1845, 390), Vector2(1815, 120)]
	var side := 190.0 if tall else 210.0
	var swap := int(maxf(age - 2.0, 0.0) / (BEAT * 2.0)) # one tile changes game every two beats
	for i in spots.size():
		var changes := (swap + spots.size() - 1 - i) / spots.size()
		var a := age - 0.25 - i * 0.05
		var since := 1.0
		if changes > 0:
			since = age - 2.0 - (i + 1 + (changes - 1) * spots.size()) * BEAT * 2.0
		var pop := back(a / 0.35, 2.4) * (1.0 + 0.25 * exp(-maxf(since, 0.0) * 8.0) * float(changes > 0 and since >= 0.0))
		var game: String = ORDER[(i + changes * spots.size()) % ORDER.size()]
		cover_tile(spots[i] + Vector2(sin(now * 1.3 + i) * 9.0, cos(now * 1.7 + i * 2.0) * 12.0), side, game, sin(now * 0.9 + i) * 0.07 + (rnd(i) - 0.5) * 0.3, pop, i)
	if tall:
		_qr_card(Vector2(540, 935), 500.0, (age - 0.35) / 0.4)
		patch_word(Vector2(540, 1330), "ON STEAM!", 150.0, age - 0.7, 4, 880.0, 0.04)
		label(Vector2(540, 1495), "Scan to open the box", 56, BLUE, (age - 1.3) / 0.35, -0.02, 33, 900)
		label(Vector2(540, 1630), "New Oddities keep landing!", 52, RED, (age - 2.0) / 0.35, 0.025, 34, 900)
	else:
		var slide := ease_out(age / 0.5)
		draw_logo(Vector2(W / 2, lerpf(-300.0, 250.0, back(age / 0.55, 1.3))), 1160.0 * (0.9 + 0.1 * slide), 1.0 + 0.022 * exp(-fposmod(now, BEAT * 2.0) * 7.0), sin(now * 1.6) * 0.008)
		_qr_card(Vector2(625, 760), 440.0, (age - 0.5) / 0.4)
		patch_word(Vector2(1260, 620), "ON STEAM!", 140.0, age - 0.9, 4, 800.0, 0.05)
		label(Vector2(1260, 780), "Scan to open the box", 56, BLUE, (age - 1.6) / 0.35, -0.018, 33, 760)
		label(Vector2(1260, 905), "New Oddities keep landing!", 56, RED, (age - 2.4) / 0.35, 0.022, 34, 760)
	burst(Vector2(W * 0.5, H * 0.45), age - 0.1, 7, 110, maxf(W, H) * 0.7, 24.0)
	for i in range(1, 6):
		var t := age - i * BEAT * 4.0
		burst(Vector2(W * (0.1 if i % 2 else 0.9), H * 0.3), t, 200 + i, 26, 420.0, 16.0)


# ------------------------------------------------------------------ transitions
func _overlays() -> void:
	_base = Transform2D.IDENTITY
	reset_xf()
	for h in hits:
		var d: float = now - h * BEAT
		if d >= 0.0 and d < 0.4 and h > 0:
			draw_rect(Rect2(0, 0, W, H), Color(1, 0.98, 0.92, 0.8 * exp(-d * 14.0)))
	for w in wipes:
		var t: float = (now - float(w) * BEAT) / 0.26 # -1 .. 1, full cover at 0
		if absf(t) >= 1.0:
			continue
		var lean := H * 0.28
		var width := W + lean * 2.0 + 240.0
		var x := W / 2.0 + signf(t) * pow(absf(t), 1.8) * (W / 2.0 + width / 2.0 + lean)
		for layer in 3:
			var shift: float = [-90.0, -45.0, 0.0][layer] * signf(t) * -1.0
			var col: Color = [CREAM, CARD, wipes[w]][layer]
			var pts := PackedVector2Array()
			var n := 14
			for i in n + 1:
				var f := float(i) / n
				pts.append(Vector2(x - width / 2.0 + lean * (0.5 - f) + (rnd(int(w) + i + layer) - 0.5) * 60.0 + shift, -40.0 + f * (H + 80.0)))
			for i in n + 1:
				var f := 1.0 - float(i) / n
				pts.append(Vector2(x + width / 2.0 + lean * (0.5 - f) + (rnd(int(w) + i + 40 + layer) - 0.5) * 60.0 + shift, -40.0 + f * (H + 80.0)))
			paper_poly(pts, col, layer)
		for i in 7:
			button(Vector2(x + (rnd(i + int(w)) - 0.5) * W * 0.8, H * (i + 0.5) / 7.0), 40.0, FELTS[(i + 2) % FELTS.size()], now * 6.0 + i)
