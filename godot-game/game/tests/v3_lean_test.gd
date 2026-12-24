extends SceneTree
## The view leans ahead of him, two fingers look ahead, a two-finger tap brings it home (Grigor 12-24 05:45-05:46Z).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_lean_test.gd
var main
var rig
var f := 0
var t0 := 39
var stage := "walk"
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "-60,40"})
	root.add_child(main)

func _go(s: String) -> void:
	stage = s
	t0 = f

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = rel
	Input.parse_input_event(e)

func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	rig = main.rig
	var el := f - t0
	var cp: Vector3 = main.captain.global_position
	match stage:
		"walk":
			main.captain.position += Vector3(0.1, 0, 0)       # 3 m/s east
			if el == 90:
				var off: Vector3 = rig._off
				var v: Vector3 = rig._vel
				ok(v.length() > 1.0 and off.length() > rig.size * 0.05, "walking: the view leans ahead (%.1f m)" % off.length())
				ok(off.normalized().dot(v.normalized()) > 0.9, "the lean points where he's going")
			if el == 91:
				_go("stop")
		"stop":
			if el == 90:
				ok(rig._off.length() < rig.size * 0.03, "stopped: the view eases back to him (%.2f m)" % rig._off.length())
				_go("fingers")
		"fingers":
			var vs: Vector2 = main.hud.vsize()
			var a := vs * Vector2(0.4, 0.45)
			var b := vs * Vector2(0.6, 0.45)
			if el == 1:
				touch(0, a, true)
			if el == 2:
				touch(1, b, true)
			if el >= 3 and el < 23:
				var k := float(el - 2)
				drag(0, a + Vector2(0, 8.0 * k), Vector2(0, 8))
				drag(1, b + Vector2(0, 8.0 * k), Vector2(0, 8))
			if el == 24:
				ok(rig.look.length() > 3.0, "two fingers dragged: the view looks away (%.1f m)" % rig.look.length())
			if el == 25:
				touch(0, a + Vector2(0, 160), false)
				touch(1, b + Vector2(0, 160), false)
			if el == 60:
				ok(rig.look.length() > 3.0, "let go, standing still: the look stays")
				touch(0, a, true)
				touch(1, b, true)
			if el == 63:
				touch(0, a, false)
				touch(1, b, false)
			if el == 65:
				ok(rig.look == Vector3.ZERO, "two-finger tap: back to him")
				rig.look_by(Vector3(8, 0, 0))
				_go("glide")
		"glide":
			main.captain.position += Vector3(0, 0, 0.1)
			if el == 75:
				ok(rig.look.length() < 1.0, "walking again: the look glides back (%.1f m)" % rig.look.length())
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
