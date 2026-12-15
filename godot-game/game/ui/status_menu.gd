class_name StatusMenu
extends Control
## The character STATUS pop-out (Grigor 2026-12-15, replaces stand / crouch / crawl cycling): tap the status button
## and three mode chips (RELAXED, SNEAK, COMBAT, which the squad copies) and two small arrows for
## stance (taller / lower, 2026-12-15 06:49Z). Tap outside closes it. Look A: dark glass, cream hairlines, amber for the lit one.

var main: Node3D
var panel: PanelContainer
var _chips := {}
var _lower: MgStyle.ArrowChip
var _rise: MgStyle.ArrowChip
var _lbl: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MgStyle.box(MgStyle.GLASS, MgStyle.a(MgStyle.CREAM, MgStyle.LINE_A), 1, 10))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	panel.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	pad.add_child(col)
	for k in [["relaxed", "Relaxed"], ["sneak", "Sneak"], ["combat", "Combat"]]:
		var ch := MgStyle.Chip.new(String(k[1]))
		var key: String = k[0]
		ch.custom_minimum_size = Vector2(120, 40)
		ch.tapped.connect(func(): _pick(key))
		col.add_child(ch)
		_chips[key] = ch
	col.add_child(HSeparator.new())
	# stance: two small arrows with the current stance between them
	var ar := HBoxContainer.new()
	ar.alignment = BoxContainer.ALIGNMENT_CENTER
	ar.add_theme_constant_override("separation", 4)
	_lower = MgStyle.ArrowChip.new(false)
	_lower.tapped.connect(func(): _step(1))
	ar.add_child(_lower)
	_lbl = MgStyle.label("STAND", 13, MgStyle.CREAM, 1, true)
	_lbl.custom_minimum_size = Vector2(52, 0)
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ar.add_child(_lbl)
	_rise = MgStyle.ArrowChip.new(true)
	_rise.tapped.connect(func(): _step(-1))
	ar.add_child(_rise)
	col.add_child(ar)


func _gui_input(ev: InputEvent) -> void:
	var pressed := false
	if ev is InputEventScreenTouch:
		pressed = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
		pressed = ev.pressed
	if pressed:
		accept_event()
		close()


func _pick(key: String) -> void:
	match key:
		"relaxed", "sneak", "combat":
			main.set_status(key)
	_refresh()
	if key in ["relaxed", "sneak", "combat"]:
		close()


## one step taller (-1) or lower (+1): stand, kneel, crawl
func _step(d: int) -> void:
	main.captain.stance = clampi(main.captain.stance + d, 0, 2)
	_refresh()


func _refresh() -> void:
	for k in _chips:
		var lit: bool = k == main.status
		if _chips[k].lit != lit:
			_chips[k].lit = lit
			_chips[k].queue_redraw()
	var st: int = main.captain.stance
	_lbl.text = ["STAND", "KNEEL", "CRAWL"][st]
	_rise.dim = st == 0
	_lower.dim = st == 2
	_rise.queue_redraw()
	_lower.queue_redraw()


## open beside the status button (above it, right edge aligned), kept inside the screen
func open_at(btn: Rect2) -> void:
	visible = true
	_refresh()
	panel.reset_size()
	var vs := get_viewport().get_visible_rect().size
	var sz := panel.get_combined_minimum_size()
	panel.size = sz
	var x := clampf(btn.end.x - sz.x, 8.0, vs.x - sz.x - 8.0)
	var y := clampf(btn.position.y - sz.y - 8.0, 8.0, vs.y - sz.y - 8.0)
	panel.position = Vector2(x, y)


func close() -> void:
	visible = false
