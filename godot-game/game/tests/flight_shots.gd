extends SceneTree
## Stills of the old game's flight in Godot (round 18), phone sized, with the twin sticks held by fake thumbs:
## xvfb-run godot --rendering-driver opengl3 --resolution 780x1688 --path . -s res://tests/flight_shots.gd -- \
##     shot=hover out=/tmp/a.png dpr=2 safe=59,0,34,0
## (the start options go on the same line: hover = start=air alt=30 x=20 z=40 hdg=130 speed=0,
##  flight = start=air alt=120 x=-60 z=60 hdg=150 speed=70 mode=flight auto=1)
##   shot=hover   Brask at 30 m, move stick pushed ahead: nose dips, pods tip, pad + drift line on the ground
##   shot=flight  Brask at 120 m in FLIGHT, turning left with the nose up: bank, pitch ring, yellow path
##   shot=t20     the T-20 in FLIGHT, banking
##   shot=stand   STAND UP in the air: the decks show at the landing heading
##   shot=sticks  Menu > STICKS (stick feel card)
var main
var f := 0
var out := "/tmp/shot.png"
var opts := {}
var shot := "hover"
var _l := Vector2(-1, -1)
var _r := Vector2(-1, -1)


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	shot = opts.get("shot", shot)
	out = opts.get("out", out)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


## main reads its options from the command line; add the scene's own
func _pass(list: Array) -> void:
	for a in list:
		var kv: PackedStringArray = String(a).split("=", true, 1)
		opts[kv[0]] = kv[1]


## fake thumbs: positions in UI units, sent in window pixels (the stretch transform maps them back)
func _win(p: Vector2) -> Vector2:
	var vs: Vector2 = root.get_viewport().get_visible_rect().size
	return p * Vector2(DisplayServer.window_get_size()) / vs


func _touch(i: int, p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _win(p)
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _win(p)
	Input.parse_input_event(e)


func _process(_d):
	f += 1
	var vs: Vector2 = root.get_viewport().get_visible_rect().size
	var L0 := Vector2(vs.x * 0.24, vs.y * 0.8)
	var R0 := Vector2(vs.x * 0.76, vs.y * 0.74)
	match shot:
		"hover":
			if f == 40:
				_touch(0, L0, true)
			if f > 40:
				var n: Vector2 = main.flight.nose(main.flight.h)
				var v3 := Vector3(n.x, 0, n.y).rotated(Vector3.UP, -main.rig.yaw)
				_drag(0, L0 + Vector2(v3.x, v3.z).normalized() * StickFeel.radius * 0.9)
			if f == 60:
				_touch(1, R0, true)
			if f > 60:
				_drag(1, R0 + Vector2(StickFeel.radius * 0.35, -StickFeel.radius * 0.25))
			if f == 230:
				return _save()
		"stand":     # in the air, then STAND UP: dark, she swings to the landing heading, the decks show
			if f == 60:
				main.hud.press("stand")
			if f > 60 and main.flight.inside >= 1.0 and opts.get("_t", "") == "":
				opts["_t"] = str(f)
			if opts.get("_t", "") != "" and f >= int(opts["_t"]) + 30:
				return _save()
			if f == 900:
				return _save()
		"flight":
			if f == 40:
				_touch(0, L0, true)
				_touch(1, R0, true)
			if f > 40:
				_drag(0, L0 + Vector2(-0.75, 0.6).normalized() * StickFeel.radius)
				_drag(1, R0 + Vector2(0, -StickFeel.radius * 0.5))
			if f == 150:
				return _save()
		"t20":
			if f == 3:
				main.go_to_t20()
				main.hud.press("t20_board")
				main.hud.press("t20_up")
			if f > 3 and f < 200:
				main.hud._btn_up = true
			if f == 200:
				main.hud._btn_up = false
				main.hud.press("mode")
			if f == 330:
				_touch(0, L0, true)
				_touch(1, R0, true)
			if f > 330:
				_drag(0, L0 + Vector2(0.9, 0.35).normalized() * StickFeel.radius)
				_drag(1, R0 + Vector2(0, -StickFeel.radius * 0.7))
			if f == 450:
				return _save()
		"sticks":
			if f == 5:
				main.ui.tab = "STICKS"
				main.ui.show_panel(true)
				main.ui._build_tabs()
				main.ui._rebuild()
			if f == 30 and opts.has("scroll"):
				main.ui._scroll.scroll_vertical = 100000
			if f == 40:
				return _save()
	return false


func _save() -> bool:
	var img = root.get_viewport().get_texture().get_image()
	img.save_png(out)
	var c: FlightCore = main.t20.core if shot == "t20" else main.flight.core
	print("saved %s %s  mode %s alt %.0f speed %.0f pitch %.1f roll %.1f thr %.2f" % [out, img.get_size(), c.mode, c.y - main.ground_height(c.pos.x, c.pos.y), c.speed(), rad_to_deg(c.pitch), rad_to_deg(c.roll), c.thr])
	return true
