extends SceneTree
## Grigor 12-25 NOTE: "When landing and there is a pad within 10 meters of where the ship is going to land, let the
## ship adjust and land right in the middle of the pad." LAND 7 m off the pad's centre: she sets down on the middle.
## LAND 30 m away: she sets down where she is.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_pad_snap_test.gd
var main
var f := 0
var fails := 0
var stage := 0
var t0 := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "fly": "1", "falt": "25", "ship_at": "6,-4"})
	root.add_child(main)

func _process(_d: float) -> bool:
	f += 1
	if f < 90:
		return false
	if stage == 0 and main.core != null:
		main.core.pos = Vector2(6, -4)
		main.core.vel = Vector2.ZERO if main.core.get("vel") is Vector2 else main.core.get("vel")
		main._land()
		ok(main._pad_snap, "LAND 7 m off the pad: she lines up on it")
		stage = 1
		t0 = f
	elif stage == 1 and main._parked:
		var at: Vector3 = main._ship_at
		ok(Vector2(at.x, at.z).length() < 0.6, "set down on the pad's middle (%.2f m off, %.1f s)" % [Vector2(at.x, at.z).length(), (f - t0) / 30.0])
		print("pad_snap fails=%d" % fails)
		quit(1 if fails else 0)
	if stage == 1 and (f - t0) % 90 == 0:
		print("ST landing=%s pending=%s pos=%s y=%.1f gy=%.1f mode=%s gear=%.2f snap=%s" % [main._landing, main._land_pending, main.core.pos, main.core.y, main.ground.height_at(main.core.pos.x, main.core.pos.y), main.core.mode, main.ship.gear, main._pad_snap])
	if f - t0 > 900 and stage == 1:
		ok(false, "landed in time")
		quit(1)
	return false
