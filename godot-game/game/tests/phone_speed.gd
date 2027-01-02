extends SceneTree
## Phone speed round (12-29): stands (or drives) at the places Grigor's play notes named and reports what the PICTURE
## costs there, pass by pass, at his phone's own size; saves a still of each so two builds can be compared pixel by pixel.
## xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 786x1504 --path . -s res://tests/phone_speed.gd -- [only=river,wreck,land_snow] [out=/dir] [opts=k:v;k:v]
var main
var spots := {
	"line26": [Vector2(112, 8), "26", "16.5"], "river16": [Vector2(1074, 178), "16", "14.4"], "river49": [Vector2(1081, 156), "49", "9.8"],
	"wreck49": [Vector2(1045, -233), "49", "10.1"], "valley57": [Vector2(1190, -382), "57", "11.8"],
	"halden50": [Vector2(100, -20), "50", "16.5"], "halden33n": [Vector2(75, -26), "33", "21.0"],
	"pad50": [Vector2(-12, 38), "50", "18.8"], "field14": [Vector2(66, -190), "14", "11.0"], "field50": [Vector2(66, -190), "50", "11.0"],
	"mill50": [Vector2(3491, -635), "50", "13.0"], "salt50": [Vector2(-5204, 2104), "50", "13.0"], "road50": [Vector2(-5066, 1662), "50", "13.0"],
	"street50": [Vector2(-3009, 180), "50", "16.5"], "street26": [Vector2(-3009, 180), "26", "16.5"], "street14": [Vector2(-3009, 180), "14", "16.5"], "halden26": [Vector2(100, -20), "26", "16.5"],
	"grass50": [Vector2(34893, 6121), "50", "10.4"], "grass16": [Vector2(34893, 6121), "16", "10.4"], "wood14": [Vector2(-28761, 7739), "14", "8.6"], "south25": [Vector2(75066, -19792), "25", "14.9"],
	"far50": [Vector2(31925, -26027), "50", "16.5"], "forest50": [Vector2(1845, 197), "50", "15.0"]}
var name_ := ""
var want_ := ""
var out := ""
var f := 0
var g: Array = []
var gh: Array = []
var wall: Array = []
var t0 := 0
var o_abl := ""               # abl=noground|nograss|nopieces|noroad|last : what one part of the picture costs

