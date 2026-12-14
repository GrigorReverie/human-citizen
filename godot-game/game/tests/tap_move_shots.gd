extends SceneTree
## Stills of tap to move (round 1), phone sized, with real touch events:
## xvfb-run godot --rendering-driver opengl3 --resolution 786x1704 -s res://tests/tap_move_shots.gd -- out=/tmp/a.png \
##     dpr=2 safe=59,0,34,0 kind=tap|walk|steer|squad
##   tap    the faint ring the moment after a tap (he starts towards it)
##   walk   1.2 s later: walking his own way, nothing on screen
##   steer  hold + drag: only a small dot where the finger landed
##   room   (round 3) someone standing on his way steps aside as he walks at them (at=frame)
##   squad  three faces selected, a hold-drag on a spot: where each will stand and the way they will face
var main
var f := 0
var out := "/tmp/shot.png"
var opts := {}
var _a := Vector2.ZERO
var _b := Vector2.ZERO


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	out = opts.get("out", out)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func scr(w: Vector2) -> Vector2:
	return main.rig.camera.unproject_position(Vector3(w.x, main.ground_height(w.x, w.y), w.y))


func ev_touch(pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)


func ev_drag(pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = pos
	Input.parse_input_event(e)


func _process(_d) -> bool:
	f += 1
	var kind: String = opts.get("kind", "tap")
	var c: Vector3 = main.captain.global_position
	var cp := Vector2(c.x, c.z)
	if f == 30 and kind == "ringp":
		var who: Person = main.people.by_id["halvar"]
		who.place("world", cp + Vector2(2.2, -1.6))
		who.order = "hold"
		who.dwell = 999.0
	if f == 30 and kind == "ringsq":
		for id in ["rook", "kaia"]:
			var p: Person = main.people.by_id[id]
			p.place("world", cp + Vector2(1.6, 1.2 if id == "rook" else 0.2))
			main.people.join_squad(p)
			p.set_meta("sel", true)
		main.hud.refresh_squad()
	if f == 60 and kind == "ring":
		main.hud.open_ring(scr(cp + Vector2(5.0, -4.0)))
	if f == 60 and kind == "ringp":
		var who2: Person = main.people.by_id["halvar"]
		main.hud.open_ring(main.rig.camera.unproject_position(who2.world_pos() + Vector3(0, 0.9, 0)))
	if f == 60 and kind == "ringsq":
		main.hud.open_ring(scr(cp + Vector2(-4.0, -5.0)))
	if f == 30 and kind == "room":
		# round 3: someone standing on his way steps aside as he walks at them
		var who3: Person = main.people.by_id["juno"]
		who3.place("world", cp + Vector2(3.2, -1.8))
		who3.dwell = 999.0
		who3.chat_with = null
		who3.yaw = 2.2
		main.rig.zoom_by(0.3)
		main.rig.snap()
	if kind == "room" and f > 30:
		main.people.by_id["juno"].dwell = 999.0
	if f == 60 and kind == "room":
		main.captain.go_to("world", cp + Vector2(8.0, -4.5))
	if f == 30 and kind == "squad":
		var i := 0
		for id in ["rook", "kaia", "odile"]:
			var p: Person = main.people.by_id[id]
			p.place("world", cp + Vector2(1.6 + i * 0.9, 1.2 - i * 0.8))
			main.people.join_squad(p)
			p.set_meta("sel", true)
			i += 1
		main.hud.refresh_squad()
	if f == 60 and not kind.begins_with("ring"):
		match kind:
			"tap", "walk":
				var s := scr(cp + Vector2(7.0, -4.0))
				ev_touch(s, true)
				ev_touch(s, false)
			"steer":
				var vs: Vector2 = main.get_viewport().get_visible_rect().size
				_a = vs * Vector2(0.62, 0.66)
				ev_touch(_a, true)
				ev_drag(_a + Vector2(16, -6))
			"squad":
				_a = scr(cp + Vector2(6.0, -5.0))
				_b = scr(cp + Vector2(9.0, -6.5))
				ev_touch(_a, true)
				ev_drag(_a.lerp(_b, 0.5))
	if kind == "steer" and f > 60 and f < 130:
		ev_drag(_a + Vector2(30, -12))
	if kind == "squad" and f > 60:
		ev_drag(_b)
	var at: int = {"tap": 62, "walk": 100, "steer": 110, "squad": 80, "ring": 70, "ringp": 70, "ringsq": 70, "room": int(opts.get("at", "100"))}[kind]
	if f == at:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " ", img.get_size())
		return true
	return false
