extends SceneTree
## Which ship is his (12-31): YOU, Test switches, Your ship. The swap on Halden's pad both ways, what stops it, the save
## remembering it, and a loaded game whose ship pictures arrive late, as they do on the phone.
## godot --headless --path . --fixed-fps 30 -s tests/v3_ship_pick_test.gd
var main
var f := 0
var part := 0
var fails := 0
var was := Vector3.ZERO

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _start(o: Dictionary) -> void:
	if main != null:
		main.free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	o.merge({"save": "1", "time_run": "0", "folk": "0"})
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0

func _next(o: Dictionary) -> void:
	part += 1
	_start(o)

func _initialize() -> void:
	_start({"new": "1", "welcome": "0", "at": "-40,20", "t": "11"})

func _process(_d: float) -> bool:
	f += 1
	match part:
		0: _swap()
		1:
			if f == 60:
				ok(main.sk.id == "brask", "the save remembers the Brask")
				ok(main.sk.decks.level == "up" and main.captain.position.distance_to(was) < 0.6, "and he wakes up in the same room upstairs")
				ShipKind.stall = true
				_next({"welcome": "1"})
		2:
			if f == 60:
				ok(main.welcome.phase == "title" and main.sk.id == "mule" and main._sk_wait != null, "start screen up, her pictures still on the way")
				ok(not main.play.save_now(), "nothing is saved over his game meanwhile")
				ShipKind.stall = false
			if f == 90:
				ok(main.sk.id == "brask" and main.sk.decks.level == "up" and main.captain.position.distance_to(was) < 0.6, "she arrives and he stands in his room")
				main.welcome._end_sweep()
				main._ship_at = main._ship_at
				main.sk.decks.level = ""
				main.captain.position = main._ship_at + Vector3(-40, 0, 20)
				main._take_off(true)
				main.core.y = 60.0
			if f == 100:
				ok(main.play.save_now(), "saved in flight")
				ShipKind.stall = true
				_next({"welcome": "1"})
		3:
			if f == 60:
				ok(main._parked, "a flight waits for her pictures")
				ShipKind.stall = false
			if f == 90:
				ok(main.sk.id == "brask" and not main._parked, "then it goes on in the Brask")
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
				return true
	return false

func _swap() -> void:
	match f:
		30:
			ok(main.sk.id == "mule", "the Mule is his first ship")
			ok(main.ui_test_rows().any(func(r): return r["id"] == "t_ship" and r["value"] == "Mule"), "Your ship: Mule, in the test switches")
			main.ui_device_press("t_ship")
			ok(main.ui_test_rows().any(func(r): return r["id"] == "t_ship=brask"), "a tap opens the two ships")
			was = main.rover.position
			main.rover.position = main._ship_at + Vector3(-22, 0, 6)
			main.ui_device_press("t_ship=brask")
			ok(main._sk_wait == null, "not while the rover stands where she would")
			main.rover.position = was
			main.ui_device_press("t_ship=brask")
		40:
			ok(main.sk.id == "brask" and main._pose.begins_with("brask_landed"), "the Brask stands on the pad")
			main.captain.position = main._ship_at + Vector3(-15, 0, 3)
			main.sk.decks.wake("main")
		45:
			main.ui_device_press("t_ship=mule")
			ok(main._sk_wait == null, "not while he is in her")
			main.sk.decks.level = ""
			main.captain.position = main._ship_at + Vector3(-40, 0, 20)
		50:
			main.ui_device_press("t_ship=mule")
		60:
			ok(main.sk.id == "mule" and main._pose.begins_with("mule"), "and back to the Mule")
			main.ui_device_press("t_ship=brask")
		70:
			main.captain.position = main._ship_at + Vector3(10, 0, 0)
			main.sk.decks.wake("up")
		80:
			was = main.captain.position
			ok(main.sk.decks.level == "up" and main.play.save_now(), "saved upstairs in the Brask")
			_next({"welcome": "0"})
