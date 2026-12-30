extends SceneTree
## Stills of the V3 camps. xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 --fixed-fps 60 --path .
##   -s res://tests/camp_shots.gd -- out=/tmp/cs only=up_a,set_day
## --fixed-fps 60 and render_loop_enabled off while waiting: no GPU here, so only the last frames before a shot are drawn
const SHOTS := {
	"up_a": [{"t": "16.8", "at": "-306,142", "zoom": "26"}, "rover", 900],
	"up_b": [{"t": "15.8", "at": "60,30", "zoom": "26"}, "rover", 1750],
	"set_day": [{"t": "15.8", "at": "60,30", "zoom": "30"}, "rover", 700],
	"nocamp": [{"t": "15.8", "at": "60,30", "zoom": "30"}, "none", 700],
	"set_night": [{"t": "21.6", "at": "60,30", "zoom": "30"}, "rover", 700],
	"foot_up": [{"t": "18.6", "at": "-300,140", "zoom": "15"}, "foot", 560],
	"foot_cook": [{"t": "20.6", "at": "-300,140", "zoom": "19"}, "cook", 1300],
	"hud_station": [{"t": "15.0", "at": "-306,142", "zoom": "17", "hud": "1"}, "station", 700],
	"night_notorch": [{"t": "21.6", "at": "-306,142", "zoom": "24"}, "rover", 700],
	"inside_day": [{"t": "15.5", "at": "-306,142", "zoom": "19"}, "inside", 700],
	"inside_night": [{"t": "23.4", "at": "60,30", "zoom": "19"}, "inside", 1400],
	"life": [{"t": "16.6", "at": "60,30", "zoom": "30"}, "rover", 3400],
	"seat": [{"t": "16.8", "at": "-306,142", "zoom": "26", "hud": "1"}, "seat", 1300],
	"forest": [{"t": "17.8", "at": "1860,215", "zoom": "30"}, "rover", 700],
}
var out := "/tmp/cs"
var names: Array = SHOTS.keys()
var i := 0
var f := 0
var main

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			names = Array(a.substr(5).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	_next()

func _next() -> void:
	if main != null:
		main.queue_free()
	if i >= names.size():
		quit()
		return
	seed(7)
	RenderingServer.render_loop_enabled = false
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o: Dictionary = SHOTS[names[i]][0].duplicate()
	if not o.has("hud"):
		o["hud"] = "0"
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0

func _process(_d) -> bool:
	f += 1
	if main == null or i >= names.size():
		return false
	var s: Array = SHOTS[names[i]]
	var kind: String = s[1]
	var cp = main.play.camp
	if f == 10:
		main.time_run = true
		main.hour = float(s[0]["t"]) - float(s[2]) / 60.0 / 45.0
		var c := Vector2(main.captain.position.x, main.captain.position.z)
		if kind in ["rover", "station", "inside", "seat"]:
			var r = main.rover
			var at: Vector2 = c + Vector2(6, -9)
			r.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
			for n in r.crew:
				r.crew[n]["node"].global_position = main.captain.position + Vector3(randf_range(-4, 4), 0, 2 + randf_range(-2, 2))
			main.torch_off = names[i] == "night_notorch"
			cp.quick = int(s[2]) == 700 or kind == "inside" or names[i] == "life"        # the standing camp: no need to wait for the crew
			if kind == "seat":
				main.captain.position = r.to_global(Vector3(1.0, 0, -3.0))
				r.get_in(true)
				for n in r.crew:
					r.crew[n]["node"].global_position = r.position + Vector3(randf_range(-4, 4), 0, 6)
			r.set_camp(true)
			cp.quick = false
		elif kind != "none":
			main.captain.facing = Vector2(1, -0.4).normalized()
			main.play.press("camp")
	if f == s[2] - 1250 and names[i] == "inside_night":
		for n in cp._seat:
			if cp._seat[n]["do"] != "watch":
				cp._take(n, "cot%d" % cp.COT_OF[n], 300.0)
	if f == s[2] - 320:
		if kind == "cook":
			main.play.kit.pack.add("forage", 3)
			main.play.press("camp_cook")
		if kind == "inside" and cp.big():
			main.captain.position = cp._g_in(cp._tl(-1.2, -0.75))
			main.captain.facing = Vector2(0, -1)
			main.cs.facing = main.captain.facing
		if kind in ["rover", "station"] and cp.fire != Vector2.ZERO:
			var q: Vector2 = cp.fire + cp._scr(Vector2(0.2, -2.6))
			if kind == "station" and cp.has("bank"):
				q = cp.things["bank"]["at"] + cp._scr(Vector2(0, -1.9))
				main.play.cave.deep.cell = 0.3
			if kind == "rover" and cp.big():
				q = cp._tl(-0.6, -5.2)                 # so the whole tent is in the picture
			main.captain.position = main.play.camp._g(q)
			main.captain.facing = cp._scr(Vector2(0, 1))
			main.cs.facing = main.captain.facing
	if f == s[2] - (int(OS.get_environment("DRAWN")) if OS.get_environment("DRAWN") != "" else 60 if kind == "station" else 8):
		RenderingServer.render_loop_enabled = true
	if f == s[2]:
		print("COST draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tex MB ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576)
		root.get_texture().get_image().save_png(out + "/" + names[i] + ".png")
		print("SHOT ", names[i], " phase ", cp.phase, " big ", cp.big(), " rise ", cp._thi - cp._tlo, " ", cp._seat.keys().map(func(n): return n + ":" + str(cp._seat[n]["do"])), " rover fits ", cp.things.size())
		i += 1
		_next()
	return false
