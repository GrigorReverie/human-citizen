extends CanvasLayer
## Test panel (one amber TEST button top right, nothing else on the live view).
## Design system: dark glass, cream hairline, caps, diamond marker, main action amber.
## Every card closes on a tap outside it (project rule).

const CREAM := Color("efe6d4")
const AMBER := Color("e0a43a")
const GLASS := Color(0.07, 0.07, 0.08, 0.78)
const LVL_COL := [Color("cfc8b8"), Color("e0b04a"), Color("e07a2e"), Color("d24a32")]
const LVL_NAME := ["CLEAN", "LIGHT", "HEAVY", "WRECKED"]
const TABS := ["DAMAGE", "EFFECTS", "PANELS", "PAINT", "ENGINES", "AIR", "LIGHT"]
const PANEL_NAMES := {"bay_L": "Side bay left", "bay_R": "Side bay right", "wing_FL": "Wing front left",
	"wing_FR": "Wing front right", "wing_RL": "Wing rear left", "wing_RR": "Wing rear right",
	"cowl_1": "Engine 1 cowl", "cowl_2": "Engine 2 cowl", "cowl_3": "Engine 3 cowl", "cowl_4": "Engine 4 cowl"}
const ROOMS := {"cockpit": "Cockpit", "crew_deck": "Crew deck", "engineering": "Engineering", "hold": "Hold"}

var main: Node3D
var ship: Brask
var tab := "DAMAGE"
var hit_mode := false
var open := false
var closed_frame := -9          # the frame the menu card last closed (the closing tap must not also walk)
var _test_btn: Button
var _veil: Control
var _panel: PanelContainer
var _tabs: HFlowContainer
var _body: VBoxContainer
var _scroll: ScrollContainer
var _hit_chip: PanelContainer
var _hit_label: Label
var _toast: Label
var _air_labels := {}
var _air_head: Label
var _eng_label: Label
var _buffer_view: TextureRect
var _refresh_soon := false


func _ready() -> void:
	ship = main.ship
	ship.changed.connect(func(): _refresh_soon = true)
	_test_btn = _button("TEST", true)
	_test_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_test_btn.position = Vector2(-104, 10)
	_test_btn.custom_minimum_size = Vector2(92, 36)
	_test_btn.pressed.connect(func(): show_panel(not open))
	add_child(_test_btn)
	# veil: catches a tap outside the panel and closes it
	_veil = Control.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.visible = false
	_veil.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			show_panel(false))
	add_child(_veil)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box(GLASS, CREAM, 1, 10))
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.visible = false
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 4)
	_tabs.add_theme_constant_override("v_separation", 4)
	v.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 5)
	_scroll.add_child(_body)
	# hit mode chip
	_hit_chip = PanelContainer.new()
	_hit_chip.add_theme_stylebox_override("panel", _box(GLASS, AMBER, 1, 8))
	_hit_chip.visible = false
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_hit_chip.add_child(hb)
	_hit_label = _label("HIT MODE  ·  TAP A PART OF THE SHIP", 13, AMBER)
	_hit_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hit_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(_hit_label)
	var done := _button("DONE", true)
	done.pressed.connect(func(): set_hit_mode(false))
	hb.add_child(done)
	add_child(_hit_chip)
	_toast = _label("", 14, CREAM)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_toast.add_theme_constant_override("shadow_offset_x", 1)
	_toast.add_theme_constant_override("shadow_offset_y", 1)
	_toast.modulate.a = 0.0
	add_child(_toast)
	_buffer_view = TextureRect.new()
	_buffer_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_buffer_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_buffer_view.position = Vector2(10, 10)
	_buffer_view.size = Vector2(170, 170)
	_buffer_view.visible = false
	_buffer_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_buffer_view)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_build_tabs()


