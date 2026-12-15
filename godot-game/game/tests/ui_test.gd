extends SceneTree
## Tim + Pip's layout check: run the game in one screen state at one phone size, show a caption and a toast,
## then check that no two pieces of the interface overlap and all sit inside the screen.
## Run per size and state (needs a real window, not --headless, so the window can take the phone size):
##   xvfb-run -s "-screen 0 2200x2200x24" godot --rendering-driver opengl3 --resolution 780x1520 --path . \
##       -s res://tests/ui_test.gd -- dpr=2 state=fly [squad=ines,tomas] [card=ines (opens that person's ring)]
## Prints "UI OK <state> <w>x<h>" or one "UI OVERLAP a / b" line per clash.
## mobiGlas round 1: scene=halden (the shipped scene) and the new pieces: character icon, radio pill, Tactical
## button, swipe grip, speech bubbles (each must stay off every other piece and off the captain); bubble=1 puts a pad
## hand beside the captain and has her talk, radio=1 has Ines call; mg=APP opens the device and checks its frame
## (inside the screen and the safe area, rail icons at least 32 pt, nothing of the app outside the frame).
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
	var scene := "res://main.tscn"
	for a in OS.get_cmdline_user_args():
		if a == "scene=halden":
			scene = "res://halden.tscn"
	main = load(scene).instantiate()
	main.ui_dpr = dpr
	root.add_child(main)


func _process(_d):
	f += 1
	if f == 50:
		main._fit_resolution()
		if state.begins_with("talk"):
			main.people.say(main.people.by_id["odile"], "Tie-down rails are rated nine tonnes a pair. The deck plate dents before they let go.")
		main.ui.toast("They can't get there.")
		if "bubble=1" in OS.get_cmdline_user_args():
			var w: Person = main.people.by_id["wenna"]
			var c: Vector3 = main.captain.global_position
			w.place("world", Vector2(c.x + 1.6, c.z - 1.0))
			w.order = "hold"
			w.dwell = 999.0
	if f == 54:
		if "bubble=1" in OS.get_cmdline_user_args():
			main.people.say(main.people.by_id["wenna"], "Pump's dry again. Want me to look at it before the dust comes in?")
		if "radio=1" in OS.get_cmdline_user_args():
			main.people.say(main.people.by_id["ines"], "Captain, the hold is secure and the ramp is clear. Standing by.")
	if f == 66:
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
	parts["shippanel"] = hud._ship_panel
	parts["mode"] = hud._mode_btn
	parts["cpl"] = hud._cpl_btn
	parts["dir"] = hud._dir_btn
	parts["charicon"] = hud._char
	parts["radio"] = hud.speech.pill
	parts["tacbtn"] = hud._tac_btn
	parts["grip"] = hud._grip
	parts["switch"] = hud._switch
	if hud.ring_menu.visible:
		var ri := 0
		for rb in hud.ring_menu.buttons:
			parts["ring%d" % ri] = rb
			ri += 1
	var bi := 0
	for b in hud.speech.visible_bubbles():
		parts["bubble%d" % bi] = b
		bi += 1
	if main.get("mobiglas") and main.mobiglas.is_open:
		_check_device()
		return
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
			if String(keys[i]).begins_with("ring") and String(keys[j]).begins_with("ring"):
				# the ring's buttons are round: neighbours on a diagonal only clash if the circles touch
				if a.get_center().distance_to(b.get_center()) < a.size.x - 1.0:
					print("UI OVERLAP %s %s / %s %s" % [keys[i], a, keys[j], b])
					fails += 1
				continue
			if a.grow(-0.5).intersects(b.grow(-0.5)):
				print("UI OVERLAP %s %s / %s %s" % [keys[i], a, keys[j], b])
				fails += 1
	# bubbles never cover the captain
	var cr: Rect2 = hud.captain_rect()
	for k in shown:
		if k.begins_with("bubble") and cr.size.x > 0.0 and shown[k].intersects(cr):
			print("UI OVERLAP %s %s / captain %s" % [k, shown[k], cr])
			fails += 1
	# thumb sizes (points): context 72, small 54, rocker 58 x 124, faces 44, card chips 44 high
	print(("UI OK " if fails == 0 else "UI FAIL ") + "%s %dx%d shown: %s" % [state, vs.x, vs.y, ", ".join(keys)])


## the open device: frame inside the screen and clear of the phone's own edges; rail icons big enough; the app inside
func _check_device() -> void:
	var mg = main.mobiglas
	var vs: Vector2 = mg.get_viewport().get_visible_rect().size
	var sa: Vector4 = main.safe
	var fr: Rect2 = mg.frame_rect
	var safe := Rect2(sa.w, sa.x, vs.x - sa.w - sa.y, vs.y - sa.x)
	if not safe.grow(0.5).encloses(fr):
		print("UI OFFSCREEN device frame %s (safe %s)" % [fr, safe])
		fails += 1
	for ri in mg.rail:
		if ri.dia < 31.9:
			print("UI SMALL rail icon %s %.1f pt" % [ri.app, ri.dia])
			fails += 1
	var inner := Rect2(mg.frame.global_position, mg.frame.size).grow(0.5)
	for c in [mg.title, mg.close_btn, mg.content]:
		var r := Rect2(c.global_position, c.size)
		if not inner.encloses(r):
			print("UI OFFSCREEN device part %s %s (frame %s)" % [c.name, r, inner])
			fails += 1
	if mg.title.get_global_rect().intersects(mg.close_btn.get_global_rect()):
		print("UI OVERLAP device title / close")
		fails += 1
	var app = mg.apps.get(mg.current)
	var tiny := 0
	for n in _all(app):
		if n is MgStyle.Chip and n.is_visible_in_tree() and not n.quiet and n.size.y < 37.5:
			tiny += 1
	if tiny > 0:
		print("UI SMALL %d chips under 38 pt" % tiny)
		fails += 1
	print(("UI OK " if fails == 0 else "UI FAIL ") + "%s %dx%d device %s frame %s" % [state, vs.x, vs.y, mg.current, fr])


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out