func _initialize():
	var only := "river16"
	var o := {"time_run": "0", "save": "0", "hud": "0", "fps": "0", "readout": "0"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
		if a.begins_with("abl="):
			o_abl = a.substr(4)
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("opts="):
			for kv in a.substr(5).split(";"):
				o[kv.get_slice(":", 0)] = kv.get_slice(":", 1)
	name_ = only
	if only.begins_with("land_"):           # land_snow, land_wetland ... = where "go" sets him down in that land
		o.merge({"go": only.substr(5), "zoom": "33", "t": "10"})
	elif only.begins_with("storm"):                   # the middle of a sandstorm in the red canyon, where Grigor stood on 01-01
		o.merge({"at": "-26300,-34700", "zoom": "40", "t": "14.5", "storm": "1", "stormt": "32" if only == "stormwall" else "90"})
	elif only in ["duskon", "dawnoff"]:                 # Halden while its lamps go on, and while they go out (the lamps' shadow pictures come and go)
		o.merge({"at": "75,-26", "zoom": "33", "t": "14" if only == "duskon" else "21"})
	elif only == "dryship":                            # the same without rain
		o.merge({"at": "60,-10", "zoom": "40", "t": "13", "fly": "1"})
	elif only == "rainship":                           # hovering over Halden in a downpour: the ship is cut out of rain and puddles
		o.merge({"at": "60,-10", "zoom": "40", "t": "13", "fly": "1"})
	elif only == "drive":                              # over the land at 60 m/s while it is set out and its pictures come in
		o.merge({"at": "1300,120", "zoom": "40", "t": "12"})
	elif only in ["vehicles", "vehnight"]:             # one of every kind of vehicle side by side, by day and by night
		o.merge({"at": "300,-40", "zoom": "50", "t": "15" if only == "vehicles" else "21"})
	elif only == "afloat":                             # the rover sailing in the pool west of Halden, with her wake
		o.merge({"at": "-580,262", "zoom": "24", "t": "15", "wx": "0"})
	elif only == "cave":                               # by the rigged pit in Lowhollow, the squad round him, lamps and torches on
		o.merge({"at": "431,-60", "zoom": "18", "t": "14"})
	else:
		var s: Array = spots[only]
		o.merge({"at": "%d,%d" % [s[0].x, s[0].y], "zoom": s[1], "t": s[2]})
	seed(7)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func _process(_d):
	f += 1
	var now := Time.get_ticks_usec()
	var RS := RenderingServer
	if f == 6 and o_abl != "":
		_ablate()
	if name_ == "rainship" and f == 20:
		main.ui_device_press("t_storm")
		main.ui_device_press("t_storm=pour")
	if name_ == "rainship" and f in range(21, 61):
		for i in 30:
			main.storm._process(0.1)             # (two minutes of rain: the land is soaked)
	if name_ == "duskon" and f == 72:
		main.hour = 21.0
	if name_ == "dawnoff" and f == 72:
		main.hour = 14.0
	if name_ == "drive" and f > 20:
		var p: Vector3 = main.captain.position + Vector3(2.0, 0.0, 0.3)
		p.y = main.ground.height_at(p.x, p.z)
		main.captain.position = p
		# and six sets of pictures nobody needed yet, one after another, each put to use as it comes
		var ps = main.pieces
		if want_ == "" and f % 8 == 0 and f < 210:
			for a in ps.mats:
				if ps.lib["atlases"].has(a) and not ps._atlas_on.get(a, false) and ps.art_here(a) and not ResourceLoader.has_cached(ps.lib["atlases"][a]["col"]):
					want_ = a
					ps.ask([ps.lib["atlases"][a]["col"], ps.lib["atlases"][a]["nh"]])
					break
		elif want_ != "" and ps.come([ps.lib["atlases"][want_]["col"], ps.lib["atlases"][want_]["nh"]]):
			ps._need(want_)
			print("CAME ", want_, " at picture ", f)
			want_ = ""
		if f == 225:
			print("READ BESIDE %d pictures, at %s" % [PixelPieces.beside_n, p])
	if name_ in ["vehicles", "vehnight"] and f == 20:
		var i := 0
		for k in VehicleKind.KINDS:
			var v := Truck.new()
			var q := Vector2(300, -40) + Vector2(0.7071, 0.7071) * ((i % 3) - 1.0) * 9.0 + Vector2(-0.7071, 0.7071) * (i / 3 - 1.5) * 13.0
			v.setup(main, k, q, deg_to_rad(-20.0 + i * 23.0), 0)
			main.add_child(v)
			i += 1
	if name_ == "afloat" and f >= 20:
		if f == 20:
			main.rover.position = Vector3(-580.0, main.ground.height_at(-580.0, 262.0), 262.0)
			main.rover.get_in(true)
			main.rover.speed = 3.3
		main._stick_id = 99
		main._stick = Vector2(0.7, 0.7)
	if name_ == "cave" and f == 20:
		_go_under()
	if f == 5:
		Engine.max_fps = 0
		RS.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if f > 130:
		wall.append((now - t0) / 1000.0)
		g.append(RS.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	t0 = now
	# (settling frames are not drawn: scripts and streaming run on; needs --fixed-fps)
	RS.render_loop_enabled = f < 8 or f > 70
	if f == 130 and out != "":
		root.get_texture().get_image().save_png(out.path_join(name_ + ".png"))
	if f >= 230:
		g.sort(); wall.sort()
		print("SPEED %-10s frame %6.1f ms (median), main view gpu %6.1f ms, world %s, draws %d, vmem %d MB, hf %.0f m px %d" % [name_, wall[wall.size() / 2], g[g.size() / 2],
			main.pixel.low_size(), RS.get_rendering_info(RS.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RS.get_rendering_info(RS.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, main.hf.extent, main.hf.px])
		quit(0)
	return false


func _go_under() -> void:
	var cv = main.play.cave
	var lip: Vector2 = cv.pit_lip()
	main.scatter.below = true
	cv.rigged = true
	cv._draw_rope()
	main.captain.position = cv._y(lip)
	var i := 0
	for nm in main.rover.crew:
		var nd = main.rover.crew[nm].get("node")
		if nd != null:
			var q: Vector2 = lip + Vector2(0.9 + 0.8 * i, 1.0 - 0.5 * i)
			nd.global_position = cv._y(q)
			i += 1


func _ablate() -> void:
	match o_abl:
		"noground":
			main.ground.near.visible = false
			main.ground.far.visible = false
		"nograss":
			main.grass.layers = 0
		"nopieces":
			main.pieces.visible = false
		"noroad":
			main.land.roads = null
			for m in main.ground.materials():
				m.set_shader_parameter("road_n", 0)
		"last":
			for m in main.ground.materials():
				m.render_priority = 100
