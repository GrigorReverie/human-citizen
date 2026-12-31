extends SceneTree
## Grigor 12-31: a squad mate who drives the rover far takes the road for as much of the way as he can, then cuts across.
## The way itself (RoadWay) for many pairs, then real drives with the trucks about.
## godot --headless --fixed-fps 30 --path . -s res://tests/v3_road_drive_test.gd [-- say only=1 wait=134] (wait: s before he sets off, so other trucks are about)
const DRIVES := [[Vector2(230, 90), Vector2(520, -820), 420.0], [Vector2(20, 30), Vector2(700, -1250), 420.0], [Vector2(1500, -2450), Vector2(2560, -1500), 420.0], [Vector2(420, -420), Vector2(500, -440), 60.0], [Vector2(240, -20), Vector2(1840, 90), 300.0]]
var main
var rv
var f := 0
var fails := 0
var trip := -1
var t0 := 0
var sum := {}
var only := -1
var knocks := 0
var wait := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = int(a.substr(5))
		if a.begins_with("wait="):
			wait = int(a.substr(5))
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "wx": "0", "play_off": "encounters"})
	root.add_child(main)

func _ways() -> void:
	var tr: Traffic = main.land.traffic
	for e in [["halden to the dunes", Vector2(60, 0), Vector2(1500, -2560), true], ["dunes to the mill", Vector2(1500, -2560), Vector2(3480, -600), true], ["the mill to Shoulder", Vector2(3480, -600), Vector2(5600, -5100), true],
			["two spots far from any road", Vector2(-900, 700), Vector2(-1200, 1100), false], ["Halden to the salt", Vector2(60, 0), Vector2(-5200, 2150), false], ["Halden to Steps", Vector2(60, 0), Vector2(2700, 5350), false]]:
		var t := Time.get_ticks_usec()
		var w := tr.way(e[1], e[2])
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		var road := RoadWay.long(w)
		var all: float = road + (e[1].distance_to(w[0]) + w[-1].distance_to(e[2]) if w.size() > 0 else 0.0)
		print("  %s: %d m by road of %d m, straight %d m, %.1f ms" % [e[0], road, all, e[1].distance_to(e[2]), ms])
		if e[3]:
			ok(road > all * 0.85, "%s: by road" % e[0])
		elif w.size() > 0:
			ok(all <= e[1].distance_to(e[2]) * 1.8 + 301.0, "%s: no silly detour" % e[0])

func _start(i: int) -> void:
	trip = i
	t0 = f
	var a: Vector2 = DRIVES[i][0]
	rv.position = Vector3(a.x, main.ground.height_at(a.x, a.y), a.y)
	rv.speed = 0.0
	var t := Time.get_ticks_usec()
	rv.drive_to(DRIVES[i][1])
	sum = {"on": 0.0, "n": 0.0, "at": a, "bumps": rv.bumps, "top": 0.0, "far": 0.0, "road": rv.by_road(), "gap": 99.0}
	print("  drive %d planned in %.0f ms, by road %s" % [i, (Time.get_ticks_usec() - t) / 1000.0, rv.by_road()])

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null:
		return false
	rv = main.rover
	if f == 40:
		_ways()
		rv.position.z += 6.0
		for n in rv.crew:
			(rv.crew[n]["node"] as Node3D).global_position = rv.position + Vector3(randf_range(-3, 3), 0, 4)
		rv.mount_up()
	if f == 400 + wait * 30:
		rv.get_in(true)
		rv.rook_drives()
		_start(only if only >= 0 else 0)
	if trip < 0:
		return false
	var here := Vector2(rv.position.x, rv.position.z)
	if rv.bumps != knocks:
		print("    bump at %s, heading %.2f, speed %.1f, on the road %s, by a truck %.1f m off" % [here, rv.heading, rv.speed, rv.on_road(), main.land.traffic.rounds.reduce(func(m, r): return minf(m, r["way"].place().distance_to(here)), 999.0)])
		knocks = rv.bumps
	var gone: float = here.distance_to(sum["at"])      # counted in metres
	sum["at"] = here
	sum["n"] += gone
	if main.land.roads.off(here) < 6.0:
		sum["on"] += gone
	sum["top"] = maxf(sum["top"], rv.speed)
	for r in main.land.traffic.rounds:
		if r["truck"] != null:
			sum["gap"] = minf(sum["gap"], r["way"].place().distance_to(here))
	if OS.get_cmdline_user_args().has("say") and (f - t0) % 60 == 0:
		print("    t%d %s h%.2f v%.1f road%s s%.0f lat%.1f/%.1f free%s back%.1f tries%d path%d" % [(f - t0) / 30, here, rv.heading, rv.speed, rv.on_road(), rv._road["way"].s if rv.on_road() else 0.0,
				rv._road["way"].side if rv.on_road() else 0.0, rv._road_lat, rv._road_free, rv._back_t, rv._tries, rv._path.size()])
	if rv.auto_to == null or f - t0 > 30 * DRIVES[trip][2]:
		var left: float = here.distance_to(DRIVES[trip][1])
		print("  drive %d: %.0f s, %.0f%% on a road, top %.1f m/s, %d bumps, nearest truck's middle %.1f m, %.0f m left" % [trip, (f - t0) / 30.0, 100.0 * sum["on"] / sum["n"], sum["top"], rv.bumps - sum["bumps"], sum["gap"], left])
		ok(left < 12.0, "drive %d: he gets there" % trip)
		ok(rv.bumps - sum["bumps"] <= 2, "drive %d: hardly a bump" % trip)
		if trip != 3:
			ok(sum["road"] and sum["on"] > sum["n"] * 0.5, "drive %d: mostly by road" % trip)
		else:
			ok(not sum["road"], "a short hop goes straight there")
		if trip + 1 < DRIVES.size() and only < 0:
			_start(trip + 1)
		else:
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
