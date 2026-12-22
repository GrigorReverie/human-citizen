extends SceneTree
## KIT look A (Grigor 12-22 06:23Z): at a store its inside is on TOP and his pack BELOW; the ME view has him + what he
## wears + carries on the left, stats under, the pack on the right; items move both ways (EQUIP / TO PACK).
## Real spaces, two-space items span two cells; a med kit into a pack with one space free says why.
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
	var pk = kit.store("pack")
	match f:
		30:
			# Grigor 12-22 22:10Z: three steps per suit (helmet / torso + helmet / whole suit)
			var lo = V3Kit.look_of
			ok(lo.call({"top": "cl_top", "legs": "cl_legs"}) == "", "clothes = no suit look")
			ok(lo.call({"top": "cl_top", "legs": "cl_legs", "helmet": "ps_helmet"}) == "suit_helm", "suit helmet over clothes")
			ok(lo.call({"top": "ps_top", "legs": "cl_legs", "gloves": "ps_gloves"}) == "suit_top", "suit torso over cargo pants")
			ok(lo.call({"top": "ps_top", "legs": "ps_legs", "helmet": "ps_helmet"}) == "suit", "whole suit")
			ok(lo.call({"top": "cl_top", "legs": "cl_legs", "armour": "ar_plate"}) == "armour_top", "cuirass = armour torso")
			ok(lo.call({"top": "em_top", "legs": "em_legs"}) == "hazmat" and lo.call({"helmet": "em_helmet"}) == "hazmat_helm", "hazmat steps")
			var rp: Vector3 = kit.ramp()
			main.captain.position = Vector3(rp.x, main.captain.position.y, rp.z)
		40:
			# fill the pack to one space short of full
			pass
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
			ok(oy < py, "the store on top, his pack below")
			var placed: Array = hud.device._grid_place(inv["stores"]["pack"], 6)[0]
			ok(placed.size() == kit.store("pack").cap - 1, "one cell per water bottle (%d)" % placed.size())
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
			hud.device._scroll["kit_bot"] = 0.0
		60:
			ok(kit.store("pack").count("medkit") == 1, "two spaces free: it goes in")
			hud.device._scroll["kit_bot"] = maxf(0.0, float(hud.device._content.get("kit_bot", 0.0)) - (hud.device._fields["kit_bot"] as Rect2).size.y + 8.0)
			snap("fits")
		61:
			# a two-space tile is twice as wide as a one-space one
			var wides: Array = rows_with("kitcell:pack:medkit")
			var ones: Array = rows_with("kitcell:pack:water")
			ok(not wides.is_empty() and not ones.is_empty() and (wides[0][0] as Rect2).size.x > (ones[0][0] as Rect2).size.x * 1.8, "a med kit spans two spaces")
		62:
			# ME: him on the left, the pack on the right
			hud.device._kit_tap("kitsel:me")
		64:
			ok(hud.device._kit_other(main.play.inventory()) == "", "ME chip shows just him")
			ok(rows_with("kitworn:").size() == 4 and rows_with("kitslot:").size() == 4, "4 worn + 4 carry slots (%d, %d)" % [rows_with("kitworn:").size(), rows_with("kitslot:").size()])
			var slot_x: float = (rows_with("kitslot:")[0][0] as Rect2).position.x
			var pack_x: float = (rows_with("kitcell:pack:")[0][0] as Rect2).position.x
			ok(slot_x < pack_x, "him on the left, pack on the right")
			# a lamp: fill the pack to the brim, then put the lamp on his belt: the pack gets its space back
			pass
			pk.items.erase("medkit")
			pk.items["water"] = kit.store("pack").cap - 1
			pk.items["lamp"] = 1
		66:
			var u0: int = int(main.play.inventory()["stores"]["pack"]["used"])
			hud.device._kit_tap("kitcell:pack:lamp")
			hud.device._kit_tap("kitbar:equip")
			var inv2: Dictionary = main.play.inventory()
			ok(String(inv2["on"]["hand"]["id"]) == "lamp", "EQUIP: the lamp goes to his hand")
			ok(int(inv2["stores"]["pack"]["used"]) == u0 - 1, "and frees its pack space (%d -> %d)" % [u0, int(inv2["stores"]["pack"]["used"])])
			ok(kit.pack.count("lamp") == 1, "the game still finds the lamp on him")
			snap("me")
			# the pack is full: TO PACK fails until a space frees
			pk.items["water"] = int(pk.items["water"]) + 1
		68:
			hud.device._kit_tap("kitslot:hand")
			hud.device._kit_tap("kitbar:unequip")
			ok(String(main.play.inventory()["on"]["hand"]["id"]) == "lamp" and hud._toast.find("No room") >= 0, "full pack: it stays on him (%s)" % hud._toast)
			pk.items["water"] = int(pk.items["water"]) - 1
			hud.device._kit_tap("kitslot:hand")
			hud.device._kit_tap("kitcell:pack:water")
			ok(String(main.play.inventory()["on"]["hand"]["id"]) == "", "picked slot + tap the pack = back in the pack")
			# from the store straight onto his sling
			hud.device._kit_tap("kitsel:brask_supplies")
			var sup = kit.store("brask_supplies")
			sup.items["rope"] = maxi(1, sup.count("rope"))
			pk.items["water"] = 2
		70:
			hud.device._kit_tap("kitcell:brask_supplies:rope")
			hud.device._kit_tap("kitslot:sling")
			ok(String(main.play.inventory()["on"]["sling"]["id"]) == "rope", "store -> sling in one go")
			hud.device._kit_tap("kitcell:brask_supplies:wrench")
		71:
			snap("store")
		72:
			# equipped things survive a save and come back
			var d: Dictionary = kit.save_state()
			kit.equip = {}
			kit.load_state(d)
			ok(String(kit.equip.get("sling", "")) == "rope", "equip saved")
			# moving it away from the pack takes it off him
			kit.store("pack").items.erase("rope")
			ok(String(main.play.inventory()["on"]["sling"]["id"]) == "", "gone from the pack = off the sling")
		74:
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
