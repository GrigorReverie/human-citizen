extends SceneTree
## The Outrider's scanning mast and her ring (Grigor 12-30: "deploy the mast just for scanning and then retract it", "tapping
## on the rover ... so it doesn't have too many buttons around the main controls").
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/rover_mast_test.gd
var main
var rv
var f := 0
var fails := 0
var p0 := Vector3.ZERO
var rolled := 0.0          # metres rolled with the mast out
var was := Vector3.ZERO

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "time_run": "0", "at": "-67,61", "rover_at": "-70,58", "rover_h": "2.6"})
	root.add_child(main)

func ids(a: Array) -> Array:
	return a.map(func(i): return String(i["id"]))

func tap_her() -> void:
	main.ui_tap(main.rig.camera.unproject_position(rv.global_position + Vector3(0, 1.2, 0)))

func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 3      # nothing here looks at the picture (needs --fixed-fps)
	if f < 40:
		return false
	rv = main.rover
	if f > 41 and rv.mast > 0.02:
		rolled += Vector2(rv.position.x - was.x, rv.position.z - was.z).length()
	was = rv.position
	match f:
		40:
			for n in rv.crew:                    # nobody standing in front of her
				rv.crew[n]["node"].global_position = rv.position + Vector3(20, 0, 20)
				rv.crew[n]["state"] = "camp"
			var on: Array = ids(main.ui_actions())
			ok(not on.has("r_camp") and not on.has("r_squad") and not on.has("r_scan"), "beside her: only the way in on screen %s" % str(on))
			tap_her()
			ok(main.hud.ring_open and main.hud.ring_target == "rover", "a tap on her opens her ring")
			ok(ids(main.hud.ring_items).has("r_mast") and ids(main.hud.ring_items).has("r_paint"), "Mast and Paint in it %s" % str(ids(main.hud.ring_items)))
			ok(main.hud.ring_items.size() <= 9, "no more than nine in the ring (%d)" % main.hud.ring_items.size())
			main.hud.close_ring()
			ok(not rv.mast_up(), "mast down at first")
			main.ui_press("r_mast")
		60:
			ok(rv.mast > 0.1 and not rv.mast_up(), "on its way, no snap (%.2f)" % rv.mast)
		130:
			ok(rv.mast_up() and not rv.camp, "all the way up, no camp set")
			main.ui_press("r_mast")
		220:
			ok(rv.mast == 0.0, "and down again")
			rv.get_in(true)
		230:
			var on: Array = ids(main.ui_actions())
			ok(on == ["r_fire", "r_tool", "r_out"], "at the wheel: the turret and the way out, nothing else %s" % str(on))
			tap_her()
			var r: Array = ids(main.hud.ring_items)
			ok(main.hud.ring_open and r.has("r_mast") and r.has("r_low") and r.has("r_camp"), "a tap on her: the rest %s" % str(r))
			main.hud.close_ring()
			main.ui_press("r_mast")
		320:
			ok(rv.mast_up() and rv.tool == "scan" and rv.fire_label() == "Scan", "up from inside, the big button is the scan")
			rv.fire()
			ok(rv._ping_t >= 0.0, "she scans")
			main._stick_id = 99
			main._stick = Vector2(0, 1)
			p0 = rv.position
		340:
			ok(not rv.mast_want and rv.mast < 1.0, "off with the stick: the mast comes down first")
		520:
			ok(rv.mast == 0.0 and rv.position.distance_to(p0) > 5.0, "then she drives (%.0f m)" % rv.position.distance_to(p0))
			ok(rolled < 0.05, "never rolled with it out (%.2f m)" % rolled)
			main.ui_press("r_mast")
			ok(not rv.mast_want, "not while she rolls")
			print("RESULT fails=%d" % fails)
			quit()
	return false
