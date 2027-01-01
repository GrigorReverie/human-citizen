extends SceneTree
## The air of each land (12-31, LandMoods + V3Mood): every land has its own, it passes slowly from one to the next, frost
## comes with cold and goes under a roof, the ground swims only when it is hot, dry and day, and high up it is all gone.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_mood_test.gd
var main
var f := 0
var fails := 0
var md
var was := {}


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "10", "fly": "0", "wx": "0", "welcome": "0", "go": "39.47,13.47"})
	root.add_child(main)


func _run(s: float) -> void:
	for i in int(s * 20.0):
		md._process(0.05)


func _air(c: float) -> void:                # the air at a set temperature, whatever the land
	main.play.surface._land_t += c - main.play.surface._air()


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4
	if f < 40:
		return false
	md = main.mood
	md.set_process(false)
	main.play.surface.set_process(false)
	for l in PlanetRecipe.LANDS:
		ok(LandMoods.OF.has(l["id"]), "the %s has its own air" % l["name"])
	var m := LandMoods.mix({"snow": 1.0, "lava": 1.0})
	ok(absf(float(m["blown"]) - 0.5 * float(LandMoods.OF["snow"]["blown"])) < 0.001, "between two lands the air is half of each")
	ok(LandMoods.mix({}) == LandMoods.PLAIN, "no land: plain air")
	ok(md.lands(main.captain.global_position).has("snow"), "he stands in the snow land")
	ok(md.lands(Vector3(0, 0, 45)).get("home", 0.0) > 0.0 and md.lands(Vector3(0, 0, 45)).size() == 1, "Halden's air is home's")
	_run(30.0)
	ok(md.frost > 0.6, "frost at the edges in the cold (%.2f)" % md.frost)
	ok(md.heat == 0.0, "nothing swims in the cold")
	ok(md.tint("sky").b > 1.04 and md.tint("sky").r < 0.94, "the snow's light is blue")
	was = md.now.duplicate()
	md._only = "lava"
	md._t = 0.0
	md._process(0.05)
	ok((md.now["haze"] as Vector3).distance_to(was["haze"]) < 0.05, "it does not jump into another land's air")
	_air(38.0)
	_run(20.0)
	ok((md.now["haze"] as Vector3).distance_to(LandMoods.OF["lava"]["haze"]) < 0.02, "but it gets there")
	ok(md.frost == 0.0, "the frost has thawed")
	ok(md.heat == 0.0, "the lava land's ground does not swim: its heat is the lava's own")
	md._only = "wetland"
	_run(20.0)
	ok(md._sheet.visible and float((md._sm.get_shader_parameter("lies") as Vector2).x) > 0.2, "mist lies on the wetland's ground")
	md._only = "desert"
	_run(20.0)
	ok(md.heat > 0.9, "hot dry ground swims (%.2f)" % md.heat)
	ok(float((main.ground.mat.get_shader_parameter("heat") as Vector4).x) > 0.5, "and the ground knows")
	main.night = 1.0
	_run(1.0)
	ok(md.heat == 0.0 and float((main.ground.mat.get_shader_parameter("heat") as Vector4).x) == 0.0, "not at night")
	main.night = 0.0
	main.rig.camera.size = 700.0
	_run(1.0)
	ok(md.tint("sun") == Color.WHITE and not md._q.visible and not md._sheet.visible, "from high up it is all gone")
	main.rig.camera.size = 40.0
	md._only = "snow"
	_air(-20.0)
	_run(30.0)
	ok(md.frost > 0.99 and md._q.visible, "deep cold: all the ice there is")
	main.captain.global_position = main._ship_at + Vector3(0, 1.0, 0)
	var roof: bool = main.storm.rain_node.roofed(main.captain.global_position)
	_run(7.0)
	ok(roof and md.frost == 0.0 and md.open == 0.0, "aboard it thaws and the air is clear")
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
	return true
