class_name StatusMenu
extends Control
## The character STATUS pop-out (Grigor 2026-12-15, replaces stand / crouch / crawl cycling): tap the status button
## and five chips come up beside it: RELAXED, SNEAK, COMBAT (the mode, which the squad copies) and KNEEL, CRAWL
## (just the body). Tap outside closes it. Look A: dark glass, cream hairlines, amber for the lit one.

var main: Node3D
var panel: PanelContainer
var _chips := {}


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
	for k in [["relaxed", "Relaxed"], ["sneak", "Sneak"], ["combat", "Combat"], ["kneel", "Kneel"], ["crawl", "Crawl"]]:
		var ch := MgStyle.Chip.new(String(k[1]))
		var key: String = k[0]
		ch.custom_minimum_size = Vector2(120, 40)
		ch.tapped.connect(func(): _pick(key))
		col.add_child(ch)
		_chips[key] = ch
		if key == "combat":
			var sep := HSeparator.new()
			col.add_child(sep)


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
		"kneel":
			main.captain.stance = 1
		"crawl":
			main.captain.stance = 2
	_refresh()
	if key in ["relaxed", "sneak", "combat"]:
		close()


func _refresh() -> void:
	for k in _chips:
		var lit: bool = (k == main.status) or (k == "kneel" and main.captain.stance == 1) or (k == "crawl" and main.captain.stance == 2)
		if _chips[k].lit != lit:
			_chips[k].lit = lit
			_chips[k].queue_redraw()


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
