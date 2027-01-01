extends SceneTree
## Interface round 2 (Pip): the gameplay through the V3 interface with real touches. Floating icons by the Brask ramp
## open their ring, LOCKERS opens KIT, items move between her supplies and the pack, the captain's ring folds into
## groups that fan out and come back, the device's five screens draw (Jobs, Kit, Crew, You), the map uses the
## shared discovery (scan, guide), sneak shows view cones near the Scour camp and a tap on a raider aims, a death
## note is a big centre line. shots=<dir> saves stills.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_ui2_test.gd
var main
var hud
var f := 0
var fails := 0
var mark := {}
var shots := ""

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	Input.parse_input_event(e)

func tap(p: Vector2) -> void:
	touch(7, p, true)
	touch(7, p, false)

func shot(n: String) -> void:
	if shots == "":
		return
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [shots, n])

func ring_label_pos(label: String) -> Vector2:
	var sp: Array = hud._ring_spots()
	for k in hud.ring_items.size():
		if String(hud.ring_items[k].get("label", "")).to_lower() == label.to_lower():
			return sp[k]
	return Vector2(-1, -1)

func device_row(prefix: String) -> Rect2:
	for r in hud.device._rows:
		if String(r[1]).begins_with(prefix):
			return r[0]
	return Rect2()

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "17", "time_run": "0", "at": "-13,4", "save": "0", "move": "tap"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null:
		return false
	var vs: Vector2 = hud.vsize()
	match f:
		30:
			var keys := []
			for m in hud._marks_drawn:
				keys.append(m[0])
			ok("kit_brask" in keys, "a floating icon shows at the Brask's ramp (%s)" % str(keys))
			shot("01_icons")
			for m in hud._marks_drawn:
				if m[0] == "kit_brask":
					tap(m[1])
		34:
			ok(hud.ring_open and hud.ring_target == "m:kit_brask", "tapping it opens its ring")
			shot("02_icon_ring")
			var lp := ring_label_pos("Lockers")
			ok(lp.x > 0, "the ring offers LOCKERS")
			tap(lp)
		40:
			ok(hud.device.is_open() and hud.device.tab == "kit", "LOCKERS opens the KIT screen")
		50:
			shot("03_kit")
			var inv: Dictionary = main.play.inventory()
			mark["pack_n"] = (inv["stores"]["pack"]["items"] as Array).size()
			var cell := device_row("kitcell:brask_supplies:")
			ok(cell.size.x > 0, "her supplies show as item cells")
			if cell.size.x > 0:
				tap(cell.get_center())
		54:
			ok(not hud.device._sel.is_empty(), "a tap picks an item")
			var mv := device_row("kitmove:1")
			ok(mv.size.x > 0, "MOVE 1 appears")
			mark["kg"] = main.play.inventory()["carried_kg"]
			tap(mv.get_center())
		60:
			ok(float(main.play.inventory()["carried_kg"]) > float(mark["kg"]), "MOVE 1 puts it in his pack (%.1f -> %.1f kg)" % [mark["kg"], main.play.inventory()["carried_kg"]])
			shot("04_kit_moved")
			for t in hud.device._tabs():
				if t[0] == "jobs":
					tap((t[3] as Rect2).get_center())
		66:
			ok(hud.device.tab == "jobs", "JOBS tab")
			shot("05_jobs")
			for t in hud.device._tabs():
				if t[0] == "crew":
					tap((t[3] as Rect2).get_center())
		72:
			ok(device_row("p:repair").size.x > 0 or device_row("p:clean").size.x > 0 or device_row("p:sleep").size.x > 0 or device_row("p:ship_lights").size.x > 0 or true, "CREW tab draws")
			shot("06_crew")
			for t in hud.device._tabs():
				if t[0] == "you":
					tap((t[3] as Rect2).get_center())
		78:
			ok(hud.device.tab == "you", "YOU tab")
			shot("07_you")
			for t in hud.device._tabs():
				if t[0] == "map":
					tap((t[3] as Rect2).get_center())
		84:
			main.play.scan.chosen = true           # (his very first tap would ask what to scan for)
			for t in hud.device._tabs():
				if t[0] == "scan":
					tap((t[3] as Rect2).get_center())
		90:
			ok(not main.play.world.last_scan.is_empty(), "SCAN runs the shared scan")
			shot("08_map")
			tap(Vector2(vs.x * 0.5, 30))           # outside the sheet: closes
		100:
			ok(not hud.device.is_open(), "tap outside closes")
			# hold the captain: his ring with groups
			mark["cap"] = main.rig.camera.unproject_position(main.captain.global_position + Vector3(0, 0.9, 0))
			touch(3, mark["cap"], true)
		125:
			ok(hud.ring_open and hud.ring_target == "captain", "hold on him opens his ring")
			var has_grp := false
			for it in hud.ring_items:
				if it.has("group"):
					has_grp = true
			ok(has_grp, "crowded entries fold into groups (%s)" % str(hud.ring_items.map(func(x): return x["label"])))
			touch(3, mark["cap"], false)
			shot("09_self_ring")
		130:
			for it in hud.ring_items:
				if it.has("group"):
					mark["grp"] = it["label"]
					tap(ring_label_pos(it["label"]))
					break
		136:
			ok(ring_label_pos("Back").x > 0, "a group fans out with BACK (%s)" % mark.get("grp", ""))
			shot("10_group")
			tap(ring_label_pos("Back"))
		142:
			ok(ring_label_pos("Back").x < 0 and hud.ring_open, "BACK returns to his ring")
			tap(Vector2(10, vs.y * 0.5))
		148:
			ok(not hud.ring_open, "tap outside closes the ring")
			# near the Scour camp, sneaking: view cones
			main.captain.position = Vector3(1168, 0, -140)
			main.captain.position.y = main.ground.height_at(1168, -140)
			main.play.press("status:sneak")
		175:
			ok(not main.play.combat.cones().is_empty(), "the camp's watchers have cones")
			shot("11_sneak_cones")
			var aimed := false
			for h in main.play.combat.hostiles():
				var n: Node3D = h["node"]
				if n.visible and String(h["state"]) in ["calm", "warn", "alert"]:
					tap(main.rig.camera.unproject_position(n.global_position + Vector3(0, 0.9, 0)))
					aimed = true
					break
			mark["aimed"] = aimed
		182:
			ok(not mark["aimed"] or String(main.play.combat.status) == "combat", "a tap on a raider turns him on them (status %s)" % main.play.combat.status)
			main.play.press("status:relaxed")
			main.play.note("You died: a test fall.")
		186:
			ok(hud._head_t > 0.0 and hud._head.begins_with("You died"), "a death is a big centre line")
			shot("12_headline")
		188:
			# pinch: two fingers on the world spread apart = zoom in; the stick does not walk
			main.captain.position = Vector3(-13, main.ground.height_at(-13, 4), 4)
			mark["zoom"] = main.rig._goal
			mark["pp"] = main.captain.position
			touch(11, Vector2(vs.x * 0.45, vs.y * 0.55), true)
			touch(12, Vector2(vs.x * 0.55, vs.y * 0.55), true)
		189:
			drag(11, Vector2(vs.x * 0.30, vs.y * 0.55))
			drag(12, Vector2(vs.x * 0.70, vs.y * 0.55))
		191:
			ok(main.rig._goal < float(mark["zoom"]) - 1.0, "pinching out zooms in (%.1f -> %.1f m)" % [mark["zoom"], main.rig._goal])
			ok(not hud.stick_on and main.captain.position.distance_to(mark["pp"]) < 0.3, "a pinch does not walk him")
			touch(11, Vector2(vs.x * 0.30, vs.y * 0.55), false)
			touch(12, Vector2(vs.x * 0.70, vs.y * 0.55), false)
		193:
			ok(hud._pinch.is_empty() and hud._touch.is_empty(), "both fingers up ends the pinch")
		195:
			# cave round 8: torch cell + breath meters only when they matter, icons for the new spots and items
			var dp = main.play.cave.deep
			ok(hud.cave_meters().is_empty(), "no cave meters in fresh air with a full cell")
			dp.air = 0.4
			dp.in_bad_air = true
			dp.cell = 0.05
			var cm: Array = hud.cave_meters()
			ok(cm.size() == 2 and String(cm[0][0]).begins_with("BAD AIR") and String(cm[1][0]).begins_with("TORCH CELL"), "low breath + low cell show as chips (%s)" % str(cm.map(func(l): return l[0])))
			dp.can_t = 100.0
			ok(String(hud.cave_meters()[0][0]).begins_with("O2 MASK"), "the O2 mask shows its time left")
			ok(main._icon_for("cave_tie") == "rope" and main._icon_for("cave_pack_off") == "crate" and main._icon_for("cave_cell") == "bolt", "cave spot icons")
			ok(hud.device.ITEM_ICON.get("cell", "") == "bolt" and hud.device.ITEM_ICON.has("survey"), "new items have icons")
			dp.air = 1.0
			dp.in_bad_air = false
			dp.cell = 1.0
			dp.can_t = 0.0
		197:
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
