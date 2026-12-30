extends SceneTree
## Places kept round him turn with the way he walks, after a few steps (Grigor 12-23 NOTE).
var main
var f := 0
var fails := 0
var cr
var start := Vector2.ZERO
var off0 := Vector2.ZERO

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-24,40"})
	root.add_child(main)

func cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)

func _process(_d):
	f += 1
	if main.get("play") == null:
		return false
	cr = main.play.crew
	if f == 30:
		main.play.press("crew_all:come")
	if f == 200:
		# walk him north-east a little so his way of travel is known, then place Kaia 6 m to his right
		start = cap2()
	if f > 200 and f < 330:
		main.captain.position += Vector3(0, 0, -0.12)      # north
	if f == 332:
		var p := cap2() + Vector2(6, 0)
		cr.press("crew_pick:none")
		cr.press("crew_pick:Kaia")
		cr.press("crew_send:%f:%f:0:0:hold:1.2" % [p.x, p.y])
		off0 = cr.rel_now("Kaia")
		ok(off0.distance_to(Vector2(6, 0)) < 0.5, "Kaia placed 6 m east of him (%s)" % str(off0))
	if f > 332 and f < 340:
		main.captain.position += Vector3(0.12, 0, 0)        # a step east: not yet
	if f == 340:
		ok(cr.rel_now("Kaia").distance_to(off0) < 0.5, "one step the other way: her place holds (%s)" % str(cr.rel_now("Kaia")))
	if f > 340 and f < 520:
		main.captain.position += Vector3(0.12, 0, 0)        # he keeps walking east
	if f == 520:
		var o: Vector2 = cr.rel_now("Kaia")
		ok(o.y > 4.0 and absf(o.x) < 2.5, "after he turned east and walked on, her place turned with him: now south of him, on his right (%s)" % str(o))
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
