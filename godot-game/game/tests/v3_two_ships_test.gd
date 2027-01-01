extends SceneTree
## Both ships at Halden (12-31, pixel/ship_fleet.gd): the Brask on the pad, the Mule on the ground off its southeast kerb.
## The one he walks up to is the one in use; each keeps her own wear and crates; the pad is not landed on twice; saved and
## continued; an older save with the Mule alone, one far from home, one in flight; pictures that come late (the phone).
## XDG_DATA_HOME=/tmp/x godot --headless --path . --fixed-fps 30 -s tests/v3_two_ships_test.gd
var main
var f := 0
var part := 0
var fails := 0
var was := Vector3.ZERO
var spares := 0
var berth := ShipFleet.beside(ShipKind.mule())

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _next(o: Dictionary) -> void:
	if main != null:
		main.free()
		part += 1
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	o.merge({"save": "1", "time_run": "0", "folk": "0", "fleet": "1", "welcome": "0"})
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0

func _old(d: Dictionary) -> void:
	d.merge({"v": 1, "hour": 11.0, "day": 3, "muted": false})
	var fl := FileAccess.open(PlaySave.PATH, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()

func at(id: String) -> Vector2:
	if main.sk.id == id:
		return Vector2(main._ship_at.x, main._ship_at.z)
	var i: int = main.fleet.index(id)
	return Vector2(main.fleet.others[i]["at"].x, main.fleet.others[i]["at"].z) if i >= 0 else Vector2.INF

func put(x: float, z: float) -> void:
	main.captain.position = Vector3(x, main.ground.height_at(x, z), z)
	main._auto.clear()

func both_home(what: String) -> void:
	ok(at("brask").length() < 0.5 and at("mule").distance_to(berth) < 0.5, what + ": the Brask on the pad, the Mule southeast of it")

func _initialize() -> void:
	_next({"new": "1", "at": "34.5,10.5", "rover_at": "41,18", "t": "11"})

func _process(_d: float) -> bool:
	f += 1
	match part:
		0: _day()
		1:
			if f == 40:
				both_home("continued")
				ok(main.sk.id == "mule" and main.captain.position.distance_to(was) < 1.0, "beside the Mule, where he stopped")
				ok(absf(main.play.wear.state.parts.get("cooler", 0.0) - 0.42) < 0.01, "the Mule's cooler is as worn as it was")
				main.play.wear.state.parts["cooler"] = 0.9
				main.play.wear.state.parts["hull"] = 0.5
				spares = main.play.kit.brask.supplies.count("coolant")
				put(-36, 0)
			if f == 42:
				ok(main.play.wear.state.parts["hull"] > 0.7 and main.sk.id == "brask", "the Brask has her own wear")
				put(berth.x - 12.0, berth.y)
			if f == 44:
				ok(main.sk.id == "mule" and absf(main.play.wear.state.parts["cooler"] - 0.9) < 0.01, "repaired since: the Mule stays repaired")
				ok(main.play.kit.brask.supplies.count("coolant") == spares, "and no spares appear from nowhere (%d)" % spares)
				put(-36, 0)
			if f == 46:
				ok(main.sk.id == "brask" and main.play.cargo.count("hold") == 1, "the Brask still has her crate")
				# --- a save from before: the Mule alone on the pad, he stands in her cabin, the rover on the pad
				_old({"captain": {"x": 0.5, "z": 0.2}, "ship": {"kind": "mule", "parked": true, "x": 0.0, "y": 0.0, "z": 0.0}, "rover": {"x": -12.0, "z": 14.0, "h": 0.0},
					"wear": {"sys": 1, "parts": {"cooler": 0.33}, "fuel": 0.5}, "cargo": {"crates": [{"s": "hold", "x": 0.0, "z": 0.0}], "to": {}}})
				_next({})
		2:
			if f == 40:
				both_home("his old save")
				ok(main.sk.id == "brask", "the Brask is his to board")
				ok(not main._trapped(main.captain.position) and main.captain.position.length() < 60.0, "he stands clear of her")
				var r := Vector2(main.rover.position.x, main.rover.position.z)
				ok(not Rect2(-33, -22, 66, 44).has_point(r) and r.length() < 60.0, "the rover too")
				put(berth.x - 12.0, berth.y)
			if f == 45:
				ok(main.sk.id == "mule" and main.play.wear.state.parts.get("cooler", 0.0) == 0.33 and main.play.wear.state.fuel == 0.5, "the Mule kept her wear and fuel")
				ok(main.play.cargo.count("hold") == 1, "and the crate in her hold")
				# --- old, far out with the Mule
				_old({"captain": {"x": 1890.0, "z": 175.0}, "ship": {"kind": "mule", "parked": true, "x": 1900.0, "y": 0.0, "z": 140.0}, "rover": {"x": 41.0, "z": 18.0, "h": 0.0}})
				_next({})
		3:
			if f == 40:
				ok(main.sk.id == "mule" and at("mule").distance_to(Vector2(1900, 140)) < 1.0, "far from home he keeps the Mule he came in")
				ok(at("brask").length() < 0.5, "and the Brask waits on the pad")
				ok(main.fleet.home_again().begins_with("Too far"), "ships are not sent home from under him")
				# --- old, in the air with the Mule over the pad
				_old({"captain": {"x": -6.0, "z": 4.0}, "ship": {"kind": "mule", "parked": false, "x": 3.0, "z": 2.0, "fy": 40.0, "h": 0.0, "y": 0.0}, "rover": {"x": 41.0, "z": 18.0, "h": 0.0}})
				_next({})
		4:
			if f == 40:
				ok(main.sk.id == "mule" and not main._parked and at("brask").length() < 0.5, "a flight in the Mule goes on, the Brask on the pad below")
				main._land()
			if f > 40 and main._parked and was != Vector3.INF:
				ok(at("mule").distance_to(berth) < 1.0, "LAND over the taken pad sets her down beside it (%.0f s)" % (f / 30.0))
				was = Vector3.INF
				f = 5000
			if f == 5010:
				_old({"captain": {"x": -42.0, "z": 20.0}, "ship": {"kind": "brask", "parked": true, "x": 0.0, "y": 0.0, "z": 0.0}, "rover": {"x": -15.0, "z": 0.0, "h": 0.0}})
				_next({})
			if f == 4000:
				ok(false, "never landed: %s y %.1f" % [str(main.core.pos), main.core.y])
				quit(1)
		5:
			if f == 40:
				both_home("an old save with the Brask")
				ok(Vector2(main.rover.position.x, main.rover.position.z).distance_to(Vector2(-15, 0)) < 1.0 and main.rover.position.y > 2.0, "the rover still in her hold")
				main.captain.position = Vector3(10, 0, 0)
				main.sk.decks.wake("up")
			if f == 50:
				was = main.captain.position
				ok(main.play.save_now(), "saved upstairs in the Brask")
				ShipKind.stall = true
				_next({"welcome": "1"})
		6:
			if f == 60:
				ok(main.welcome.phase == "title" and main.sk.id == "mule" and at("mule").distance_to(berth) < 0.5, "her pictures late: only the Mule stands there, in her own place")
				ok(not main.play.save_now(), "nothing is saved over his game meanwhile")
				ShipKind.stall = false
			if f == 90:
				both_home("then")
				ok(main.sk.id == "brask" and main.sk.decks.level == "up" and main.captain.position.distance_to(was) < 0.6, "she arrives and he stands in his room")
				DirAccess.remove_absolute(ProjectSettings.globalize_path(PlaySave.PATH))
				ShipKind.stall = true
				_next({"new": "1", "at": "34.5,10.5", "rover_at": "41,18", "t": "11"})
		7:
			if f == 40:
				ok(main.sk.id == "mule" and not main.fleet.others[0]["up"], "a new game before she is here: the pad is empty")
				ok(not main._solid(Vector3(5, 0, 5)), "and nothing unseen in his way")
				ShipKind.stall = false
			if f == 60:
				both_home("a moment later")
				ok(main.sk.id == "brask", "and she is his to board")
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	return false

## a new game: walking between them, crates, crew, the pad taken
func _day() -> void:
	match f:
		30:
			both_home("a new game")
			ok(main.sk.id == "brask", "the Brask is the one in use")
			ok(main.pieces.chunks.has("ship") and main.pieces.chunks.has("ship2"), "both are drawn")
			ok(main._solid(Vector3(berth.x + 2.0, 0, berth.y)) and main._solid(Vector3(12, 0, 0)), "both are solid")
			ok(not main._trapped(main.captain.position), "he starts free")
			var lo := INF
			var hi := -INF
			for x in range(-10, 11, 2):
				for z in range(-7, 8, 2):
					if is_nan(main._ship_floor(berth.x + x, berth.y + z)):
						var h: float = main.ground.height_at(berth.x + x, berth.y + z)
						lo = minf(lo, h)
						hi = maxf(hi, h)
			ok(hi - lo < 0.15, "level ground under the Mule (%.2f m)" % (hi - lo))
			ok(main.ui_targets().any(func(t): return t["id"] == "ship@mule"), "a finger held on the Mule finds her")
			main.play.cargo.start(2)
			main.play.cargo._to_hold(0)
			put(berth.x - 12.0, berth.y)
		35:
			ok(main.sk.id == "mule" and main._pose == "mule_landed" and main.ramp_open, "he walks up to the Mule: she is the one in use")
			ok(main.pieces.chunks.has("ship") and main.pieces.chunks.has("ship2") and at("brask").length() < 0.5, "the Brask stands where she stood")
			ok(main.play.wear is V3ShipSys and main.play.kit.brask.hold.title == "Mule hold", "her own systems and stores' names")
			ok(main.play.cargo.count("hold") == 0, "the crate stayed in the Brask's hold")
			main.play.wear.state.parts["cooler"] = 0.42
			main.play.asks._send_ship("Rook", "ship")
			ok(main.play.asks.job.has("Rook"), "Rook sees to her")
			ok(main._near_ship(), "FLY is offered")
			put(berth.x, berth.y)
		60:
			ok(main.in_ship(main.captain.position) == "cabin" and main.walk_in.is_inside("ship"), "her cabin opens round him")
			ok(main.sk.id == "mule", "she stays the one in use while he is in her")
			put(20, 25)
		65:
			ok(main.fleet.take("brask") and main.sk.id == "brask", "held or tapped from afar, the Brask is the one he means")
			ok(not main.play.asks.job.has("Rook"), "Rook lets the Mule be")
			put(-15, 3)
			main.sk.decks.wake("main")
		75:
			ok(main.sk.decks.level == "main" and main.walk_in.is_inside("ship"), "her decks open round him")
			main.sk.decks.level = ""
			put(berth.x - 12.0, berth.y)
		80:
			ok(main.sk.id == "mule", "and over to the Mule again")
			main._take_off(true)
			main.core.y = 30.0
			main.core.pos = Vector2(4, 3)
		85:
			ok(at("brask").length() < 0.5 and main.pieces.chunks.has(main.fleet.others[0]["key"]) and not main.pieces.chunks.has(main._ship_key), "the Mule flies, the Brask stays on the pad")
			ok(main.land_blocked(Vector2(4, 3)) == "another ship", "nobody sets down on the Brask")
			ok(main._pad_target() != null and (main._pad_target() as Vector2).distance_to(berth) < 0.5, "LAND over the pad means the ground beside it")
			main.core.pos = berth
			main.core.y = 0.2
			main._touch_down(0.0)
			main.captain.visible = true
			main.aboard_parked = false
			main._shut_k = 0.0
			main._pods_k = 0.0
			main.ramp_open = true
			main._ramp_move = 0.0
			main._auto.clear()
			put(berth.x - 14.0, berth.y + 1.0)
		115:
			ok(main.sk.id == "mule" and at("mule").distance_to(berth) < 0.5, "down beside the pad again")
			was = main.captain.position
			ok(main.play.save_now(), "saved")
			_next({})
