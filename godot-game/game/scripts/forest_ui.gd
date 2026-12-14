extends "res://scripts/halden_ui.gd"
## The test panel for Tarrow Vale (forest round 1): Halden's tabs plus VALLEY (jump to the ford, the pool, the lake,
## the forest, the treeline and the snow; what the ground, the air and the water are doing where you stand; canopy).

const F_TABS := ["VALLEY", "TESTS", "WEATHER", "COVER", "SPEED", "LIGHT", "EFFECTS", "DAMAGE", "PANELS", "PAINT", "ENGINES", "AIR"]
const FOREST_WX := ["clear", "breeze", "gale", "rain", "storm", "fog"]
var _va_label: Label
var tests: TestChecks          # the shared TESTS panel (owned by the interface thread; do not restyle here)


func _ready() -> void:
	super._ready()
	if tab == "WEATHER" or tab == "DAMAGE":
		tab = "VALLEY"
		_build_tabs()


func _build_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	for t in F_TABS:
		var b := _button(t, false, t == tab)
		b.custom_minimum_size = Vector2(0, 30)
		b.pressed.connect(func():
			tab = t
			_build_tabs()
			_rebuild())
		_tabs.add_child(b)


func _rebuild() -> void:
	_va_label = null
	if tab == "VALLEY":
		_wx_label = null
		_cv_label = null
		_sp_label = null
		_clear()
		_tab_valley()
	elif tab == "TESTS":
		_clear()
		if tests == null:
			tests = TestChecks.new(main, self)
		tests.build(_body)
	else:
		super._rebuild()


func _process(delta: float) -> void:
	super._process(delta)
	if tests:
		tests.sync(_scroll.get_global_rect(), open and tab == "TESTS")
	if open and tab == "VALLEY" and is_instance_valid(_va_label):
		_va_label.text = valley_text()


func valley_text() -> String:
	var c: Node3D = main.captain
	var p: Vector3 = c.global_position
	var place: ForestValley = main.place
	var fx: Fx = main.fx
	var key: StringName = fx.surface_at(p) if fx else &""
	var lines := [
		"Height %.0f m  ·  air %.0f C  ·  treeline ~%.0f m  ·  snow line ~%.0f m" % [p.y, main.temp_at(p.y), place.treeline_at(p.x, p.z), place.snowline_at(p.x, p.z)],
		"Ground: %s  ·  slope %.0f°" % [String(FxSurfaces.get_s(key)["label"]) if key != &"" else "-", place.slope_at(p.x, p.z)],
	]
	if fx:
		var d := fx.depth_at(p)
		if d > 0.0:
			lines.append("Water %.2f m deep here%s" % [d, "  ·  swimming" if c.swimming else ""])
		elif key == &"snow":
			lines.append("Snow %.2f m deep here" % fx.snow_depth(p))
	return "\n".join(lines)


func _tab_valley() -> void:
	_head("Go to")
	var spots := [["THE PAD", "start"], ["THE FORD", "ford"], ["THE POOL", "pool"], ["GREYMERE (LAKE)", "lake"], ["IN THE FOREST", "forest"], ["THE TREELINE", "treeline"], ["THE SNOW", "snow"], ["STEEP SLOPE", "steep"], ["STEEP ROCK", "cliff"]]
	var row := []
	for sp in spots:
		var b := _button(sp[0], false)
		b.pressed.connect(func():
			main.go_to(sp[1])
			show_panel(false))
		row.append(b)
		if row.size() == 2:
			_row(row)
			row = []
	if row.size() > 0:
		_row(row)
	_head("Where you stand")
	_va_label = _label(valley_text(), 12)
	_body.add_child(_va_label)
	_head("Trees between you and the camera")
	_row([_toggle("GHOST ONLY", not main.thin_canopy, func(): main.set_thin(false)),
		_toggle("THIN THE CROWNS", main.thin_canopy, func(): main.set_thin(true))])
	_body.add_child(_label("Greybox: the firs, alders, snags and logs are stand-ins at real size (young fir 4.5 m, grown 18 m, old 28 m); round 2 paints them. The ford straight up from the pad is a knee-deep riffle; the pool to its left and the middle of Greymere are deep enough to swim. The air cools as you climb, breath shows when it is cold, and the snow deepens from the ankle at its edge to the waist higher up.", 12))


func _tab_weather() -> void:
	var wx: Weather = main.weather
	_head("Weather in Tarrow Vale")
	var row := []
	for k in FOREST_WX:
		var b := _button(Weather.KINDS[k]["label"].to_upper(), false, wx.kind == k and not wx.live)
		b.pressed.connect(func():
			wx.set_live(false)
			wx.set_kind(k)
			_rebuild())
		row.append(b)
		if row.size() == 2:
			_row(row)
			row = []
	var lv := _button("LIVE: CHANGES BY ITSELF", true, wx.live)
	lv.pressed.connect(func():
		wx.set_live(not wx.live)
		_rebuild())
	_row([lv])
	_head("Wind comes from")
	var r2 := []
	for d in [["LEFT", 45.0], ["TOP", 135.0], ["RIGHT", 225.0], ["BOTTOM", 315.0]]:
		var b := _button(d[0])
		b.pressed.connect(func(): wx.set_wind_from(d[1]))
		r2.append(b)
	_row(r2)
	_wx_label = _label(wx.readout(), 12)
	_body.add_child(_wx_label)
	_body.add_child(_label("Rain and fog come often in the valley; there are no sandstorms or dust devils here. Up near the snow the rain falls as snow and fills your tracks.", 12))
