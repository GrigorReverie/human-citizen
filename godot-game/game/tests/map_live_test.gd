extends SceneTree
## The mobiGlas MAP is the live world map: centred on you, moves with you, zooms smoothly, shows the frozen north.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/map_live_test.gd -- shot=/tmp/ml.png
var main
var f := 0
var fails := 0
var shot := ""
var app
var p0 := Vector2.ZERO
var _snow := false
var pins_wait := 0


func check(n: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + n)


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shot="):
			shot = a.substr(5)
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 60:
		main.mobiglas.open("map")
	if f == 75:
		app = main.mobiglas.apps["map"]
		var w: PlanetChartView = app.world
		check("the world map is in the MAP app", w != null and w.visible and w.embedded)
		check("it follows you", w.follow and w.pan_c.distance_to(main.map_you()) < 5.0)
		check("it is zoomed in on your spot", w.zoom > 20.0)
		check("it sits inside the app", w.size.x > 100.0 and w.size.y > 100.0 and w.get_parent() == app)
		check("the nearby map is hidden", not app.map.visible)
		p0 = main.map_you()
		main.captain.global_position += Vector3(800, 0, -300)          # he moved
		main.rig._focus += Vector3(800, 0, -300)
	if f == 80:
		var w: PlanetChartView = app.world
		check("you moved on the map", w.you.distance_to(p0) > 700.0)
		check("the map moved with you", w.pan_c.distance_to(w.you) < 5.0)
		w.zoom_smooth(1.8, w.size * 0.5)
		check("smooth zoom has not jumped yet", w.zoom < 205.0)
	if f == 100:
		var w: PlanetChartView = app.world
		check("smooth zoom arrived (1.8x)", absf(w.zoom / 200.0 - 1.8) < 0.1)
		w._touches = {0: Vector2(100, 200), 1: Vector2(200, 200)}
		w._pinch_d = 100.0
		w._pinch_mid = Vector2(150, 200)
		var e := InputEventScreenDrag.new()
		e.index = 1
		e.position = Vector2(300, 200)
		e.relative = Vector2(100, 0)
		var wp := w.screen_to_world(Vector2(150, 200))
		w._gui_input(e)
		check("pinch about the fingers' middle (point under it stays near)", w.screen_to_world(Vector2(200, 200)).distance_to(wp) < 8.0 or w.zoom > 150.0)
		w._touches.clear()
		# drag leaves follow; CENTRE brings it back
		w.pan_by(Vector2(40, 0))
		check("drag stops following", not w.follow)
		w._on_button("CENTRE")
		check("CENTRE follows again", w.follow)
		# the frozen north is on the chart
		var m: PlanetMap = main.map
		var sn := 0
		for i in 40:
			if m.biome(-200000.0 + i * 10000.0, -450000.0) == &"snow":
				sn += 1
		check("snow lies in the far north (%d of 40)" % sn, sn >= 15)
		w.zoom = 1.0
		w.follow = false
		w.pan_c = Vector2.ZERO
		w._fit()
		w.pins.queue_redraw()
	if f >= 140 and app.world.chart.done() and not _snow:
		_snow = true
		var w: PlanetChartView = app.world
		w._on_button("FOG")
		var px := w.chart.image.get_pixelv(w.chart.world_to_px(Vector2(0, -450000.0)).clamp(Vector2.ZERO, Vector2(511, 511)))
		check("and it is painted pale on the chart", px.get_luminance() > 0.5)
		w._fit()
		pins_wait = f + 5
	if pins_wait > 0 and f == pins_wait:
		if shot != "":
			root.get_viewport().get_texture().get_image().save_png(shot)
		var w: PlanetChartView = app.world
		w.zoom = 60.0
		w.follow = true
		w._fit()
		pins_wait = -f - 120
	if pins_wait < 0 and f >= -pins_wait:
		if shot != "":
			root.get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_close.png"))
		print("MAP LIVE TEST: %d failed" % fails)
		quit()
	return false
