extends SceneTree
## Saved in a room of the Brask, loaded again: he wakes up in that room, on that storey, not outside by the ramp.
## godot --headless --path . --fixed-fps 30 -s tests/v3_ship_decks_save_test.gd
const SPOTS := [["main", Vector2(-15, 3)], ["up", Vector2(10, 0)]]
var main
var f := 0
var n := 0
var fails := 0
var was := Vector3.ZERO

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _start(fresh: bool) -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"save": "1", "t": "11", "time_run": "0", "folk": "0", "ship": "brask", "welcome": "0"}
	if fresh:
		o["new"] = "1"
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0

func _initialize() -> void:
	_start(true)

func _process(_d: float) -> bool:
	f += 1
	var lv: String = SPOTS[n / 2][0]
	if n % 2 == 0:
		if f == 60:
			var c: Vector2 = SPOTS[n / 2][1]
			main.captain.position = main._ship_at + Vector3(c.x, 0, c.y)
			main.sk.decks.wake(lv)
		if f == 70:
			was = main.captain.position
			ok(main.sk.decks.level == lv, "he stands on %s" % lv)
			ok(main.play.save.write(main.play.state()), "saved")
			main.free()
			n += 1
			_start(false)
	elif f == 60:
		ok(main.sk.decks.level == lv and main.captain.position.distance_to(was) < 0.6, "loaded: on %s again (%.1f m off)" % [lv, main.captain.position.distance_to(was)])
		main.free()
		n += 1
		if n / 2 >= SPOTS.size():
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
			return true
		_start(true)
	return false
