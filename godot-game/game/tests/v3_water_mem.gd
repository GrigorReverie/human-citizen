extends SceneTree
## Phone memory with the whole squad swimming in the pool (all the water sheets in use at once), then 25 s on dry land.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_water_mem.gd
var main
var f := 0
var top := 0.0


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "at": "-560,215", "zoom": "22", "t": "15", "wx": "0"})
	root.add_child(main)


func _put(p: Vector2) -> void:
	main.captain.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
	var k := 0
	for n in main.play.crew.members():
		main.play.crew.orders[n] = "follow"
		var c: Dictionary = main.play.crew.members()[n]
		c["state"] = "order"
		c["node"].visible = true
		var q := p + Vector2(1.6 * (k - 2), -2.2)
		c["node"].global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
		k += 1


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4 or f % 30 >= 28      # two drawn frames a second are enough here
	if f == 6:
		_put(Vector2(-560, 215))
	if f == 10:
		var cb: Basis = main.rig.camera.global_basis
		main._stick_id = 99
		main._stick = Vector2(Vector2(cb.x.x, cb.x.z).normalized().y, Vector2(-cb.z.x, -cb.z.z).normalized().y).normalized() * 0.7
	if f == 26 * 30:
		main._stick_id = -1
		main._stick = Vector2.ZERO
	if f == 32 * 30:
		_put(Vector2(-560, 180))
	if f % 60 == 0:
		var v := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
		top = maxf(top, v)
		var sw := 0
		for n in main.play.crew.members():
			var c: Dictionary = main.play.crew.members()[n]
			sw += 1 if main.play.surface.of(c["cs"])["swim"] else 0
		print("MEM %d s  video %.0f MB  memory %.0f MB  captain swims %s, squad swimming %d" % [f / 30, v,
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, main.play.surface.of(main.cs)["swim"], sw])
	if f == 58 * 30:
		print("MEM top video %.0f MB, top memory %.0f MB" % [top, Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0])
		quit()
	return false
