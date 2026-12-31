extends SceneTree
## A ship out of the camera's view keeps no pictures in video memory, and is there before any of her can be seen (12-31,
## PixelPieces.sight, ShipFleet.in_sight). He is moved down Halden's street and back to the pad at a walk, a run and the
## rover's pace; on every frame each ship with a point in the view must be drawn.
## godot --headless --path . --fixed-fps 30 -s tests/v3_ship_sight_test.gd
const LEGS := [[Vector2(118, -14), 7.0], [Vector2(-12, 36), 7.0], [Vector2(118, -14), 22.0], [Vector2(-12, 36), 22.0], [Vector2(4, 90), 22.0], [Vector2(20, -34), 40.0]]
var main
var f := 0
var leg := 0
var wait := 0.0                      # s of game time: the pictures go after 8 s, however fast the frames come
var fails := 0
var missing := []
var gone := {}
var seen := {}
var early := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	root.size = Vector2i(393, 852)         # (his phone upright: a wide window sees the ships from the far end of the street)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "fleet": "1", "welcome": "0", "t": "11", "at": "20,30"})
	root.add_child(main)

func _ships() -> Array:
	return [[main.sk, main._ship_at, main._ship_key]] + main.fleet.others.map(func(e): return [e["kind"], e["at"], e["key"]])

func _in_view(kd: ShipKind, at: Vector3) -> bool:
	var r: Rect2 = root.get_visible_rect()
	for i in 13:
		for j in 9:
			var q: Vector2 = kd.half.position + kd.half.size * Vector2(i / 12.0, j / 8.0)
			if main._in_outline(kd.pic, q.x, q.y) and r.has_point(main.rig.camera.unproject_position(at + Vector3(q.x, 1.5, q.y))):
				return true
	return false

func _drawn(key: String) -> bool:
	for c in main.pieces.chunks[key].get_children():
		if c.has_meta("real_atlas"):
			var m: ShaderMaterial = main.pieces.mats[c.get_meta("real_atlas")]
			if not c.visible or m.get_shader_parameter("col") == null or m.get_shader_parameter("nh") == null:
				return false
	return true

func _process(d: float) -> bool:
	f += 1
	if f < 40:
		return false
	for s in _ships():
		var there := _drawn(s[2])
		if _in_view(s[0], s[1]):
			seen[s[0].id] = true
			if not there:
				missing.append([s[0].id, f, main.captain.position])
		elif not there:
			gone[[s[0].id, leg]] = true
	if wait > 0.0:
		wait -= d
		if wait <= 0.0:
			if leg == 0:
				var p = main.pieces
				ok(not p._atlas_on.get("brask_landed", false) and not p._atlas_on.get("mule_parked", false), "at the far end of the street neither ship holds pictures")
				ok(main.fleet.solid(main.fleet.others[0]["at"]) or main.fleet.solid(main.fleet.others[0]["at"] + Vector3(3, 0, 0)), "she is still solid there")
			leg += 1
			if leg == LEGS.size():
				ok(seen.size() == 2, "both ships came into view")
				ok(gone.keys().any(func(k): return k[0] == "brask" and k[1] == 2) and gone.keys().any(func(k): return k[0] == "mule" and k[1] == 2), "their pictures go again the second time")
				ok(missing.is_empty(), "a ship in the view is always drawn %s" % str(missing.slice(0, 4)))
				print("DONE %d fails" % fails)
				quit(1 if fails > 0 else 0)
		return false
	var to: Vector2 = LEGS[leg][0]
	var c := Vector2(main.captain.position.x, main.captain.position.z).move_toward(to, float(LEGS[leg][1]) * minf(d, 0.05))
	main.captain.position = Vector3(c.x, main.ground.height_at(c.x, c.y), c.y)
	main._auto.clear()
	if c == to:
		wait = 11.0
	return false
