extends SceneTree
## MAP range modes: SHIP / LOCAL / SECTOR / REGION / PLANET / SYSTEM (+ SOLAR, GALAXY later).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/map_ranges_test.gd -- shot=/tmp/mr
var main
var f := 0
var fails := 0
var shot := ""
var app


func check(n: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + n)


func _tap(i: int) -> void:
	app.bar.picked.emit(i)


func _snap(name: String) -> void:
	if shot != "":
		root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shot, name])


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
	if f == 70:
		app = main.mobiglas.apps["map"]
		var w: PlanetChartView = app.world
		check("outside the ship it opens on SECTOR", app.rng == 2 and app.bar.sel == 2 and w.visible)
		check("SECTOR is about 5 km across", absf(PlanetMap.SIZE / w.zoom - 5000.0) < 600.0)
		check("the range bar has 8 ranges, the last 2 unavailable", MapRanges.NAMES.size() == 8 and not app.bar.avail[6] and not app.bar.avail[7])
		_tap(3)
	if f == 100:
		var w: PlanetChartView = app.world
		check("REGION is about 50 km", app.rng == 3 and absf(PlanetMap.SIZE / w.zoom - 50000.0) < 6000.0)
		_tap(4)
	if f == 130:
		var w: PlanetChartView = app.world
		check("PLANET shows the whole chart", app.rng == 4 and w.zoom < 1.1 and w.pan_c.length() < 1000.0 and not w.follow)
		_tap(5)
	if f == 135:
		check("SYSTEM shows the orbit view", app.system_view.visible and not app.world.visible and app.rng == 5)
	if f == 140:
		_snap("system")
		_tap(6)
	if f == 142:
		check("SOLAR is not available yet: the range stays", app.rng == 5)
		_tap(1)
	if f == 146:
		check("LOCAL shows the nearby map", app.map.visible and not app.world.visible and app._row.visible)
		_tap(0)
	if f == 150:
		check("SHIP shows the deck plan", app.ship_plan.visible and not app.map.visible)
		main.captain.stand()
		main.mobiglas.close()
	if f == 160:
		main.mobiglas.open("map")
	if f == 175:
		check("aboard, it opens on SHIP", app.rng == 0 and app.ship_plan.visible)
		var it: Interior = main.interior
		check("the deck follows you (%s)" % app.ship_plan.deck, app.ship_plan.deck == it.deck_of(main.captain.lp))
		check("the walk map made a floor picture", app.ship_plan._tex.has(app.ship_plan.deck) or it.walk.is_empty() or app.ship_plan.deck == "main")
	if f == 185:
		_snap("ship")
		app.ship_plan._gui_input(_click(app.ship_plan._chip_rects["up"].get_center()))
		check("the UPPER chip switches deck", app.ship_plan.deck == "up" and not app.ship_plan.auto)
		_tap(2)
	if f == 215:
		_snap("sector")
		var mg = main.mobiglas
		var wv: PlanetChartView = app.world
		check("the map starts in the half sheet", not mg.full)
		wv._tap_or_double(Vector2(120, 120))
		check("a tap on the map takes it full screen, no pin", mg.full and wv.marker == main.waypoint)
		check("the sheet covers the screen", is_equal_approx(mg.frame.size.x, root.get_visible_rect().size.x) and is_equal_approx(mg.frame.size.y, root.get_visible_rect().size.y))
		check("SMALLER is showing", app._shrink.visible)
	if f == 230:
		_snap("full")
		var wv2: PlanetChartView = app.world
		wv2._last_tap = [Vector2.ZERO, 0]
		wv2._tap_or_double(Vector2(120, 140))
		check("a tap when full works as before (drops the pin)", wv2.marker != Vector2.INF and main.mobiglas.full)
		app._shrink.tapped.emit()
		check("SMALLER brings the half sheet back", not main.mobiglas.full and not app._shrink.visible)
	if f == 240:
		print("MAP RANGES TEST: %d failed" % fails)
		quit()
	return false


func _click(p: Vector2) -> InputEvent:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = p
	e.pressed = false
	return e
