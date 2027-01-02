extends SceneTree
## Stills of the vehicle kit in the game: every kind side by side, more of a kind out of the same parts, and one driven by hand.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 1000x1000 --fixed-fps 30 --path . -s res://tests/vehicle_shots.gd -- save=0 t=15 at=300,-40 zoom=40 what=kinds out=/tmp/veh
##   what = kinds | more | drive (veh=rally, secs=8, way=x,z)
var n := 0
var opt := {}
var list: Array = []
var d: DriveVehicle
var t := 0.0
var shot := 0
var cost := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	change_scene_to_file("res://pixel/pixel_valley.tscn")


func _draw() -> bool:
	if opt.get("sun", "0") == "1":             # with the ground's own baked shadows, as it looks in the game: that needs more drawn pictures
		return opt.get("what", "kinds") != "drive" or n < 60 or (shot + 1) * float(opt.get("secs", "8")) / 4.0 - t < 1.2
	if opt.get("what", "kinds") != "drive":
		return n > 112
	return (shot + 1) * float(opt.get("secs", "8")) / 4.0 - t < 0.25


func _put(m, kind: String, at: Vector2, h: float, look := 0) -> Truck:
	var k := Truck.new()
	k.setup(m, kind, at, h, look)
	m.add_child(k)
	list.append(k)
	return k


func _save(m, what: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("STILL ", what)
		return
	get_root().get_texture().get_image().save_png("%s_%s.png" % [opt.get("out", "/tmp/veh"), what])
	print("SAVED ", what, " ", Engine.get_frames_drawn())


func _process(dt: float) -> bool:
	n += 1
	# drawn only for the last pictures before a still (software drawing is slow): needs --fixed-fps
	RenderingServer.render_loop_enabled = n < 4 or _draw()
	if n < 40:
		return false
	var m = current_scene
	var c := Vector2(m.captain.position.x, m.captain.position.z)
	var rt := Vector2(0.7071, 0.7071)          # right on the screen, and down it
	var dn := Vector2(-0.7071, 0.7071)
	if n == 40:
		if opt.get("nohud", "1") == "1":
			for l in m.find_children("*", "CanvasLayer", true, false):
				if l.layer > 0:
					l.visible = false
		match opt.get("what", "kinds"):
			"kinds":
				var i := 0
				for k in VehicleKind.KINDS:
					var big: bool = VehicleKind.KINDS[k]["frame"] == "truck"
					_put(m, k, c + rt * ((i % 4) - 1.5) * 9.5 + dn * (i / 4 - 1) * 15.0, deg_to_rad(float(opt.get("h", "-20")) + i * 23.0))
					i += 1
			"more":
				for i in 12:
					_put(m, ["rally", "saloon", "estate", "p_crates", "p_wool", "trader"][i % 6], c + rt * ((i % 4) - 1.5) * 9.5 + dn * (i / 4 - 1) * 14.0, deg_to_rad(-20.0 + i * 41.0), i + 1)
			"drive":
				var k := _put(m, opt.get("veh", "rally"), c + Vector2(4, 0), deg_to_rad(float(opt.get("h", "0"))), int(opt.get("look", "0")))
				d = DriveVehicle.new()
				m.add_child(d)
				m.captain.visible = false
	if d == null:
		if n == 120:
			_save(m, opt.get("what", "kinds"))
			quit()
		return false
	if n == 60:
		d.start(m, list[0])
		m.rig.target = d
		d.crashed.connect(func(dv, at): print("CRASH %.1f m/s at %s" % [dv, at]))
	if n > 60:
		t += dt
		var turn: float = float(opt.get("turn", "0.9"))
		var s := Vector2(cos(0.35 - turn * maxf(0.0, t - 2.0)), -sin(0.35 - turn * maxf(0.0, t - 2.0)))
		if opt.has("way"):                       # straight that way (x,z)
			s = Vector2(float(opt["way"].get_slice(",", 0)), float(opt["way"].get_slice(",", 1))).normalized()
		var us := Time.get_ticks_usec()
		d.step(dt, s, t > 4.0 and t < 4.4 and not opt.has("way"))
		cost.append((Time.get_ticks_usec() - us) / 1000.0)
		m.captain.position = d.position
		if int(t * 30.0) % 10 == 0:
			print("%.1f s  at %.1f,%.1f  %.1f m/s  slide %.2f  dig %.2f  stuck %.2f" % [t, d.position.x, d.position.z, d.speed, d.slide, d.body.wheels[2].dig, d.stuck])
		if t > (shot + 1) * float(opt.get("secs", "8")) / 4.0:
			shot += 1
			_save(m, "drive%d" % shot)
			if shot == 4:
				d.stop()
				cost.sort()
				print("a step: %.2f ms in the middle, %.2f at most" % [cost[cost.size() / 2], cost[-1]])
				quit()
	return false
