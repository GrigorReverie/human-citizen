extends SceneTree
## Pip's headless playtest of the special effects (no window needed):
##   godot --headless --fixed-fps 60 --path . -s res://fx/tests/fx_test.gd
## Walks the greybox walker over the range and checks the rules, not the looks.

var lab
var fx: Fx
var cap
var passed := 0
var failed := 0


func _initialize() -> void:
	lab = load("res://fx/lab/fx_lab.tscn").instantiate()
	root.add_child(lab)
	_run()


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("  pass  ", what)
	else:
		failed += 1
		print("  FAIL  ", what)


func wait(sec: float) -> void:
	var t0: float = fx.now
	while fx.now - t0 < sec:
		await process_frame


func walk(points: Array, run := false) -> void:
	cap.auto_path.clear()
	for p in points:
		cap.auto_path.append(p)
	cap.auto_run = run
	var guard := 0
	while not cap.auto_path.is_empty() and guard < 6000:
		guard += 1
		await process_frame
	await wait(0.4)          # the last print shows a moment after the last heel strike


func fresh(world := &"tessaly", weather := "CLEAR") -> void:
	lab.set_world(world)
	lab.set_weather(weather)
	fx.clear()
	fx.wet = 0.0
	fx.puddles = 0.0
	fx.ice = 0.0
	fx.age_speed = 1.0
	cap.set_stance(0)
	cap.feet.boots_wet = 0.0
	cap.feet.body_wet = 0.0
	cap.feet.carry = 0
	await process_frame


func count(kind: int, surf := &"") -> int:
	var n := 0
	var m: FxMarks = fx.marks
	for i in m.count:
		if m.alive[i] == 1 and m.kind[i] == kind and (surf == &"" or FxSurfaces.ORDER[m.surf[i]] == surf):
			n += 1
	return n


