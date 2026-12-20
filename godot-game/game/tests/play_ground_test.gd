extends SceneTree
## Version 3 gameplay round G5: rough ground (steep cliff stops him, a long drop stops him, scramble pace), and a
## rigged rope that lets him climb the cliff band by the cave, coiled again at the top; ropes kept in the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_ground_test.gd
var main
var g
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _start(opts: Dictionary) -> void:
	if main != null:
		main.queue_free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", opts)
	root.add_child(main)
	t0 = f

func _initialize():
	_start({"save": "1", "new": "1", "time_run": "0", "t": "11"})

func _put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

## the stick that walks him along world direction d (x, z)
func _stick_for(d: Vector2) -> Vector2:
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	var v := Vector2(d.dot(r), d.dot(u))
	return v.normalized() * 0.7

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 10:
				g = main.play.ground
				var foot := PixelPlay.cliff_foot() + Vector2(9, -12)      # round props: a boulder sits on the old line at x+15
				_put(foot)
				mark["y0"] = main.captain.position.y
				main.captain.facing = Vector2(0, 1)
				main._stick_id = 99
				main._stick = _stick_for(Vector2(0, 1))
			if k == 130:
				var rise: float = main.captain.position.y - float(mark["y0"])
				ok(rise < 6.0, "the cliff stops him at its foot (rose %.1f m)" % rise)
				ok(g.slope_ahead > V3Ground.UP_MAX, "too steep ahead (%.0f deg)" % g.slope_ahead)
				ok(main.play.notes.has("Too steep to climb. A rope would do it."), "he says why")
				ok(not g.can_rig() or main.play.kit.pack.count("rope") > 0, "no rope, no RIG ROPE")
				main.play.kit.pack.add("rope", 1)
				ok(g.can_rig() and main.play.self_items()[0][1] == "rope_rig", "RIG ROPE first on his ring with a rope in the pack")
				var r: String = main.play.press("rope_rig")
				ok(g.ropes.size() == 1 and main.play.kit.pack.count("rope") == 0, "rope rigged (%s)" % r)
				ok((g.ropes[0]["b"] as Vector3).y - main.captain.position.y > 20.0, "tied off at the top")
			if k == 132:
				ok(g.on_rope and main.play.speed_factor() < 0.4 and not main.play.can_run(), "on the rope: slow climb, no running")
			if k == 1150:
				main._stick = Vector2.ZERO
				var top: Vector3 = g.ropes[0]["b"]
				ok(main.captain.position.y > top.y - 3.0, "climbed to the top (%.1f of %.1f m)" % [main.captain.position.y, top.y])
				var rm := {}
				for m in main.play.markers():
					if String(m["key"]).begins_with("rope_"):
						rm = m
				ok(not rm.is_empty(), "TAKE ROPE at the top end")
				main.play.press(rm["items"][0][1])
				ok(g.ropes.is_empty() and main.play.kit.pack.count("rope") == 1, "rope coiled and back in the pack")
				main._stick = _stick_for(Vector2(0, -1))
				mark["y1"] = main.captain.position.y
			if k == 1270:
				main._stick = Vector2.ZERO
				ok(main.captain.position.y > float(mark["y1"]) - 4.0, "a long drop stops him at the edge")
				# scramble pace on middling slopes
				g.on_rope = false
				g.slope_ahead = 36.0
				ok(g.speed_factor() < 0.6 and not g.can_run(), "scrambling up 36 deg: slow, no running")
				g.slope_ahead = 0.0
				# a rope stays rigged in the save
				main.play.press("rope_rig")
				ok(g.ropes.size() == 1, "rigged down from the top")
				main.play.save_now()
				_start({"save": "1", "time_run": "0"})
				stage = 1
		1:
			if k == 30:
				ok(main.play.ground.ropes.size() == 1, "rope kept in the save and drawn")
				main.play.save.wipe()
				print("play_ground_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	if f > 6000:
		ok(false, "timed out at stage %d" % stage)
		quit(1)
	return false
