extends SceneTree
## Playtest of the wide land without a screen: mode=drive (Rook drives from the pad to a place), mode=fly (full
## throttle to the edge of the charted land and the turn back), mode=walk (he walks out of the valley).
## godot --headless --fixed-fps 30 --path . -s res://tests/wide_play_test.gd -- mode=drive to=w_mill land=12
var main: Node
var f := 0
var o := {"mode": "drive", "to": "w_mill", "land": "12"}
var from := Vector2.ZERO
var last := Vector2.ZERO
var dist := 0.0
var top := 0.0
var ms_sum := 0.0
var ms_max := 0.0
var t_us := 0
var still := 0
var turned := -1
var seen := 0
var worst_clear := INF

func _initialize():
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		if p.size() == 2:
			o[p[0]] = p[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var m := {"t": "13", "save": "0", "time_run": "0", "land": o["land"], "at": "-12,38"}
	if o.has("rat"):                            # start the drive somewhere else
		m["rover_at"] = o["rat"]
		m["at"] = o["rat"]
	if o["mode"] == "fly":
		m.merge({"fly": "1", "falt": "120"})
	if o["mode"] == "walk":
		m["at"] = "-500,-600"
	main.set_meta("opts", m)
	root.add_child(main)

func at() -> Vector2:
	var n: Node3D = main.rover if o["mode"] == "drive" else main.captain
	return main.core.pos if o["mode"] == "fly" and main.core != null else Vector2(n.global_position.x, n.global_position.z)

func done(s: String) -> void:
	if o["mode"] == "drive":
		var r = main.rover
		print("  stands at %s, next %s, legs %d, bumps %d, wood %.2f, free ahead %s" % [last, r._path.slice(0, 3), r._path.size(), r.bumps, main.ground.kinds_at(last.x, last.y).r, r._free(r.heading)])
	print("%s: %s | %.0f m in %.0f s, top %.0f m/s, frame %.1f ms mean %.0f worst, chunks %d, static %.0f MB" % [o["mode"], s, dist, f / 30.0, top,
		ms_sum / maxf(f - 60, 1), ms_max, main.pieces.chunks.size(), OS.get_static_memory_usage() / 1048576.0])
	quit()

func _process(_d):
	f += 1
	var now := Time.get_ticks_usec()
	if f > 60:
		ms_sum += (now - t_us) / 1000.0
		ms_max = maxf(ms_max, (now - t_us) / 1000.0)
	t_us = now
	if f < 45:
		return false
	var goal: Vector2 = WideMap.PLACES[o["to"]]["at"] + Vector2(6, 30)
	if f == 45:
		if o["mode"] == "walk":                  # the W and A keys held down
			for kc in [KEY_W, KEY_A]:
				var e := InputEventKey.new()
				e.keycode = kc
				e.pressed = true
				Input.parse_input_event(e)
		from = at()
		last = from
		if o["mode"] == "drive":
			main.rover.position.z += 6.0
			main.rover.mount_up()
		elif o["mode"] == "fly":
			main.core.toggle_mode(main.flight.alt)
		return false
	if o["mode"] == "drive" and f < 300:
		return false
	if o["mode"] == "drive" and f == 300:       # squad aboard, a spot marked on the map, "Rook: marker"
		main.rover.get_in(true)
		main.play.world.waypoint = goal
		main.play.world.waypoint_name = "the marker"
		var t := Time.get_ticks_msec()
		main.ui_press("r_rook")
		print("legs %d in %d ms" % [main.rover._path.size(), Time.get_ticks_msec() - t])
		last = at()
		return false
	if o.has("max") and f > int(o["max"]) * 30:         # long enough for now
		done("time up on the way to %s, %.0f m to go" % [o["to"], at().distance_to(goal)])
		return true
	var p := at()
	var step := p.distance_to(last)
	dist += step
	top = maxf(top, step * 30.0)
	last = p
	if f % 1800 == 0:
		print("  %d s at (%.0f, %.0f) %s, height %.0f" % [f / 30, p.x, p.y, main.place_name(), main.ground.height_at(p.x, p.y)])
	match String(o["mode"]):
		"drive":
			still = still + 1 if step < 0.01 else 0
			if o.has("say") and main.rover.bumps != seen:      # every bump: where, and what stood there
				seen = main.rover.bumps
				var rv = main.rover
				var ah: Vector3 = rv.position + Vector3(cos(rv.heading), 0, -sin(rv.heading)) * 4.2
				print("  bump %d at %s: solid %s, rise %.2f, water %.2f, tries %d, next %s of %d" % [seen, p, rv._hits(ah), (main.ground.height_at(ah.x, ah.z) - main.ground.height_at(p.x, p.y)) / 4.2, main.ground.kinds_at(ah.x, ah.z).g, rv._tries, rv._path.slice(0, 2), rv._path.size()])
			if main.rover.auto_to == null or still > 900:
				done("%s %s, %.0f m off" % ["arrived at" if p.distance_to(goal) < 25.0 else "STOPPED short of", o["to"], p.distance_to(goal)])
		"fly":
			if main.core.ho == "" and main.core.mode == "flight":
				main.core.thr = 1.0
			var clear: float = main.ship.global_position.y - main.ground.height_at(p.x, p.y)
			worst_clear = minf(worst_clear, clear)
			if main._edge_on and turned < 0:
				turned = f
				print("  turns back at (%.0f, %.0f) after %.0f s" % [p.x, p.y, f / 30.0])
			if turned > 0 and f > turned + 900 or f > 9000:
				done("%s, lowest %.0f m over the land, in bounds %s" % ["turned back" if turned > 0 else "NEVER TURNED", worst_clear, main.land.rect.has_point(p)])
		"walk":
			if f > 2400:
				done("from (%.0f, %.0f) to (%.0f, %.0f), %s, feet %.2f m off the ground" % [from.x, from.y, p.x, p.y, main.place_name(), main.captain.global_position.y - main.ground.height_at(p.x, p.y)])
	return false
