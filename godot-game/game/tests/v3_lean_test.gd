extends SceneTree
## Her LEAN shows (Grigor 12-25 23:40Z, what he misses from V1's flying: "The 3D and the inertia the most"):
## hover push = nose down, let go = nose up while she brakes, a FLIGHT turn = the bank (left and right), level again
## after. The lean pictures come from their own atlas (tools/bake_ship_turns.gd set=lean). Link lean=0 = level only.
## xvfb-run ... -s res://tests/v3_lean_test.gd [-- shot]   (-- lean=0 checks the switch)
var main
var f := 0
var fails := 0
var seen := {}
var shots := OS.get_cmdline_user_args().has("shot")
var off := OS.get_cmdline_user_args().has("lean=0")
var phase := ""
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"save": "0", "time_run": "0", "t": "11", "fly": "1", "falt": "60", "move": "stick", "dir": "0", "ship_at": "0,-350", "at": "0,-350"}   # room for her turn before the valley's edge
	if off:
		o["lean"] = "0"
	main.set_meta("opts", o)
	root.add_child(main)
func snap(n: String) -> void:
	if shots:
		root.get_texture().get_image().save_png("/tmp/lean_%s.png" % n)
		var sp2: Vector2 = main.rig.camera.unproject_position(main.ship.global_position)
		print("SHIP %s %d %d" % [n, sp2.x, sp2.y])
func _process(_d) -> bool:
	f += 1
	if f < 60 or main.core == null:
		return false
	var core = main.core
	var sp = main.ship
	var t := f - 60
	main._stick_id = 99
	if t < 90:
		phase = "push"
		main._stick = Vector2(0, 1)
	elif t < 210:
		phase = "brake"
		main._stick = Vector2(0, -1)     # pull straight back from her nose: the brakes
	elif t == 210:
		main._stick = Vector2.ZERO
		core.toggle_mode(main.flight.alt)
	elif t < 510:
		phase = "fly"
		main._stick = Vector2.ZERO
		if core.ho == "" and core.mode == "flight":
			core.thr = 0.7
	elif t < 620:
		phase = "right"
		main._stick = Vector2(1, 0)
	elif t < 720:
		phase = "level"
		main._stick = Vector2.ZERO
	elif t < 830:
		phase = "left"
		main._stick = Vector2(-1, 0)
	if sp.lean != "":
		var k: String = phase + ":" + sp.lean + (":flip" if sp.frame.ends_with("flip") else "")
		if not seen.has(k):
			seen[k] = true
			print("  %s  frame %s  pitch %.2f roll %.2f" % [k, sp.frame, core.pitch, core.roll])
			snap(k.replace(":", "_"))
	if t % 30 == 0:
		print("  t%d %s p %.2f r %.2f att %s spd %.0f mode %s at %s" % [t, phase, core.pitch, core.roll, sp._attitude(), core.speed(), core.mode, core.pos.round()])
	if t == 70 and shots:
		snap("push_t70")
	if t == 580 and shots:
		snap("right_t520")
	if t == 710:
		ok(off or sp.lean != "bank", "wings level again after the turn (%s)" % sp.frame)
	if t == 840:
		var keys := " ".join(seen.keys())
		if off:
			ok(seen.is_empty(), "lean=0: she never leans")
		else:
			ok(keys.contains("push:nd"), "pushing off in hover: nose down")
			ok(keys.contains("brake:nu"), "pulling back: nose up while she brakes")
			ok(keys.contains("right:bank"), "a FLIGHT turn: she banks")
			ok(keys.contains("left:bank"), "the other way: she banks the other side")
			ok(main.ship._lcol != null, "lean atlas loaded in the air")
		print("RESULT %s" % ("ALL PASS" if fails == 0 else "%d FAIL" % fails))
		quit(fails)
	return false
