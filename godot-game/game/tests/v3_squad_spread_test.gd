extends SceneTree
## Grigor 12-23 19:05Z: a search spreads them out, each their own part and way; nobody ever stands on top of anyone;
## "bring the rover" ends with it driven to a spot close to him, in view.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_squad_spread_test.gd [-- shot]
var main
var f := 0
var fails := 0
var cr
var mark := {}
var min_d := 99.0
var watch := false

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/spread_%s.png" % n)

func out() -> Array:
	return cr.orders.keys().filter(func(n): return cr.node_of(n) != null and cr.node_of(n).visible)

func p2(n: String) -> Vector2:
	var p: Vector3 = cr.node_of(n).global_position
	return Vector2(p.x, p.z)

func closest() -> float:
	var ns := out()
	var best := 99.0
	for i in ns.size():
		for j in range(i + 1, ns.size()):
			best = minf(best, p2(ns[i]).distance_to(p2(ns[j])))
		var cp: Vector3 = main.captain.global_position
		best = minf(best, p2(ns[i]).distance_to(Vector2(cp.x, cp.z)))
	return best

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "40,10"})
	root.add_child(main)

func _process(_d):
	f += 1
	if main.get("play") == null:
		return false
	cr = main.play.crew
	if watch:
		min_d = minf(min_d, closest())
		for n in out():
			if not mark.has("path_" + n):
				mark["path_" + n] = []
			if f % 15 == 0:
				mark["path_" + n].append(p2(n))
	match f:
		30:
			main.play.press("crew_all:come")
		300:
			ok(out().size() >= 4, "the away team is out (%d)" % out().size())
			ok(closest() > 0.8, "COME: gathered round him, nobody on top of anyone (closest %.2f m)" % closest())
			var t: Vector2 = Vector2(main.captain.position.x, main.captain.position.z) + Vector2(4, 16)
			mark["t"] = t
			cr.press("crew_pick:all")
			cr.press("crew_send:%f:%f:0:0:look:1.2" % [t.x, t.y])
			min_d = 99.0
			watch = true
		1400:
			snap("search")
			watch = false
			var done := 0
			for n in out():
				if String(cr.act.get(n, "")) == "area checked":
					done += 1
			ok(done >= out().size() - 1, "SEARCH: they all finish their part (%d of %d)" % [done, out().size()])
			ok(min_d > 0.7, "... and never stand on top of each other on the way (closest %.2f m)" % min_d)
			# their routes differ: the middle of each one's walk lies in a different direction from the spot
			var angs := []
			for n in out():
				var pts: Array = mark.get("path_" + n, [])
				if pts.size() < 4:
					continue
				var mid := Vector2.ZERO
				for q in pts.slice(pts.size() / 3):
					mid += q
				mid /= float(pts.size() - pts.size() / 3)
				angs.append(rad_to_deg((mid - mark["t"]).angle()))
			angs.sort()
			var gap_min := 360.0
			for i in angs.size():
				var nx: float = angs[(i + 1) % angs.size()] + (360.0 if i == angs.size() - 1 else 0.0)
				gap_min = minf(gap_min, nx - angs[i])
			ok(angs.size() >= 3 and gap_min > 30.0, "... each by their own way round the area (closest two %.0f deg apart)" % gap_min)
			# the rover, 40 m off: ROOK, BRING THE ROVER
			main.play.press("crew_all:follow")
			main.rover.position = main.captain.position + Vector3(-36, 0, 18)
			main.rover.position.y = main.ground.height_at(main.rover.position.x, main.rover.position.z)
		1500:
			main.play.press("role_rover")
			mark["t_rv"] = f
		2900:
			var cp: Vector3 = main.captain.global_position
			var d := Vector2(main.rover.position.x - cp.x, main.rover.position.z - cp.z).length()
			ok(d < 12.0, "BRING THE ROVER: she's parked close to him (%.1f m)" % d)
			var cam: Camera3D = main.rig.camera
			var sp := cam.unproject_position(main.rover.position)
			var vs := root.get_visible_rect().size
			ok(Rect2(Vector2.ZERO, vs).has_point(sp), "... and in view")
			ok(not main.play.roles.task.has("Rook"), "... Rook's done")
			snap("rover")
			main.rover.dismount()
			main.play.press("crew_all:follow")
		3000, 3360:
			# Grigor 19:18Z: following while relaxed looser, formation kept for sneaking and combat
			var sneak := f == 3360
			for n in out():
				cr.stance_of[n] = "sneak" if sneak else "relaxed"
			main.play.press("crew_all:follow")
			mark["rel"] = {}
			mark["sneak"] = sneak
		3090, 3450:
			min_d = 99.0
			watch = true
			for n in out():
				mark["rel"][n] = []
		3340, 3700:
			watch = false
			var cp: Vector3 = main.captain.global_position
			var spreads := []
			for n in out():
				var pts: Array = mark.get("path_" + n, [])
				var lo := Vector2(1e9, 1e9)
				var hi := Vector2(-1e9, -1e9)
				for q in pts.slice(max(0, pts.size() - 16)):
					lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
					hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
				spreads.append(snappedf((hi - lo).length(), 0.1))
			var most: float = spreads.max()
			if not mark["sneak"]:
				ok(most > 0.8, "RELAXED FOLLOW: they drift about on their own, not pinned to the spot (moved up to %.1f m: %s)" % [most, spreads])
				ok(min_d > 0.7, "... still nobody on top of anyone (closest %.2f m)" % min_d)
				snap("loose")
			else:
				ok(most < 0.6, "SNEAK: they hold their formation spot (moved up to %.1f m: %s)" % [most, spreads])
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
			for n in out():
				mark["path_" + n] = []
	return false
