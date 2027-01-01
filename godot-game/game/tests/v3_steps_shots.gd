extends SceneTree
## Stills of walking on each kind of ground (01-01): he walks a line, and the picture shows his prints and the dust he kicks up.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_steps_shots.gd -- out=/tmp/st only=ash,salt [push=1 to run] [zoom=10]
## each: name, options (go = a land), what the ground must be (GroundKind), or null, which way
var SHOTS := [
	["ash", {"go": "lava", "t": "15"}, 3], ["salt", {"go": "salt", "t": "15"}, 2], ["dunes", {"go": "dunes", "t": "15"}, 0], ["canyon", {"go": "canyon", "t": "15"}, 9],
	["grass", {"go": "grass", "t": "13"}, 5], ["high", {"go": "high", "t": "13"}, 5], ["forest", {"go": "forest", "t": "13"}, 4], ["jungle", {"go": "jungle", "t": "13"}, 4],
	["wetland", {"go": "wetland", "t": "13"}, 6], ["snow", {"go": "snow", "t": "12"}, 7],
	["halden", {"at": "-80,56", "t": "15"}, -1], ["town", {"at": "62,-15", "t": "15"}, -1], ["rock", {"at": "-23,341", "t": "15"}, -1], ["pad", {"at": "37,17", "t": "15", "dir": "-1,0"}, -1],
	["meadow", {"at": "1880,137", "t": "13"}, -1],
	["home_forest", {"at": "1355,319", "t": "13"}, -1],
	["mud", {"at": "1066,166.6", "t": "15"}, -1],
	["night_ash", {"go": "lava", "t": "22"}, 3],
]
var out := "/tmp/st"
var main
var given := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		given[kv[0]] = kv[1]
	out = given.get("out", out)
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _wait(n: int, draw := 0) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - draw
		await process_frame


func _run() -> void:
	for s in SHOTS:
		if given.has("only") and not String(given["only"]).split(",").has(s[0]):
			continue
		var o := {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0", "zoom": "11", "fly": "0", "welcome": "0", "traffic": "0"}
		o.merge(s[1], true)
		for k in given:
			if not k in ["out", "only", "push", "sec", "tag"]:
				o[k] = given[k]
		main = load("res://pixel/pixel_valley.tscn").instantiate()
		main.set_meta("opts", o)
		root.add_child(main)
		await _wait(40, 2)
		var dir := Vector3(1, 0, 0.25)
		if o.has("dir"):
			dir = Vector3(float(o["dir"].get_slice(",", 0)), 0, float(o["dir"].get_slice(",", 1)))
		dir = dir.normalized()
		if int(s[2]) >= 0:
			_find(int(s[2]), dir)
		if given.has("put"):                     # just there (x,z): to stand on the same spot as another version
			var q := Vector2(float(given["put"].get_slice(",", 0)), float(given["put"].get_slice(",", 1)))
			main.captain.global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
		var sec := float(given.get("sec", "4.5"))
		var n := int(sec * 30.0)
		for i in n:
			RenderingServer.render_loop_enabled = i < 2 or i >= n - 70
			for ui in main.find_children("*", "CanvasLayer", true, false):
				ui.offset = Vector2(5000, 0)
			var r: Vector3 = main.rig.camera.global_basis.x
			var u: Vector3 = -main.rig.camera.global_basis.z
			main._stick_id = 99
			main._stick = Vector2(dir.dot(Vector3(r.x, 0, r.z).normalized()), dir.dot(Vector3(u.x, 0, u.z).normalized())).normalized() * float(given.get("push", "0.7"))
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out, s[0], given.get("tag", "")])
		var p: Vector3 = main.captain.global_position
		print("SHOT ", s[0], " at ", p.round(), " move ", main.cs.move, " dip ", snappedf(main.cs.position.y, 0.001), " thrown ", main.footfall.thrown if main.get("footfall") != null else "", " boots ", main.footfall.boots.get("him") if main.get("footfall") != null else "")
		main.queue_free()
		await process_frame
	quit()


func _find(kind: int, dir: Vector3) -> void:
	var c: Vector3 = main.captain.global_position
	var book = load("res://pixel/library/ground_kind.gd") if ResourceLoader.exists("res://pixel/library/ground_kind.gd") else null
	if book == null:
		if given.has("put_" + str(kind)):
			c = Vector3.ZERO
		return
	seed(5)
	var best := -1.0
	var at := c
	for i in 500:
		var q := c + Vector3(randf_range(-160, 160), 0, randf_range(-160, 160))
		if Vector2(q.x - c.x, q.z - c.z).length() < 30.0 or main._solid(q):
			continue
		var v := 0.0
		for k in 5:
			var e: Vector3 = q + dir * k * 1.7
			var g: Dictionary = book.at(main, e.x, e.z)
			v += (1.0 if g.kind == kind else 0.0) + 0.3 * float(g.get(book.NAMES[kind], 0.0)) - (2.0 if main._solid(e) or g.wet > 0.0 else 0.0) - absf(main.ground.height_at(e.x + 1.0, e.z) - main.ground.height_at(e.x, e.z))
		if v > best:
			best = v
			at = q
	print("found ", kind, " score ", snappedf(best, 0.01), " at ", at)
	at.y = main.ground.height_at(at.x, at.z)
	main.captain.global_position = at
