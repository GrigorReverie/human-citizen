extends SceneTree
## T-20 flight camera: zooms out with altitude, looks ahead along the flight.
var main
var f := 0
var fails := 0
func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func ok(c: bool, msg: String) -> void:
	print(("PASS " if c else "FAIL ") + msg)
	if not c:
		fails += 1
func _process(d):
	f += 1
	var t2: T20Ship = main.t20
	if f == 5:
		main.go_to_t20()
		main.captain.place_world(t2.global_transform * Vector3(4.85, 0, 3.2))
		main.hud.press("t20_board")
		main.hud.press("t20_up")
	if f > 5 and f < 300:
		t2.up = true
	if f == 300:
		t2.core.y += 120.0
		t2.core.vel = Vector2(70, 0)
	if f == 400 or f == 700:
		print("f%d alt %.1f speed %.1f boost %.2f look %s" % [f, t2.alt, t2.speed(), main.rig.boost, str(main._look)])
	if f == 400:
		ok(main.rig.boost > 1.4, "view zoomed out while climbing")
		ok(main._look.x > 20.0, "view looks ahead along the flight")
	if f == 700:
		main.show_brask()
		ok(main.ship.visible and main.people.crew[0].mode == "ship", "Brask and crew back")
		print("DONE fails=", fails)
		return true
	return false
