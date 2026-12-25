extends SceneTree
## Stick direction = screen direction (Grigor 12-19 "when I drag up he goes down"): a stick pushed UP walks the captain
## UP the screen, RIGHT walks him right. Checked with the camera's own projection of his feet.
var main
var f := 0
var fails := 0
var p0 := Vector2.ZERO

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "13", "time_run": "0", "at": "-60,60"})
	root.add_child(main)

func scr() -> Vector2:
	return main.rig.camera.unproject_position(main.captain.global_position)

func _process(_d):
	f += 1
	var cam: Camera3D = main.rig.camera
	if f == 20:
		main._stick_id = 99
		set_meta("w", main.captain.global_position)
		main._stick = Vector2(0, 1)
	if f == 60:
		var a0: Vector3 = get_meta("w")
		var b0: Vector3 = main.captain.global_position
		ok(cam.unproject_position(b0).y < cam.unproject_position(a0).y - 3.0, "stick UP walks him up the screen (%.1f px)" % (cam.unproject_position(b0).y - cam.unproject_position(a0).y))
		main._stick = Vector2(1, 0)
		set_meta("w", main.captain.global_position)
	if f == 100:
		var a: Vector3 = get_meta("w")
		var b: Vector3 = main.captain.global_position
		var sa := cam.unproject_position(a)
		var sb := cam.unproject_position(b)
		ok(sb.x > sa.x + 3.0, "stick RIGHT walks him right on screen (%.1f px)" % (sb.x - sa.x))
		main._stick = Vector2(0, -1)
		set_meta("w", b)
	if f == 140:
		var a: Vector3 = get_meta("w")
		var b: Vector3 = main.captain.global_position
		ok(cam.unproject_position(b).y > cam.unproject_position(a).y + 3.0, "stick DOWN walks him down the screen")
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false

var _w0 := Vector3.INF
func _moved_up() -> bool:
	return false