func blocks_walk() -> bool:
	return open or hit_mode


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	# the menu card: right half sideways, full width upright; clear of the phone's own edges (safe areas)
	var sa: Vector4 = main.safe if main and main.get("safe") != null else Vector4.ZERO
	var mr := 8.0 + sa.y
	var ml := 8.0 + sa.w
	var w := minf(clampf(vs.x * 0.46, 300.0, 440.0), vs.x - ml - mr)
	if vs.y > vs.x:
		w = vs.x - ml - mr
	_panel.offset_left = -w - mr
	_panel.offset_right = -mr
	_panel.offset_top = 12.0 + sa.x + 44.0 + 8.0
	_panel.offset_bottom = -maxf(8.0, sa.z)
	_hit_chip.reset_size()
	_hit_chip.position = Vector2((vs.x - _hit_chip.get_combined_minimum_size().x) * 0.5, 10)
	_toast.position = Vector2(vs.x * 0.5 - 300, vs.y - 64)
	_toast.size = Vector2(600, 40)


func show_panel(on: bool) -> void:
	if open and not on:
		closed_frame = Engine.get_process_frames()
	open = on
	_panel.visible = on
	_veil.visible = on
	if on:
		_rebuild()


func set_hit_mode(on: bool) -> void:
	hit_mode = on
	_hit_chip.visible = on
	_layout()
	_test_btn.visible = not on
	if on:
		show_panel(false)


func toast(text: String) -> void:
	_toast.text = text
	var tw := create_tween()
	_toast.modulate.a = 1.0
	tw.tween_interval(3.2)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.8)


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 30 == 0:
		_layout()
	if _refresh_soon and open:
		_refresh_soon = false
		_rebuild()
	if open and tab == "AIR":
		_update_air()
	if open and tab == "ENGINES" and _eng_label:
		_eng_label.text = main.engine_status()


