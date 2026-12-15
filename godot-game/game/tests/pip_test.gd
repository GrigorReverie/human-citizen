extends SceneTree
## Pip's playtest (headless): groups per zone level, panels, liveries, nothing below the ground in any
## pose, hit boxes, hover test outcomes, venting against damage_model.py, and a walk round the ship.
## Run from the game folder:  godot --headless -s res://tests/pip_test.gd

var main
var f := 0
var fails := 0
var step := 0
var t := 0.0
var route := []
var ri := 0
var stuck := 0.0
var last := Vector3.ZERO


func ok(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1


func _initialize():
	Flight.kneel_enabled = false       # the bare ship on her gear, ramp shut, as these checks were written
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func min_y() -> float:
	var m := INF
	for mi in main.ship.mesh_instances:
		if mi.is_visible_in_tree():
			var a: AABB = mi.global_transform * mi.get_aabb()
			m = minf(m, a.position.y)
	return m


func pivot_min_y() -> float:
	var m := INF
	for mi in main.ship.mesh_instances:
		if mi.is_visible_in_tree() and main.ship.frame_of[mi] != "ship" and not String(main.ship.frame_of[mi]).begins_with("g:") and not String(main.ship.frame_of[mi]).begins_with("move_"):
			var a: AABB = mi.global_transform * mi.get_aabb()
			m = minf(m, a.position.y)
	return m


func visible_groups() -> Array:
	var out := []
	for g in main.ship.groups:
		if main.ship.groups[g].visible:
			out.append(g)
	return out


func _process(d):
	f += 1
	var ship: Brask = main.ship
	if f == 3:
		# 1. every zone at every level shows exactly its own groups
		var bad := 0
		for z in Brask.ZONE_ORDER:
			for l in 4:
				ship.set_level(z, l)
				ship.apply_all()
				var vis := visible_groups()
				for ll in 4:
					for g in ship.info["zones"][z]["groups"][str(ll)]:
						if (g in vis) != (ll == l):
							bad += 1
			ship.set_level(z, 0)
		ship.apply_all()
		ok(bad == 0, "13 zones x 4 levels: exactly one level shown per zone (%d wrong)" % bad)
		# 2. panels: open only on a clean zone
		ship.set_panel("cowl_2", true)
		ship.apply_all()
		var v1 := visible_groups()
		ok("open_cowl_2__tilt_pod_2" in v1 and not ("dmg_pod_2_L0__tilt_pod_2" in v1), "engine 2 cowl opens instead of the L0 skin")
		ok(not ("livery_trader_pod2__tilt_pod_2" in v1), "engine 2 stencil goes with its armour cheek when the cowl is open")
		ship.set_level("pod_2", 2)
		ship.apply_all()
		var v2 := visible_groups()
		ok(not ("open_cowl_2__tilt_pod_2" in v2) and ("dmg_pod_2_L2__tilt_pod_2" in v2), "damaged engine 2: cowl panel can't show, L2 does")
		ok(not ("livery_trader_pod2__tilt_pod_2" in v2), "engine 2 stencil gone at level 2 (cheek blown off)")
		ship.set_panel("cowl_2", false)
		ship.set_level("pod_2", 0)
		ship.set_livery("factory")
		ship.apply_all()
		var v3 := visible_groups()
		ok("livery_factory" in v3 and not ("livery_trader" in v3), "factory livery swaps the stencils")
		ship.set_livery("trader")
		ship.apply_all()
		ok(absf(min_y()) < 0.08, "clean, landed: lowest point %.3f m (gear feet on the pad)" % min_y())
		var all3 := {}
		for z in Brask.ZONE_ORDER:
			all3[z] = 3
		ship.set_levels(all3)
		ship.apply_all()
	if f == 3 + 90:
		ok(min_y() > -0.08 and pivot_min_y() > 0.3, "everything wrecked, wings drooped: lowest point %.3f m, lowest wing/pod part %.2f m above the pad" % [min_y(), pivot_min_y()])
		ship.set_tilt_goal(1.0)
		ship.tilt = 1.0
	if f == 3 + 95:
		ok(min_y() > -0.08 and pivot_min_y() > 0.3, "wrecked + pods in hover pose: lowest wing/pod part %.2f m above the pad" % pivot_min_y())
		for p in ship.info["panels"]:
			ship.set_levels({})
		ship.apply_all()
		for p in ship.info["panels"]:
			ship.set_panel(p, true)
		ship.apply_all()
	if f == 3 + 100:
		ok(min_y() > -0.08, "all panels open + pods down: lowest point %.3f m" % min_y())
		var top := 0.0
		var n_ground := 0
		for p in ship.info["panels"]:
			for g in ship.info["panels"][p].get("ground", []):
				n_ground += 1
				for mi in ship.groups[g].find_children("*", "MeshInstance3D", true, false):
					if mi.is_visible_in_tree():
						top = maxf(top, (mi.global_transform * mi.get_aabb()).end.y)
		ok(n_ground >= 8 and top < 0.7, "removed armour lies flat on the pad: %d plates, highest point %.2f m" % [n_ground, top])
		for p in ship.info["panels"]:
			ship.set_panel(p, false)
		ship.tilt = 0.0
		ship.set_tilt_goal(0.0)
		# 3. hit boxes: a ray from the camera's direction through each zone centre hits that zone (or one in front)
		var dir: Vector3 = -main.rig.camera.global_transform.basis.z
		var hits := 0
		var lines := []
		for z in ship.info["zones"]:
			var hb: Array = ship.info["zones"][z]["hit_boxes"][0]
			var c := Vector3((hb[0] + hb[1]) * 0.5, (hb[4] + hb[5]) * 0.5, -(hb[2] + hb[3]) * 0.5)
			c = ship.global_transform * c
			var got := ship.hit_zone(c - dir * 200.0, dir)
			if got == z:
				hits += 1
			else:
				lines.append("%s->%s" % [z, got])
		ok(hits >= 9, "hit boxes from the game camera: %d/13 zone centres hit their own zone (in front: %s)" % [hits, ", ".join(lines)])
		# 4. flight (the slice flies from the chair): clean ship lifts
		ok(main.flight.take_off() == "", "clean ship: take-off accepted")
	if f > 3 + 100 and step == 0:
		t += d
		if main.flight.phase == "air" and main.flight.alt > 6.0:
			ok(main.ship.position.y > 5.5, "clean ship lifts off (%.1f m after %.1f s)" % [main.flight.alt, t])
			main.flight.land()
			step = 1
			t = 0.0
		elif t > 40.0:
			ok(false, "clean ship never lifted (phase %s)" % main.flight.phase)
			step = 1
	elif step == 1:
		t += d
		if main.flight.phase == "parked" and ship.settled:
			ok(main.ship.position.y < 0.01 and main.ship.tilt < 0.01, "landed again, pods level after touchdown (%.1f s)" % t)
			main.set_preset(main.ship.model.data["presets"]["2"])
			var why: String = main.flight.take_off()
			ok(why != "" and main.flight.phase == "parked", "story 2 (engine 2 dead, 4 at 85%%): take-off refused (%s)" % why)
			main.set_preset({"wing_FR": 3})
			step = 30
			t = 0.0
		elif t > 90.0:
			ok(false, "never landed again (phase %s, alt %.1f, tilt %.2f goal %.2f kneel %.2f)" % [main.flight.phase, main.flight.alt, ship.tilt, ship.tilt_goal, main.flight.kneel])
			step = 5
	elif step == 30:
		t += d
		if t > 3.0:
			var g := "dmg_wing_FR_L3_ground"
			ok(ship.breaks["FR"] > 0.99, "landed, engines off: the broken wing sags (droop %.2f)" % ship.breaks["FR"])
			ok(ship.groups[g].visible and ship.groups[g].global_transform.is_equal_approx(ship.ground_rest[g]), "its debris lies on the pad")
			ok(main._sparks.size() > 0, "sparks from the torn wiring of the wing: %d spots" % main._sparks.size())
			main.ship.set_panel("cowl_1", true)
			var why2: String = main.flight.take_off()
			if why2 == "":
				ok(main.ship.open_panels.is_empty(), "lift-off bolts the service panels back on")
				step = 31
			else:
				print("NOTE  wrecked wing: take-off refused (%s)" % why2)
				main.close_panels()
				main.set_zone("wing_RR", 2)
				step = 33
			t = 0.0
	elif step == 31:
		t += d
		if main.flight.phase == "air" and main.flight.alt > 4.0:
			ok(ship.breaks["FR"] < 0.05, "engines on: the pod's thrust holds the broken wing level (droop %.2f)" % ship.breaks["FR"])
			main.set_zone("wing_RR", 2)
			main.flight.land()
			step = 32
			t = 0.0
		elif t > 40.0:
			ok(false, "wrecked-wing lift-off never got going (%s)" % main.flight.phase)
			step = 33
	elif step == 32:
		t += d
		var g2 := "dmg_wing_RR_L2_ground"
		if not ship.settled:
			if ship.groups[g2].visible:
				ok(false, "debris appeared while the ship was off the ground")
				step = 33
			var g := "dmg_wing_FR_L3_ground"
			if not ship.groups[g].global_transform.is_equal_approx(ship.ground_rest[g]):
				ok(false, "debris already on the pad moved with the ship")
				step = 33
		elif t > 0.5:
			step = 33
			t = 0.0
	elif step == 33:
		t += d
		if t > 2.5:
			var g2 := "dmg_wing_RR_L2_ground"
			ok(ship.groups[g2].visible and ship.groups[g2].global_transform.is_equal_approx(ship.ground_rest[g2]), "hit in the air: the torn gear door only drops once landed, then lies on the pad")
			ok(ship.breaks["FR"] > 0.99, "after landing the broken wing sags again")
			main.set_preset({})
			# 5. walk round the ship: past the gear legs, under the belly, round the nose
			route = [Vector3(-31, 0, 8), Vector3(-29, 0, 14), Vector3(-10, 0, 14), Vector3(12, 0, 13), Vector3(32, 0, 6), Vector3(33, 0, -6),
				Vector3(12, 0, -14), Vector3(-10, 0, -14), Vector3(-29, 0, -14), Vector3(-34, 0, -8), Vector3(-34, 0, 4), Vector3(-2, 0, 2), Vector3(14, 0, 0)]
			# the route is drawn in ship space (nose +X): turn it to the ship's parked heading
			var sb: Transform3D = main.ship.global_transform
			for i in route.size():
				var w: Vector3 = sb * route[i]
				route[i] = Vector3(w.x, 0, w.z)
			main.captain.global_position = route[0] + Vector3(0, 0.05, 0)
			step = 4
			t = 0.0
	elif step == 4:
		t += d
		var c: Vector3 = main.captain.global_position
		if ri >= route.size():
			ok(true, "walked round the ship and under the belly in %.0f s, never stuck" % t)
			step = 5
		else:
			var to: Vector3 = route[ri] - c
			to.y = 0
			if to.length() < 0.8:
				ri += 1
			else:
				# steer like a thumb on the stick, in camera space
				var local := to.normalized().rotated(Vector3.UP, -main.rig.yaw)
				main.touch.stick = Vector2(local.x, local.z) * 0.95
			if c.distance_to(last) < 0.01:
				stuck += d
			else:
				stuck = 0.0
			last = c
			if stuck > 3.0 or t > 200.0:
				ok(false, "walk stuck near %s on the way to waypoint %d" % [c, ri])
				step = 5
	if step == 5:
		# 6. venting against damage_model.py (story 3, space)
		var v = DamageModel.Vent.new(main.ship.model)
		var s: Dictionary = main.ship.model.state(main.ship.model.data["presets"]["3"])
		for i in 1200:
			v.step(0.1, s["breach"], 0.0)
		var py: Dictionary = {}
		for r in main.ship.model.data["reports"]:
			if r["name"].contains("stage 3"):
				py = r["env"]["space"]["compartments"]
		var same := true
		for c in py:
			for k in ["alarm", "suits", "armstrong"]:
				if py[c].has(k) and absf(float(py[c][k]) - float(v.marks[c].get(k, -99))) > 0.2:
					same = false
					print("   %s %s python %s godot %s" % [c, k, py[c][k], v.marks[c].get(k)])
		ok(same, "story 3 in space: alarm / helmets / vacuum times match damage_model.py")
		print("RESULT %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
		return true
	return false
