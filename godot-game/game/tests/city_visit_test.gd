extends SceneTree
## To the city street and back from YOU, Test switches (12-31): his saved game is written before, untouched on the street,
## and goes on where it was. godot --headless --path . --fixed-fps 30 -s res://tests/city_visit_test.gd
var fails := 0
var f := 0
var part := 0
var was := Vector3.ZERO
var text := ""


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _start(o: Dictionary) -> void:
	if current_scene != null:
		current_scene.free()
	var m = load("res://pixel/pixel_valley.tscn").instantiate()
	m.set_meta("opts", o)
	root.add_child(m)
	current_scene = m
	f = 0
	part += 1


func _saved() -> String:
	return var_to_str(PlaySave.new().read())


func _initialize() -> void:
	_start({"save": "1", "new": "1", "welcome": "0", "at": "-40,20", "t": "11", "time_run": "0"})


func _process(_d: float) -> bool:
	f += 1
	var m = current_scene
	if f != 60 or m == null:
		return false
	match part:
		1:
			was = m.captain.position
			var r: Array = m.ui_test_rows().filter(func(q): return q["id"] == "t_street")
			ok(r.size() == 1 and r[0]["label"] == "City street", "a row in the test switches")
			ok(m.play.save_now(), "his game saves at home")
			text = _saved()
			CityStreet.visit = 1                  # (reloading drops the test's own options: the scene is started by hand)
			_start({"welcome": "0", "time_run": "0"})
		2:
			ok(m.city != null and m.captain.position.distance_to(m.city.at) < 60.0, "he stands on the street")
			ok(not m.play.save_now() and _saved() == text, "nothing is saved over his game there")
			ok(m.ui_test_rows().any(func(q): return q["id"] == "t_street" and q["label"] == "Back to your game"), "the row leads back")
			CityStreet.visit = -1
			_start({"save": "1", "welcome": "0", "time_run": "0", "go": "street"})
		3:
			ok(m.city == null and m.captain.position.distance_to(was) < 1.0, "home, where he left it (%.2f m)" % m.captain.position.distance_to(was))
			m.ui_device_press("t_street")
			part = 4
			f = 0
		4:
			ok(m.city != null, "the row itself starts the street")
			m.ui_device_press("t_street")
			part = 5
			f = 0
		5:
			ok(m.city == null, "and brings him home")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
			return true
	return false
