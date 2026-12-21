extends SceneTree
## KIT split view (Grigor 12-21 23:16Z): ON YOU on top, LOOKING AT below; real spaces, two-space items span two cells;
## a med kit into a pack with one space free says why.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_kit_test.gd [-- shot]
var main
var hud
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/kit_%s.png" % n)

func rows_with(prefix: String) -> Array:
	return hud.device._rows.filter(func(r): return String(r[1]).begins_with(prefix))

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null or main.get("play") == null:
		return false
	var kit = main.play.kit
	match f:
		30:
			var rp: Vector3 = kit.ramp()
			main.captain.position = Vector3(rp.x, main.captain.position.y, rp.z)
		40:
			# fill the pack to one space short of full
			var pk = kit.store("pack")
			for id in pk.items.keys():
				pk.items.erase(id)
			pk.items["water"] = pk.cap - 1
			hud.device.open("kit")
			hud.device.kit_focus = "brask_supplies"
		50:
			var inv: Dictionary = main.play.inventory()
			ok(inv["stores"].size() >= 2, "a store is in reach by the ramp (%s)" % str(inv["stores"].keys()))
			var pack_cells: Array = rows_with("kitcell:pack:")
			var other_cells: Array = hud.device._rows.filter(func(r): return String(r[1]).begins_with("kitcell:") and not String(r[1]).begins_with("kitcell:pack:"))
			ok(not pack_cells.is_empty() and not other_cells.is_empty(), "both fields have items")
			var py: float = (pack_cells[0][0] as Rect2).position.y if not pack_cells.is_empty() else 1e9
			var oy: float = (other_cells[0][0] as Rect2).position.y if not other_cells.is_empty() else -1e9
			ok(py < oy, "ON YOU above, LOOKING AT below")
			ok(pack_cells.size() == kit.store("pack").cap - 1, "one cell per water bottle (%d)" % pack_cells.size())
			snap("split")
			# pick a med kit in the store, send it to the pack: one space free, it takes two
			var st: String = hud.device._kit_other(inv)
			var has_med: bool = kit.store(st).count("medkit") > 0
			if not has_med:
				kit.store(st).items["medkit"] = 1
		52:
			var st2: String = hud.device._kit_other(main.play.inventory())
			hud.device._kit_tap("kitcell:%s:medkit" % st2)
		54:
			snap("nofit")
			hud.device._kit_tap("kitmove:1")
		56:
			ok(hud._toast.find("takes 2 spaces") >= 0, "no room says why: %s" % hud._toast)
			ok(kit.store("pack").count("medkit") == 0, "and it stays where it was")
			kit.store("pack").items["water"] = kit.store("pack").cap - 2
		58:
			hud.device._kit_tap("kitmove:1")
		60:
			ok(kit.store("pack").count("medkit") == 1, "two spaces free: it goes in")
			snap("fits")
		61:
			# a two-space tile is twice as wide as a one-space one
			var wides: Array = rows_with("kitcell:pack:medkit")
			var ones: Array = rows_with("kitcell:pack:water")
			ok(not wides.is_empty() and not ones.is_empty() and (wides[0][0] as Rect2).size.x > (ones[0][0] as Rect2).size.x * 1.8, "a med kit spans two spaces")
		62:
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
