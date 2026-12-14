extends CanvasLayer
## Panel for the effects range. Design system: dark glass, cream hairline, caps, diamond marker,
## main action amber. One FX button top right and one stance button bottom right; nothing else on
## the view. The panel closes on a tap outside it.

const CREAM := Color("efe6d4")
const AMBER := Color("e0a43a")
const GLASS := Color(0.07, 0.07, 0.08, 0.78)
const STANCES := ["STAND", "KNEEL", "CRAWL"]

var lab: Node3D
var open := false
var _btn: Button
var _stance: Button
var _veil: Control
var _panel: PanelContainer
var _body: VBoxContainer
var _status: Label
var _toast: Label
var _dia: ImageTexture
var _t := 0.0


func _ready() -> void:
	_btn = _button("FX", true)
	_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn.position = Vector2(-104, 10)
	_btn.custom_minimum_size = Vector2(92, 36)
	_btn.pressed.connect(func(): show_panel(not open))
	add_child(_btn)
	_stance = _button("STAND", true)
	_stance.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_stance.position = Vector2(-128, -56)
	_stance.custom_minimum_size = Vector2(116, 42)
	_stance.pressed.connect(func(): lab.cycle_stance())
	add_child(_stance)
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
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 5)
	scroll.add_child(_body)
	_toast = _label("", 14, CREAM)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_toast.add_theme_constant_override("shadow_offset_x", 1)
	_toast.add_theme_constant_override("shadow_offset_y", 1)
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)
	get_viewport().size_changed.connect(_layout)
	_layout()


func blocks_walk() -> bool:
	return open


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var w := clampf(vs.x * 0.46, 300.0, 440.0)
	_panel.offset_left = -w - 8
	_panel.offset_right = -8
	_panel.offset_top = 52
	_panel.offset_bottom = -8
	_toast.position = Vector2(vs.x * 0.5 - 300, vs.y - 64)
	_toast.size = Vector2(600, 40)


func show_panel(on: bool) -> void:
	open = on
	_panel.visible = on
	_veil.visible = on
	_stance.visible = not on
	if on:
		_rebuild()


func refresh() -> void:
	_stance.text = STANCES[lab.captain.stance]
	if open:
		_rebuild()


func toast(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	var tw := create_tween()
	_toast.modulate.a = 1.0
	tw.tween_interval(3.2)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.8)


func _process(delta: float) -> void:
	_t += delta
	if open and _status and _t > 0.3:
		_t = 0.0
		_status.text = lab.status_line()


func _rebuild() -> void:
	for c in _body.get_children():
		c.queue_free()
	_status = _label(lab.status_line(), 12, AMBER)
	_body.add_child(_status)
	_head("World")
	_row([_pick("TESSALY", lab.world == &"tessaly", func(): lab.set_world(&"tessaly")),
		_pick("PELL (MOON)", lab.world == &"pell", func(): lab.set_world(&"pell"))])
	_head("Pond water")
	_row([_pick("FRESH", lab.pond.liquid != &"brine", func(): lab.set_pond_liquid(&"water")),
		_pick("BRINE", lab.pond.liquid == &"brine", func(): lab.set_pond_liquid(&"brine"))])
	_head("Weather")
	var names: Array = lab.WEATHER.keys()
	for i in range(0, names.size(), 4):
		var items := []
		for n in names.slice(i, i + 4):
			items.append(_pick(n, lab.weather == n, func(): lab.set_weather(n)))
		_row(items)
	_row([_pick("COLDER", false, func(): lab.set_temp(lab.fx.temp - 6.0)), _pick("WARMER", false, func(): lab.set_temp(lab.fx.temp + 6.0))])
	_captain_rows()
	_head("Time (how fast prints wear and puddles dry)")
	_row([_pick("X1", lab.fx.age_speed == 1.0, func(): lab.set_speed(1.0)), _pick("X8", lab.fx.age_speed == 8.0, func(): lab.set_speed(8.0)),
		_pick("X60", lab.fx.age_speed == 60.0, func(): lab.set_speed(60.0))])
	_head("Ship")
	var sb := _button(lab.ship_label(), true)
	sb.pressed.connect(func():
		lab.ship_button()
		if lab.ship_state == "descend":
			lab.go_to(lab.SPOTS["LANDING FIELD"])
			lab.rig._goal = 96.0
			show_panel(false))
	_row([sb])
	_head("Go to")
	var spots: Array = lab.SPOTS.keys()
	for i in range(0, spots.size(), 3):
		var items := []
		for n in spots.slice(i, i + 3):
			items.append(_pick(n, false, func():
				lab.go_to(lab.SPOTS[n])
				lab.rig._goal = 96.0 if n == "LANDING FIELD" else 15.0
				show_panel(false)))
		_row(items)
	_body.add_child(_label("Walk: drag on the left (push far to run). Pinch to zoom. The button bottom right switches stand, kneel and crawl.", 12, Color(CREAM.r, CREAM.g, CREAM.b, 0.65)))


