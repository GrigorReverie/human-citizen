extends SceneTree
## Gale's probe: how long one route search takes on Halden (desktop numbers; a phone is ~4-6x slower).
##   godot --headless --fixed-fps 30 --path . -s res://tests/route_perf.gd
var main
var frames := 0
var done := false

func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)

func _physics_process(_d: float) -> bool:
	frames += 1
	if frames < 60 or done:
		return done
	done = true
	var w := WalkRoute.new()
	w.height_fn = main.ground_height
	w.space = main.get_world_3d().direct_space_state
	w.exclude = [main.captain.get_rid()]
	var c := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	for b in [c + Vector2(20, 0), c + Vector2(-60, 40), c + Vector2(90, 90), c + Vector2(-120, -60), c + Vector2(0, 150)]:
		var t0 := Time.get_ticks_usec()
		var r := w.find(c, b)
		var t1 := Time.get_ticks_usec()
		var r2 := w.find(c, b)
		var t2 := Time.get_ticks_usec()
		print("to %s: %d pts, looked %d, cold %.1f ms, warm %.1f ms, cache %d" % [b, r.size(), w.looked, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, w._solid.size()])
	w.shelter_fn = main.shelter_at
	print("rocks %d bushes %d" % [main.foliage.blockers.size(), main.foliage.bushes.size()])
	var hist := [0, 0, 0, 0]
	for z in range(-300, 300, 2):
		for x in range(-300, 300, 2):
			var v: float = main.shelter_at(x, z)
			hist[mini(3, int(v * 4.0))] += 1
	print("shelter hist ", hist)
	for zz in range(70, 112, 3):
		var line := ""
		for xx in range(-80, -18, 1):
			var v: float = main.shelter_at(xx + 0.5, zz + 0.5)
			line += " .:-=+*#%@"[clampi(int(v * 10.0), 0, 9)]
		print("%4d %s" % [zz, line])
	var cnt := {}
	for bb in main.foliage.bushes:
		if bb["h"] < 1.0:
			continue
		var k := Vector2i(floori(bb["pos"].x / 20.0), floori(bb["pos"].z / 20.0))
		cnt[k] = cnt.get(k, 0) + 1
	var ks := cnt.keys()
	ks.sort_custom(func(x, y): return cnt[x] > cnt[y])
	for i in 6:
		print("dense 20 m cell ", ks[i] * 20, " tall bushes ", cnt[ks[i]], " from cap ", Vector2(ks[i] * 20) + Vector2(10, 10) - c)
	for ab in [[Vector2(-75, 70), Vector2(-25, 110)], [Vector2(-80, 90), Vector2(-20, 92)], [Vector2(-50, 65), Vector2(-48, 115)], [Vector2(-70, 105), Vector2(-28, 104)]]:
		c = ab[0]
		var b: Vector2 = ab[1]
		var t0 := Time.get_ticks_usec()
		var r := w.find(c, b, true, true)
		var t1 := Time.get_ticks_usec()
		var r0 := w.find(c, b, true, false)
		print("sneak to %s: %d pts, looked %d, %.1f ms; len %.0f vs %.0f m, shelter %.2f vs %.2f" % [b, r.size(), w.looked, (t1 - t0) / 1000.0,
				_len(c, r), _len(c, r0), _shelter(c, r), _shelter(c, r0)])
	# into the cliff / unreachable
	var t3 := Time.get_ticks_usec()
	var s := w.begin(c, c + Vector2(400, 0))
	var fr := 0
	while not s.step(2500):
		fr += 1
	print("far: looked %d, frames %d, %.1f ms total" % [s.looked, fr + 1, (Time.get_ticks_usec() - t3) / 1000.0])
	quit(0)
	return true


func _len(a: Vector2, r: PackedVector2Array) -> float:
	var n := 0.0
	var p := a
	for q in r:
		n += p.distance_to(q)
		p = q
	return n


func _shelter(a: Vector2, r: PackedVector2Array) -> float:
	var tot := 0.0
	var n := 0
	var p := a
	for q in r:
		var k := int(ceil(p.distance_to(q) / 0.5))
		for i in k:
			var m := p.lerp(q, float(i) / k)
			tot += main.shelter_at(m.x, m.y)
			n += 1
		p = q
	return tot / maxf(n, 1)
