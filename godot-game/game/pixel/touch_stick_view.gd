extends Control
## The floating thumb stick made visible (V3, Pip 12-19: an invisible stick felt vague). A faint cream ring where the
## thumb came down and a knob where it is now; nothing shows while no thumb is on the stick. Draws only; input stays in
## valley_main._unhandled_input.
const R := 70.0
var main: Node


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	if main == null or main._stick_id < 0 or main._stick_id == 99:
		return
	var o: Vector2 = main._stick_o
	var s: Vector2 = main._stick
	draw_circle(o, R, Color(0.05, 0.06, 0.07, 0.18))
	draw_arc(o, R, 0.0, TAU, 48, Color(0.93, 0.89, 0.80, 0.45), 1.5, true)
	draw_circle(o + Vector2(s.x, -s.y) * R, 22.0, Color(0.93, 0.89, 0.80, 0.35))
	draw_arc(o + Vector2(s.x, -s.y) * R, 22.0, 0.0, TAU, 32, Color(0.93, 0.89, 0.80, 0.7), 1.5, true)
