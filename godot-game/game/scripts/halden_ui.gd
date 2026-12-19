extends "res://scripts/ui.gd"
## The test panel for the Halden demo: main.gd's tabs plus WEATHER and COVER.

const H_TABS := ["PLAY", "TESTS", "STICKS", "WEATHER", "COVER", "SPEED", "LIGHT", "DAMAGE", "EFFECTS", "PANELS", "PAINT", "ENGINES", "AIR"]
var _wx_label: Label
var _cv_label: Label
var _sp_label: Label
var _fps_layer: CanvasLayer
var _fps_label: Label
var _fps_t := 0.0
var tests: TestChecks


func _ready() -> void:
	super._ready()
	show_fps.call_deferred(true)          # Grigor 2026-12-14: fps, draws and triangles always on
	if tab == "DAMAGE":
		tab = "PLAY"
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
	_sp_label = null
	if tab == "PLAY":
		_clear()
		_tab_play()
	elif tab == "TESTS":
		_clear()
		if tests == null:
			tests = TestChecks.new(main, self)
		tests.build(_body)
	elif tab == "SPEED":
		_clear()
		_tab_speed()
	elif tab == "STICKS":
		_clear()
		_tab_sticks()
	elif tab == "WEATHER":
		_clear()
		_tab_weather()
	elif tab == "COVER":
		_clear()
		_tab_cover()
	elif tab == "TESTS":
		_clear()
		if tests == null:
			tests = TestChecks.new(main, self)
		tests.build(_body)
	else:
		super._rebuild()


