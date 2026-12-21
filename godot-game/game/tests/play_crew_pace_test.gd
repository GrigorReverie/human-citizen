extends SceneTree
## Grigor 12-21 22:54Z: "my crew characters, when they follow me, don't adjust to the speed I'm going: if I'm running
## they don't run; going slow they switch between moving and not moving. They should do pretty much what I do."
## ALL FOLLOW, then the captain walks slowly, walks, runs, sneaks and stops on the stick; the crew must keep up, run when
## he runs, and never stop-start while he keeps moving.
## Grigor 12-21 23:27Z (video): "always adapt to a proper speed in animations so it doesn't flicker": the crew's
## gait (stand / walk / run) must hold steady while he keeps one pace, and they turn smoothly, never flick round.
## godot --headless --fixed-fps 30 --path . -s res://tests/play_crew_pace_test.gd
var main
var f := 0
var fails := 0
var t0 := 0
var leg := ""
var legs := [["slow", 0.3, 12.0], ["walk", 0.7, 10.0], ["run", 1.0, 12.0], ["walk2", 0.7, 10.0], ["zigzag", 0.7, 10.0],
	["stopgo", 0.7, 12.0], ["sneak", 0.7, 10.0], ["stop", 0.0, 4.0]]
var li := -1
var stats := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	# open flats west of the pad, heading west: room to run
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "-60,60"})
	root.add_child(main)

func _names() -> Array:
	return main.play.crew.orders.keys()

func _next() -> void:
	li += 1
	t0 = f
	if li >= legs.size():
		return
	leg = legs[li][0]
	if leg == "sneak":
		main.play.press("status:sneak")
	elif leg == "stop":
		main.play.press("status:relaxed")
	stats = {"stops": {}, "moving": {}, "worst_gap": 0.0, "cap_d": 0.0, "crew_d": {}, "last": {}, "gait": {}, "gaits": {},
		"face": {}, "flicks": {}}
	print("-- %s" % leg)

func _process(_d) -> bool:
	f += 1
	if f == 30:
		# the crew come out of the rover to him first, then ALL FOLLOW
		var rv = main.rover
		rv.position = Vector3(-52, rv.position.y, 66)
		main.play.press("crew_all:follow")
		ok(_names().size() >= 2, "ALL FOLLOW: %s on him" % str(_names()))
		main._stick_id = 99
	if f == 300:
		_next()
	if li < 0 or li >= legs.size():
		return false
	# west on the stick (screen directions)
	var cam: Basis = main.rig.camera.global_basis
	var r := Vector2(cam.x.x, cam.x.z).normalized()
	var u := Vector2(-cam.z.x, -cam.z.z).normalized()
	var w := Vector2(-1, 0.15).normalized()
	var k := f - t0
	if leg == "zigzag":
		w = w.rotated(0.6 if (k / 30) % 2 == 0 else -0.6)      # weave left and right each second
	var push := float(legs[li][1])
	if leg == "stopgo" and (k / 45) % 2 == 1:
		push = 0.0                                              # walk 1.5 s, stand 1.5 s
	main._stick = Vector2(w.dot(r), w.dot(u)).normalized() * push
	var cp: Vector3 = main.captain.global_position
	var warm := f - t0 > 75                     # 2.5 s to settle into the new pace
	for n in _names():
		var nd: Node3D = main.play.crew.node_of(n)
		var p := nd.global_position
		var gap := Vector2(p.x - cp.x, p.z - cp.z).length()
		var last: Vector3 = stats["last"].get(n, p)
		var moved := Vector2(p.x - last.x, p.z - last.z).length()
		stats["last"][n] = p
		var cs: CaptainSprite = main.play.crew.members()[n]["cs"]
		var g: String = cs.move
		var fc: Vector2 = cs.facing
		var lf: Vector2 = stats["face"].get(n, fc)
		stats["face"][n] = fc
		if warm and lf != Vector2.ZERO and fc != Vector2.ZERO and absf(lf.angle_to(fc)) > 0.45:
			stats["flicks"][n] = int(stats["flicks"].get(n, 0)) + 1
		if warm and stats["gait"].has(n) and stats["gait"][n] != g:
			stats["gaits"][n] = int(stats["gaits"].get(n, 0)) + 1
		stats["gait"][n] = g
		if not warm:
			continue
		stats["worst_gap"] = maxf(stats["worst_gap"], gap)
		stats["crew_d"][n] = float(stats["crew_d"].get(n, 0.0)) + moved
		var mv: bool = moved > 0.002
		if stats["moving"].has(n) and stats["moving"][n] and not mv and main.play.crew.cap_spd > 0.2:
			stats["stops"][n] = int(stats["stops"].get(n, 0)) + 1
		stats["moving"][n] = mv
	if warm:
		stats["cap_d"] += main.play.crew.cap_spd / 30.0
	if f - t0 >= int(float(legs[li][2]) * 30.0):
		var secs := float(legs[li][2]) - 2.5
		var cs := float(stats["cap_d"]) / secs
		var line := []
		for n in _names():
			line.append("%s %.1f m/s" % [n, float(stats["crew_d"].get(n, 0.0)) / secs])
		print("  captain %.1f m/s, crew %s, worst gap %.1f m, stops while he moved %s, gait changes %s, facing flicks %s" % [cs,
			", ".join(line), stats["worst_gap"], str(stats["stops"]), str(stats["gaits"]), str(stats["flicks"])])
		var flicks := 0
		for n in stats["flicks"]:
			flicks += int(stats["flicks"][n])
		ok(flicks == 0, "%s: nobody snaps round (%s)" % [leg, str(stats["flicks"])])
		var most := 0
		for n in stats["gaits"]:
			most = maxi(most, int(stats["gaits"][n]))
		var allow := 9 if leg == "stopgo" else 1                 # stop-go: walk/stand each 1.5 s, no more
		ok(most <= allow, "%s: walk/run/stand holds steady (most changes %d, allowed %d)" % [leg, most, allow])
		if leg in ["zigzag", "stopgo"]:
			ok(float(stats["worst_gap"]) < 9.0, "%s: the crew keep up (worst %.1f m from him)" % [leg, stats["worst_gap"]])
		elif leg == "stop":
			for n in _names():
				ok(float(stats["crew_d"].get(n, 0.0)) / secs < 0.3, "%s stands when he stands" % n)
		else:
			ok(float(stats["worst_gap"]) < 9.0, "%s: the crew keep up (worst %.1f m from him)" % [leg, stats["worst_gap"]])
			var stops := 0
			for n in stats["stops"]:
				stops += int(stats["stops"][n])
			ok(stops == 0, "%s: nobody stops and starts while he keeps moving (%s)" % [leg, str(stats["stops"])])
			for n in _names():
				var v := float(stats["crew_d"].get(n, 0.0)) / secs
				ok(absf(v - cs) < maxf(0.35, cs * 0.2), "%s: %s keeps his pace (%.1f vs his %.1f m/s)" % [leg, n, v, cs])
		_next()
		if li >= legs.size():
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
