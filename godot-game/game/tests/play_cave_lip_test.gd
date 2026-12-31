extends SceneTree
## Up the scree onto the ledge from any side of the slope, at any pace (12-31: the slope met the ledge in a 0.24 m lip,
## and he stood still at it unless his steps happened to be tiny). The sheer faces still stop him.
## godot --headless --fixed-fps 30 --path . -s res://tests/play_cave_lip_test.gd
var main
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "14", "time_run": "0", "at": "419,-78"})
	root.add_child(main)

## how far of the way from a to b his steps of one length take him, 0..1 (cave local metres)
func _go(a: Vector2, b: Vector2, step: float) -> float:
	var p := V3Cave.pt(a.x, a.y)
	var e := V3Cave.pt(b.x, b.y)
	var n := ceili(p.distance_to(e) / step)
	for i in n:
		var u := p.lerp(e, float(i) / n)
		var v := p.lerp(e, float(i + 1) / n)
		if not main.scatter.cave_step_ok(Vector3(u.x, 0, u.y), Vector3(v.x, 0, v.y)):
			return float(i) / n
	return 1.0

func _process(_d) -> bool:
	f += 1
	if f < 30:
		return false
	main.scatter.below = true
	var bad := []
	var n := 0
	for side in [-0.9, -0.5, 0.0, 0.5, 0.9]:
		for step in [0.015, 0.03, 0.045, 0.06, 0.1, 0.16]:
			n += 1
			var got := _go(Vector2(20.0 + side, 28.6), Vector2(21.4 + side * 0.6, 34.0), step)
			if got < 1.0:
				bad.append([side, step, snappedf(got, 0.01)])
	ok(bad.is_empty(), "%d ways up the scree onto the ledge, stopped on %d %s" % [n, bad.size(), str(bad.slice(0, 4))])
	var up := 0
	for step in [0.015, 0.03, 0.045, 0.06, 0.1, 0.16]:
		if _go(Vector2(21.0, 39.0), Vector2(21.4, 35.0), step) >= 1.0:
			up += 1
	ok(up == 0, "the ledge's 4 m face still can't be walked up (%d)" % up)
	print("DONE fails=%d" % fails)
	quit(fails)
	return true
