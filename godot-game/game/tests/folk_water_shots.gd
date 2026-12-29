extends SceneTree
## Halden's townsfolk beside the captain where he struggles: wading, swimming, mud, sandstorm, rain (Grigor 12-29:
## "whatever happens to my character should be able to happen to other NPCs as well"). Prints the move each one plays.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/folk_water_shots.gd -- out=/tmp/fw only=wade
## each: name, options, walk direction (x, z), seconds of walking, moves that may be seen
var SHOTS := [
	["wade", {"at": "1081,169", "zoom": "15", "t": "15"}, Vector2(0.2, 1), 9.0, ["wade", "mud"]],
	["swim", {"at": "-560,215", "zoom": "15", "t": "15"}, Vector2(0, 1), 26.0, ["swim", "tread"]],
	["mud", {"at": "1068,166.6", "zoom": "15", "t": "15"}, Vector2(1, 0.12), 3.0, ["mud"]],
	["storm", {"at": "104,-10", "zoom": "15", "t": "15", "storm": "1", "stormt": "80"}, Vector2(1, 0), 4.0, ["dust_walk", "wind_idle"]],
	["life", {"at": "104,-10", "zoom": "13", "t": "15"}, Vector2(0, 0), 3.0, ["wave", "drink", "carry", "rest"]],
	["hurt", {"at": "104,-10", "zoom": "13", "t": "15"}, Vector2(0, 0), 3.0, ["limp", "down", "talk", "point"]],
	["cold", {"at": "1064,166.6", "zoom": "15", "t": "6.6"}, Vector2(0, 0), 3.0, ["cold_idle"]],
]
const OFF := [Vector2(-1.7, 0.2), Vector2(1.7, -0.3), Vector2(-0.9, -1.9), Vector2(1.0, -2.0)]
var out := "/tmp/fw"
var who := ["nadia", "senna", "juno", "ama"]
var i := 0
var f := 0
var main
var four := []
var fails := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("who="):
			who = Array(a.substr(4).split(","))
		if a.begins_with("only="):
			var keep: PackedStringArray = a.substr(5).split(",")
			SHOTS = SHOTS.filter(func(e): return keep.has(e[0]))
	DirAccess.make_dir_recursive_absolute(out)
	_next()


func _next() -> void:
	if main != null:
		main.queue_free()
	four = []
	if i >= SHOTS.size():
		print("folk water: %d failed" % fails)
		quit(1 if fails else 0)
		return
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o: Dictionary = {"save": "0", "new": "1", "time_run": "0", "hud": "0"}
	o.merge(SHOTS[i][1], true)
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0


func _process(d: float) -> bool:
	f += 1
	if i >= SHOTS.size():
		return true
	var s: Array = SHOTS[i]
	var last := 10 + int(float(s[3]) * 30.0)
	RenderingServer.render_loop_enabled = f < 4 or f > last - 12      # needs --fixed-fps: only the last pictures are drawn
	var dir: Vector2 = (s[2] as Vector2).normalized()
	if f == 6:
		main.folk.set_process(false)
		for k in 4:
			var x: Dictionary = main.folk.folk[k]
			main.folk.wear(x, who[k])
			x.erase("bld")
			x["node"].visible = true
			four.append(x)
	if f == 10 and dir != Vector2.ZERO:
		var cb: Basis = main.rig.camera.global_basis
		main._stick_id = 99
		main._stick = Vector2(dir.dot(Vector2(cb.x.x, cb.x.z).normalized()), dir.dot(Vector2(-cb.z.x, -cb.z.z).normalized())).normalized() * 0.7
	if s[0] == "cold" and f == 20:
		for c in [main.cs] + four.map(func(x): return x["cs"]):
			main.play.surface._new(c)
			main.play.surface.st[c.get_instance_id()]["cold"] = 0.9
	for k in four.size():
		var x: Dictionary = four[k]
		var q := Vector2(main.captain.position.x, main.captain.position.z) + (OFF[k] as Vector2)
		var was: Vector2 = x.get("at", q)
		x["at"] = q
		x["node"].position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
		x["cs"].facing = dir if dir != Vector2.ZERO else Vector2(-1, 1).normalized()
		main.folk._blown(x)
		if s[0] in ["life", "hurt"]:                 # shown on purpose, not by the game's own rules: one move each
			var mv0: String = s[4][k]
			CaptainSprite._folk_moves(x["cs"].get_meta("folk"))
			x["cs"].facing = Vector2(0.75, 1) if k % 2 == 0 else Vector2(1, 0.2)
			x["cs"]._once = ""                         # the fourth was getting down on one knee when the scene began
			x["cs"].play(mv0)
			if mv0 in ["wave", "drink", "talk", "point"]:
				x["cs"]._t = 4.0
			x["cs"].advance(d, 1.0 if mv0 in ["carry", "limp"] else 0.0)
			continue
		x["cs"].drive(d, was.distance_to(q) / maxf(d, 0.001), 0)
	if f == last:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		print("%s: captain %s, video %.0f MB" % [s[0], main.cs._name_of(main.cs.move), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		for k in 4:
			var mv: String = four[k]["cs"]._name_of(four[k]["cs"].move)
			var good: bool = mv.get_slice("/", mv.get_slice_count("/") - 1) in s[4] and mv.begins_with("folk_")
			fails += 0 if good else 1
			print("  ", "PASS " if good else "FAIL ", who[k], " ", mv)
		i += 1
		_next()
	return false
