extends RefCounted
## Comic inking for drawn shapes. A thick draw_polyline leaves notches and gaps
## at sharp corners, which made the bursts and bubbles look cheap; instead the
## outline here is the shape grown outward with mitred corners and filled in
## ink underneath, so the line stays one even weight and spikes stay sharp.

const INK := Color("141414")


static func area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var q := p[(i + 1) % p.size()]
		a += p[i].x * q.y - q.x * p[i].y
	return a * 0.5


## `p` grown outward by `w`, each corner pushed out along its bisector (mitre
## capped at `limit` x w so needle spikes don't shoot off).
static func grow(p: PackedVector2Array, w: float, limit := 3.5) -> PackedVector2Array:
	var s := 1.0 if area(p) > 0.0 else -1.0
	var out := PackedVector2Array()
	var n := p.size()
	for i in n:
		var a := p[(i - 1 + n) % n]
		var b := p[i]
		var c := p[(i + 1) % n]
		var n1 := (b - a).normalized().orthogonal() * s
		var n2 := (c - b).normalized().orthogonal() * s
		var m := (n1 + n2).normalized()
		if m == Vector2.ZERO: m = n1
		out.append(b + m * (w / maxf(m.dot(n1), 1.0 / limit)))
	return out


## Fill `p`, with an even ink outline `w` thick and a hard offset shadow.
## `limit` <= 0 rounds the outline instead (Geometry2D offset), which is safer
## for merged shapes like a bubble with its tail.
static func shape(ci: CanvasItem, p: PackedVector2Array, fill: Color, w := 8.0, shadow := Vector2(12, 12), limit := 3.5) -> void:
	var o: PackedVector2Array
	if limit <= 0.0:
		var off := Geometry2D.offset_polygon(p, w, Geometry2D.JOIN_ROUND)
		o = off[0] if off.size() > 0 else p
		for q in off:
			if absf(area(q)) > absf(area(o)): o = q
	else:
		o = grow(p, w, limit)
	if shadow != Vector2.ZERO:
		var sh := PackedVector2Array()
		for q in o: sh.append(q + shadow)
		ci.draw_colored_polygon(sh, INK)
	ci.draw_colored_polygon(o, INK)
	ci.draw_colored_polygon(p, fill)


## Points of a quadratic Bezier from a to b bending toward c (excluding a).
static func bezier(a: Vector2, c: Vector2, b: Vector2, steps := 10) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(1, steps + 1):
		var t := float(i) / steps
		out.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return out
