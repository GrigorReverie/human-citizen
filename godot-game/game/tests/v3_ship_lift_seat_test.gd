extends SceneTree
## "when I say go up and fly the brask, I want him to use the lift instead of the ladders" (Grigor 12-31): from wherever he
## is, BOARD takes him to the pilot's seat by the lift, and GET OUT brings him down by it.
## godot --headless --fixed-fps 30 --path . -s tests/v3_ship_lift_seat_test.gd [-- from=0..4]     from= just that one
var main
var f := 0
var fails := 0
var i := 0
var t0 := 0
var out := false
var climbed := false
var rode := false
var last := Vector3.INF
var jump := 0.0
# storey ("" = outside), x, z on the ship; "ramp" = the way in he should take from outside
var from := [["the ramp", "", -40.0, 3.0, "ramp"], ["beside her nose", "", 24.0, 12.0, "lift"], ["the hold", "main", -14.0, 2.0, ""],
	["right beside the ladder", "main", 5.45, -4.65, ""], ["the galley", "up", -8.1, -1.2, ""]]

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			from = [from[int(a.trim_prefix("from="))]]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "wx": "0", "ship": "brask", "steps": "1", "welcome": "0", "t": "10", "at": "-40,9"})
	root.add_child(main)

func place() -> void:
	var e: Array = from[i]
	var dk: ShipDecks = main.sk.decks
	dk.level = ""
	main.captain.position = main._ship_at + Vector3(e[2], 0, e[3])
	main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)
	if e[1] != "":
		dk.wake(e[1])
	climbed = false
	rode = false
	out = false
	last = Vector3.INF
	jump = 0.0
	main.board_ship()
	t0 = f

func _process(_d: float) -> bool:
	f += 1
	if f < 40:
		return false
	if f == 40:
		place()
		return false
	if not main._auto.is_empty():
		var k: String = main._auto[0]["k"]
		climbed = climbed or k == "climb"
		rode = rode or k == "lift"
	var p: Vector3 = main.captain.position
	if last != Vector3.INF:
		jump = maxf(jump, Vector2(p.x - last.x, p.z - last.z).length())
	last = p
	var s := (f - t0) / 30.0
	if not out:
		if main.aboard_parked:
			ok(rode and not climbed or from[i][1] == "up" and not climbed, "from %s: in the seat by the lift, no ladder (%.0f s)" % [from[i][0], s])
			ok(jump < 0.45, "... walked all the way (longest step %.2f m)" % jump)
			out = true
			climbed = false
			rode = false
			jump = 0.0
			t0 = f
			main.get_out()
		elif s > 60:
			ok(false, "from %s: gets to the seat (stuck at %s, %s)" % [from[i][0], str(p - main._ship_at), str(main._auto.slice(0, 2))])
			return done()
	elif s > 2.0 and not main.auto_busy() and main.sk.decks.level == "":
		ok(rode and not climbed, "GET OUT: down by the lift and out over the ramp (%.0f s)" % s)
		ok(jump < 0.45 and main.in_ship(p) == "", "... on free ground (longest step %.2f m)" % jump)
		i += 1
		if i >= from.size():
			return done()
		place()
	elif s > 60:
		ok(false, "GET OUT (stuck at %s, %s)" % [str(p - main._ship_at), str(main._auto.slice(0, 2))])
		return done()
	return false

func done() -> bool:
	print("DONE fails=%d" % fails)
	quit(1 if fails else 0)
	return false
