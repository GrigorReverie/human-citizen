extends SceneTree
## Grigor 12-31: "I want to be able to assign Ines to move to a marker waypoint the same way I assigned Rook to drive
## the rover." Aboard on the ground: no marker = the map opens; with one she spools up, lifts, flies there, lowers the
## gear and sets her down. Out walking with him, she says so.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_ines_marker_test.gd
var main
var hud
var f := 0
var fails := 0
var mark := {}
var stage := 0
var t0 := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "time_run": "0", "at": "-6,12", "squad": "pick", "steps": "1", "welcome": "0"})
	root.add_child(main)


func btn(id: String) -> Dictionary:
	for b in main.ui_actions():
		if b["id"] == id:
			return b
	return {}


func done() -> void:
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	match stage:
		0:
			if f == 40:
				var cr = main.play.crew
				cr.join("Ines")
				main.board_ship()
				stage = 1
				t0 = f
		1:
			if main.aboard_parked:
				ok(not btn("ines_go").is_empty(), "aboard: an Ines button by his thumb")
				# Ines is out on the pad with him (she joined): she says so
				main.play.crew.flown.erase("Ines")   # (she may have made it aboard with him by now)
				main.ui_press("ines_go")
				ok(not main.ines_trip, "Ines out walking: no trip (%s)" % str(main.play.crew.members().keys()))
				main.play.crew.leave("Ines")
				ok(main.ines_aboard(), "back aboard, she's at the controls")
				main.ui_press("ines_go")
				ok(main.ines_trip and hud.device.is_open() and hud.device.tab == "map", "no marker yet: the map opens to place one")
				hud.device.close()
				var spot = main.play.land_near(Vector2(260, 60), 140.0)
				if spot == null:
					spot = Vector2(260, 60)
				mark["wp"] = spot
				main.play.world.waypoint = spot
				stage = 2
				t0 = f
			elif f - t0 > 900:
				ok(false, "he never got aboard")
				done()
		2:
			if main.flight.phase == "air" and main.core.pilot:
				ok(true, "she spooled up, lifted and has the controls (%.1f s)" % ((f - t0) / 30.0))
				stage = 3
				t0 = f
			elif f - t0 > 1500:
				ok(false, "she never got airborne (engines %s, parked %s)" % [main.engines_on, main._parked])
				done()
		3:
			mark["top"] = maxf(float(mark.get("top", 0.0)), main.flight.alt)
			if main.core.arrived and not main.ines_trip:
				ok(absf(main.flight.alt - 300.0) < 30.0, "there she holds a hover about 300 m up (%.0f m, %.0f s, highest %.0f)" % [main.flight.alt, (f - t0) / 30.0, mark["top"]])
				ok(main.core.pos.distance_to(mark["wp"]) < 30.0, "over the marker (%.0f m off)" % main.core.pos.distance_to(mark["wp"]))
				ok(main.flight.phase == "air" and not main._landing, "and waits for his word to land")
				ok(String(btn("land").get("label", "")) == "Ines: land", "the main button says Ines: land (%s)" % str(btn("land").get("label", "")))
				main.ui_press("land")
				stage = 4
				t0 = f
			elif f - t0 > 3600:
				ok(false, "she never got there (alt %.0f, %.0f m to go, arrived %s, trip %s, mode %s)" % [main.flight.alt, main.core.pos.distance_to(mark["wp"]), main.core.arrived, main.ines_trip, main.core.mode])
				done()
		4:
			if main._parked and main.flight.phase != "air":
				var at := Vector2(main._ship_at.x, main._ship_at.z)
				ok(at.distance_to(mark["wp"]) < 30.0, "told to, she set her down at the marker (%.0f m off, %.0f s)" % [at.distance_to(mark["wp"]), (f - t0) / 30.0])
				ok(not main._gear_up, "on her legs, not her belly")
				done()
			elif f - t0 > 3600:
				ok(false, "she never landed (alt %.0f, landing %s, pending %s, gear %.2f up %s, pilot %s)" % [main.flight.alt, main._landing, main._land_pending, main.ship.gear, main._gear_up, main.core.pilot])
				done()
	return false
