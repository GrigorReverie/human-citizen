extends SceneTree
## Floating icon buttons over usable things (the old game's interaction markers): near the T-20 they float over the
## ramp and the crew door, far away they are gone, a tap opens the action ring with that thing's functions.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/markers_test.gd -- out=/tmp/mk.png
var main
var f := 0
var fails := 0
var out := ""
var ramp0 := 0


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out":
			out = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _process(_d) -> bool:
	f += 1
	match f:
		20:
			ok(main.hud.use_markers._marks.is_empty(), "no markers far from anything (%d)" % main.hud.use_markers._marks.size())
			var t2: T20Ship = main.t20
			var dw: Vector3 = t2.door_world()
			main.captain.global_position = dw + Vector3(0, 0, 1.5)
			ramp0 = t2.ramp_cmd
		30:
			var um: UseMarkers = main.hud.use_markers
			ok(um._marks.has("t20_ramp") and um._marks.has("t20_door"), "ramp and door icons float near the T-20 (%s)" % [um._marks.keys()])
			var specs: Array = main.hud.marker_specs()
			var door_items: Array = []
			for s in specs:
				if s["key"] == "t20_door":
					door_items = s["items"]
			ok(door_items.size() >= 2 and door_items[0][0] == "FLY T-20", "door menu offers FLY T-20 first, then the door (%s)" % [door_items.map(func(x): return x[0])])
			um._tap("t20_ramp")
			ok(main.hud.ring_menu.visible and um._marks["t20_ramp"].lit is bool, "tap opens the ring at the icon")
			main.hud._ring_pick(0)
			ok(main.t20.ramp_cmd != ramp0, "the ring's RAMP item works the ramp")
			if out != "":
				um._tap("t20_door")
		40:
			if out != "":
				root.get_viewport().get_texture().get_image().save_png(out)
			main.hud.close_ring()
			main.captain.global_position = Vector3(-80, 0, 80)
		50:
			ok(main.hud.use_markers._marks.is_empty(), "icons go when he walks away")
			var t2: T20Ship = main.t20
			t2.ramp = 1.0
			t2.ramp_cmd = 1
			main.captain.global_position = t2.spot_world(Vector2(2.0, 0.0)) + Vector3(0, 0.1, 0)
		60:
			var t2: T20Ship = main.t20
			ok(t2.inside, "he is inside the T-20")
			var um: UseMarkers = main.hud.use_markers
			ok(um._marks.has("life_galley") and um._marks.has("life_booth"), "cabin spots float icons (%s)" % [um._marks.keys()])
			var acts: Array = main.hud._actions_now()
			var lab := acts.map(func(a): return a[0])
			ok(not lab.has("EAT") and not lab.has("RAMP DOWN") and not lab.has("RAMP UP") and not lab.has("OPEN DOOR") and not lab.has("CLOSE DOOR"), "no bottom buttons for them (%s)" % [lab])
			ok(main.systems.life.get("_icons") == null, "the yellow spheres are gone")
			var e1 := 1.0 / Glyphs.fit_scale("ramp", 1.0)
			var e2 := 1.0 / Glyphs.fit_scale("door", 1.0)
			ok(absf(Glyphs.fit_scale("ramp", 14.0) * e1 - Glyphs.fit_scale("door", 14.0) * e2) < 0.01, "ramp and door icons fit the same size")
			um._tap("life_galley")
			ok(main.hud.ring_menu.visible and main.hud.ring_labels().has("EAT") and main.hud.ring_labels().has("DRINK"), "tap the galley icon: EAT / DRINK (%s)" % [main.hud.ring_labels()])
			main.hud.close_ring()
			main.captain.global_position = Vector3(-80, 0, 80)
		70:
			ok(main.hud.use_markers._marks.is_empty(), "icons gone again outside")
	if f == 75:
		print("MARKERS TEST: %d failed" % fails)
		quit(1 if fails > 0 else 0)
	return false
