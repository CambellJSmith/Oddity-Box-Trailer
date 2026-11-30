extends "res://_trailer_bot_base.gd"
# Goalf: hold on the title (its AI ghost golfers are already playing), start a
# run, then putt along the generated course corridor toward the cup: aim a
# few route points ahead, power scaled to distance, chip straight in when
# close.
func play() -> void:
	await wait(60)
	await change_scene("res://scenes/game.tscn")
	var t := 0
	var settle := 0
	while t < secs(int(OS.get_environment("GOALF_SECS")) if OS.has_environment("GOALF_SECS") else 36):
		var game := scene()
		var ball = game.get("_ball")
		var def = game.get("_current_definition")
		if ball and def and ball.is_stopped() and not ball.is_sinking() and not ball.is_spawning() and not game.get("_transitioning"):
			settle += 1
			if settle > 24:
				settle = 0
				var pos: Vector2 = ball.global_position
				var cup: Vector2 = def.cup_position
				var target := cup
				if pos.distance_to(cup) > 140.0 and def.route_points.size() > 2:
					var nearest := 0
					for i in def.route_points.size():
						if def.route_points[i].distance_to(pos) < def.route_points[nearest].distance_to(pos):
							nearest = i
					# Furthest route point still in a straight line of sight along
					# the corridor centerline (every point between stays near the
					# shot line), capped so shots stay readable.
					var pts: Array = def.route_points
					var best := mini(nearest + 1, pts.size() - 1)
					for j in range(nearest + 1, pts.size()):
						var ok := true
						for k in range(nearest + 1, j):
							var seg_p := Geometry2D.get_closest_point_to_segment(pts[k], pos, pts[j])
							if seg_p.distance_to(pts[k]) > 10.0: ok = false; break
						if not ok or pos.distance_to(pts[j]) > 600.0: break
						best = j
					target = pts[best]
				var dist := pos.distance_to(target)
				var power := clampf(dist / 600.0 + rng.randf_range(-0.03, 0.05), 0.25, 1.0)
				ball.call("_fire", (target - pos).normalized(), power)
		else:
			settle = 0
		await wait(1); t += 1
