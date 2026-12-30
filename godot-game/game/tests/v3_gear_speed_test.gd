extends SceneTree
## Grigor NOTE 12-30 r1798609847216: "When in hover mode, when I lift gears up, I can go much faster. When in flight
## mode, I want flight to switch from directional to native". Hover top speed by her legs; FLIGHT = native sticks.
var main
var f := 0
var fails := 0
var v_down := 0.0
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "time_run": "0", "save": "0", "at": "-6,40", "fly": "1", "falt": "150", "alt": "stick", "move": "stick", "steps": "1"})
	root.add_child(main)
func _process(_d):
	f += 1
	var core = main.core
	if f < 40 or core == null:
		return false
	if f == 40:
		main._gear_up = false
		main.ship.gear = 0.0
		core.directional = true
	var hud = main.hud
	var o := Vector2(hud.vsize().x * 0.25, hud.vsize().y * 0.72)
	if f == 41:
		hud._down(21, o)
	if f > 41 and f < 40 + 30 * 40:
		hud._move(21, o + Vector2(0, -V3Style.pt(70)))
	if f == 40 + 30 * 20:
		v_down = core.ground_speed()
		ok(v_down <= core.P.hover_top * 0.8, "legs down, hover tops out careful (%.0f m/s)" % v_down)
		main.gear_toggle()
	if (f - 40) % 150 == 0:
		print("  t=%d v=%.1f gear=%.2f pos=%s top=%.1f" % [(f - 40) / 30, core.ground_speed(), main.ship.gear, str(core.pos), core.htop()])
	if f == 40 + 30 * 40:
		var v_up: float = core.ground_speed()
		ok(main.ship.gear > 0.99 and v_up > v_down * 1.6, "legs up, she goes much faster (%.0f m/s)" % v_up)
		ok(core.mode == "hover", "folding the legs doesn't change the mode")
		hud._up(21, o)
		main.ui_press("f_mode")
	if f > 40 + 30 * 40 and core.mode == "flight" and not core.locked() and f < 40 + 30 * 70 and not has_meta("fl"):
		set_meta("fl", f)
		ok(not core.directional, "FLIGHT: native sticks (not directional)")
		main.ui_press("f_mode")
	if has_meta("fl") and core.mode == "hover" and not core.locked() and not has_meta("hv"):
		set_meta("hv", f)
		ok(core.directional, "back in HOVER: his directional stick again")
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	if f == 40 + 30 * 110:
		ok(false, "FLIGHT and back (fl %s hv %s, mode %s)" % [str(get_meta("fl", -1)), str(get_meta("hv", -1)), core.mode])
		print("DONE fails=%d" % fails)
		quit(1)
	return false
