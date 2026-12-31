extends SceneTree
## Stills of the city street and the storeys of its house. xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704
##   --fixed-fps 60 --path . -s res://tests/city_shots.gd -- out=/tmp/cs only=street,bar
const SHOTS := {      # opts, storey, spot (street: x, y; house: x, z)
	"street": [{"zoom": "50"}, "", Vector2(-9.5, 0)], "close": [{"zoom": "24"}, "", Vector2(-12.7, 1.0)], "east": [{"zoom": "34"}, "", Vector2(20, 0)], "west": [{"zoom": "34"}, "", Vector2(-25, 0)],
	"night": [{"zoom": "36", "t": "21.5"}, "", Vector2(-9.5, 0)], "noon": [{"zoom": "36", "t": "12"}, "", Vector2(2, 0)],
	"bar": [{"zoom": "30"}, "0", Vector2(-2.0, 1.4)], "clinic": [{"zoom": "30"}, "1", Vector2(-0.3, 1.0)], "rooms": [{"zoom": "30"}, "2", Vector2(-0.2, -3.4)], "cellar": [{"zoom": "30"}, "c", Vector2(-1.0, 1.2)],
	"in14": [{"zoom": "14"}, "", Vector2(-12.7, 1.0)], "in20": [{"zoom": "20"}, "", Vector2(-12.7, 1.0)], "in14_bar": [{"zoom": "17"}, "0", Vector2(-2.0, 1.4)], "out70": [{"zoom": "70"}, "", Vector2(-9.5, 0)],
	"gap": [{"zoom": "50"}, "", Vector2(24.4, 9.0)], "gap26": [{"zoom": "26"}, "", Vector2(24.4, 9.0)], "gap2": [{"zoom": "34"}, "", Vector2(-7, -18.6)],
	"al_back": [{"zoom": "34"}, "", Vector2(24.5, 17.0)], "al_mid": [{"zoom": "34"}, "", Vector2(1.0, 24.0)], "al_west": [{"zoom": "34"}, "", Vector2(-16.5, 23.0)], "al_south": [{"zoom": "34"}, "", Vector2(1.25, -14.0)], "al_south2": [{"zoom": "34"}, "", Vector2(-15.25, -14.0)], "al_c1": [{"zoom": "15"}, "", Vector2(24.2, 9.0)], "al_c2": [{"zoom": "15"}, "", Vector2(-16.8, 23.0)], "al_c3": [{"zoom": "15"}, "", Vector2(1.0, -14.0)], "al_c4": [{"zoom": "15"}, "", Vector2(1.0, 24.0)], "al_night": [{"zoom": "26", "t": "21.5"}, "", Vector2(24.4, 9.0)], "al_mouth": [{"zoom": "30"}, "", Vector2(24.4, 2.0)],
	"e_e": [{"zoom": "45"}, "", Vector2(61, 3)], "e_w": [{"zoom": "45"}, "", Vector2(-55, 5)], "e_n": [{"zoom": "45"}, "", Vector2(-30, 42)], "e_s": [{"zoom": "45"}, "", Vector2(30, -42)], "p_front": [{"zoom": "36"}, "", Vector2(-16.0, 3.0)], "p_mouth": [{"zoom": "36"}, "", Vector2(24.5, 3.0)], "a_mend": [{"zoom": "28"}, "", Vector2(-33.7, 8.5)], "a_kettle": [{"zoom": "28"}, "", Vector2(-19.2, 9.5)], "a_slit": [{"zoom": "28"}, "", Vector2(-0.8, 9.5)], "a_lane1": [{"zoom": "34"}, "", Vector2(-24, 17.2)], "a_lane2": [{"zoom": "34"}, "", Vector2(8, 17.2)], "a_lane3": [{"zoom": "34"}, "", Vector2(27, 17.2)],
	"a_wash": [{"zoom": "28"}, "", Vector2(-16.9, 24.0)], "a_bridge": [{"zoom": "28"}, "", Vector2(0.6, 24.0)], "a_den": [{"zoom": "28"}, "", Vector2(18.2, 25.0)], "a_back1": [{"zoom": "34"}, "", Vector2(-20, 31.0)], "a_back2": [{"zoom": "34"}, "", Vector2(0, 32.0)], "a_back3": [{"zoom": "34"}, "", Vector2(24, 32.0)],
	"a_n1": [{"zoom": "28"}, "", Vector2(-29.6, 38)], "a_n2": [{"zoom": "28"}, "", Vector2(-9.8, 38.5)], "a_n3": [{"zoom": "28"}, "", Vector2(10.9, 38.5)], "a_n4": [{"zoom": "28"}, "", Vector2(29.2, 39)],
	"a_s1": [{"zoom": "28"}, "", Vector2(-15.6, -13)], "a_s3": [{"zoom": "28"}, "", Vector2(22.4, -13)], "a_sl1": [{"zoom": "34"}, "", Vector2(-24, -19.2)], "a_sl2": [{"zoom": "34"}, "", Vector2(10, -19.4)], "a_sl3": [{"zoom": "34"}, "", Vector2(30, -19.2)],
	"a_t1": [{"zoom": "28"}, "", Vector2(-25.6, -24)], "a_t2": [{"zoom": "28"}, "", Vector2(-9.1, -24)], "a_t3": [{"zoom": "28"}, "", Vector2(10.2, -24)], "a_t4": [{"zoom": "28"}, "", Vector2(31.4, -24)], "a_u1": [{"zoom": "34"}, "", Vector2(-18, -29.2)], "a_u2": [{"zoom": "34"}, "", Vector2(16, -30.6)],
	"a_v1": [{"zoom": "28"}, "", Vector2(-17.2, -34)], "a_v2": [{"zoom": "28"}, "", Vector2(-0.1, -35.5)], "a_v3": [{"zoom": "28"}, "", Vector2(21.2, -35.5)],
	"n_den": [{"zoom": "28", "t": "21.5"}, "", Vector2(18.2, 25.0)], "n_kettle": [{"zoom": "28", "t": "21.5"}, "", Vector2(-19.2, 9.5)], "n_mend": [{"zoom": "28", "t": "21.5"}, "", Vector2(-34.4, 11)], "n_bridge": [{"zoom": "28", "t": "21.5"}, "", Vector2(0.6, 24.0)],
	"phone": [{"zoom": "26", "hud": "1"}, "0", Vector2(-1.0, 1.0)], "phone_street": [{"zoom": "26", "hud": "1"}, "", Vector2(-14, 0)]}
