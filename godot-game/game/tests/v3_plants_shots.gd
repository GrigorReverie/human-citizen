extends SceneTree
## Stills of plants giving way and swaying (12-30, Grigor: "The bushes and stuff don't move much when I walk through ...
## grass to be higher and also move and sway with me walking through and the winds").
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_plants_shots.gd -- out=/tmp/pl only=meadow
## He walks a straight line; a still every `every` frames from frame `from` on, cropped round him.
var SHOTS := {
	"meadow": [{"at": "1912,130", "zoom": "13", "t": "11"}, Vector2(0.6, -0.35)],
	"meadow_far": [{"at": "1912,130", "zoom": "40", "t": "11"}, Vector2(0.6, -0.35)],
	"bank": [{"at": "1040,160", "zoom": "14", "t": "11"}, Vector2(0.6, 0.0)],
	"dry": [{"at": "66,-190", "zoom": "11", "t": "11"}, Vector2(0.6, 0.1)],
	"dry_far": [{"at": "66,-190", "zoom": "40", "t": "11"}, Vector2(0.6, 0.1)],
	# (row: these plants stood in a row along his way)
	"row": [{"at": "150,60", "zoom": "8", "t": "11"}, Vector2(0.8, 0.0), ["dsr_brittle", "nat_saltbush", "sage_bush", "dsr_marigold", "nat_whips", "dry_grass"]],
	"row2": [{"at": "150,60", "zoom": "8", "t": "11"}, Vector2(0.8, 0.0), ["fn_ferns", "berry_bush", "fern", "wd_bramble", "tall_grass_a", "dead_shrub"]],
	"pad": [{"at": "10,30", "zoom": "60", "t": "11"}, Vector2.ZERO],
	"town": [{"at": "80,-20", "zoom": "45", "t": "11"}, Vector2.ZERO],
	"night": [{"at": "66,-190", "zoom": "14", "t": "22"}, Vector2(0.6, 0.1)],
	"drive": [{"at": "66,-190", "rover_at": "66,-194", "drive": "1", "zoom": "18", "t": "11"}, Vector2(0.0, 1.0)],
	"storm": [{"at": "66,-190", "zoom": "16", "t": "11", "storm": "1", "stormt": "60"}, Vector2.ZERO],
}
var out := "/tmp/pl"
var names: Array = ["meadow"]
var from := 40
var n := 4
var every := 8
var stop_at := 9999
var i := 0
var f := 0
var main


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"out": out = kv[1]
			"only": names = Array(kv[1].split(","))
			"from": from = int(kv[1])
			"n": n = int(kv[1])
			"every": every = int(kv[1])
			"stop": stop_at = int(kv[1])
	DirAccess.make_dir_recursive_absolute(out)
	_next()


func _next() -> void:
	if main != null:
		main.queue_free()
		main = null
	if i >= names.size():
		quit()
		return
	seed(5)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o: Dictionary = {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0"}
	o.merge(SHOTS[names[i]][0], true)
	if o.has("storm"):
		o.erase("wx")
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0


func _process(_d) -> bool:
	if main == null:
		return true
	f += 1
	for ui in main.find_children("*", "CanvasLayer", true, false):
		ui.offset = Vector2(5000, 0)
	var k := f - from
	RenderingServer.render_loop_enabled = f < 4 or k > -2 and (k % every == 0 or k % every == every - 1)
	if f == 6 and SHOTS[names[i]].size() > 2:
		main.pieces.begin_chunk("test_row")
		var at := Vector2(main.captain.global_position.x, main.captain.global_position.z)
		for k2 in 12:
			var p: Vector2 = at + Vector2(0.7071, 0.7071) * (1.2 + k2 / 2 * 1.5) + Vector2(0.7071, -0.7071) * (0.45 if k2 % 2 else -0.35)
			main.pieces.add(SHOTS[names[i]][2][k2 / 2], Vector3(p.x, main.ground.height_at(p.x, p.y), p.y))
		main.pieces.end_chunk()
	if f > 8 and f < stop_at and SHOTS[names[i]][1] != Vector2.ZERO:
		main._stick_id = 99
		main._stick = SHOTS[names[i]][1]
	elif f == stop_at:
		main._stick = Vector2.ZERO
	if main.get_script() == null or f > from + n * every + 5:
		print("STOPPED: the game did not start")
		quit(1)
		return true
	if k >= 0 and k % every == 0:
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [out, names[i], k / every])
		if k / every == n - 1:
			print("%s him %s pieces %d" % [names[i], main.captain.global_position.round(), main.pieces.count()])
			if "dbg" in OS.get_cmdline_user_args():
				var g = main.grass
				print(g, g.visible, " ", g.multimesh.visible_instance_count, " tall ", g.tall_at(Vector2(main.captain.global_position.x, main.captain.global_position.z)), " active ", main.plants.active.size())
				for u in ["grid", "show", "reach", "focus", "tuft", "tuft_m", "clear_at", "wind"]:
					print(u, g.mat.get_shader_parameter(u))
			i += 1
			_next()
	return false
