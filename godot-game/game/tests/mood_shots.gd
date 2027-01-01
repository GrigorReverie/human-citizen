extends SceneTree
## A still of each land without the screen's buttons, to draw moods on (12-31): -- land=snow zoom=26 out=/tmp/m.png [any link option]
var main
var f := 0
var o := {"save": "0", "time_run": "0", "t": "10", "fly": "0", "wx": "0", "welcome": "0", "zoom": "28"}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	if not o.has("go") and o.has("land"):
		var h: Vector2 = Planet.new().heart(o["land"])
		o["go"] = "%f,%f" % [h.x, h.y]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4 or f > 130                      # (needs --fixed-fps)
	if f > 60 and f < 150:
		main._stick_id = 99
		main._stick = Vector2(0.8, -0.1)
	if f == 5 and main.mood != null and o.has("ice"):
		main.mood.frost = float(o["ice"])
	if f == 180:
		for c in root.find_children("*", "CanvasLayer", true, false):
			c.visible = c.get_script() == null or not String(c.get_script().resource_path).contains("hud")
		if main.get("hud") != null and main.hud is CanvasItem:
			main.hud.visible = false
	if f == 215 and o.has("two"):                                  # a second look half a second on, to see what moves
		root.get_texture().get_image().save_png(o["two"])
	if f == (215 if o.has("two") else 200):
		quit()
	if f == 200:
		root.get_texture().get_image().save_png(o["out"])
		print("SHOT ", o.get("land", ""), " frost ", main.mood.frost if main.mood else 0, " heat ", main.mood.heat if main.mood else 0, " ", o.get("go", ""), " ", main.captain.global_position)
	return false
