extends SceneTree
## Pixel valley: walk, take off (live 3D Brask + shadow card), climb, land back to the flat picture.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/pixel_valley_test.gd
var main
var f := 0
var fails := 0
var p0: Vector3
var phase := "walk"
var t0 := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "17", "time_run": "0", "at": "-6,40"})
	root.add_child(main)

func _process(_d):
	f += 1
	if f == 10:
		p0 = main.captain.position
		main._stick_id = 99            # scripted stick (the keyboard leaves it alone)
		main._stick = Vector2(0.5, 0.0)
	if f == 70:
		main._stick = Vector2.ZERO
		ok(main.captain.position.distance_to(p0) > 2.0, "captain walks (%.1f m)" % main.captain.position.distance_to(p0))
		ok(absf(main.captain.position.y - main.ground.height_at(main.captain.position.x, main.captain.position.z)) < 0.05, "feet on the land")
		ok(main.pieces.chunks.has("fixed"), "parked ship picture in the fixed set")
		main._take_off()
		t0 = f
		phase = "air"
	if phase == "air" and f == t0 + 5:
		ok(main.ship != null and main.ship.is_inside_tree(), "3D Brask live when flying")
		ok(not main.captain.visible, "captain aboard")
		main._btn["up"].button_pressed = true
		main._up = 1.0
	if phase == "air" and f == t0 + 150:
		main._btn["up"].button_pressed = false
		main._up = 0.0
		ok(main.flight.alt > 15.0, "climbs (alt %.1f m)" % main.flight.alt)
		ok(main.ss_strength > 0.0, "ship shadow map on while flying (%.2f)" % main.ss_strength)
		ok(main.core.vy_goal == null, "height handed to the stick after the climb-out")
		main._stick = Vector2(0.0, 0.8)
	if phase == "air" and f == t0 + 260:
		main._stick = Vector2.ZERO
		main._land()
		phase = "landing"
		t0 = f
	if phase == "landing" and main._parked:
		ok(main.ship == null, "3D ship freed on touch-down")
		ok(main.pieces.chunks.has("ship"), "landed picture placed where she touched down")
		ok(main.captain.visible, "captain steps off")
		ok(main.ss_strength == 0.0, "ship shadow map off when parked")
		print("landed after %d frames at %s" % [f - t0, str(main._ship_at)])
		ok(Vector2(main._ship_at.x, main._ship_at.z).length() > 20.0, "flew off the pad before landing")
		phase = "done"
	if phase == "landing" and f > t0 + 1800:
		ok(false, "lands within 60 s (alt %.1f)" % main.flight.alt)
		phase = "done"
	if phase == "done":
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false
