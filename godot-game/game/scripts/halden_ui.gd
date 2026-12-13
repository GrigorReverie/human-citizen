extends "res://scripts/ui.gd"
## The test panel for the Halden demo: main.gd's tabs plus WEATHER and COVER.

const H_TABS := ["WEATHER", "COVER", "LIGHT", "DAMAGE", "EFFECTS", "PANELS", "PAINT", "ENGINES", "AIR"]
var _wx_label: Label
var _cv_label: Label


func _ready() -> void:
	super._ready()
	if tab == "DAMAGE":
		tab = "WEATHER"
		_build_tabs()


func _build_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	for t in H_TABS:
		var b := _button(t, false, t == tab)
		b.custom_minimum_size = Vector2(0, 30)
		b.pressed.connect(func():
			tab = t
			_build_tabs()
			_rebuild())
		_tabs.add_child(b)


func _rebuild() -> void:
	_wx_label = null
	_cv_label = null
	if tab == "WEATHER":
		_clear()
		_tab_weather()
	elif tab == "COVER":
		_clear()
		_tab_cover()
	else:
		super._rebuild()


func _process(_delta: float) -> void:
	super._process(_delta)
	if open and tab == "WEATHER" and is_instance_valid(_wx_label):
		_wx_label.text = main.weather.readout()
	if open and tab == "COVER" and is_instance_valid(_cv_label):
		var c: Dictionary = main.cover_now
		var lines := ["Seen %d%%  ·  noise %d%%" % [roundi(c["seen"] * 100.0), roundi(c["noise"] * 100.0)], Cover.describe(c, main.captain.stance) + "."]
		for w in main.watchers:
			lines.append(w.status())
		_cv_label.text = "\n".join(lines)


func _tab_weather() -> void:
	var wx: Weather = main.weather
	_head("Weather at Halden Flats")
	var row := []
	for k in Weather.ORDER:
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
	_head("Colour")
	var rc := []
	for g in 3:
		var b := _button(["BEFORE (GREY)", "NO HAZE", "NO HAZE + A LITTLE COLOUR"][g], false, main.grade == g)
		b.pressed.connect(func():
			main.set_grade(g)
			_rebuild())
		rc.append(b)
	_row(rc)
	_head("Effects look (air, smoke, fire)")
	var rs := []
	for k in 3:
		var b := _button(["SOFT (OLD)", "BRUSH STROKES", "FLAT + THIN LINE"][k], false, main.fx_style == k)
		b.pressed.connect(func():
			main.set_fx_style(k)
			_rebuild())
		rs.append(b)
	_row(rs)
	_head("The pond (in the wash, down-left of the pad)")
	var gp := _button("TAKE ME TO THE POND", true)
	gp.pressed.connect(func():
		main.go_to_pond()
		show_panel(false))
	_row([gp])
	var rw := []
	for k in 3:
		var b := _button(["SEEP GREEN", "CLEAR TEAL", "SILTY"][k], false, main.water_look == k)
		b.pressed.connect(func():
			main.set_water_look(k)
			_rebuild())
		rw.append(b)
	_row(rw)
	_head("Wind comes from")
	var r2 := []
	# screen directions: the camera looks towards (+x, -z)
	for d in [["LEFT", 45.0], ["TOP", 135.0], ["RIGHT", 225.0], ["BOTTOM", 315.0]]:
		var b := _button(d[0])
		b.pressed.connect(func(): wx.set_wind_from(d[1]))
		r2.append(b)
	_row(r2)
	_wx_label = _label(wx.readout(), 12)
	_body.add_child(_wx_label)
	_body.add_child(_label("A picked weather rolls in over a few seconds; live weather takes about half a minute. The sandstorm arrives as a wall along the wind. Wet ground dries faster in wind. Wind and rain mask the noise you make; rain, fog and dust shorten how far anyone can see.", 12))


func _tab_cover() -> void:
	_head("Stance")
	var row := []
	for i in 3:
		var b := _button(Cover.STANCE_NAME[i], false, main.captain.stance == i)
		b.pressed.connect(func():
			main.captain.stance = i
			_rebuild())
		row.append(b)
	_row(row)
	_head("Right now")
	_cv_label = _label("", 13)
	_body.add_child(_cv_label)
	_body.add_child(_label("A bush hides the part of you it is tall enough to cover, so kneel or crawl. Being inside it or keeping it between you and a watcher both count. Moving makes the bush rustle and gives you away, unless the wind is already shaking everything. Two people can notice you here: the surveyor out by the wash and the pad hand by the road gate. They stop, turn and walk over; nothing is drawn over the world.", 12))
