extends SceneTree
## Items-only inventory: the box on top, you below; taps move items, straps block, spots open their store.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/inventory_test.gd -- shot=/tmp/inv.png
var main
var f := 0
var fails := 0
var shot := ""


func check(n: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + n)


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shot="):
			shot = a.substr(5)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 40:
		_run()
	if f == 49:
		var inv: Inventory = main.inventory
		var r: Rect2 = inv._panel.get_global_rect()
		check("the panel sits on screen", r.size.x > 200 and r.end.x <= root.get_visible_rect().size.x and r.end.y <= root.get_visible_rect().size.y)
	if f == 50:
		if shot != "":
			root.get_viewport().get_texture().get_image().save_png(shot)
		print("INVENTORY TEST: ", fails, " failed")
		quit()
	return false


func _run() -> void:
	var inv: Inventory = main.inventory
	var sy = main.systems
	var st: ShipState = sy.life.state
	var pk: Pack = sy.pack
	check("inventory exists and starts closed", inv != null and not inv.is_open)
	var with_pic := []
	for id in Items.TABLE:
		if Inventory.art_of(id) != null:
			with_pic.append(id)
	check("library pictures load for the items that have one (%d: %s)" % [with_pic.size(), ", ".join(with_pic)], with_pic.size() >= 19 and "medkit" in with_pic and "crate" in with_pic)
	check("rope + wrench have pictures, seal keeps its line icon", Inventory.art_of("rope") != null and Inventory.art_of("wrench") != null and Inventory.art_of("seal") == null)
	# a locker spot opens its store on the inventory
	main.hud.press("life_locker")
	check("the locker spot opens the inventory with the locker on top", inv.is_open and inv.box == st.locker)
	check("the hud treats it as a blocking screen", main.hud.blocks_walk())
	var meds := pk.count("medkit")
	var before := st.locker.count("medkit")
	inv._tap_item(st.locker, "medkit")
	check("first tap only picks the item", st.locker.count("medkit") == before and inv.sel_id == "medkit")
	inv._tap_item(st.locker, "medkit")
	check("second tap moves 1 to the pack", st.locker.count("medkit") == before - 1 and pk.count("medkit") == meds + 1)
	# straps block the hold
	main.hud.press("life_boxes")
	check("the boxes spot opens the hold with straps shown", inv.box == st.hold and inv.box_strap)
	st.hold.strapped = true
	inv._tap_item(st.hold, "crate")
	inv._move(1)
	check("strapped hold gives nothing", st.hold.count("crate") == 2 and inv.msg.contains("straps"))
	st.hold.strapped = false
	pk.set_kind("frame")
	inv._move(1)           # the crate is still picked
	check("released hold gives a crate to a big pack", st.hold.count("crate") == 1 and pk.count("crate") == 1)
	# a full small pack refuses
	pk.set_kind("frame")
	var full := Items.Store.new("Tiny", 1)
	inv.open(full)
	inv.sel_store = pk.store
	inv.sel_id = "crate"
	# the box is "Tiny" (cap 1): a crate (6) does not fit
	inv._move(1)
	check("no room is said plainly", inv.msg.contains("No room") and pk.count("crate") == 1)
	# the bag opens with just the pack
	inv.open(null)
	check("BAG shows only the pack", inv.is_open and inv.box == null)
	inv.close()
	check("close releases the hud", not main.hud.blocks_walk())
	main.hud.press("life_supplies")
	check("supplies spot opens the supplies store", inv.is_open and inv.box == st.supplies)
	inv._tap_item(st.supplies, "meal")

