extends SceneTree
## Tim + Pip's layout check: run the game in one screen state at one phone size, show a caption and a toast,
## then check that no two pieces of the interface overlap and all sit inside the screen.
## Run per size and state (needs a real window, not --headless, so the window can take the phone size):
##   xvfb-run -s "-screen 0 2200x2200x24" godot --rendering-driver opengl3 --resolution 780x1520 --path . \
##       -s res://tests/ui_test.gd -- dpr=2 state=fly [squad=ines,tomas] [card=ines]
## Prints "UI OK <state> <w>x<h>" or one "UI OVERLAP a / b" line per clash.
var main
var f := 0
var state := ""
var fails := 0


func _initialize():
	var dpr := 1.0
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "dpr":
			dpr = float(kv[1])
		if kv.size() == 2 and kv[0] == "state":
			state = kv[1]
	main = load("res://main.tscn").instantiate()
	main.ui_dpr = dpr
	root.add_child(main)


func _process(_d):
	f += 1
	if f == 50:
		main._fit_resolution()
		if state.begins_with("talk"):
			main.people.say(main.people.by_id["odile"], "Tie-down rails are rated nine tonnes a pair. The deck plate dents before they let go.")
		main.ui.toast("They can't get there.")
	if f == 58:
		_check()
		return true
	return false


func _rect(c: Control) -> Rect2:
	if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		return Rect2(c.global_position, Vector2(c.size.x, c.get_combined_minimum_size().y))
	if c is Label:
		return Rect2(c.global_position, Vector2(minf(c.size.x, c.get_combined_minimum_size().x + 2.0), c.get_combined_minimum_size().y))
	return Rect2(c.global_position, c.size.max(c.get_combined_minimum_size()))


func _check() -> void:
	var hud = main.hud
	var vs: Vector2 = hud.get_viewport().get_visible_rect().size
	var parts := {}
	parts["test"] = main.ui._test_btn
	parts["readout"] = hud._read
	parts["hint"] = hud._msg
	parts["toast"] = main.ui._toast
	parts["dial"] = hud._dial
	parts["caption"] = hud._cap_panel
	parts["squad"] = hud._squad
	parts["context"] = hud._ctx
	parts["small1"] = hud._sec[0]
	parts["small2"] = hud._sec[1]
	parts["rocker"] = hud._rock
	parts["card"] = hud._card
	parts["shippanel"] = hud._ship_panel
	parts["mode"] = hud._mode_btn
	parts["cpl"] = hud._cpl_btn
	parts["dir"] = hud._dir_btn
	var shown := {}
	for k in parts:
		var c: Control = parts[k]
		if not c.is_visible_in_tree():
			continue
		if c is Label and (c.text == "" or c.modulate.a < 0.05):
			continue
		if k == "squad" and c.get_child_count() == 0:
			continue
		shown[k] = _rect(c)
	var keys := shown.keys()
	var screen := Rect2(Vector2.ZERO, vs).grow(0.5)
	for i in keys.size():
		var a: Rect2 = shown[keys[i]]
		if not screen.encloses(a):
			print("UI OFFSCREEN %s %s (screen %s)" % [keys[i], a, vs])
			fails += 1
		for j in range(i + 1, keys.size()):
			var b: Rect2 = shown[keys[j]]
			if a.grow(-0.5).intersects(b.grow(-0.5)):
				print("UI OVERLAP %s %s / %s %s" % [keys[i], a, keys[j], b])
				fails += 1
	# thumb sizes (points): context 72, small 54, rocker 58 x 124, faces 44, card chips 44 high
	print(("UI OK " if fails == 0 else "UI FAIL ") + "%s %dx%d shown: %s" % [state, vs.x, vs.y, ", ".join(keys)])
