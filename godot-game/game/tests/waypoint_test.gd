extends SceneTree
## The course arrow: a waypoint set on the world map shows an arrow with the distance on the padded screen edge,
## becomes a ring marker when on screen, clears on arrival.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/waypoint_test.gd -- shot=/tmp/wp.png
var main
var f := 0
var fails := 0
var shot := ""
var wa: WaypointArrow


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
		for c in main.hud.get_children():
			if c is WaypointArrow:
				wa = c
		check("the arrow exists in the hud", wa != null)
		check("no course: nothing shown", main.waypoint_local() == Vector2.INF and not wa.visible)
		main.set_waypoint(main.place.anchor + Vector2(4000, -3000))
	if f == 70:
		check("course set: the arrow shows", wa.visible and main.waypoint_local().is_equal_approx(Vector2(4000, -3000)))
		var r := wa.inner_rect()
		var vs := root.get_visible_rect().size
		check("the padded rect is inside the screen with room", r.position.x >= 30.0 and r.end.x <= vs.x - 30.0 and r.position.y >= 60.0 and r.end.y <= vs.y - 100.0)
		var off := wa.screen_offset(Vector2(4000, -3000))
		check("5 km away is far off screen", off.length() > vs.length())
		check("the distance reads 5.0 km", wa.dist_text(5000.0) == "5.0 km" and wa.dist_text(850.0) == "850 m" and wa.dist_text(250000.0) == "250 km")
		# a point a few metres ahead (screen-wise) is on screen: ring marker
		var near := wa.screen_offset(Vector2(2, 0))
		check("a near point projects close to the middle", near.length() < vs.x * 0.5)
		# the opposite direction points the opposite way
		check("opposite sides point opposite ways", wa.screen_offset(Vector2(-4000, 3000)).dot(off) < 0.0)
		if shot != "":
			root.get_viewport().get_texture().get_image().save_png(shot)
		# arrival clears it
		var fc: Vector3 = main.rig._focus
		main.set_waypoint(main.place.anchor + Vector2(fc.x + 30.0, fc.z))
	if f == 80:
		check("arriving clears the course", main.waypoint_local() == Vector2.INF)
		# the chart button
		main._toggle_chart()
	if f == 85:
		var cv: PlanetChartView = main.chart_view
		cv.marker = Vector2(50000, 20000)
		cv._on_button("FLY THERE")
		check("FLY THERE on the chart sets the course", main.waypoint == Vector2(50000, 20000))
		main._toggle_chart()
		check("re-opening the chart keeps the course marked", main.chart_view != null and main.chart_view.marker == Vector2(50000, 20000))
		main.chart_view._on_button("FLY THERE")
		check("tapping it again clears the course", main.waypoint == Vector2.INF)
		print("WAYPOINT TEST: ", fails, " failed")
		quit()
	return false
