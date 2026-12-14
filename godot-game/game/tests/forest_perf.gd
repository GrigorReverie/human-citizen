extends SceneTree
## Forest walk speed probe (copy of flight_perf.gd): go=<spot> walk=1 moves the captain 1.4 m/s up-screen.
## Flight speed probe: one scenario per run, phone-sized window, software GL in the cloud (so ms are slow and only
## the differences count). Prints avg / worst frame ms, script ms, draws, triangles, height-buffer redraws.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 390x844 --fixed-fps 30 --path . -s res://tests/flight_perf.gd -- \
##     case=flight start=air alt=120 x=280 z=-280 hdg=225 speed=110 mode=flight [off=hf,ring,fx,fol,boost,weather]
##     (case only names the run; stand also presses STAND UP)
var main
var f := 0
var case_ := "flight"
var off := []
var opts_zoom := 0.0
var warm := 40
var n := 90
var t_last := 0
var ms := []
var proc := 0.0
var dc := 0.0
var pr := 0.0
var hf_redraws := 0
var mask_valid := 0
var _hf_o := Vector2.INF
var opts := {}


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	case_ = opts.get("case", case_)
	opts_zoom = float(opts.get("zoom", "0"))
	off = Array(opts.get("off", "").split(",", false))
	main = load("res://%s.tscn" % opts.get("scene", "forest")).instantiate()
	root.add_child(main)


func _process(_d):
	if opts.has("night"):
		main.night = 1.0            # moving lamps on (flashlight on foot, landing lights low in the air)
	f += 1
	if f == 3:
		_setup()
	if f < 3:
		return false
	_drive()
	var now := Time.get_ticks_usec()
	if f > warm and f <= warm + n:
		ms.append((now - t_last) / 1000.0)
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if main.hf._mask_wait == 0 or main.hf.get("_mask_ok") == true:
			mask_valid += 1
		if main.hf.origin != _hf_o:
			_hf_o = main.hf.origin
			hf_redraws += 1
	t_last = now
	if f == warm + n:
		ms.sort()
		var avg := 0.0
		for m in ms:
			avg += m
		avg /= ms.size()
		print("RESULT case=%s off=%s  avg %.0f ms  p90 %.0f ms  script %.1f ms  draws %.0f  tris %.0fk  hf-redraws %d/%d frames  zoom %.0f m  mask %d/%d" % [case_, ",".join(off), avg, ms[int(ms.size() * 0.9)], proc / n, dc / n, pr / n / 1000.0, hf_redraws, n, main.rig.camera.size, mask_valid, n])
		return true
	return false


func _setup():
	if main.has_method("go_to"):
		main.go_to(opts.get("go", "forest"))
	if "hf" in off:
		main.hf.set_mode("off")
	if "ring" in off:
		StickFeel.ring = false
	if "fx" in off and main.fx:
		main.fx.process_mode = Node.PROCESS_MODE_DISABLED
		main.fx.visible = false
	if "fol" in off and main.foliage:
		main.foliage.visible = false
		main.foliage.process_mode = Node.PROCESS_MODE_DISABLED
	if opts_zoom > 0.0:
		main.rig._goal = opts_zoom
		main.rig.snap()
	if "ss" in off and main.get("ship_shadow"):
		main.ship_shadow.process_mode = Node.PROCESS_MODE_DISABLED
	if "ship" in off:
		main.ship.visible = false
	if "ui" in off:
		main.hud.visible = false
		if main.has_node("TouchControls"):
			main.get_node("TouchControls").visible = false
	if "weather" in off and main.weather:
		main.weather.process_mode = Node.PROCESS_MODE_DISABLED
	if "watch" in off:
		for w in main.watchers:
			w.process_mode = Node.PROCESS_MODE_DISABLED
	if "people" in off and main.get("people"):
		main.people.process_mode = Node.PROCESS_MODE_DISABLED
	if case_ == "stand":
		main.hud.press("stand")


func _drive():
	if opts.get("walk", "0") == "1" and f > 3:
		var c = main.captain
		c.global_position += Vector3(0.7071, 0, -0.7071) * 1.4 / 30.0
		c.global_position.y = main.place.ground_y(c.global_position)
	if "hfdraw" in off and f == warm - 5:
		main.hf.process_mode = Node.PROCESS_MODE_DISABLED     # height buffer frozen, live shadow march still on
	if "boost" in off:
		main.rig.boost = 1.0