func _process(_delta: float) -> void:
	super._process(_delta)
	if tests:
		tests.sync(_scroll.get_global_rect(), open and tab == "TESTS")
	_fps_t -= _delta
	if _fps_t <= 0.0:
		_fps_t = 0.5
		if open and tab == "SPEED" and is_instance_valid(_sp_label):
			_sp_label.text = speed_text()
		if _fps_label:
			# top centre, just under the phone's own top edge (clear of the character icon and MENU)
			var vs := get_viewport().get_visible_rect().size
			var sa: Vector4 = main.safe if main and main.get("safe") != null else Vector4.ZERO
			_fps_label.position = Vector2(0, sa.x + 2.0)
			_fps_label.size = Vector2(vs.x, 16)
			_fps_label.text = "%d fps · %d draws · %dk tris" % [FrameCap.picture_fps(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0]
	if tests:
		tests.sync(_scroll.get_global_rect(), open and tab == "TESTS")
	if open and tab == "WEATHER" and is_instance_valid(_wx_label):
		_wx_label.text = main.weather.readout()
	if open and tab == "COVER" and is_instance_valid(_cv_label):
		var c: Dictionary = main.cover_now
		var lines := ["Seen %d%%  ·  noise %d%%" % [roundi(c["seen"] * 100.0), roundi(c["noise"] * 100.0)], Cover.describe(c, main.captain.stance) + "."]
		for w in main.watchers:
			lines.append(w.status())
		_cv_label.text = "\n".join(lines)


## PLAY: the things a player wants (ships, places, quick settings); every other tab is a test tool
func _tab_play() -> void:
	_pixel_rows()
	if main.has_method("_toggle_chart"):
		# the world map lives here now (it used to be a loose MAP button on the screen)
		_body.add_child(_label("WORLD", 12, AMBER))
		var wm := _button("OPEN THE WORLD MAP", true)
		wm.custom_minimum_size = Vector2(0, 44)
		wm.pressed.connect(func():
			show_panel(false)
			main._toggle_chart())
		_body.add_child(wm)
	_body.add_child(_label("SHIPS", 12, AMBER))
	var t2 = main.get("t20")
	var busy: bool = t2 != null and t2.flying
	var fly := _button("TRY THE T-20 BUNKHOUSE", true)
	fly.custom_minimum_size = Vector2(0, 44)
	fly.disabled = busy
	fly.pressed.connect(func():
		main.go_to_t20()
		show_panel(false)
		toast("At the T-20's crew door: tap FLY T-20."))
	_body.add_child(fly)
	var br := _button("BACK TO THE BRASK", false)
	br.custom_minimum_size = Vector2(0, 44)
	br.disabled = busy
	br.pressed.connect(func():
		main.go_to_brask()
		show_panel(false)
		toast("At the Brask's ramp: walk up it to board."))
	_body.add_child(br)
	var seat := _button("SIT IN THE BRASK'S CHAIR", false)
	seat.custom_minimum_size = Vector2(0, 44)
	seat.disabled = busy or main.flight.phase != "parked"
	seat.pressed.connect(func():
		main.captain.sit()
		main.people.on_captain_sat()
		show_panel(false))
	_body.add_child(seat)
	_body.add_child(_label("PLACES", 12, AMBER))
	if main.has_method("travel_to"):
		_planet_places()
	var pond := _button("GO TO THE POND", false)
	pond.custom_minimum_size = Vector2(0, 44)
	pond.disabled = busy
	pond.pressed.connect(func():
		main.go_to_pond()
		show_panel(false))
	if not main.has_method("travel_to"):
		_body.add_child(pond)
	else:
		pond.free()
	var cv = main.get("cave")
	if cv:
		var gc := _button("GO TO THE CAVE", false)
		gc.custom_minimum_size = Vector2(0, 44)
		gc.disabled = busy
		gc.pressed.connect(func():
			main.go_to_cave()
			show_panel(false)
			toast("The cave rock: walk into the mouth."))
		_body.add_child(gc)
		# which generated cave lies behind the mouth (six baked seeds)
		var row := HFlowContainer.new()      # wraps, so a narrow phone never pushes the panel past its edge
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		var k := 0
		for sd in cv.seeds:
			var b := _button(String(sd["name"]).to_upper(), sd["id"] == cv.seed_id)
			b.custom_minimum_size = Vector2(0, 40)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.tooltip_text = "%s cave, %d rooms, %.1f m down" % [sd["size"], sd["rooms"], sd["depth"]]
			var sid: String = sd["id"]
			b.pressed.connect(func():
				main.set_cave_seed(sid)
				_rebuild()
				toast("%s: %s cave, %d rooms, %.1f m down." % [sd["name"], sd["size"], sd["rooms"], sd["depth"]]))
			row.add_child(b)
			k += 1
		_body.add_child(row)
	_body.add_child(_label("SETTINGS", 12, AMBER))
	var tap_on: bool = main.touch.scheme == "tap"
	var mv := _button("ON FOOT: TAP TO MOVE" if tap_on else "ON FOOT: OLD STICK", false, tap_on)
	mv.custom_minimum_size = Vector2(0, 44)
	mv.pressed.connect(func():
		main.touch.set_scheme("stick" if main.touch.scheme == "tap" else "tap")
		toast("Tap to move: tap to walk, double tap to run, drag to steer, hold still for actions." if main.touch.scheme == "tap" else "Old stick: drag on the left of the screen to walk.")
		_rebuild())
	_body.add_child(mv)
	var sf := _button("STICK FEEL", false)
	sf.custom_minimum_size = Vector2(0, 44)
	sf.pressed.connect(func():
		tab = "STICKS"
		_build_tabs()
		_rebuild())
	_body.add_child(sf)
	var sp := _button("GAME SPEED AND DETAIL", false)
	sp.custom_minimum_size = Vector2(0, 44)
	sp.pressed.connect(func():
		tab = "SPEED"
		_build_tabs()
		_rebuild())
	_body.add_child(sp)
	_body.add_child(_label("Weather, light, damage and the rest are test tools: the tabs above.", 12, Color(CREAM.r, CREAM.g, CREAM.b, 0.7)))


## the endless planet: jump to the nearest forest, lake shore, canyon..., a town or a cave (lands there, the
## ground streams in as you walk). Biomes are searched outward from where he stands.
func _planet_places() -> void:
	var names := {&"desert": "DESERT", &"scrub": "SCRUB", &"forest": "FOREST", &"snow": "SNOW", &"cold_desert": "COLD DESERT", &"salt_pan": "SALT PAN", &"canyon": "CANYON", &"lake": "LAKE SHORE"}
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	for b in names:
		var bt := _button(names[b], false)
		bt.custom_minimum_size = Vector2(0, 40)
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bk: StringName = b
		bt.pressed.connect(func():
			var at: Vector2 = main.nearest_biome(bk)
			if at == Vector2.INF:
				toast("No %s within 300 km." % String(names[bk]).to_lower())
				return
			show_panel(false)
			main.travel_to(at))
		row.add_child(bt)
	_body.add_child(row)
	var home := _button("HALDEN PAD (HOME)", false)
	home.custom_minimum_size = Vector2(0, 40)
	home.pressed.connect(func():
		show_panel(false)
		main.travel_to(Vector2.ZERO))
	_body.add_child(home)
	for kind in ["outpost", "town", "cave"]:
		for pl in main.nearest_places(kind, 2 if kind == "outpost" else (3 if kind == "town" else 2)):
			var tb := _button("%s  %d KM" % [String(pl["name"]).to_upper(), int(pl["km"])], false)
			tb.custom_minimum_size = Vector2(0, 40)
			var pp: Vector2 = pl["pos"]
			tb.pressed.connect(func():
				show_panel(false)
				main.travel_to(pp))
			_body.add_child(tb)


var _stick_key := "L"


## Stick feel (the old game's Controls card): a curve per stick and axis, size, which thumb holds which stick,
## the nose direction per ship, the ring round the ship
func _tab_sticks() -> void:
	StickFeel.load_once()
	var kb := _stick_key.substr(0, 1)
	_head("Which stick")
	_row([_stick_btn("MOVE (LEFT)" if not StickFeel.mirrored else "MOVE (RIGHT)", "L" + _stick_key.substr(1), kb == "L"), _stick_btn("HEIGHT · THROTTLE", "R" + _stick_key.substr(1), kb == "R")])
	_row([_stick_btn("UP AND DOWN", kb, not _stick_key.ends_with("x")), _stick_btn("SIDE TO SIDE", kb + "x", _stick_key.ends_with("x"))])
	var ce := CurveEdit.new()
	ce.key = _stick_key
	_body.add_child(ce)
	_body.add_child(_label("Drag the points: the dead zone along the bottom, the middle two for a soft or sharp start, the top one for the most it gives. Touch the graph to try a push.", 11, Color(CREAM.r, CREAM.g, CREAM.b, 0.7)))
	var row := []
	for n in ["SOFTER", "DEFAULT", "SHARPER"]:
		var b := _button(n, false)
		var name: String = n
		b.pressed.connect(func():
			StickFeel.preset(_stick_key, name)
			StickFeel.save()
			_rebuild())
		row.append(b)
	var rs := _button("RESET", false)
	rs.pressed.connect(func():
		StickFeel.reset(_stick_key)
		StickFeel.save()
		_rebuild())
	row.append(rs)
	_row(row)
	_head("Stick size")
	var sl := HSlider.new()
	sl.min_value = 36
	sl.max_value = 90
	sl.step = 1
	sl.value = StickFeel.radius
	sl.custom_minimum_size = Vector2(240, 30)
	sl.value_changed.connect(func(v):
		StickFeel.radius = v
		StickFeel.save())
	_body.add_child(sl)
	_head("Thumbs")
	_row([_toggle("LEFT MOVES HER", not StickFeel.mirrored, func(): _set_mirror(false)), _toggle("SWAPPED", StickFeel.mirrored, func(): _set_mirror(true))])
	_head("Nose in flight")
	for sh in [["Brask", true], ["T-20", false]]:
		var nm: String = sh[0]
		var inv := StickFeel.invert_for(nm, sh[1])
		_body.add_child(_label(nm.to_upper() + ": PUSH THE STICK UP AND THE NOSE GOES", 11, Color(CREAM.r, CREAM.g, CREAM.b, 0.7)))
		_row([_toggle("DOWN", inv, func(): _set_inv(nm, true)), _toggle("UP", not inv, func(): _set_inv(nm, false))])
	_head("Ring round the ship")
	_row([_toggle("ON", StickFeel.ring, func(): _set_ring(true)), _toggle("OFF", not StickFeel.ring, func(): _set_ring(false))])


func _stick_btn(text: String, key: String, on: bool) -> Button:
	var b := _button(text, false, on)
	b.pressed.connect(func():
		_stick_key = key
		_rebuild())
	return b


func _set_mirror(v: bool) -> void:
	StickFeel.mirrored = v
	StickFeel.save()


func _set_inv(ship: String, v: bool) -> void:
	StickFeel.invert[ship] = v
	StickFeel.save()


func _set_ring(v: bool) -> void:
	StickFeel.ring = v
	StickFeel.save()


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
	if row.size() > 0:
		_row(row)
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


## Pixel look (2026-12-17): size of the art pixels + the Gemini colour pass, on PLAY and SPEED
func _pixel_rows() -> void:
	var px = main.get("pixel")
	if px == null:
		return
	_body.add_child(_label("LOOK: PIXEL ART", 12, AMBER))
	_row([_toggle("PAINTED", px.pix == 0, func(): px.set_pix(0)),
		_toggle("AUTO", px.auto and px.pix != 0, func(): px.set_pix(-1))])
	var r := []
	for n in [2, 3, 4]:
		r.append(_toggle("%d PX" % n, px.pix == n and not px.auto, func(): px.set_pix(n)))
	_row(r)
	_row([_toggle("GAME", px.colour == 0, func(): px.set_colour(0)),
		_toggle("SOFT", px.colour == 1, func(): px.set_colour(1)),
		_toggle("GEMINI", px.colour == 2, func(): px.set_colour(2))])
	_row([_toggle("NO LINES", px.outline == 0, func(): px.set_outline(0)),
		_toggle("SOFT LINES", px.outline == 1, func(): px.set_outline(1)),
		_toggle("DARK LINES", px.outline == 2, func(): px.set_outline(2))])
	_row([_toggle("ENGINE PIXELS", not px.smooth_pass, func(): px.set_smooth(false)),
		_toggle("SMOOTH GLIDE", px.smooth_pass, func(): px.set_smooth(true))])
	var sl = main.get("still_lights")
	if sl != null:
		_body.add_child(_label("NIGHT LIGHTS (pad lamps, town lamps, camp fires)", 12, AMBER))
		_row([_toggle("LIGHTS ON", sl.enabled, func(): sl.enabled = true),
			_toggle("LIGHTS OFF", not sl.enabled, func(): sl.enabled = false)])
		_row([_toggle("4-STEP POOLS", sl.bands, func(): sl.bands = true),
			_toggle("SMOOTH POOLS", not sl.bands, func(): sl.bands = false)])
		_row([_toggle("FLICKER", sl.flicker, func(): sl.flicker = true),
			_toggle("STEADY", not sl.flicker, func(): sl.flicker = false)])


## SPEED (performance round 1): what the frame costs right now, the place's budget, and the switches to compare
func speed_text() -> String:
	var f: Foliage = main.foliage
	var lc: Dictionary = f.lod_counts()
	var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var tr := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://places/halden/budget.json"))
	var hf: HeightField = main.hf
	var sh := "baked (still)" if hf._mask_wait == 0 and hf.still_shadows else "live (something moving)"
	return "\n".join([
		"%d fps  ·  %.1f ms a frame%s" % [FrameCap.picture_fps(), 1000.0 / maxf(FrameCap.picture_fps(), 1.0), "  ·  idle rate (nothing moving)" if FrameCap.idle else ""],
		"Draw calls %d  (budget %d)  ·  triangles %dk  (budget %dk)" % [dc, b["draws"], tr / 1000.0, b["tris"] / 1000.0],
		"Zoom %.0f m  ·  %.1f px per metre  ·  plant groups as full meshes: %d plants, swapped: %d" % [main.rig.camera.size, lc["ppm"], lc["full"], lc["swapped"]],
		"Shadows: %s  ·  area %.0f m  ·  baked %d times" % [sh, hf.extent, hf.mask_bakes],
		main.quality.readout() if main.get("quality") != null else "",
		main.pixel.readout() if main.get("pixel") != null else "",
		main.still_lights.readout() if main.get("still_lights") != null else "",
	])


func _tab_speed() -> void:
	var f: Foliage = main.foliage
	var hf: HeightField = main.hf
	_pixel_rows()
	_head("Right now")
	_sp_label = _label(speed_text(), 12)
	_body.add_child(_sp_label)
	_head("Plants far away")
	_row([_toggle("ALL FULL", not f.lod_on, func(): f.lod_on = false),
		_toggle("SMART CARDS", f.lod_on, func(): f.lod_on = true)])
	_head("Swap to a card below")
	var r := []
	for px in [24.0, 40.0, 64.0]:
		r.append(_toggle("%d PX" % px, is_equal_approx(f.lod_card_px, px), func(): f.lod_card_px = px))
	_row(r)
	_head("Shadows when nothing moves")
	_row([_toggle("LIVE SHADOWS", not hf.still_shadows, func(): hf.still_shadows = false),
		_toggle("BAKED ONCE", hf.still_shadows, func():
			hf.still_shadows = true
			hf.sun_changed())])
	_black_box_section()
	_head("Readout at the top: fps, draws, triangles (always on)")
	_body.add_child(_label("Plants smaller than the card size on screen are drawn as one painted card each (painted from the same plant at this exact camera angle, lit by the same sun), and below 1.5 px they melt into the ground colour. Bushes within 10 m of the captain and the landmarks always stay full. When nothing big moves, shadows are worked out once and reused; while the ship or the sun moves they are live.", 12))


## the crash monitor (scripts/black_box.gd): last session's verdict, the history, copy + fake crash
func _black_box_section() -> void:
	var bb: BlackBox = main.get("black_box")
	if bb == null:
		return
	_head("Last session (crash monitor)")
	var v := bb.verdict
	var line := "Nothing to report: the last session ended cleanly." if not v.get("unclean", false) else "%s, about %s." % [v.get("title", ""), bb.when_text(float(bb.prev.get("t", 0)))]
	if bb.prev.is_empty():
		line = "No earlier session on this phone yet."
	_body.add_child(_label(line, 12))
	var b_show := _button("SHOW LAST REPORT")
	var b_copy := _button("COPY REPORT")
	var b_fake := _button("FAKE A CRASH")
	_row([b_show, b_copy, b_fake])
	b_show.pressed.connect(func():
		show_panel(false)
		bb.show_card())
	b_copy.pressed.connect(func(): bb.copy_report())
	b_fake.pressed.connect(func():
		show_panel(false)
		bb.fake_crash())
	_body.add_child(_label("Earlier unexpected endings:\n" + bb.history_text(), 12))


func _toggle(text: String, on: bool, fn: Callable) -> Button:
	var b := _button(text, false, on)
	b.pressed.connect(func():
		fn.call()
		_rebuild())
	return b


func show_fps(on: bool) -> void:
	if on and _fps_layer == null:
		_fps_layer = CanvasLayer.new()
		_fps_layer.layer = 50
		_fps_label = _label("", 12)
		_fps_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		_fps_label.add_theme_constant_override("outline_size", 4)
		_fps_layer.add_child(_fps_label)
		main.add_child(_fps_layer)
	elif not on and _fps_layer:
		_fps_layer.queue_free()
		_fps_layer = null
		_fps_label = null
