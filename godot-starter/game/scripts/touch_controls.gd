extends CanvasLayer
## Phone controls, minimal on screen:
##  - put a finger anywhere on the left 2/3 and drag: a stick appears under it (push far to run)
##  - two fingers: pinch to zoom
##  - small "Ink" button top right turns the outline on/off
## On a computer: WASD or arrows to walk, Shift to run, mouse wheel or +/- to zoom, I for ink.

var main: Node3D
var stick := Vector2.ZERO
var _stick_id := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _touches := {}
var _pinch_dist := 0.0
var _draw: Control
var _label: Label
const RADIUS := 70.0


func _ready() -> void:
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	var btn := Button.new()
	btn.text = "INK"
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn.position = Vector2(-86, 14)
	btn.size = Vector2(70, 40)
	btn.add_theme_color_override("font_color", Color("efe6d4"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.55)
	sb.border_color = Color("efe6d4")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	for st in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, sb)
	btn.pressed.connect(func(): main.toggle_ink())
	add_child(btn)
	_label = Label.new()
	_label.text = "Godot starter  ·  drag to walk, pinch to zoom"
	_label.position = Vector2(16, 14)
	_label.add_theme_color_override("font_color", Color("efe6d4"))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	add_child(_label)
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(_label, "modulate:a", 0.0, 1.5)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 2:
				_end_stick()
				var p: Array = _touches.values()
				_pinch_dist = p[0].distance_to(p[1])
			elif _stick_id == -1 and event.position.x < get_viewport().get_visible_rect().size.x * 0.66:
				_stick_id = event.index
				_origin = event.position
				_knob = event.position
		else:
			_touches.erase(event.index)
			if event.index == _stick_id:
				_end_stick()
		_draw.queue_redraw()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			var p: Array = _touches.values()
			var d: float = p[0].distance_to(p[1])
			if _pinch_dist > 10.0 and d > 10.0:
				main.rig.zoom_by(_pinch_dist / d)
			_pinch_dist = d
		elif event.index == _stick_id:
			var v: Vector2 = event.position - _origin
			if v.length() > RADIUS:
				v = v.normalized() * RADIUS
			_knob = _origin + v
			stick = v / RADIUS
			_draw.queue_redraw()


func _end_stick() -> void:
	_stick_id = -1
	stick = Vector2.ZERO
	_draw.queue_redraw()


func _on_draw() -> void:
	if _stick_id == -1:
		return
	_draw.draw_arc(_origin, RADIUS, 0, TAU, 48, Color(0.94, 0.9, 0.83, 0.55), 1.5, true)
	_draw.draw_circle(_knob, 22.0, Color(0.94, 0.9, 0.83, 0.35))
	_draw.draw_arc(_knob, 22.0, 0, TAU, 32, Color(0.94, 0.9, 0.83, 0.8), 1.5, true)
