extends SceneTree
## Version 3 slice (12-21): Lowhollow played the way he would, on the stick (no teleports): the climber's cache outside,
## into the slot, the pit (rig the rope, climb down and back), the squeeze (pack off, through, the foul hall, back,
## pack on), up the scree to the ledge (tie the rope, down to the survey camp, the case, back up), and out again.
## Paths come from a 0.5 m grid search with the valley's own walk rules; the stick follows them. Prints each leg's
## time, every time he is held up, what the rings offer at each place, notes and falls.
## godot --headless --fixed-fps 30 --path . -s res://tests/play_cave_walk_test.gd        (logic)
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_cave_walk_test.gd -- shots=/tmp/c
var main
var f := 0
var fails := 0
var shots := ""
var steps: Array = []
var si := 0
var t_step := 0
var path: Array = []
var stuck_t := 0
var stuck_n := 0
var side_t := 0
var last_p := Vector3.ZERO
var held: Array = []
var notes_seen := 0
var o := Vector3.ZERO
const G := 0.5

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
			DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "14", "time_run": "0", "at": _start()})
	root.add_child(main)

func _start() -> String:
	return "414,-26"

func W(lx: float, ly: float) -> Vector2:
	return Vector2(o.x + lx, o.z - ly)

func _cap() -> Vector3:
	return main.captain.global_position

func _shot(n: String) -> void:
	if shots != "":
		root.get_viewport().get_texture().get_image().save_jpg(shots.path_join(n + ".jpg"), 0.85)

# ------------------------------------------------------------------ the walk planner (the valley's rules)
func _cell_ok(x: float, z: float) -> bool:
	return main.scatter.cave_walkable(x, z) and not main._solid(Vector3(x, 0, z)) and main.ground.kinds_at(x, z).g < 0.45

func _edge_ok(a: Vector2, b: Vector2) -> bool:
	if not _cell_ok(b.x, b.y):
		return false
	var sc = main.scatter
	var run := a.distance_to(b)
	var rise: float = sc.cave_floor_dy(b.x, b.y) - sc.cave_floor_dy(a.x, a.y)
	if rise > maxf(0.12, run * 1.2) or rise < -maxf(0.25, run * 1.6):
		return false
	if main.play.ground.slope_at(Vector3(a.x, 0, a.y), (b - a).normalized()) > 40.0:
		return false
	return true

func _plan(from: Vector2, to: Vector2) -> Array:
	var sc = main.scatter                 # (a target over one of the cave's floors is down in the cave)
	var was: bool = sc.below
	sc.below = was or sc.over_cave(to.x, to.y)
	var out := _plan_on(from, to)
	sc.below = was
	return out

func _plan_on(from: Vector2, to: Vector2) -> Array:
	var s := from.snapped(Vector2(G, G))
	var g := to.snapped(Vector2(G, G))
	var came := {s: s}
	var cost := {s: 0.0}
	var open := [[from.distance_to(to), s]]
	var n := 0
	while not open.is_empty() and n < 60000:
		n += 1
		var bi := 0
		for i in open.size():
			if open[i][0] < open[bi][0]:
				bi = i
		var c: Vector2 = open[bi][1]
		open.remove_at(bi)
		if c.distance_to(g) < G * 1.5:
			var out := [Vector3(to.x, 0, to.y)]
			var k := c
			while k != s:
				out.push_front(Vector3(k.x, 0, k.y))
				k = came[k]
			return _thin(out)
		for d in [Vector2(G, 0), Vector2(-G, 0), Vector2(0, G), Vector2(0, -G), Vector2(G, G), Vector2(-G, G), Vector2(G, -G), Vector2(-G, -G)]:
			var nb: Vector2 = c + d
			if not _edge_ok(c, nb):
				continue
			var nc: float = cost[c] + d.length()
			if not cost.has(nb) or nc < cost[nb]:
				cost[nb] = nc
				came[nb] = c
				open.append([nc + nb.distance_to(g), nb])
	return []

func _thin(pts: Array) -> Array:
	var out := []
	for i in pts.size():
		if i % 2 == 1 or i == pts.size() - 1:
			out.append(pts[i])
	return out

# ------------------------------------------------------------------ the stick
func _steer() -> bool:
	if path.is_empty():
		main._stick = Vector2.ZERO
		return true
	var to: Vector3 = path[0]
	var d := Vector2(to.x - _cap().x, to.z - _cap().z)
	if d.length() < 0.7:
		path.pop_front()
		return path.is_empty()
	var cam: Basis = main.rig.camera.global_basis
	var r := Vector2(cam.x.x, cam.x.z).normalized()
	var u := Vector2(-cam.z.x, -cam.z.z).normalized()
	var w := d.normalized()
	if side_t > 0:
		side_t -= 1
		w = w.rotated(1.4 if (stuck_n % 2) == 1 else -1.4)
	main._stick = Vector2(w.dot(r), w.dot(u)).normalized() * (0.8 if d.length() > 4.0 else 0.55)
	if _cap().distance_to(last_p) < 0.004:
		stuck_t += 1
		if stuck_t == 12:
			stuck_n += 1
			side_t = 24
			stuck_t = 0
			held.append(Vector2(_cap().x, _cap().z).round())
	else:
		stuck_t = 0
	last_p = _cap()
	return false

func _rings(key_prefix: String) -> Array:
	var out := []
	for m in main.play.markers():
		if String(m["key"]).begins_with(key_prefix):
			out.append(m)
	return out

