extends SceneTree
## Pip's playtest of the slice (headless): walk to the ramp, board, climb to the flight deck, sit, take
## off, fly by the nose rule, stand up mid-flight (dark -> turn -> interior, in that order), talk to the
## pilot, sit, fly back, auto-align below 30 m, land on the pad, kneel + ramp, walk out with a crew member
## following, talk to a pad person, send the crew member to a spot, and the take-off block.
## Run from the game folder:  godot --headless --fixed-fps 30 -s res://tests/slice_test.gd

var main
var steps := []
var si := 0
var t := 0.0
var fails := 0
var route := PackedVector2Array()
var ri := 0
var mem := {}
var frames := 0


func ok(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1


func step(name: String, timeout: float, fn: Callable) -> void:
	steps.append({"name": name, "timeout": timeout, "fn": fn})


func stick_world(dir: Vector2) -> void:
	if dir.length() < 0.001:
		main.touch.stick = Vector2.ZERO
		return
	var v := Vector3(dir.x, 0, dir.y).normalized().rotated(Vector3.UP, -main.rig.yaw)
	main.touch.stick = Vector2(v.x, v.z)


func drive_world(target: Vector2, near := 0.4) -> bool:
	var c: Vector3 = main.captain.global_position
	var d := target - Vector2(c.x, c.z)
	if d.length() < near:
		stick_world(Vector2.ZERO)
		return true
	stick_world(d)
	return false


func drive_route() -> bool:
	var cap = main.captain
	while ri < route.size() and cap.lp.distance_to(route[ri]) < 0.12:
		ri += 1
	if ri >= route.size():
		stick_world(Vector2.ZERO)
		return true
	var dl: Vector2 = route[ri] - cap.lp
	var dw: Vector3 = main.ship.global_transform.basis * Vector3(dl.x, 0, dl.y)
	stick_world(Vector2(dw.x, dw.z))
	# ease off near each corner (walk, not run) so a slow frame can't carry him past it and back
	main.touch.stick *= clampf(dl.length() / 0.6, 0.3, 0.8)
	return false


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	var I := Interior
	step("parked: kneeling, ramp down, pad grid knows the ship", 6.0, func(_d):
		if frames < 20:
			return false
		var fl: Flight = main.flight
		ok(fl.parked_ready(), "starts parked, kneeling, ramp down")
		ok(absf(main.ship.position.y + Flight.KNEEL) < 0.01, "ship sits 2.6 m lower on its knees (y %.2f)" % main.ship.position.y)
		ok(main.nav.ship_in, "pad walk grid has the parked ship in it")
		ok(main.people.crew.size() == 7 and main.people.pad.size() == 8, "7 crew and 8 pad people")
		var inside := 0
		for p in main.people.pad:
			if p.lp.length() < 33.0:
				inside += 1
		ok(inside <= 2, "pad people keep to the apron (%d inside the ring, by the ship)" % inside)
		return true)
	# the ramp foot and the way up it follow the parked heading (Flight.LAND_H)
	step("walk to the ramp foot", 25.0, func(_d):
		var foot3: Vector3 = main.ship.global_transform * Vector3(I.FOOT_X - 4.8, 0, 0.4)
		return drive_world(Vector2(foot3.x, foot3.z)))
	step("walk up onto the ramp", 8.0, func(_d):
		var nose3: Vector3 = main.ship.global_transform.basis * Vector3(1, 0, 0)
		stick_world(Vector2(nose3.x, nose3.z).normalized())
		return main.captain.mode == "ship")
	step("climb the ramp, cross the hold, stairs, corridor, to the flight deck", 120.0, func(_d):
		if route.is_empty():
			ok(true, "boarded by the ramp foot at local x %.1f" % main.captain.lp.x)
			route = main.interior.path(main.captain.lp, I.spot("chair_side"))
			ri = 0
			ok(route.size() > 3, "deck route to the command chair has %d legs" % route.size())
		if main.captain.lp.x > -20.0 and not mem.has("cut"):
			mem["cut"] = true
			mem["cut_t"] = t
		if drive_route():
			ok(main.flight.inside >= 0.999, "cutaway is showing while aboard")
			ok(not main.ship.exterior, "hull hidden while the cutaway shows")
			ok(main.captain.lp.distance_to(I.spot("chair_side")) < 0.5, "captain reached the command chair")
			ok(absf(main.captain.global_position.y - (main.ship.position.y + I.F2)) < 0.05, "captain stands on the upper deck (y %.2f)" % main.captain.global_position.y)
			return true
		return false)
	step("sit", 4.0, func(_d):
		if not mem.has("sat"):
			var acts: Array = main.hud._actions_now()
			ok(not acts.is_empty() and acts[0][1] == "sit", "SIT is offered at the chair")
			main.hud.press("sit")
			mem["sat"] = true
		return main.captain.mode == "seat" and main.flight.inside <= 0.0)
	step("take off", 60.0, func(_d):
		var fl: Flight = main.flight
		if fl.phase == "parked":
			if not mem.has("to_t") or t - mem["to_t"] > 3.0:
				mem["to_t"] = t
				var why: String = fl.take_off()
				if why != "":
					print("      (take-off waits: %s)" % why)
			return false
		if fl.phase == "prep":
			mem["prep"] = true
			mem["vz_jump"] = 0.0
			mem["vz_last"] = 0.0
			return false
		# lift-off is gradual: the climb rate never jumps (Grigor 2026-12-13)
		mem["vz_jump"] = maxf(mem["vz_jump"], absf(fl.vz_v - mem["vz_last"]))
		mem["vz_last"] = fl.vz_v
		if fl.alt < 1.0:
			mem["vz_lift"] = maxf(mem.get("vz_lift", 0.0), fl.vz_now)
		return fl.alt >= 11.5)
	step("after take-off", 1.0, func(_d):
		var fl: Flight = main.flight
		ok(mem.has("prep"), "ramp closed and ship rose off its knees before lifting")
		ok(fl.ramp <= 0.001 and fl.kneel <= 0.001, "ramp up, knees straight in the air")
		ok(not main.nav.ship_in, "pad grid cleared when she lifted")
		ok(main.ship.tilt > 0.99, "pods in hover pose near the ground")
		ok(mem["vz_jump"] < 0.1001, "climb rate builds smoothly (largest step %.3f m/s per frame)" % mem["vz_jump"])
		ok(mem.get("vz_lift", 0.0) < 2.0, "lifts off the pad gently (%.1f m/s in the first metre)" % mem.get("vz_lift", 0.0))
		for p in main.people.crew:
			if p.mode != "ship":
				ok(false, "%s left outside at take-off" % p.first)
		return true)
	step("climb above 45 m", 20.0, func(_d):
		main.hud._btn_up = true
		if main.flight.alt > 45.0:
			main.hud._btn_up = false
			return true
		return false)
	step("AUTO above 30 m: gear folds away", 15.0, func(_d):
		var ship: Brask = main.ship
		if ship.gear < 0.999:
			return false
		ok(ship.tilt > 0.99, "hovering still: pods stay down with no speed")
		ok(main.flight.auto, "AUTO is on by default")
		if ship.has_moving():
			var pv: Node3D = ship.pivots["move_LEG_f1_thigh"]
			ok(pv.transform.origin.distance_to(Vector3.ZERO) > 0.5 or not pv.transform.basis.is_equal_approx(Basis()), "front leg folded into its bay")
		return true)
	step("hover: push ahead, she tilts her lift and speeds up, pods tip with the speed", 40.0, func(_d):
		var fl: Flight = main.flight
		var n: Vector2 = fl.nose(fl.h)
		var v3 := Vector3(n.x, 0, n.y).rotated(Vector3.UP, -main.rig.yaw)
		main.touch.stick = Vector2(v3.x, v3.z)
		if not mem.has("hf"):
			mem["hf"] = true
			mem["tilt_at_10"] = -1.0
			mem["tilt_at_20"] = -1.0
			mem["pitch_min"] = 0.0
		mem["pitch_min"] = minf(mem["pitch_min"], fl.core.pitch)
		if mem["tilt_at_10"] < 0.0 and fl.fwd_speed >= 10.0:
			mem["tilt_at_10"] = main.ship.tilt
			mem["t10"] = t
		if mem["tilt_at_20"] < 0.0 and fl.fwd_speed >= 20.0:
			mem["tilt_at_20"] = main.ship.tilt
		if fl.fwd_speed < 30.0:
			return false
		ok(mem.get("t10", 0.0) > 2.5, "a heavy ship: %.1f s to 10 m/s (the lift tilts with a lag)" % mem.get("t10", 0.0))
		ok(mem["tilt_at_10"] < 0.95 and mem["tilt_at_10"] > mem["tilt_at_20"], "pods tip further as she goes faster (tilt %.2f at 10 m/s, %.2f at 20)" % [mem["tilt_at_10"], mem["tilt_at_20"]])
		ok(mem["pitch_min"] < -0.08, "she dips her nose to speed up (%.0f deg)" % rad_to_deg(mem["pitch_min"]))
		ok(fl.core.mode == "hover", "still hover at %.0f m/s: flight only by the button" % fl.fwd_speed)
		var ship_b: Basis = main.ship.global_transform.basis
		ok(ship_b.x.y < -0.05, "the 3D ship really pitches (nose dips %.2f)" % ship_b.x.y)
		return true)
	step("FLIGHT button: sticks locked for the hand-over, then flight", 20.0, func(_d):
		var fl: Flight = main.flight
		if not mem.has("fb"):
			mem["fb"] = true
			ok(main.hud._mode_btn.visible and main.hud._mode_btn.text == "FLIGHT", "HOVER / FLIGHT button between the sticks")
			main.hud.press("mode")
			mem["lock_t"] = -1.0
		if fl.core.locked():
			mem["lock_t"] = t
		if fl.core.mode != "flight" or fl.core.locked():
			return false
		main.touch.stick = Vector2.ZERO
		ok(mem["lock_t"] > 3.8 and mem["lock_t"] < 4.6, "hand-over took %.1f s (0.5 + 2.5 + 1.2)" % mem["lock_t"])
		ok(main.ship.tilt < 0.02, "pods flat in flight")
		ok(fl.core.thr > 0.15, "throttle starts where her speed was (%.0f%%)" % (fl.core.thr * 100.0))
		return true)
	step("flight: throttle up on the right stick, turn left on the left stick", 16.0, func(_d):
		var fl: Flight = main.flight
		if not mem.has("ft"):
			mem["ft"] = true
			mem["h0"] = fl.h
			mem["roll_min"] = 0.0
			mem["slip"] = 0.0
		main.touch.stick_r = Vector2(0, -1) if t < 3.0 else Vector2.ZERO
		main.touch.r_held = t < 3.0
		main.touch.stick = Vector2(-1, 0) if t > 4.0 else Vector2.ZERO
		mem["roll_min"] = minf(mem["roll_min"], fl.core.roll)
		mem["turned"] = mem.get("turned", 0.0) + angle_difference(mem.get("h_prev", fl.h), fl.h)
		mem["h_prev"] = fl.h
		if fl.speed() > 20.0 and t > 6.0:
			var va := atan2(-fl.vel.y, fl.vel.x)
			mem["slip"] = maxf(mem["slip"], absf(rad_to_deg(angle_difference(va, fl.h))))
		if t < 14.0:
			return false
		main.touch.stick = Vector2.ZERO
		ok(fl.core.thr > 0.5, "throttle stays where he left it (%.0f%%)" % (fl.core.thr * 100.0))
		ok(fl.speed() > 40.0, "flying at %.0f m/s" % fl.speed())
		ok(mem["turned"] > 0.5, "turned left %.0f deg" % rad_to_deg(mem["turned"]))
		ok(mem["roll_min"] < -0.15, "she banks into the turn (%.0f deg)" % rad_to_deg(mem["roll_min"]))
		ok(mem["slip"] < 15.0, "her path follows the nose (slip at most %.0f deg)" % mem["slip"])
		var bx: Vector3 = main.ship.global_transform.basis.x
		ok(absf(angle_difference(atan2(-bx.z, bx.x), fl.shown_h)) < 0.01, "ship turns smoothly: drawn at its exact heading")
		ok(not fl.on_pad(), "left the pad (%.0f m away)" % fl.pos.distance_to(fl.pad))
		return true)
	step("flight: pull the nose up (Brask: push up = nose down), she climbs; let go, the nose levels", 14.0, func(_d):
		var fl: Flight = main.flight
		if not mem.has("np"):
			mem["np"] = true
			mem["vy_max"] = 0.0
			mem["p_max"] = 0.0
			mem["a0"] = fl.alt
		main.touch.stick = Vector2(0, 1) if t < 4.0 else Vector2.ZERO
		mem["vy_max"] = maxf(mem["vy_max"], fl.core.vy)
		mem["p_max"] = maxf(mem["p_max"], fl.core.pitch)
		if t < 11.0:
			return false
		ok(mem["p_max"] > 0.15 and mem["p_max"] < 0.45, "nose up %.0f deg (kept under about 20)" % rad_to_deg(mem["p_max"]))
		ok(mem["vy_max"] > 5.0, "she climbs (%.0f m/s)" % mem["vy_max"])
		ok(absf(fl.core.pitch) < 0.06, "let go: the nose comes back level (%.1f deg)" % rad_to_deg(fl.core.pitch))
		return true)
	step("stand up mid-flight: dark, then turn, then interior", 20.0, func(_d):
		var fl: Flight = main.flight
		if not mem.has("stood"):
			mem["stood"] = true
			mem["h_before"] = fl.h
			mem["frame_before"] = fl.frame
			mem["v_before"] = fl.speed()
			main.hud.press("stand")
			mem["bad_order"] = false
		if fl.frame != mem["frame_before"] and fl.dark < 0.999 and fl.inside <= 0.0:
			mem["bad_order"] = true
		if fl.inside > 0.0 and (fl.frame != fl.land_frame() or fl.dark < 0.999):
			mem["bad_order"] = true
		if fl.inside < 0.999:
			return false
		ok(not mem["bad_order"], "order kept: outside dark first, then the ship steps round, then the interior")
		ok(mem["frame_before"] != fl.land_frame(), "the ship had to step round (from step %d)" % mem["frame_before"])
		ok(absf(angle_difference(main.ship.rotation.y, Flight.LAND_H)) < 0.001, "ship shown at the interior heading (the landing heading)")
		ok(absf(angle_difference(fl.h, mem["h_before"])) < deg_to_rad(2.0), "real heading kept while standing")
		ok(fl.speed() > mem["v_before"] * 0.8, "pilot holds speed while the captain stands (%.0f m/s)" % fl.speed())
		ok(not main.hud._dial.visible and main.hud.ring.alpha < 0.05 and not main.hud._mode_btn.visible, "no flight screen while he walks about")
		ok(fl.core.pilot and absf(fl.core.pitch) < 0.05, "Ines has her, nose level (%.1f deg)" % rad_to_deg(fl.core.pitch))
		var heard: Array = main.hud.speech.heard
		var last_who: String = heard[-1]["who"] if not heard.is_empty() else ""
		ok(last_who == "Ines", "Ines says she has her (bubble or radio since the mobiGlas round): %s" % (heard[-1]["line"] if not heard.is_empty() else ""))
		ok(main.captain.mode == "ship", "captain is on his feet on the flight deck")
		return true)
	step("talk to the pilot face to face", 3.0, func(_d):
		var ines: Person = main.people.by_id["ines"]
		ok(ines.visible and ines.room() == "deck", "Ines is at the helm")
		main.hud.tap_person(ines)
		var hd: Array = main.hud.speech.heard
		ok(not main.hud.card_open and hd.size() >= 2 and hd[-2]["who"] == "You" and hd[-1]["who"] == "Ines", "a tap talks: his line, then Ines answers (no card)")
		main.hud.speak_to(ines, "report")
		ok(String(ines.log[-1]).begins_with("Height"), "she reports the flight: %s" % ines.log[-1])
		return true)
	step("sit down: interior fades, ship steps back, outside returns", 20.0, func(_d):
		var fl: Flight = main.flight
		if not mem.has("sat2"):
			mem["sat2"] = true
			main.hud.press("sit")
		if fl.inside > 0.0 or fl.dark > 0.0:
			return false
		ok(fl.frame == fl.step_of(fl.h), "ship drawn at its real heading again")
		ok(main.ship.exterior, "hull is back")
		return true)
	step("throttle off: hover takes over below 14 m/s, pods swing back down", 90.0, func(_d):
		var fl: Flight = main.flight
		main.touch.stick = Vector2.ZERO
		main.touch.stick_r = Vector2(0, 1) if fl.core.thr > 0.0 and fl.core.mode == "flight" else Vector2.ZERO
		main.touch.r_held = main.touch.stick_r != Vector2.ZERO
		if not mem.has("slow"):
			mem["slow"] = true
			mem["engaged_at"] = -1.0
		if mem["engaged_at"] < 0.0 and fl.core.ho_dir < 0:
			mem["engaged_at"] = fl.speed()
		if fl.core.mode != "hover" or fl.core.locked() or fl.speed() > 0.8 or main.ship.tilt < 0.97:
			return false
		main.touch.stick_r = Vector2.ZERO
		main.touch.r_held = false
		ok(mem["engaged_at"] >= 0.0 and mem["engaged_at"] <= FlightCore.V_HOVER + 0.5, "hover engaged at %.1f m/s" % mem["engaged_at"])
		ok(fl.core.coupled and fl.core.directional, "hover comes back coupled and directional")
		return true)
	step("ship controls: gear and engines by hand, held at 4 m with the gear up", 150.0, func(_d):
		var fl: Flight = main.flight
		var hud = main.hud
		var ship: Brask = main.ship
		if not mem.has("sc"):
			mem["sc"] = 0
			mem["warns"] = []
			fl.warn.connect(func(w): mem["warns"].append(w))
			var acts: Array = hud._actions_now()
			var ids := []
			for x in acts:
				ids.append(x[1])
			ok(ids.has("ship"), "SHIP button in the chair (%s)" % ", ".join(ids))
			hud.press("ship")
			ok(hud.ship_open and hud._ship_panel.visible, "ship-controls panel opens")
		if int(t) % 10 == 0 and not mem.has("scp%d" % int(t)):
			mem["scp%d" % int(t)] = true
			print("      ship controls t %.0f sc %d alt %.1f gear %.2f tilt %.2f mode %s ho %s vy %.1f down %s" % [t, mem["sc"], fl.alt, ship.gear, ship.tilt, fl.core.mode, fl.core.ho, fl.core.vy, fl.down])
		match mem["sc"]:
			0:
				hud._ship_tap(0)                       # gear: down
				ok(not fl.auto and not fl.gear_up, "manual GEAR DOWN switches AUTO off")
				mem["sc"] = 1
			1:
				if ship.gear > 0.0:
					return false
				hud._ship_tap(1)                       # engines: back to flight, by hand
				mem["sc"] = 11
			11:
				if ship.tilt > 0.001:
					return false
				ok(not fl.pods_hover, "engines swung to FLIGHT by hand while slow")
				hud._ship_tap(1)                       # engines: hover
				mem["sc"] = 2
			2:
				if ship.tilt < 0.999:
					return false
				ok(fl.pods_hover, "engines swung to HOVER by hand")
				hud._ship_tap(0)                       # gear: up again
				mem["sc"] = 3
			3:
				if ship.gear < 0.999:
					return false
				hud._btn_down = true
				mem["sc"] = 4
			4:
				if fl.alt > Flight.GEAR_MIN + 0.05:
					return false
				mem["hold_t"] = t
				mem["sc"] = 5
			5:
				if t - mem["hold_t"] < 1.5:
					return false
				ok(fl.alt >= Flight.GEAR_MIN - 0.01, "gear up: she holds at %.1f m instead of landing" % fl.alt)
				ok(mem["warns"].size() > 0 and String(mem["warns"][-1]).contains("Gear"), "warning: %s" % (mem["warns"][-1] if mem["warns"].size() > 0 else "none"))
				ok(main.engines.blast_power > 0.1, "the blast reaches the ground from 4 m (%.2f)" % main.engines.blast_power)
				var plumes := 0
				for d in main.engines.pods:
					if d["plume"].visible:
						plumes += 1
				ok(plumes == 4, "four plumes burning (%d)" % plumes)
				hud._ship_tap(0)                       # gear down: she can come lower
				mem["sc"] = 6
			6:
				if ship.gear > 0.0 or fl.alt > 2.05:
					return false
				hud._btn_down = false
				mem["warns"].clear()
				hud._ship_tap(0)                       # gear up at 2 m: refused
				ok(not fl.gear_up and mem["warns"].size() == 1, "too low to raise the gear: %s" % (mem["warns"][0] if mem["warns"].size() > 0 else "no warning"))
				hud._ship_tap(2)
				ok(fl.auto, "AUTO back on")
				hud._btn_up = true
				mem["sc"] = 7
			7:
				if fl.alt < 34.0:
					return false
				hud._btn_up = false
				hud.close_ship_panel()
				ok(not hud.ship_open, "panel closes")
				return true
		return false)
	step("fly back to the pad", 300.0, func(_d):
		var fl: Flight = main.flight
		if fl.core.mode == "flight" and not fl.core.locked():
			main.hud.press("mode")
		var d: Vector2 = fl.pad - fl.pos
		if d.length() < 12.0:
			main.touch.stick = Vector2.ZERO
			return fl.speed() < 6.0
		var v := Vector3(d.x, 0, d.y).normalized().rotated(Vector3.UP, -main.rig.yaw)
		main.touch.stick = Vector2(v.x, v.z) * clampf(d.length() / 120.0, 0.25, 1.0)
		if int(t) % 15 == 0 and not mem.has("fb%d" % int(t)):
			mem["fb%d" % int(t)] = true
			print("      fly back t %.0f pos %s alt %.1f spd %.1f stick %s phase %s seated %s card %s ui %s auto %s hover %s" % [t, fl.pos, fl.alt, fl.speed(), fl.stick, fl.phase, fl.seated, main.hud.card_open, main.ui.open, fl.auto, fl.pods_hover])
		return false)
	step("land: auto-align below 30 m", 120.0, func(d):
		var fl: Flight = main.flight
		if not mem.has("land"):
			mem["land"] = true
			main.hud.press("land")
			mem["max_rate"] = 0.0
			mem["h_last"] = fl.h
			mem["touch_err"] = 999.0
		if fl.alt < Flight.ALIGN_ALT and fl.phase == "air":
			if absf(angle_difference(fl.h, Flight.LAND_H)) > deg_to_rad(1.0):
				mem["unaligned_min"] = minf(mem.get("unaligned_min", 99.0), fl.alt)
				mem["turn_err_10"] = maxf(mem.get("turn_err_10", 0.0), rad_to_deg(absf(angle_difference(fl.h, Flight.LAND_H))) if fl.alt < 10.5 else 0.0)
			mem["max_rate"] = maxf(mem["max_rate"], absf(angle_difference(mem["h_last"], fl.h)) / maxf(d, 0.001))
			mem["low_seen"] = true
			if fl.alt <= 2.01:
				mem["held"] = true
		mem["h_last"] = fl.h
		if fl.phase != "parked":
			return false
		ok(mem.has("low_seen"), "came down through 30 m")
		ok(mem.get("unaligned_min", 99.0) >= 9.9, "held at 10 m until lined up (lowest while turning %.1f m, still %.0f deg to go at 10 m)" % [mem.get("unaligned_min", 99.0), mem.get("turn_err_10", 0.0)])
		ok(rad_to_deg(mem["max_rate"]) < 10.5, "lined up at no more than 10 deg/s (%.1f)" % rad_to_deg(mem["max_rate"]))
		ok(absf(angle_difference(fl.h, Flight.LAND_H)) < 0.001, "touched down on the landing heading")
		ok(fl.pos.distance_to(fl.pad) < 3.0, "on the pad centre (%.1f m off)" % fl.pos.distance_to(fl.pad))
		ok(main.ship.gear <= 0.0, "gear down at touchdown")
		return true)
	step("kneel and lower the ramp", 30.0, func(_d):
		if not main.flight.parked_ready() or not main.nav.ship_in:
			return false
		ok(true, "kneeling, ramp down, pad grid has the ship again")
		var pod_min := INF
		for mi in main.ship.mesh_instances:
			if mi.is_visible_in_tree() and main.ship.frame_of[mi] != "ship" and not String(main.ship.frame_of[mi]).begins_with("move_"):
				pod_min = minf(pod_min, (mi.global_transform * mi.get_aabb()).position.y)
		ok(pod_min > 0.0, "pods clear the ground when kneeling (lowest %.2f m)" % pod_min)
		return true)
	step("stand, take Rook along, walk out by the ramp", 150.0, func(_d):
		if not mem.has("out"):
			mem["out"] = true
			main.hud.press("stand")
			var rook: Person = main.people.by_id["rook"]
			main.people.do(rook, "follow")
			ok(main.people.squad.has(rook), "Rook joins the squad (With me)")
			route = main.interior.path(main.captain.lp, Vector2(I.FOOT_X + 0.4, 0.0))
			ri = 0
		if main.captain.mode == "ship":
			if drive_route():
				var aft: Vector3 = main.ship.global_transform.basis * Vector3(-1, 0, 0)
				stick_world(Vector2(aft.x, aft.z).normalized())
			return false
		var out3: Vector3 = main.ship.global_transform * Vector3(I.FOOT_X - 12.3, 0, 7.0)
		return drive_world(Vector2(out3.x, out3.z)))
	step("Rook follows out to the pad", 60.0, func(_d):
		var rook: Person = main.people.by_id["rook"]
		if rook.mode != "world" or rook.world_pos().distance_to(main.captain.global_position) > 4.5 or not rook.arrived():
			return false
		ok(true, "Rook followed the captain's path out and stopped %.1f m behind" % rook.world_pos().distance_to(main.captain.global_position))
		ok(main.captain.global_position.y < 0.2, "captain back on the ground")
		return true)
	step("send Rook to a spot", 90.0, func(_d):
		var rook: Person = main.people.by_id["rook"]
		if not mem.has("sent"):
			mem["sent"] = true
			rook.set_meta("sel", true)
			ok(main.people.send("world", Vector2(-46.0, 14.0)), "selected + spot = on his way")
			ok(main.people.selected().is_empty(), "selection clears after the send (07:43Z rule)")
		if rook.order != "hold":
			return false
		ok(rook.lp.distance_to(Vector2(-46.0, 14.0)) < 1.0, "Rook holds at the spot")
		return true)
	step("pad person: talk, help, memory, witnesses", 60.0, func(_d):
		var who: Person = main.people.by_id["halvar"]
		if who.world_pos().distance_to(main.captain.global_position) > 2.6:
			drive_world(Vector2(who.lp.x, who.lp.y), 2.0)
			return false
		stick_world(Vector2.ZERO)
		main.hud.tap_person(who)
		ok(not main.hud.card_open and main.hud.speech.heard[-1]["who"] == who.first, "a tap talks to %s (no card)" % who.first)
		var before := who.tie
		main.hud.speak_to(who, "help")
		ok(who.tie > before, "helping raises what he thinks of the captain (%.0f -> %.0f)" % [before, who.tie])
		ok(not who.memory.is_empty(), "he remembers: %s" % who.memory[-1])
		main.hud.speak_to(who, "rumour")
		ok(who.log.size() >= 2, "rumour: %s" % who.log[-1])
		var wenna: Person = main.people.by_id["wenna"]
		var tw := wenna.tie
		main.people._deed(who, -12.0, "were rude to")
		if wenna.world_pos().distance_to(who.world_pos()) <= People.WITNESS_RANGE:
			ok(wenna.tie < tw, "his friend Wenna saw the rudeness and thinks less of the captain")
		else:
			main.people._gossip(who, wenna)
			ok(wenna.tie < tw, "his friend Wenna hears of the rudeness later and thinks less of the captain")
		main.hud.close_card()
		return true)
	step("take-off is refused while crew are on the pad", 3.0, func(_d):
		var why: String = main.flight.take_off()
		ok(why != "", "refused: %s" % why)
		ok(main.people.squad.is_empty(), "the crew outside are called aboard")
		return true)
	step("Rook runs back aboard", 90.0, func(_d):
		var rook: Person = main.people.by_id["rook"]
		return rook.mode == "ship" and rook.lp.x > -22.0)


func _process(d: float) -> bool:
	frames += 1
	if main.flight == null or frames < 5:
		return false
	if si >= steps.size():
		print("\n%s  slice playtest: %d failed" % ["OK" if fails == 0 else "FAILED", fails])
		quit(1 if fails > 0 else 0)
		return true
	t += minf(d, 0.05)      # game time: the flight steps at most 0.05 s a frame, so a slow test machine keeps the same clock
	var s: Dictionary = steps[si]
	if s["fn"].call(d):
		print("----  %s (%.1f s)" % [s["name"], t])
		si += 1
		t = 0.0
	elif t > s["timeout"]:
		ok(false, "TIMEOUT: " + s["name"])
		var rk: Person = main.people.by_id["rook"]
		print("      captain ", main.captain.mode, " lp ", main.captain.lp, " world ", main.captain.global_position, " route ", ri, "/", route.size(), " next ", route[ri] if ri < route.size() else Vector2.ZERO)
		print("      rook ", rk.mode, " lp ", rk.lp, " order ", rk.order, " path ", rk.path.size(), " crumb_i ", rk.crumb_i, " crumbs ", main.captain.crumbs.size(), " act ", rk.act)
		main.touch.stick = Vector2.ZERO
		si += 1
		t = 0.0
	return false
