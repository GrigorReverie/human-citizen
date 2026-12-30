extends SceneTree
## Pip's flight-controls playtest (V3, Grigor 12-19): stick up = forward along the nose, stick right = turn right
## (clockwise seen from above), UP climbs, DOWN descends, letting go holds height.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/flight_controls_test.gd
var main
var f := 0
var fails := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func press(n: String, on: bool) -> void:
	# the V3 climb / descend rocker (pixel/ui/v3_hud.gd)
	main.hud.hold_rocker((1.0 if n == "up" else -1.0) if on else 0.0)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"dir": "0", "t": "13", "time_run": "0", "at": "-6,40", "fly": "1", "falt": "40"})
	root.add_child(main)

func _process(_d):
	f += 1
	if f < 40 or main.core == null:
		return false
	var c = main.core
	if f == 40:
		main._stick_id = 99
		mark["y"] = c.y
		press("up", true)
	if f == 130:
		press("up", false)
		ok(c.y > mark["y"] + 8.0, "UP climbs (%.1f m)" % (c.y - mark["y"]))
		mark["y"] = c.y
		press("down", true)
	if f == 220:
		press("down", false)
		# 12-25 V1 lift weight (spool 0.5): she takes ~1 s to start down, so 3 s of DOWN gives ~4.4 m (6.5 with link v1=0)
		ok(c.y < mark["y"] - 3.5, "DOWN descends (%.1f m)" % (c.y - mark["y"]))
	if f == 280:
		mark["y"] = c.y
	if f == 340:
		ok(absf(c.y - mark["y"]) < 2.5, "let go holds height (%.1f m)" % (c.y - mark["y"]))
		mark["pos"] = c.pos
		mark["nose"] = c.nose()
		main._stick = Vector2(0, 1)
	if f == 430:
		main._stick = Vector2.ZERO
		var mv: Vector2 = c.pos - mark["pos"]
		ok(mv.length() > 15.0 and mv.normalized().dot(mark["nose"]) > 0.9, "stick up flies forward along the nose (%.1f m, dot %.2f)" % [mv.length(), mv.normalized().dot(mark["nose"])])
	if f == 470:
		mark["h"] = c.h
		main._stick = Vector2(1, 0)
	if f == 530:
		main._stick = Vector2.ZERO
		var dh := angle_difference(mark["h"], c.h)
		# seen from above (y up), clockwise = heading angle going down with this rotation convention
		# (12-21: Version 2's heavy turn again, 0.19 rad/s nose-relative with a slow start: about 0.16 rad in these 2 s)
		ok(dh < -0.1, "stick right turns her right / clockwise (%.2f rad)" % dh)
		mark["pos"] = c.pos
	if f == 600:
		mark["pos"] = c.pos
		main._stick = Vector2(0, -1)
	if f == 720:
		main._stick = Vector2.ZERO
		var mv2: Vector2 = c.pos - mark["pos"]
		ok(mv2.dot(c.nose()) < -2.0, "stick down backs her up (%.1f m)" % mv2.dot(c.nose()))
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false