func _print_rings(where: String) -> void:
	var cp := _cap()
	var keys := []
	for m in main.play.markers():
		if (m["pos"] as Vector3).distance_to(cp) < 6.0:
			keys.append("%s%s" % [m["key"], str((m["items"] as Array).map(func(it): return it[0]))])
	print("  RINGS at %s: %s" % [where, ", ".join(keys)])
	var si_items: Array = main.play.self_items().map(func(it): return it[0])
	if not si_items.is_empty():
		print("  SELF at %s: %s" % [where, str(si_items)])

func _press_ring(key: String, nth := 0) -> String:
	for m in main.play.markers():
		if m["key"] == key:
			var it: Array = m["items"][nth]
			var r: String = main.play.press(it[1])
			print("  PRESS %s '%s' -> %s" % [key, it[0], r])
			return r
	print("  PRESS %s: no ring here" % key)
	return ""

## the way he goes (gen_cave_walk_test.gd has its own)
func _steps() -> Array:
	var cm: Vector2 = PixelPlay.cave_mouth()
	var dp = main.play.cave.deep
	return [
		["walk", "cache", PixelPlay.cave_mouth() + Vector2(-6, 16) + Vector2(1.0, 0.5)],
		["ring", "find_cave_cache"],
		["walk", "slot", W(-3.0, 3.0)],
		["walk", "pit lip", W(-11.0, 30.0)],
		["shot", "c1_pit_lip"],
		["look"],
		["ring", "cave_pit"],
		["wait", 9.0],
		["look"],
		["ring", "cave_pit"],
		["shot", "c2_pit_climb"],
		["wait", 16.0],
		["look"],
		["ring", "cave_pit", 1],
		["walk", "squeeze", W(1.0, 36.6)],
		["look"],
		["ring", "cave_squeeze"],
		["wait", 1.0],
		["shot", "c3_squeeze"],
		["walk", "through", W(-5.0, 42.0)],
		["look"],
		["walk", "back", W(1.0, 36.6)],
		["look"],
		["ring", "cave_pack"],
		["walk", "scree foot", W(20.5, 27.0)],
		["self", "status:sneak"],
		["walk", "ledge top", dp.top_spot()],
		["self", "status:relaxed"],
		["look"],
		["ring", "cave_ledge"],
		["wait", 6.0],
		["look"],
		["shot", "c4_ledge"],
		["ring", "cave_ledge"],
		["wait_auto", 14.0],
		["shot", "c5_hall"],
		["walk", "camp", W(20.0, 41.4)],
		["look"],
		["ring", "find_cave_camp"],
		["shot", "c6_camp"],
		["walk", "rope foot", dp.bottom_spot()],
		["look"],
		["ring", "cave_ledge"],
		["wait_auto", 14.0],
		["look"],
		["ring", "cave_ledge", 1],
		["walk", "scree foot again", W(20.5, 27.0)],
		["walk", "out", W(-3.0, 3.0)],
		["walk", "outside", cm + Vector2(2, 8)],
		["end"],
	]

func _process(_d) -> bool:
	f += 1
	if f < 20:
		return false
	if f == 20:
		o = main.scatter.cave["o"]
		main._stick_id = 99
		steps = _steps()
		t_step = f
	if si >= steps.size():
		return false
	var s: Array = steps[si]
	var secs := float(f - t_step) / 30.0
	match s[0]:
		"walk":
			if path.is_empty() and secs < 0.05:
				var from := Vector2(_cap().x, _cap().z)
				path = _plan(from, s[2])
				held.clear()
				stuck_n = 0
				if path.is_empty():
					ok(false, "a walk route to %s exists" % s[1])
					_next()
					return false
			if _steer() or secs > 120.0:
				main._stick = Vector2.ZERO
				var d := Vector2(_cap().x, _cap().z).distance_to(s[2])
				ok(d < 2.5, "walked to %s (%.0f s, %.1f m off%s)" % [s[1], secs, d, ", held up at " + str(held) if not held.is_empty() else ""])
				print("  floor dy %.2f in_cave %s dark %s torch %s" % [main.scatter.cave_floor_dy(_cap().x, _cap().z), main.scatter.in_cave(_cap().x, _cap().z), str(main.get("in_cave_dark")), str(main.play.combat.torch_on())])
				path = []
				_next()
		"look":
			_print_rings(str(steps[si - 1][1]) if steps[si - 1].size() > 1 else "?")
			_next()
		"ring":
			if secs < 0.05:
				_press_ring(s[1], s[2] if s.size() > 2 else 0)
			# he walks over to it first (12-30): the thumb stays off the stick until he is there
			elif not main.auto_busy() or main._auto_what != "Walking over":
				_next()
		"self":
			print("  SELF PRESS %s -> %s" % [s[1], main.play.press(s[1])])
			_next()
		"wait":
			if secs >= float(s[1]):
				_next()
		"wait_auto":
			if (not main.auto_busy() and not main.play.cave.rope_step() and secs > 0.5) or secs > float(s[1]):
				print("  waited %.1f s (at %s, floor dy %.2f)" % [secs, str(Vector2(_cap().x, _cap().z).round()), main.scatter.cave_floor_dy(_cap().x, _cap().z)])
				_next()
		"shot":
			_shot(s[1])
			_next()
		"end":
			var notes: Array = main.play.notes
			print("NOTES: %s" % str(notes))
			print("BODY: %s" % str(main.play.body.status()))
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false

func _next() -> void:
	si += 1
	t_step = f
	var notes: Array = main.play.notes
	while notes_seen < notes.size():
		print("  NOTE: %s" % notes[notes_seen])
		notes_seen += 1
