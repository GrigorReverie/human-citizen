extends SceneTree
## Version 3 interface playtest with real touch events (Pip): drag = walk, a finger that never lifts can't lock the
## stick, FLY by the right thumb, the rocker climbs, hold the captain = ring, tap outside closes, tap = thought,
## the device opens, switches screens, sets a waypoint and closes on a tap outside.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_ui_test.gd
var main
var hud
var f := 0
var fails := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

## game px -> window px (events come in window pixels and the stretch maps them back)
func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	Input.parse_input_event(e)

const IOS_ID := -1534567890

func o_last() -> Vector2:
	var vs: Vector2 = hud.vsize()
	return Vector2(vs.x * 0.25, vs.y * 0.75) + Vector2(0, -V3Style.pt(60))

func cap_screen() -> Vector2:
	return main.rig.camera.unproject_position(main.captain.global_position + Vector3(0, 0.9, 0))

func btn(id: String) -> Dictionary:
	for b in hud._buttons:
		if b["id"] == id:
			return b
	return {}

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "17", "time_run": "0", "at": "-6,12", "alt": "buttons"})   # the Mule is the ship now: FLY shows within her 18 m
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	var vs: Vector2 = hud.vsize() if hud else Vector2.ZERO
	match f:
		20:
			mark["p"] = main.captain.position
			var o := Vector2(vs.x * 0.25, vs.y * 0.75)
			# an iPhone finger: its number arrives huge and wrapped negative (Grigor 12-20: stick showed, he never moved)
			touch(IOS_ID, o, true)
			drag(IOS_ID, o + Vector2(0, -V3Style.pt(60)))
		50:
			ok(main.captain.position.distance_to(mark["p"]) > 1.5, "an iPhone thumb drag (finger %d) walks him (%.1f m)" % [IOS_ID, main.captain.position.distance_to(mark["p"])])
			touch(IOS_ID, o_last(), false)
			# a second finger comes down while the first never lifted (lost touch): the stick must still work after
			touch(0, Vector2(vs.x * 0.3, vs.y * 0.7), true)
			drag(0, Vector2(vs.x * 0.3, vs.y * 0.7) + Vector2(V3Style.pt(60), 0))
			mark["p"] = main.captain.position
		70:
			ok(main.captain.position.distance_to(mark["p"]) > 1.0, "a finger that never lifted does not lock the stick")
			touch(0, Vector2(vs.x * 0.3, vs.y * 0.7), false)
		72:
			ok(main._stick_id == -1 and main._stick == Vector2.ZERO, "let go = stick off")
			ok(not btn("fly").is_empty(), "FLY shows by the right thumb near the ship")
			# tap the captain: a thought
			touch(1, cap_screen(), true)
		74:
			touch(1, cap_screen(), false)
		76:
			ok(hud.bubbles.any(func(bb): return bb["kind"] == "thought"), "tap the captain = a thought bubble")
			touch(2, cap_screen(), true)
		100:
			ok(hud.ring_open and hud.ring_target == "captain", "hold the captain = his ring")
			touch(2, cap_screen(), false)
		102:
			touch(3, Vector2(vs.x * 0.1, vs.y * 0.1), true)
		104:
			touch(3, Vector2(vs.x * 0.1, vs.y * 0.1), false)
		106:
			ok(not hud.ring_open, "tap outside closes the ring")
			var d: Dictionary = btn("device")
			touch(4, d["c"], true)
		108:
			touch(4, btn("device")["c"], false)
		120:
			ok(hud.device.is_open() and hud.device.tab == "map", "device opens on the map")
			# tap the CREW tab
			var crew_r: Rect2 = hud.device._tabs()[3][3]
			touch(5, crew_r.get_center(), true)
		122:
			touch(5, hud.device._tabs()[3][3].get_center(), false)
		124:
			ok(hud.device.tab == "crew", "CREW tab")
			var map_r: Rect2 = hud.device._tabs()[0][3]
			touch(5, map_r.get_center(), true)
		126:
			touch(5, hud.device._tabs()[0][3].get_center(), false)
		128:
			var mr: Rect2 = hud.device._map_rect()
			touch(6, mr.get_center() + Vector2(mr.size.x * 0.2, mr.size.y * 0.2), true)
		130:
			var mr2: Rect2 = hud.device._map_rect()
			touch(6, mr2.get_center() + Vector2(mr2.size.x * 0.2, mr2.size.y * 0.2), false)
		132:
			ok(hud.device.waypoint != null, "tap the map = waypoint (%s)" % hud.device.waypoint_line())
			touch(7, Vector2(vs.x * 0.3, vs.y * 0.3), true)       # clear of the messages up top (a tap there lets a message go)
		134:
			touch(7, Vector2(vs.x * 0.3, vs.y * 0.3), false)
		150:
			ok(not hud.device.is_open(), "tap outside closes the device")
			touch(8, btn("fly")["c"], true)
		152:
			touch(8, btn("fly")["c"], false)
		154:
			ok(main.auto_busy(), "FLY: he walks to the ramp and up into her first (no snapping)")
			main.auto_finish()
		160:
			ok(main.flight.phase == "air", "FLY takes off")
		200:
			mark["y"] = main.core.y
			var r: Dictionary = btn("rocker")
			ok(not r.is_empty(), "CLIMB / DESCEND rocker in flight")
			touch(9, (r["rect"] as Rect2).position + Vector2(r["rect"].size.x * 0.5, r["rect"].size.y * 0.2), true)
		280:
			ok(main.core.y > mark["y"] + 5.0, "hold CLIMB climbs (%.1f m)" % (main.core.y - mark["y"]))
			var r2: Rect2 = btn("rocker")["rect"]
			drag(9, r2.position + Vector2(r2.size.x * 0.5, r2.size.y * 0.8))
			mark["y"] = main.core.y
		400:                               # the Mule carries her climb a moment before she sinks
			ok(main.core.y < mark["y"] - 3.0, "slide to DESCEND descends (%.1f m)" % (main.core.y - mark["y"]))
			touch(9, Vector2.ZERO, false)
		402:
			ok(main._up == 0.0, "let go = hold height")
			print("RESULT fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
