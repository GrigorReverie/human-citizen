extends SceneTree
## The wind in everything (01-01, Grigor: "I don't see leaves flying around. I don't see the trees bending").
## godot --headless --fixed-fps 30 --path . -s res://tests/v3_wind_test.gd
var main
var f := 0
var bad := 0
var calm := 0


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "welcome": "0", "time_run": "0", "wx": "0", "go": "forest", "zoom": "40", "t": "11"})
	root.add_child(main)


func ok(what: String, yes: bool) -> void:
	print("PASS " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func _run(frames: int, strong: float, busy := false, flying := false) -> int:
	var b: WindBits = main.bits
	var n := 0
	for i in frames:
		main._wind_t += 1.0 / 30.0
		b.follow(main._want_mid, 40.0, 0.46, Vector4(1, 0, strong, 0), main._wind_t, 1.0 / 30.0, busy, flying)
		n = maxi(n, b.alive())
	return n


func _process(_d) -> bool:
	f += 1
	if f < 120:
		return false
	var b: WindBits = main.bits
	ok("the wind's clock runs", main._wind_t > 1.0)
	ok("there are trees to shed leaves (%d)" % b._near.size(), b._near.size() > 3)
	b._ends.fill(-1.0)
	calm = _run(240, 0.15)
	b._ends.fill(-1.0)
	var hard := _run(240, 1.1)
	ok("leaves fly in a light wind (%d)" % calm, calm > 5)
	ok("many more in a storm (%d)" % hard, hard > calm * 2)
	b._ends.fill(-1.0)
	ok("none start while he flies the ship", _run(120, 1.1, false, true) == 0)
	_run(1, 1.0, true)
	ok("none in a cave or a ship's rooms", not b.visible)
	for id in WindBits.TREE:
		if not main.pieces.has(id):
			ok("the tree %s is still in the library" % id, false)
	for id in LandKits.KITS:
		ok("the land %s has something on the wind" % id, WindBits.LAND.has(id))
	var sheds := 0
	for id in main.pieces.lib["pieces"]:
		var d: Dictionary = main.pieces.lib["pieces"][id]
		if d["kind"] == "tree" and float(d["sway"]) >= 0.1 and float(d["height_m"]) > 3.1 and not WindBits.TREE.has(id):
			ok("the tree %s sheds something" % id, false)
			sheds += 1
	ok("every leafy tree sheds", sheds == 0)
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad)
	quit(bad)
	return true
