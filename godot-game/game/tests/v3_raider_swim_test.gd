extends SceneTree
## Raiders in water (Grigor 12-29 "I don't want my character to be struggling or swimming and the other ones just to
## kind of stroll by"): they wade the creek at his pace, the current takes them, one who is after him swims the pool
## and cannot shoot while he swims; a calm one walks round deep water.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_raider_swim_test.gd
var main
var f := 0
var fails := 0
var r: Dictionary
var from := Vector3.ZERO
var shots := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "at": "-560,240", "t": "15", "wx": "0"})
	root.add_child(main)


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, main.ground.height_at(x, z), z)


func _go(to: Vector2) -> void:
	var cb = main.play.combat
	var n: Node3D = r["node"]
	var d := to - Vector2(n.position.x, n.position.z)
	cb._move(r, d.normalized(), 4.0, 1.0 / 30.0, to)
	n.position = main.play.surface.swept(n.position, true, 1.0 / 30.0)
	n.position.y = main.ground.height_at(n.position.x, n.position.z)
	(r["cs"] as CaptainSprite).drive(1.0 / 30.0, main.play.surface.slowed(n.position, 4.0))


func _process(_d) -> bool:
	f += 1
	var cb = main.play.combat
	var sf = main.play.surface
	if f < 10:
		return false
	if f == 10:
		if cb.raiders.is_empty():
			cb._spawn()
		r = cb.raiders[0].duplicate()        # his own copy: the fight itself doesn't move him
		cb.raiders.erase(cb.raiders[0])
		(r["node"] as Node3D).visible = true
		r["state"] = "calm"
		(r["node"] as Node3D).position = _at(1085, 174)
		from = (r["node"] as Node3D).position
	var n: Node3D = r["node"]
	var cs: CaptainSprite = r["cs"]
	if f > 10 and f < 100:
		_go(Vector2(1085, 200))
	if f == 60:
		ok(cs.ground == &"wade" and cs.sink > 0.5, "a raider wades the creek (%.2f m deep in it)" % cs.sink)
		ok(sf.pace(n.position) < 0.6, "slowed as he is (%.2f)" % sf.pace(n.position))
		ok(n.position.x < from.x - 0.1, "the current takes him (%.2f m)" % (from.x - n.position.x))
	if f == 100:
		n.position = _at(-560, 209)
		sf.swam_t = 999.0
	if f > 100 and f < 300:
		sf.swam_t = 999.0
		_go(Vector2(-560, 250))
		if f % 20 == 0:
			ok(not cb.swimming(cs), "calm: he keeps out of deep water (%.2f m)" % sf.water_at(n.position)) if f == 280 else null
	if f == 300:
		n.position = _at(-560, 209)
		r["state"] = "alert"
	if f > 300 and f < 700:
		sf.swam_t = 0.0
		_go(Vector2(-560, 250))
	if f == 699:
		ok(cb.swimming(cs) and cs.ground == &"swim", "after the captain he swims (%.2f m)" % sf.water_at(n.position))
		var t0 = r.get("fired_t")
		cb.raider_shot(r, {"node": main.captain, "who": "_cap", "k": 0.0})
		ok(r.get("fired_t") == t0, "and cannot shoot while he does")
	if f == 700:
		print("DONE fails=%d" % fails)
		quit()
	return false
