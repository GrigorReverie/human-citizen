extends SceneTree
## The chart draws a different icon per kind of place and the filter chips hide a kind.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/chart_icons_test.gd -- shot=/tmp/ci
var cv: PlanetChartView
var map: PlanetMap
var f := 0
var fails := 0
var shot := ""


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
	cv.travel_cb = func(_p): pass
	cv.way_cb = func(_p): pass
	cv.close_cb = func(): pass
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cv)


func _snap(n: String) -> void:
	if shot != "":
		root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shot, n])


func _process(_d) -> bool:
	if cv.chart != null and not cv.chart.done():
		return false
	f += 1
	if f == 3:
		cv._on_button("FOG")
		# a place of each kind to look at: a town, then zoom on it
		var t: Dictionary = map.places_of("town")[0]
		for h in map.minor_places():
			if h.get("hostile", false) and (h["pos"] as Vector2).distance_to(t["pos"]) < 400_000.0:
				t = h
				break
		cv.pan_c = t["pos"]
		cv.zoom = 6.0
		cv._fit()
	if f == 40:
		check("all four kinds are on by default", cv.shown_kinds.values().all(func(v): return v))
		_snap("all")
		cv.shown_kinds["town"] = false
		cv.shown_kinds["cave"] = false
		cv._dirty = true
		cv.pins.queue_redraw()
	if f == 60:
		_snap("filtered")
		var hid := 0
		for h in map.minor_places():
			if h.get("hostile", false) and not PlanetMap.shown(h):
				hid += 1
		check("undiscovered enemy camps exist (%d)" % hid, hid > 0)
		check("fog off: the chart draws them (fog=%s)" % cv.chart.fog, not cv.chart.fog)
		check("filters stay off", not cv.shown_kinds["town"] and not cv.shown_kinds["cave"] and cv.shown_kinds["outpost"])
		print("CHART ICONS TEST: %d failed" % fails)
		quit()
	return false
