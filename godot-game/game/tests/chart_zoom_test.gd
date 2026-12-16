extends SceneTree
## World map: pinch / wheel / double tap zoom from the whole planet to about 2 km, a sharp window repaints, a tap pins
## (snapping to a named place) and opens a card with TELEPORT / SET COURSE.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/chart_zoom_test.gd -- shot=/tmp/cz.png
var cv: PlanetChartView
var map: PlanetMap
var f := 0
var fails := 0
var shot := ""
var travelled := Vector2.INF
var course := Vector2(-1, -1)
var closed := false
var _done := -1


func check(n: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + n)


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shot="):
			shot = a.substr(5)
	map = PlanetMap.new(7)
	cv = PlanetChartView.new()
	cv.map = map
	cv.travel_cb = func(p): travelled = p
	cv.way_cb = func(p): course = p
	cv.close_cb = func(): closed = true
	cv.you = Vector2.ZERO
	root.add_child(cv)


func _touch(i: int, p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = pressed
	cv._gui_input(e)


func _drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = rel
	cv._gui_input(e)


func _process(_d) -> bool:
	f += 1
	var vs: Vector2 = root.get_visible_rect().size
	if f == 3:
		cv._on_button("FOG")        # the still shows the terrain, not the fog
	if f == 20:
		check("starts zoomed out, centred", cv.zoom == 1.0 and cv.pan_c == Vector2.ZERO)
		# pinch: two fingers apart
		_touch(0, vs * 0.5 + Vector2(-40, 0), true)
		_touch(1, vs * 0.5 + Vector2(40, 0), true)
		_drag(0, vs * 0.5 + Vector2(-80, 0), Vector2(-40, 0))
		_drag(1, vs * 0.5 + Vector2(80, 0), Vector2(40, 0))
		check("a pinch zooms in", cv.zoom > 1.8)
		_touch(0, vs * 0.5 + Vector2(-80, 0), false)
		_touch(1, vs * 0.5 + Vector2(80, 0), false)
		check("lifting a pinch drops no pin", cv.marker == Vector2.INF)
		# the keep-the-point-under-the-fingers rule
		var w0 := cv.screen_to_world(Vector2(100, 200))
		cv.zoom_at(2.0, Vector2(100, 200))
		check("zoom keeps the point under the finger", cv.screen_to_world(Vector2(100, 200)).distance_to(w0) < 500.0)
		# zoom all the way (the + button route)
		for i in 12:
			cv.zoom_at(1.8, vs * 0.5)
		check("zoom stops at about 2 km across", is_equal_approx(cv.zoom, PlanetChartView.ZOOM_MAX) and cv.view_rect().size.x < 4000.0)
		cv.zoom_at(0.0001, vs * 0.5)
		check("and zooms back out to the whole planet", cv.zoom == 1.0)
		# go to a town, zoom in on it
		var town: Dictionary = map.places()[1]
		cv.pan_c = town["pos"]
		cv.zoom = 1.0
		cv._fit()
		cv.zoom_at(300.0, vs * 0.5)
		check("close in, the window centres on the town", cv.screen_to_world(vs * 0.5).distance_to(town["pos"]) < 50.0)
	if f > 20 and f < 400 and cv.det == null:
		return false
	if f >= 400 and cv.det == null:
		check("a sharp window painted", false)
		print("CHART ZOOM TEST: ", fails, " failed")
		quit()
		return false
	if cv.det != null and f < 1000 and _done < 0:
		f = 1000
		check("a sharp window was painted under the view", cv.det.span < 20000.0 and cv._det_rect.visible)
		check("10 m contours when close", cv.det.minor == 10.0)
		# a tap on the town snaps to it and opens the card
		var town: Dictionary = map.places()[1]
		var sp := cv.world_to_screen(town["pos"])
		_touch(0, sp + Vector2(6, 4), true)
		_touch(0, sp + Vector2(6, 4), false)
		check("tap near a town pins the town", cv.marker == town["pos"] and cv.pin_name == String(town["name"]))
		check("the card opens beside the pin", cv.pop.visible)
		var pr := cv.pop.get_global_rect()
		check("the card is on the screen", pr.position.x >= 0.0 and pr.end.x <= vs.x and pr.end.y <= vs.y)
		cv._on_button("SET COURSE")
		check("SET COURSE sets the arrow's course and closes the map", course == town["pos"] and closed)
		closed = false
		cv._on_button("SET COURSE")
		check("again clears it", course == Vector2.INF)
		cv._on_button("TELEPORT")
		check("TELEPORT lands there", travelled == town["pos"])
		# a tap on empty ground pins that spot
		_touch(0, Vector2(40, 400), true)
		_touch(0, Vector2(40, 400), false)
		check("a tap on open ground pins the spot", cv.marker != Vector2.INF and cv.pin_name == "")
		# the card for the still: pin the town again, then wait a few frames before the picture
		_touch(0, sp + Vector2(6, 4), true)
		_touch(0, sp + Vector2(6, 4), false)
		print("CHART ZOOM TEST: ", fails, " failed")
		_done = 0
	if _done >= 0:
		_done += 1
		if _done == 6:
			if shot != "":
				root.get_viewport().get_texture().get_image().save_png(shot)
			quit()
	return false