var out := "/tmp/cs"
var names: Array = SHOTS.keys()
var i := 0
var f := 0
var drawn := 200                     # fewer, and the shadow picture is not up to date yet: false dark streets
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
	var o: Dictionary = {"go": "street", "welcome": "0", "hud": "0"}
	o.merge(SHOTS[names[i]][0], true)
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0


func _process(_d) -> bool:
	f += 1
	if main == null or i >= names.size():
		return false
	var s: Array = SHOTS[names[i]]
	if main.get("city") == null:
		print("NO CITY")
		quit(1)
		return true
	var c: CityStreet = main.city
	if f == 5:
		if s[1] == "":
			main.captain.position = c.spot(s[2].x, s[2].y)
		else:
			c.level = s[1]
			main.captain.position = c.hp + Vector3(s[2].x, c.y_at(s[1], s[2].x, s[2].y), s[2].y)
			c._last_y = c.y_at(s[1], s[2].x, s[2].y)
		main.captain.facing = Vector2(0.4, 1)
		main.cs.facing = Vector2(0.4, 1)
	if f == 330 - drawn:
		RenderingServer.render_loop_enabled = true
	if f == 330:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, names[i]])
		print("SHOT ", names[i], " level '", c.level, "' at ", main.captain.position - c.hp, " folk ", main.folk.folk.filter(func(q): return q.has("city")).size(), " vram %.0f MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
		i += 1
		_next()
	return false
