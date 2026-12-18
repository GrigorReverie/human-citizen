extends SceneTree
## The captain's weapon (aim, then a FIRE button; never fires on its own) and the arms of watchers and hostiles
## pointing FORWARD, not backwards.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/gun_test.gd
var main
var f := 0
var fails := 0
var h: Watcher
var shots0 := 0


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func labels() -> Array:
	return main.hud._actions_now().map(func(a): return a[0])


func _process(_d) -> bool:
	f += 1
	match f:
		10:
			var c: Vector3 = main.captain.global_position
			main.combat.place_hostile(c.x + 10, c.z)
			h = main.combat.hostiles[0]
			ok(not labels().has("AIM") and not labels().has("FIRE"), "no gun buttons outside Combat (%s)" % [labels()])
			main.set_status("combat")
		14:
			ok(labels().has("AIM"), "Combat + a hostile in range: AIM button (%s)" % [labels()])
			main.captain.facing = Vector2(0, 1)          # looking 90 degrees away from it (it is on +x): can't aim outside the view cone
			main.hud.press("aim")
			ok(not main.combat.is_aiming(), "can't aim at a target outside the 110 degree view cone")
			main.captain.facing = Vector2(1, 0.4).normalized()   # within the view cone, off the 20 degree fire cone
			main.hud.press("aim")
			ok(main.combat.is_aiming(), "AIM picks the hostile")
			ok(not labels().has("FIRE") and labels().has("STOP AIM"), "no FIRE button, STOP AIM instead (%s)" % [labels()])
			h.state = "alert"
			h.notice = 1.3
		40:
			ok(main.combat.shots.any(func(s): return not s["hostile"]), "aimed within the cone: he fired by himself")
			var arms: Array = h._body.get_meta("arms")
			ok(arms[1].rotation.x > 1.0 and arms[0].rotation.x > 1.0, "a hostile in alert points its arms forward (%.2f, %.2f)" % [arms[0].rotation.x, arms[1].rotation.x])
			main.combat.stop_aim()
			var n0: int = main.combat.shots.size()
			main.captain.facing = Vector2(0, 1)
			main.combat._cap_cd = 0.0
			main.combat._auto_fire()
			ok(main.combat.shots.size() == n0, "facing 90 degrees off: no shot")
			main.captain.facing = Vector2.from_angle(deg_to_rad(15.0))
			var dd: Vector3 = h.global_position - main.captain.global_position
			main.captain.facing = Vector2(dd.x, dd.z).normalized().rotated(deg_to_rad(15.0))
			main.combat._auto_fire()
			ok(main.combat.shots.size() == n0, "15 degrees off (outside the 20 degree cone): no shot")
			main.captain.facing = Vector2(dd.x, dd.z).normalized().rotated(deg_to_rad(8.0))
			main.combat._cap_cd = 0.0
			main.combat._auto_fire()
			ok(main.combat.shots.size() == n0 + 1, "8 degrees off (inside the cone): he fires")
			var guard := 0
			while h.hp > 0 and guard < 300:
				main.combat._cap_cd = 0.0
				main.captain.facing = Vector2(dd.x, dd.z).normalized()
				main.combat._auto_fire()
				guard += 1
			ok(h.hp <= 0 and h.state == "down", "enough shots put it down")
			main.set_status("relaxed")
			main.combat._cap_cd = 0.0
			ok(not main.combat.gun_ready(), "no gun outside Combat")
			print("GUN TEST: %d failed" % fails)
			quit(1 if fails > 0 else 0)
	return false