# ------------------------------------------------------------------ widgets
func _box(bg: Color, line: Color, lw := 1, r := 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = line
	sb.set_border_width_all(lw)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _button(text: String, main_action := false, on := false, col := Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.text = text
	if main_action:
		b.icon = _diamond()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_font_size_override("font_size", 13)
	var fg := AMBER if main_action else CREAM
	var bg := Color(0.1, 0.1, 0.11, 0.6)
	if on:
		bg = Color(fg.r, fg.g, fg.b, 0.9) if col.a == 0.0 else col
		fg = Color("17171a")
	elif col.a > 0.0:
		fg = col
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _box(bg, AMBER if main_action else Color(CREAM.r, CREAM.g, CREAM.b, 0.55), 1, 6))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	return b


var _dia: ImageTexture


## the design system's diamond marker, drawn (the web font has no ◆ glyph)
func _diamond() -> ImageTexture:
	if _dia:
		return _dia
	var n := 12
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := absf(x - (n - 1) * 0.5) + absf(y - (n - 1) * 0.5)
			var a := clampf((n * 0.5 - 0.5) - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(AMBER.r, AMBER.g, AMBER.b, a))
	_dia = ImageTexture.create_from_image(img)
	return _dia


func _label(text: String, sz := 13, col := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _head(text: String) -> void:
	var l := _label(text.to_upper(), 12, Color(CREAM.r, CREAM.g, CREAM.b, 0.65))
	_body.add_child(l)


func _row(items: Array) -> Container:
	# a row that would be wider than a phone panel folds into two columns
	var total := 0.0
	for it in items:
		if it is Control:
			total += (it as Control).get_combined_minimum_size().x + 4.0
	var box: Container
	if total > 320.0 and items.size() > 1:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 4)
		g.add_theme_constant_override("v_separation", 4)
		box = g
	else:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		box = h
	for it in items:
		if it is Control:
			if it is Button:
				it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(it)
	_body.add_child(box)
	return box


func _build_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	for t in TABS:
		var b := _button(t, false, t == tab)
		b.custom_minimum_size = Vector2(0, 30)
		b.pressed.connect(func():
			tab = t
			_build_tabs()
			_rebuild())
		_tabs.add_child(b)


func _clear() -> void:
	for c in _body.get_children():
		c.queue_free()
	_air_labels.clear()
	_eng_label = null


func _rebuild() -> void:
	_clear()
	match tab:
		"DAMAGE": _tab_damage()
		"EFFECTS": _tab_effects()
		"PANELS": _tab_panels()
		"PAINT": _tab_paint()
		"ENGINES": _tab_engines()
		"AIR": _tab_air()
		"LIGHT": _tab_light()


# ------------------------------------------------------------------ tabs
func _tab_damage() -> void:
	var hit := _button("HIT THE SHIP (TAP A PART)", true)
	hit.pressed.connect(func(): set_hit_mode(true))
	_row([hit])
	_head("Each zone: clean · light · heavy · wrecked")
	for z in Brask.ZONE_ORDER:
		var lvl := int(ship.levels[z])
		var name: String = ship.info["zones"][z]["label"]
		var l := _label(name, 12)
		l.custom_minimum_size = Vector2(150, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var items: Array = [l]
		for i in 4:
			var b := _button(str(i), false, i == lvl, LVL_COL[i] if i == lvl else Color(0, 0, 0, 0))
			b.custom_minimum_size = Vector2(34, 30)
			b.size_flags_horizontal = Control.SIZE_SHRINK_END
			b.pressed.connect(func(): main.set_zone(z, i))
			items.append(b)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		for it in items:
			h.add_child(it)
		_body.add_child(h)
	_head("Story (round 13 stages)")
	var r := []
	for i in 4:
		var b := _button(["CLEAN", "STORY 1", "STORY 2", "STORY 3"][i])
		b.pressed.connect(func(): main.set_preset(ship.model.data["presets"][str(i)]))
		r.append(b)
	_row(r)
	_head("Mixes")
	var mixes: Dictionary = ship.model.data["mixes"]
	for k in mixes:
		var b := _button(String(k).to_upper())
		b.pressed.connect(func(): main.set_preset(mixes[k]))
		_row([b])


func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _tab_effects() -> void:
	var s := ship.state()
	var env_key: String = main.env_key
	var f := ship.model.flight(s, env_key)
	_head("Flight (%s)" % ship.model.envs[env_key]["label"])
	var t: Dictionary = s["thrust"]
	_body.add_child(_label("Engines  1 %s · 2 %s · 3 %s · 4 %s" % [_pct(t["1"]), _pct(t["2"]), _pct(t["3"]), _pct(t["4"])]))
	var li: Dictionary = s["lift"]
	_body.add_child(_label("Wing lift  FL %s · FR %s · RL %s · RR %s" % [_pct(li["L_front"]), _pct(li["R_front"]), _pct(li["L_rear"]), _pct(li["R_rear"])]))
	var hov := "no gravity here" if f["tw"] < 0.0 else ("hover thrust / weight %.2f, %s" % [f["tw"], "can hover" if f["can_hover"] else "CAN'T HOVER"])
	_body.add_child(_label(hov, 13, CREAM if f["can_hover"] else LVL_COL[2]))
	if f["landing_speed"] > 0.0:
		_body.add_child(_label("Landing needs a run-in at %d m/s on the wings" % int(f["landing_speed"]), 13, LVL_COL[2]))
	var fw: bool = s["flightworthy"] and f["can_fly"]
	_body.add_child(_label("Flightworthy: %s" % ("yes" if fw else "NO"), 13, CREAM if fw else LVL_COL[3]))
	_head("Systems")
	_body.add_child(_label("Power %s · Sensors %s · Comms %s · Drag ×%.2f · Yaw hold %s" % [_pct(s["power"]), _pct(s["sensors"]), s["comms"], s["drag"], _pct(s["yaw"])]))
	_body.add_child(_label("O2 %d bottles (%.1f h) · Fuel use ×%.2f · Fuel leak %.1f kg/s · Cargo lost %s" % [int(s["o2"]), f["o2_hours"], s["fuel_use"], s["fuel_leak"], _pct(s["cargo_lost"])]))
	_body.add_child(_label("Armour  left %s · right %s" % [_pct(s["armour"]["L"]), _pct(s["armour"]["R"])]))
	if not s["breach"].is_empty():
		var parts := []
		for c in s["breach"]:
			parts.append("%s %.2f m²" % [ROOMS.get(c, c), s["breach"][c]])
		_body.add_child(_label("Hull breach: " + ", ".join(parts), 13, LVL_COL[2]))
	_head("Ship says")
	if s["says"].is_empty():
		_body.add_child(_label("All systems nominal."))
	for line in s["says"]:
		if line != "":
			_body.add_child(_label("· " + line, 12))
	var rep := ship.model.repair_list(s)
	if not rep.is_empty():
		_head("Parts to fix it")
		_body.add_child(_label(", ".join(rep), 12))


func _tab_panels() -> void:
	_head("Service panels (landed, clean zone): armour comes off and lies on the pad")
	for p in PANEL_NAMES:
		var allowed := ship.panel_allowed(p)
		var is_open := ship.open_panels.has(p)
		var b := _button("%s: %s" % [PANEL_NAMES[p].to_upper(), "OPEN" if is_open else "SHUT"], false, is_open)
		b.disabled = not allowed
		if not allowed:
			b.text = PANEL_NAMES[p].to_upper() + ": " + ship.panel_block(p).to_upper()
		b.pressed.connect(func(): ship.set_panel(p, not is_open))
		_row([b])
	var all := _button("OPEN ALL")
	all.pressed.connect(func():
		for p in PANEL_NAMES:
			if ship.panel_allowed(p):
				ship.set_panel(p, true))
	var none := _button("CLOSE ALL")
	none.pressed.connect(func():
		for p in PANEL_NAMES:
			ship.set_panel(p, false))
	_row([all, none])


func _tab_paint() -> void:
	_head("Livery")
	var a := _button("FACTORY", false, ship.livery == "factory")
	a.pressed.connect(func(): ship.set_livery("factory"))
	var b := _button("USED TRADER", false, ship.livery == "trader")
	b.pressed.connect(func(): ship.set_livery("trader"))
	_row([a, b])
	_body.add_child(_label("Factory: clean grey-green Brask Heavy paint. Used trader: Halden Haulage ochre, faded, grimy, rust and swapped panels. Engine stencils go when an engine's cheek is shot off.", 12))
	_head("Art pass (baked crease shadows, panel seams, wear, bounce light)")
	var on := _button("ART PASS", false, ship.art)
	on.pressed.connect(func(): ship.set_art(true))
	var off := _button("BEFORE", false, not ship.art)
	off.pressed.connect(func(): ship.set_art(false))
	_row([on, off])


func _tab_engines() -> void:
	_head("Engine pods")
	var a := _button("FLIGHT (NOZZLES AFT)", false, ship.tilt_goal < 0.5)
	a.pressed.connect(func(): main.set_tilt(0.0))
	var b := _button("HOVER (NOZZLES DOWN)", false, ship.tilt_goal > 0.5)
	b.pressed.connect(func(): main.set_tilt(1.0))
	_row([a, b])
	_head("Hover test")
	var h := _button("LAND" if main.hover_state != "parked" else "HOVER TEST", true)
	h.pressed.connect(func():
		main.hover_button()
		_rebuild())
	_row([h])
	_eng_label = _label(main.engine_status(), 12)
	_body.add_child(_eng_label)
	_body.add_child(_label("Pods swing down, the burners light per engine, and the ship lifts only if the damaged engines still give hover thrust above 1.05 × weight. A dead engine stays dark; weak yaw hold makes it wander.", 12))


func _tab_air() -> void:
	_head("Outside")
	var r := []
	for k in ["ground", "thin_air", "space"]:
		var b := _button(["LANDED", "THIN AIR", "SPACE"][["ground", "thin_air", "space"].find(k)], false, main.env_key == k)
		b.pressed.connect(func():
			main.set_env(k)
			_rebuild())
		r.append(b)
	_row(r)
	_air_head = _label("", 12)
	_body.add_child(_air_head)
	_head("Cabin pressure")
	for c in ROOMS:
		var l := _label("", 13)
		_air_labels[c] = l
		_body.add_child(l)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 101.3
		bar.custom_minimum_size = Vector2(0, 6)
		var fill := StyleBoxFlat.new()
		fill.bg_color = CREAM
		fill.set_corner_radius_all(3)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.08)
		bg.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		l.set_meta("bar", bar)
		_body.add_child(bar)
	var rp := _button("REPRESSURISE / RESTART THE BREACH")
	rp.pressed.connect(func(): main.vent.reset())
	_row([rp])
	_update_air()


func _update_air() -> void:
	if _air_labels.is_empty():
		return
	var vent = main.vent
	var s := ship.state()
	var breach: Dictionary = s["breach"]
	_air_head.text = ("No hull breach." if breach.is_empty() else "Venting for %.0f s. Hatches shut 4 s after a fast drop." % vent.t) if main.env_key != "ground" else "Landed in breathable air: nothing vents."
	for c in _air_labels:
		var p: float = vent.p(c)
		var note := ""
		var mk: Dictionary = vent.marks[c]
		if mk.has("armstrong"):
			note = "  vacuum, suits only"
		elif mk.has("suits"):
			note = "  helmets on (%.0f s)" % mk["suits"]
		elif mk.has("alarm"):
			note = "  alarm"
		var col := CREAM if p > 75.0 else (LVL_COL[1] if p > 50.0 else LVL_COL[3])
		_air_labels[c].text = "%s  %.0f kPa%s%s" % [ROOMS[c].to_upper(), p, "  · BREACHED" if breach.has(c) else "", note]
		_air_labels[c].add_theme_color_override("font_color", col)
		var bar: ProgressBar = _air_labels[c].get_meta("bar")
		bar.value = p
		(bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = col


func _tab_light() -> void:
	_head("Shadows")
	var r := []
	for m in ["live", "baked", "off"]:
		var b := _button(["LIVE HEIGHT BUFFER", "BLENDER BAKE", "OFF"][["live", "baked", "off"].find(m)], false, main.hf.mode == m)
		b.pressed.connect(func():
			main.hf.set_mode(m)
			_rebuild())
		r.append(b)
	_row(r)
	_head("Sun")
	var r2 := []
	for i in 5:
		var b := _button(["MORNING", "NOON", "AFTERNOON", "LOW 15°", "NIGHT"][i], false, main.sun_preset == i and not main.sun_sweep)
		b.pressed.connect(func():
			main.set_sun_preset(i)
			_rebuild())
		r2.append(b)
	_row(r2)
	var sw := _button("SUN SWEEP", false, main.sun_sweep)
	sw.pressed.connect(func():
		main.sun_sweep = not main.sun_sweep
		_rebuild())
	_row([sw])
	_head("Look")
	var ink := _button("THIN LINES: %s" % ("ON" if main.outline.visible else "OFF"), false, main.outline.visible)
	ink.pressed.connect(func():
		main.outline.visible = not main.outline.visible
		_rebuild())
	var q := _button("QUALITY: %s" % ("PHONE" if main.hf.steps < 32 else "BEST"))
	q.pressed.connect(func():
		main.hf.set_steps(24 if main.hf.steps >= 32 else 40)
		_rebuild())
	_row([ink, q])
	var bv := _button("SHOW HEIGHT BUFFER", false, _buffer_view.visible)
	bv.pressed.connect(func():
		_buffer_view.visible = not _buffer_view.visible
		_buffer_view.texture = main.hf.top_vp.get_texture()
		_rebuild())
	_row([bv])
	_body.add_child(_label("Live buffer: drawn from the ship as it is now (pods, droop, holes, open panels), top and underside layers, 112 m around the pad. Blender bake: the P14 walk-top height map from the round 14 render (landed ship, top layer only).", 12))