func _run() -> void:
	await process_frame
	fx = lab.fx
	cap = lab.captain
	lab.set_npcs(false)          # the range's people make prints too: these checks count only the walker's
	print("Special effects playtest")

	await fresh()
	lab.go_to(Vector3(3, 0, 4))
	var born0: int = fx.parts.born
	await walk([Vector3(11, 0, 4)])
	ok(count(FxMarks.BOOT, &"dust") >= 8, "walking 8 m on dust leaves boot prints (%d)" % count(FxMarks.BOOT, &"dust"))
	ok(fx.parts.born > born0, "each step on dust kicks up dust (%d)" % (fx.parts.born - born0))
	var m: FxMarks = fx.marks
	var spacing := 0.0
	var last := Vector3.INF
	var n := 0
	for i in m.count:
		if m.alive[i] == 1:
			if last != Vector3.INF:
				spacing += m.pos[i].distance_to(last)
				n += 1
			last = m.pos[i]
	ok(n > 0 and absf(spacing / n - 0.73) < 0.2, "walking step length is about 0.7 m (%.2f)" % (spacing / maxf(n, 1)))

	await fresh()
	lab.go_to(Vector3(31, 0, 4))
	await walk([Vector3(40, 0, 4)])
	ok(fx.marks.alive_count() == 0, "clean boots leave nothing on dry paving")

	await fresh()
	lab.go_to(Vector3(22, 0, 4))
	await walk([Vector3(40, 0, 4)])
	var tr := count(FxMarks.TRACE, &"trace_dirt")
	ok(tr >= 4 and tr <= 8, "mud is carried onto paving for a few steps, then stops (%d)" % tr)

	await fresh()
	lab.go_to(Vector3(-10, 0, 4))
	cap.set_stance(2)
	born0 = fx.parts.born
	await walk([Vector3(-7, 0, 4)])
	ok(count(FxMarks.DRAG) >= 8 and count(FxMarks.BOOT) == 0, "crawling leaves a drag mark, no boot prints (%d drags)" % count(FxMarks.DRAG))
	ok(fx.parts.born == born0, "crawling raises no puffs")

	await fresh()
	lab.go_to(Vector3(5, 0, -4))
	cap.set_stance(1)
	await wait(1.2)
	ok(count(FxMarks.KNEE) == 1, "taking a knee leaves one knee mark")
	cap.set_stance(0)

	# weather and time
	await fresh()
	lab.go_to(Vector3(16, 0, 4))
	await walk([Vector3(24, 0, 4)])
	lab.set_weather("RAIN")
	fx.age_speed = 8.0
	await wait(6.0)
	var w := 0.0
	for i in m.count:
		if m.alive[i] == 1 and FxSurfaces.ORDER[m.surf[i]] == &"mud":
			w = maxf(w, m.water[i])
	ok(w > 0.5, "rain fills the prints in mud with water (%.2f)" % w)
	ok(fx.wet > 0.9 and fx.puddles > 0.2, "rain wets the ground and puddles grow (wet %.2f, puddles %.2f)" % [fx.wet, fx.puddles])
	fx.age_speed = 1.0
	lab.go_to(Vector3(3, 0, -6))
	born0 = fx.parts.born
	cap.feet.boots_wet = 0.0
	await walk([Vector3(6, 0, -6)])
	ok(fx.parts.born - born0 <= 14, "wet dust does not puff (%d grains only)" % (fx.parts.born - born0))
	lab.set_weather("FROST")
	fx.age_speed = 60.0
	await wait(3.0)
	var fz := 0
	for i in m.count:
		if m.alive[i] == 1 and m.frozen[i] == 1:
			fz += 1
	ok(fz > 0 and fx.ice > 0.9, "frost freezes the water in the prints (%d frozen)" % fz)
	await wait(8.0)
	ok(count(FxMarks.DEEP, &"mud") >= 6, "frost holds the mud prints (still %d after 11 game minutes)" % count(FxMarks.DEEP, &"mud"))
	ok(fx.ground_feel(Vector3(21, 0, 4)).x < 0.05, "frozen mud is firm: no sinking in")

	# deep ground: snow to the shin, mud over the ankle
	await fresh()
	lab.go_to(Vector3(-35, 0, 6))
	await wait(1.0)
	var clod0: int = fx.parts.born_by.get(FxParticles.CLOD, 0)
	var t_snow: float = fx.now
	await walk([Vector3(-35, 0, -4)])
	var v_snow: float = 10.0 / (fx.now - t_snow)
	var sink_snow: float = -cap.global_position.y
	var sd_here: float = fx.snow_depth(cap.global_position)
	ok(absf(sink_snow - 0.92 * sd_here) < 0.08, "the walker sinks as deep as the snow lies (%.2f m in %.2f m)" % [sink_snow, sd_here])
	ok(v_snow < 1.25, "knee-deep snow is slow going (%.2f m/s)" % v_snow)
	# along a metre of the walk: the path never stops, and somewhere in it a boot went in deep
	var path_d := 1.0
	var hole_d := 0.0
	for k in 21:
		path_d = minf(path_d, fx.deform.depth_at(Vector3(-35, 0, 0.5 + 0.05 * k)))
		for j in 13:          # the boots land a little to each side of the path's middle
			hole_d = maxf(hole_d, fx.deform.depth_at(Vector3(-35.18 + 0.03 * j, 0, 0.5 + 0.05 * k)))
	ok(path_d > 0.08 and hole_d > 0.3 and fx.snow_holes >= 9 and count(FxMarks.BOOT, &"snow") == 0,
		"deep snow: a ploughed path (%.2f m) with long boot holes (%.2f m deep, %d), no flat prints" % [path_d, hole_d, fx.snow_holes])
	ok(fx.deform.depth_at(Vector3(-35, 0, -5.2)) == 0.0, "no track ahead of where the walker has been")
	ok(fx.parts.born_by.get(FxParticles.CLOD, 0) - clod0 >= 30, "each step kicks out lumps of snow (%d)" % (fx.parts.born_by.get(FxParticles.CLOD, 0) - clod0))
	# ankle-deep snow: short prints, no ploughed path
	await fresh()
	lab.go_to(Vector3(-35, 0, 14))
	await wait(0.5)
	await walk([Vector3(-35, 0, 10.5)])
	var sh_hole := 0.0
	for k in 41:
		for j in 13:
			sh_hole = maxf(sh_hole, fx.deform.depth_at(Vector3(-35.18 + 0.03 * j, 0, 13.0 - 0.05 * k)))
	ok(-cap.global_position.y < 0.08 and sh_hole > 0.03 and sh_hole < 0.08 and fx.snow_holes >= 3,
		"ankle-deep snow: shallow prints (%.2f m), the walker hardly sinks (%.2f m)" % [sh_hole, -cap.global_position.y])
	ok(fx.deform.depth_at(Vector3(-35, 0, 12.0)) < 0.03 or fx.deform.depth_at(Vector3(-35, 0, 11.5)) < 0.03, "ankle-deep snow: no ploughed path between the prints")
	# waist-deep snow: a cleared channel nearly to the bottom, snow heaped beside it, a crawl of a walk
	await fresh()
	lab.go_to(Vector3(-37, 0, -10.5))
	await wait(1.5)
	var t_deep: float = fx.now
	await walk([Vector3(-37, 0, -14.0)])
	var v_deep: float = 3.5 / (fx.now - t_deep)
	ok(-cap.global_position.y > 0.85 and -cap.global_position.y <= 1.0, "the deepest snow comes to his waist and no deeper (%.2f m)" % -cap.global_position.y)
	if cap.sprite:
		ok(cap.sprite.sink < 0.8 and cap.sprite.push > 2.0, "in his tunnel the snow surface never cuts him off like a waterline (hidden %.2f m)" % cap.sprite.sink)
	ok(v_deep < 0.6, "waist-deep snow is a crawl of a walk (%.2f m/s)" % v_deep)
	var ch: float = fx.deform.depth_at(Vector3(-37, 0, -12.5))
	var bm := 0.0
	for j in 20:
		bm = maxf(bm, fx.deform.pile_at(Vector3(-37.3 - 0.03 * j, 0, -12.5)))
	ok(ch > 0.75 and bm > 0.03, "waist deep: a cleared channel (%.2f m) with a berm pushed up beside it (%.2f m)" % [ch, bm])
	# walking in from the salt: the track starts where the snow starts, and crossing paths merge
	await fresh()
	lab.go_to(Vector3(-25, 0, 3))
	await wait(0.5)
	await walk([Vector3(-33, 0, 3), Vector3(-33, 0, 6), Vector3(-31, 0, 6), Vector3(-31, 0, 0)])
	var in_d := 0.0
	for j in 13:
		in_d = maxf(in_d, fx.deform.depth_at(Vector3(-30.5 + 0.05 * j, 0, 2.82 + 0.03 * j)))
	ok(fx.deform.depth_at(Vector3(-27.0, 0, 3)) == 0.0 and in_d > 0.03,
		"coming in from the salt, the track starts at the edge of the snow (%.3f, %.3f)" % [fx.deform.depth_at(Vector3(-27.0, 0, 3)), in_d])
	ok(fx.deform.depth_at(Vector3(-31, 0, 3)) > 0.1 and fx.deform.depth_at(Vector3(-31, 0, 3)) <= 0.45,
		"where the path crosses itself the two tracks merge into one")
	await fresh()
	lab.go_to(Vector3(21, 0, 8))
	await wait(1.0)
	var t_mud: float = fx.now
	await walk([Vector3(21, 0, 0)])
	var v_mud: float = 8.0 / (fx.now - t_mud)
	var sink_mud: float = -cap.global_position.y
	ok(sink_mud > 0.14 and sink_mud < 0.25, "mud: boots sink in over the ankle (%.2f m)" % sink_mud)
	ok(v_mud < 0.95, "mud drags at every step (%.2f m/s)" % v_mud)
	ok(count(FxMarks.DEEP, &"mud") >= 7, "mud: deep boot holes (%d)" % count(FxMarks.DEEP, &"mud"))
	lab.go_to(Vector3(36, 0, 4))
	await wait(1.0)
	ok(absf(cap.global_position.y) < 0.01, "back on paving the walker stands on top again")

	await fresh()
	lab.go_to(Vector3(-12, 0, -4))
	await walk([Vector3(-4, 0, -4)])
	var sand0 := count(FxMarks.SLUMP, &"sand")
	fx.age_speed = 8.0
	await wait(5.0)
	ok(count(FxMarks.SLUMP, &"sand") == sand0, "calm air: sand prints are still there after 40 s (%d)" % sand0)
	lab.set_weather("SANDSTORM")
	born0 = fx.parts.born
	await wait(5.0)
	ok(count(FxMarks.SLUMP, &"sand") == 0, "a sandstorm wipes sand prints within 40 s")
	ok(fx.parts.born > born0, "strong wind lifts gust dust off loose ground")

	await fresh(&"pell")
	lab.go_to(Vector3(3, 0, 4))
	await walk([Vector3(11, 0, 4)])
	var moon0 := count(FxMarks.BOOT, &"regolith")
	fx.age_speed = 60.0
	await wait(10.0)
	ok(moon0 >= 5 and count(FxMarks.BOOT, &"regolith") == moon0, "Pell: prints never fade (%d after 10 game minutes)" % moon0)
	ok(fx.rain == 0.0 and fx.wet == 0.0 and fx.depth_at(Vector3(21, 0, 30)) == 0.0, "Pell: no weather, no water")
	ok(absf(fx.g - 1.6) < 0.01, "Pell gravity 1.6, Tessaly 7.4")

	# from one ground to the next: the boots bring the last one along for a few steps; puffs are painted wisps
	await fresh()
	lab.go_to(Vector3(20, 0, 4))
	await wait(0.5)
	var car0: int = fx.carried_steps
	var wisp0: int = fx.parts.born_by.get(FxParticles.WISP, 0)
	await walk([Vector3(6, 0, 4)])
	ok(fx.carried_steps - car0 >= 2, "off the mud onto dust, the boots leave mud for a few steps (%d)" % (fx.carried_steps - car0))
	ok(fx.parts.born_by.get(FxParticles.WISP, 0) - wisp0 >= 6, "dust steps throw flat painted wisps (%d)" % (fx.parts.born_by.get(FxParticles.WISP, 0) - wisp0))

	# water: the seep pond (the same one as Halden): wade the shelf, swim the deep middle, walk out
	await fresh()
	lab.go_to(Vector3(21, 0, 20))
	var rip0: int = fx.ripples_made
	var wk0: int = fx.wake_points
	born0 = fx.parts.born
	await walk([Vector3(21, 0, 27.4)])
	ok(fx.wake_points - wk0 >= 15 and fx.ripples_made - rip0 <= 6,
		"wading draws a wake along the path (%d points), not a string of rings (%d)" % [fx.wake_points - wk0, fx.ripples_made - rip0])
	ok(fx.parts.born > born0, "walking into the water splashes")
	ok(cap.feet.in_water and fx.depth_at(cap.global_position) > 0.8 and not cap.swimming,
		"the pond's shelf is waist deep and he wades it (%.2f m)" % fx.depth_at(cap.global_position))
	cap.auto_path.append(Vector3(23.5, 0, 27.4))
	await wait(1.0)
	ok(Vector2(cap.velocity.x, cap.velocity.z).length() < 0.7, "waist-deep wading is slow (%.2f m/s)" % Vector2(cap.velocity.x, cap.velocity.z).length())
	await wait(3.0)
	var rip1: int = fx.ripples_made
	await wait(9.0)
	ok(fx.ripples_made - rip1 >= 1 and fx.ripples_made - rip1 <= 5, "standing in water: now and then a small ring (%d in 9 s)" % (fx.ripples_made - rip1))
	await walk([Vector3(21, 0, 30)])
	cap.auto_path.append(Vector3(17, 0, 30))
	var rip2: int = fx.ripples_made
	await wait(3.5)
	var swim_v := Vector2(cap.velocity.x, cap.velocity.z).length()
	ok(cap.swimming and cap.sprite.move == "swim", "in the deep middle he swims (%.2f m deep, move %s)" % [fx.depth_at(cap.global_position), cap.sprite.move])
	ok(swim_v > 0.3 and swim_v <= 0.65 and cap.sprite.sink > 1.15 and cap.sprite.sink < 1.3, "a slow swim (%.2f m/s), only head and shoulders above the water (%.2f m under)" % [swim_v, cap.sprite.sink])
	ok(fx.ripples_made - rip2 >= 1, "each stroke leaves a ring (%d)" % (fx.ripples_made - rip2))
	cap.auto_path.clear()
	await wait(3.0)
	ok(cap.swimming and cap.sprite.move == "tread", "stopped in deep water he treads water (%s)" % cap.sprite.move)
	var dr: WaterDrift = lab.pond.drift
	var near_bits := 0
	var cp := Vector2(cap.global_position.x, cap.global_position.z)
	for b in dr.pos:
		if b.distance_to(cp) < 0.4:
			near_bits += 1
	ok(dr.pushed > 0.3 and near_bits == 0, "floating leaves part round him as he swims (push %.2f, %d still on him)" % [dr.pushed, near_bits])
	ok(cap.sprite.water_sink > 1.0 and cap.sprite.sink < 1.42, "treading: shoulders and head above the water, the rest shows faintly through (%.2f m under)" % cap.sprite.sink)
	# the floating weed mats: pushed aside, turned and squashed as he wades through, then they ease back home
	var best: Dictionary = {}
	var bd := 0.0
	for fl in dr.floaters:
		var hd: float = lab.pond.depth_at(fl["home"].x, fl["home"].y)
		if hd > bd and hd < 1.1:
			bd = hd
			best = fl
	var hm: Vector2 = best["home"]
	lab.go_to(Vector3(hm.x - 1.8, 0, hm.y))
	await wait(0.5)
	await walk([Vector3(hm.x + 1.8, 0, hm.y)])
	var moved: float = best["off"].length()
	ok(moved > 0.15 and absf(best["spin"]) + best["squish"] >= 0.0, "a weed mat he wades through is pushed aside (%.2f m, water %.2f m)" % [moved, bd])
	await wait(15.0)
	ok(best["off"].length() < moved * 0.8, "and drifts back toward where it is rooted (%.2f m -> %.2f m)" % [moved, best["off"].length()])
	await walk([Vector3(27, 0, 21)])
	ok(not cap.swimming and fx.depth_at(cap.global_position) == 0.0 and absf(cap.global_position.y - lab.ground_y(cap.global_position)) < 0.05,
		"he swims to the bank and walks out onto it (y off %.2f)" % (cap.global_position.y - lab.ground_y(cap.global_position)))
	ok(lab.pond.plants_placed >= 40, "reeds, rushes, weed and the rock sill grow round the pond (%d)" % lab.pond.plants_placed)
	await walk([Vector3(34, 0, 12), Vector3(40, 0, 6)])
	ok(count(FxMarks.TRACE, &"trace_wet") >= 4, "wet boots leave dark prints on the paving (%d)" % count(FxMarks.TRACE, &"trace_wet"))
	ok(count(FxMarks.BLOT) >= 3, "a soaked captain drips for a while (%d drips)" % count(FxMarks.BLOT))

	# indoors
	await fresh()
	cap.feet.boots_wet = 1.0
	lab.go_to(Vector3(40, 0, 0))
	await walk([Vector3(50, 0, 0)])
	var inside := 0
	for i in m.count:
		if m.alive[i] == 1 and m.indoor[i] == 1:
			inside += 1
	ok(inside >= 4, "wet boots carry prints indoors (%d inside)" % inside)
	lab.set_weather("RAIN")
	fx.age_speed = 8.0
	await wait(3.0)
	var in_left := 0
	var out_left := 0
	for i in m.count:
		if m.alive[i] == 1 and m.kind[i] == FxMarks.TRACE:
			if m.indoor[i] == 1:
				in_left += 1
			else:
				out_left += 1
	ok(in_left >= 4 and out_left == 0, "rain washes the prints outside, the ones indoors stay (%d in, %d out)" % [in_left, out_left])
	lab.set_weather("FROST")
	fx.age_speed = 1.0
	lab.go_to(Vector3(7, 0, 8))
	born0 = fx.parts.born
	await wait(7.0)
	ok(fx.parts.born - born0 >= 6, "breath fogs in the cold outdoors")
	lab.go_to(Vector3(50, 0, 0))
	await wait(0.5)
	born0 = fx.parts.born
	await wait(7.0)
	ok(fx.parts.born == born0, "no breath fog indoors")

	# ship
	await fresh()
	lab.go_to(Vector3(-6, 0, -60))
	await walk([Vector3(6, 0, -60)])
	var field0 := count(FxMarks.BOOT)
	lab.go_to(Vector3(-30, 0, -36))
	born0 = fx.parts.born
	lab.ship_button()
	var guard := 0
	var wash_max := 0.0
	var leaf0: int = fx.parts.born_by.get(FxParticles.CLOD, 0)
	while lab.ship_state != "landed" and guard < 4000:
		guard += 1
		for ws in fx.wash_slots:
			wash_max = maxf(wash_max, ws.z)
		await process_frame
	ok(lab.ship_state == "landed", "the Brask lands on the field")
	ok(wash_max > 0.5, "the plants feel the blast from the pods (power %.2f)" % wash_max)
	ok(fx.parts.born_by.get(FxParticles.CLOD, 0) - leaf0 > 20, "the blast tears bits off the grass (%d)" % (fx.parts.born_by.get(FxParticles.CLOD, 0) - leaf0))
	ok(field0 >= 8 and count(FxMarks.BOOT) == 0, "the landing blast wipes the footprints under the ship (%d before)" % field0)
	ok(fx.parts.born - born0 > 150, "the blast throws a ring of dust (%d)" % (fx.parts.born - born0))
	var jets: int = fx.parts.born_by.get(FxParticles.JET, 0)
	var billows: int = fx.parts.born_by.get(FxParticles.BILLOW, 0)
	ok(jets > 2 * billows / 3 and billows > 100, "the blast is mostly fast sharp dashes, with clouds behind (%d dashes, %d clouds)" % [jets, billows])
	ok(count(FxMarks.SWEEP) >= 2, "the ground under the pods is swept in streaks (%d)" % count(FxMarks.SWEEP))
	var gear := count(FxMarks.GEAR)
	ok(gear >= 3 and gear <= 20, "the landing gear presses dents into the ground (%d)" % gear)
	var fits := true
	for mi in lab.ship.mesh_instances:
		if mi.is_visible_in_tree():
			var a: AABB = mi.global_transform * mi.get_aabb()
			for c in [a.position, a.end]:
				if Vector2(c.x - lab.FIELD_C.x, c.z - lab.FIELD_C.y).length() > lab.FIELD_R + 0.5:
					fits = false
	ok(fits, "the 58 m Brask fits inside the 66 m landing ring")
	lab.ship_button()
	guard = 0
	while lab.ship_state != "away" and guard < 6000:
		guard += 1
		await process_frame
	ok(lab.ship_state == "away" and count(FxMarks.GEAR) == gear, "after take-off the gear dents stay")
	await wait(2.0)
	ok(fx.wash_slots.all(func(w): return w.z < 0.05), "once the ship is gone the plants settle")

	# the blast acts only where a jet points: level = nothing; slanted = downstream only; people feel it as wind
	await fresh()
	var b0: int = fx.parts.born
	for i in 30:
		fx.wash(Vector3(0, 0, 20), 8.0, 0.5, 1.0 / 30.0, Vector3(1, 0.05, 0))
		await process_frame
	ok(fx.parts.born == b0, "a jet pointing level blows nothing on the ground")
	for i in 30:
		fx.wash(Vector3(0, 0, 20), 8.0, 0.5, 1.0 / 30.0, Vector3(1, -1, 0))
		await process_frame
	var down_w: float = fx.blast_wind(Vector3(5, 0, 20)).length()
	var up_w: float = fx.blast_wind(Vector3(-5, 0, 20)).length()
	ok(fx.parts.born > b0 + 50 and down_w > 3.0 * up_w and down_w > 5.0, "a slanted jet blows downstream (%.1f m/s), hardly upstream (%.1f)" % [down_w, up_w])
	lab.go_to(Vector3(2, 0, 20))
	for i in 45:
		fx.wash(Vector3(0, 0, 20), 8.0, 0.5, 1.0 / 30.0)
		await process_frame
	ok(cap.sprite.weather == &"wind", "standing in the blast, the captain braces as in a gale (%s)" % cap.sprite.weather)
	await wait(2.0)

	# bleeding: a trail of small drops that fade; a headache drains the colour
	await fresh()
	lab.go_to(Vector3(-10, 0, 4))
	cap.set_health(&"bleed")
	var drops0: int = fx.blood_drops
	await walk([Vector3(-2, 0, 4)])
	var drops: int = fx.blood_drops - drops0
	ok(drops >= 4 and drops <= 14, "bleeding leaves a small trail of drops (%d over 8 m)" % drops)
	cap.sprite.coat.bandage(2)
	drops0 = fx.blood_drops
	await walk([Vector3(-8, 0, 4)])
	ok(fx.blood_drops == drops0, "bandaged, he stops dripping")
	var bl := 0
	for i in fx.marks.count:
		if fx.marks.alive[i] == 1 and fx.marks.kind[i] == FxMarks.BLOOD:
			bl += 1
	fx.age_speed = 100.0
	await wait(2.5)
	fx.age_speed = 1.0
	var bl2 := 0
	for i in fx.marks.count:
		if fx.marks.alive[i] == 1 and fx.marks.kind[i] == FxMarks.BLOOD:
			bl2 += 1
	ok(bl >= 4 and bl2 == 0, "the drops fade away in a few minutes (%d, then %d)" % [bl, bl2])
	cap.set_health(&"headache")
	await wait(3.0)
	ok(fx.ache_k > 0.9, "a headache drains the colour and throbs at the edges (%.2f)" % fx.ache_k)
	cap.set_health(&"")

	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
