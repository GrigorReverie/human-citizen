extends SceneTree
## Grigor 12-25 NOTE: "When landing and there is a pad within 10 meters of where the ship is going to land, let the
## ship adjust and land right in the middle of the pad", and 23:22Z: "When I tap for the ship to go to a pad, it goes
## to and it gets to the pad. I tap land. If the position is within the square of the pad, it finds the center of the
## pad and lands in the center of the pad automatically."
## Cases: tap a corner of the pad's square and fly there, then LAND; LAND at the other corners (one by the pad gear),
## LAND just past the kerb (within 10 m), LAND well off the pad (sets down where she is). While she slides over she
## stays above the pad gear.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_pad_snap_test.gd
var CASES := [
	{"name": "tap the pad's corner, fly there, LAND", "from": Vector2(-60, 70), "tap": Vector2(27, -27), "snap": true},
	{"name": "LAND over the corner by the pad gear", "at": Vector2(-30, 29), "snap": true},
	{"name": "LAND over the far corner", "at": Vector2(30, 30), "snap": true},
	{"name": "LAND 7 m past the kerb", "at": Vector2(39, 4), "snap": true},
	{"name": "LAND well off the pad", "at": Vector2(70, 60), "snap": false},
]
var ci := -1
var main
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var low := 99.0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	_next()

func _next() -> void:
	if main:
		main.queue_free()
		main = null
	ci += 1
	if ci >= CASES.size():
		print("pad_snap fails=%d" % fails)
		quit(1 if fails else 0)
		return
	var c: Dictionary = CASES[ci]
	var at: Vector2 = c.get("from", c.get("at"))
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "fly": "1", "falt": "25", "ship_at": "%d,%d" % [at.x, at.y]})
	root.add_child(main)
	f = 0
	stage = 0
	low = 99.0

func _process(_d: float) -> bool:
	if main == null:
		return false
	f += 1
	if f < 90:
		return false
	var c: Dictionary = CASES[ci]
	if stage == 0 and main.core != null:
		if c.has("tap"):
			var tp: Vector2 = c["tap"]
			main.ctl.goto = Vector3(tp.x, main.ground.height_at(tp.x, tp.y), tp.y)
			stage = 5
			t0 = f
			return false
		main.core.pos = c["at"]
		stage = 1
	if stage == 5:
		if main.ctl.goto == null and (main.core.vel as Vector2).length() < 1.0:
			var tp: Vector2 = c["tap"]
			print("   flew to ", main.core.pos, " (tapped ", tp, ") in %.1f s" % ((f - t0) / 30.0))
			ok(ValleyMap.pad_under(main.core.pos) != null, c["name"] + ": she got there, over the pad")
			stage = 1
		elif f - t0 > 1800:
			ok(false, c["name"] + ": got to the tapped spot in time")
			_next()
			return false
		else:
			return false
	if stage == 1:
		main._land()
		ok(main._pad_snap == c["snap"], c["name"] + (": she lines up on the pad" if c["snap"] else ": no pad, she comes down here"))
		stage = 2
		t0 = f
		return false
	if stage == 2:
		var a := 0.0
		if main.core != null:
			var off: float = main.core.pos.distance_to(Vector2.ZERO)
			a = main.core.y - main.ground.height_at(main.core.pos.x, main.core.pos.y)
			if c["snap"] and off > 2.0:
				low = minf(low, a)
		if main._parked:
			var sp: Vector3 = main._ship_at
			var d := Vector2(sp.x, sp.z).length()
			if c["snap"]:
				ok(d < 0.6, c["name"] + ": set down on the middle (%.2f m off, %.1f s)" % [d, (f - t0) / 30.0])
				ok(low >= main.PAD_CLEAR - 1.0, c["name"] + ": above the pad gear while sliding over (lowest %.1f m)" % low)
			else:
				var want: Vector2 = c["at"]
				ok(Vector2(sp.x, sp.z).distance_to(want) < 3.0, c["name"] + ": set down where she was (%.1f m)" % Vector2(sp.x, sp.z).distance_to(want))
			_next()
		elif f - t0 > 1500:
			ok(false, c["name"] + ": landed in time (alt %.1f)" % a)
			_next()
	return false
