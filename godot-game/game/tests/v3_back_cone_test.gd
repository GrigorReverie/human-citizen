extends SceneTree
## Grigor 12-31: "a cone within the rover joystick that if I stay within it, it goes straight back and doesn't try to
## turn around". Drives the rover with the stick held straight behind her (and just inside / outside the wedge):
## inside she backs straight as far as he holds it; with backcone off (old) she swings round after 8 m.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_back_cone_test.gd
var main
var rv
var f := 0
var fails := 0
var case_i := -1
var t0 := 0
var p0 := Vector3.ZERO
const START := Vector3(-12, 0, 92)
## [name, off-angle from straight back (rad), cone on]
var CASES := [["straight back", 0.0, true], ["inside the wedge, 0.3 off", 0.3, true], ["old: straight back, no wedge", 0.0, false], ["outside the wedge, 0.7 off", 0.7, true]]

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "12", "time_run": "0", "at": "-12,80", "save": "0", "welcome": "0", "traffic": "0"})
	root.add_child(main)

func _ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1

func _start(i: int) -> void:
	case_i = i
	t0 = f
	rv.speed = 0.0
	rv.backing = false
	rv.heading = PI
	rv.rotation.y = PI
	rv.position = START + Vector3(0, main.ground.height_at(START.x, START.z), 0)
	rv.back_cone_on = CASES[i][2]
	p0 = rv.position

func _stick_for(off: float) -> Vector2:
	var cam: Camera3D = main.rig.camera
	var r := Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
	var u := Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized()
	var h: float = rv.heading + PI + off
	var w := Vector3(cos(h), 0, -sin(h))
	return Vector2(w.dot(r), w.dot(u))

var h_start := 0.0
func _process(_d: float) -> bool:
	f += 1
	if f == 60:
		rv = main.rover
		rv.get_in(true)
		rv.directional = true
		rv.lever_mode = false
		main._stick_id = 99
		_start(0)
		return false
	if case_i < 0:
		return false
	var c = CASES[case_i]
	if f - t0 == 1:
		h_start = rv.heading
	# the stick is held at a fixed screen direction, as a thumb would be (the angle off her tail at the start)
	if f - t0 <= 1:
		set_meta("st", _stick_for(c[1]))
	main._stick = get_meta("st")
	if f - t0 == 330:
		var dh := absf(angle_difference(rv.heading, h_start))
		var d := Vector2(rv.position.x - p0.x, rv.position.z - p0.z)
		var back := Vector2(cos(h_start + PI), -sin(h_start + PI))
		var along := d.dot(back)
		print("%s: turned %.2f rad, moved %.1f m back, in wedge %s" % [c[0], dh, along, rv.in_back_cone])
		match case_i:
			0:
				_ok(dh < 0.05 and along > 15.0, "straight back: she backs straight more than 15 m and does not turn (%.2f rad, %.1f m)" % [dh, along])
			1:
				_ok(dh < 0.05 and along > 15.0, "0.3 rad off, inside the wedge: still straight back (%.2f rad, %.1f m)" % [dh, along])
			2:
				_ok(dh > 0.4, "old way (backcone=0): she swings round after 8 m (%.2f rad)" % dh)
			3:
				_ok(dh > 0.2, "0.7 rad off, outside the wedge: she steers her tail toward the stick as before (%.2f rad)" % dh)
		if case_i + 1 < CASES.size():
			_start(case_i + 1)
		else:
			print("DONE fails=%d" % fails)
			quit()
	return false