## the captain's health and clothes: each health state changes how he moves; the care buttons change his clothes
func _captain_rows() -> void:
	var w = lab.captain
	var sp: CaptainSprite = w.sprite
	_head("Captain: how he is")
	var hs := [["FINE", &""], ["HURT LEG", &"leg"], ["HURT ARM", &"arm"], ["BLEEDING", &"bleed"], ["DIZZY", &"dizzy"],
		["HEADACHE", &"headache"], ["TIRED", &"tired"], ["SICK", &"sick"]]
	for i in range(0, hs.size(), 4):
		var items := []
		for h in hs.slice(i, i + 4):
			var key: StringName = h[1]
			items.append(_pick(h[0], w.health == key, func(): w.set_health(key)))
		_row(items)
	var down: bool = sp != null and sp.is_down()
	_row([_pick("GET UP" if down else "FAINT", down, func():
			if sp:
				if sp.is_down():
					sp.get_up()
				else:
					sp.faint()
				show_panel(false)),
		_pick("FLINCH", false, func():
			if sp:
				sp.flinch()
			show_panel(false)),
		_pick("SLIPPERY", w.slippery, func(): w.slippery = not w.slippery)])
	_head("Captain: clothes")
	_row([_pick("BANDAGE", false, func(): _care(sp, false)), _pick("SPLINT", false, func(): _care(sp, true)),
		_pick("HEAL", false, func():
			if sp:
				sp.coat.heal_all()
			w.health = &"")])
	_row([_pick("CLEAN", false, func():
			if sp:
				sp.coat.clean()),
		_pick("DIRTY", false, func():
			if sp:
				sp.coat.dirty()),
		_pick("SOAK", false, func():
			if sp:
				sp.coat.soak())])


## bandage every hurt part (and splint the limbs)
func _care(sp: CaptainSprite, splint: bool) -> void:
	if sp == null:
		return
	for i in range(1, CaptainCoat.PARTS.size()):
		var v: Vector4 = sp.coat.inj[i]
		if v.z > 0.0 or v.w > 0.0:
			sp.coat.bandage(i, splint and i > 3)


func _pick(text: String, on: bool, fn: Callable) -> Button:
	var b := _button(text, false, on)
	b.pressed.connect(func():
		fn.call()
		refresh())
	return b


# ------------------------------------------------------------------ widgets (same as the game's test panel)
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


func _button(text: String, main_action := false, on := false) -> Button:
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
		bg = Color(fg.r, fg.g, fg.b, 0.9)
		fg = Color("17171a")
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _box(bg, AMBER if main_action else Color(CREAM.r, CREAM.g, CREAM.b, 0.55), 1, 6))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	return b


func _diamond() -> ImageTexture:
	if _dia:
		return _dia
	var n := 12
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := absf(x - (n - 1) * 0.5) + absf(y - (n - 1) * 0.5)
			img.set_pixel(x, y, Color(AMBER.r, AMBER.g, AMBER.b, clampf((n * 0.5 - 0.5) - d, 0.0, 1.0)))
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
	_body.add_child(_label(text.to_upper(), 12, Color(CREAM.r, CREAM.g, CREAM.b, 0.65)))


func _row(items: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	for it in items:
		it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(it)
	_body.add_child(h)
