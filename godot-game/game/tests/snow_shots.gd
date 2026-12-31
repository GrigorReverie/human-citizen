extends SceneTree
## Stills of somebody walking through the snow land (12-31): he walks a line for some seconds, then the picture.
## xvfb-run ... godot --path . --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 -s res://tests/snow_shots.gd -- go=39.47,13.47 d=0.9 dir=1,0 s=6 zoom=14 t=10 out=/tmp/s.png
## d = walk where the snow is about so deep; dir = which way (world x, z); s = seconds; with=1: two of the squad behind him
var main
var f := 0
var o := {"save": "0", "time_run": "0", "t": "10", "fly": "0", "wx": "0", "welcome": "0", "s": "5", "zoom": "14", "dir": "1,0"}
var at := Vector3.ZERO
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	var go := 40
	var n := go + int(float(o["s"]) * 30.0)
	RenderingServer.render_loop_enabled = f < 4 or f > n - int(o.get("draw", "10"))      # (needs --fixed-fps)
	var dir := Vector3(float(o["dir"].get_slice(",", 0)), 0, float(o["dir"].get_slice(",", 1))).normalized()
	if f == go:
		seed(int(o.get("seed", "5")))
		var c: Vector3 = main.captain.global_position
		var want := float(o.get("d", "0.5"))
		var best := INF
		for i in 6000:
			var q := c + Vector3(randf_range(-150, 150), 0, randf_range(-150, 150))
			if Vector2(q.x - c.x, q.z - c.z).length() < 40.0:
				continue
			var e := 0.0
			for k in 4:
				e += absf(main.ground.planet.snow_depth(q.x + dir.x * k * 1.2, q.z + dir.z * k * 1.2) - want)
			if e < best and not main._solid(q):
				best = e
				at = q
		at.y = main.ground.height_at(at.x, at.z)
		main.captain.global_position = at
		if o.get("with", "") != "":
			main.play.crew.join_team()
			var i := 0
			for who in main.play.crew.members():
				var nd: Node3D = main.play.crew.members()[who]["node"]
				var q := at - dir * (1.6 + 1.5 * i) + Vector3(dir.z, 0, -dir.x) * (1.5 if i % 2 == 0 else -1.5)
				nd.global_position = Vector3(q.x, main.ground.height_at(q.x, q.z), q.z)
				nd.visible = true
				i += 1
	if f > go and f <= n:                     # with the stick, as he would
		var off: bool = f - go > int(float(o.get("stop", "999")) * 30.0)
		var r: Vector3 = main.rig.camera.global_basis.x
		var u: Vector3 = -main.rig.camera.global_basis.z
		var st := Vector2(dir.dot(Vector3(r.x, 0, r.z).normalized()), dir.dot(Vector3(u.x, 0, u.z).normalized()))
		main._stick_id = 99
		main._stick = Vector2.ZERO if off else st.normalized() * float(o.get("push", "0.8"))
	if f == n:
		root.get_texture().get_image().save_png(o.get("out", "/tmp/s.png"))
		var p: Vector3 = main.captain.global_position
		print("SHOT at ", main.captain.global_position, " ", o.get("out"), " depth ", main.play.surface.snow.depth(p), " pace ", main.play.surface.pace(p), " move ", main.cs.move, " dip ", main.cs.position.y, " air ", main.play.surface._air(), " MB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		quit()
	return false
