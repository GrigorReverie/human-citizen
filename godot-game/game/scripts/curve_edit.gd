extends Control
class_name CurveEdit
## The Stick feel curve, drawn and draggable (the old game's Menu > Settings > Controls card): drag the dead zone along
## the bottom, the two middle points up and down, and the top point for the most the stick gives.
## A test bar under it: touch-drag across the graph to try a push.

signal changed

const CREAM := Color("efe6d4")
const AMBER := Color("e0a43a")
var key := "L"
var _drag := -1
var _try := -1.0


func _init() -> void:
	custom_minimum_size = Vector2(260, 170)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _box() -> Rect2:
	return Rect2(Vector2(14, 10), size - Vector2(28, 30))


func _to_px(p: Vector2) -> Vector2:
	var b := _box()
	return Vector2(b.position.x + p.x * b.size.x, b.position.y + (1.0 - p.y) * b.size.y)


func _from_px(q: Vector2) -> Vector2:
	var b := _box()
	return Vector2(clampf((q.x - b.position.x) / b.size.x, 0.0, 1.0), clampf(1.0 - (q.y - b.position.y) / b.size.y, 0.0, 1.0))


func _gui_input(ev: InputEvent) -> void:
	var pos := Vector2.ZERO
	var pressed := false
	var moved := false
	if ev is InputEventScreenTouch:
		pos = ev.position
		pressed = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position
		pressed = ev.pressed
	elif ev is InputEventScreenDrag or ev is InputEventMouseMotion:
		pos = ev.position
		moved = true
	else:
		return
	accept_event()
	if not moved:
		if pressed:
			var pts := StickFeel.points(key)
			_drag = -1
			var best := 30.0
			for i in 4:
				var d := _to_px(pts[i]).distance_to(pos)
				if d < best:
					best = d
					_drag = i
			if _drag == -1:
				_try = _from_px(pos).x
		else:
			if _drag != -1:
				StickFeel.save()
				changed.emit()
			_drag = -1
			_try = -1.0
		queue_redraw()
		return
	if _drag == -1:
		if _try >= 0.0:
			_try = _from_px(pos).x
			queue_redraw()
		return
	var v := _from_px(pos)
	var c: Dictionary = StickFeel.curves[key]
	match _drag:
		0:
			c["dz"] = clampf(v.x, 0.0, 0.5)
		1:
			c["y1"] = clampf(v.y, 0.0, c["top"])
		2:
			c["y2"] = clampf(v.y, c["y1"], c["top"])
		3:
			c["top"] = clampf(v.y, 0.3, 1.0)
			c["y2"] = minf(c["y2"], c["top"])
			c["y1"] = minf(c["y1"], c["y2"])
	queue_redraw()


func _draw() -> void:
	var b := _box()
	draw_rect(b, Color(0.05, 0.05, 0.06, 0.6))
	for i in 5:
		var x := b.position.x + b.size.x * i / 4.0
		var y := b.position.y + b.size.y * i / 4.0
		draw_line(Vector2(x, b.position.y), Vector2(x, b.end.y), Color(CREAM.r, CREAM.g, CREAM.b, 0.08), 1.0)
		draw_line(Vector2(b.position.x, y), Vector2(b.end.x, y), Color(CREAM.r, CREAM.g, CREAM.b, 0.08), 1.0)
	draw_line(_to_px(Vector2(0, 0)), _to_px(Vector2(1, 1)), Color(CREAM.r, CREAM.g, CREAM.b, 0.2), 1.0, true)
	var pts := PackedVector2Array()
	for i in 61:
		var x := i / 60.0
		pts.append(_to_px(Vector2(x, StickFeel.f(key, x))))
	draw_polyline(pts, AMBER, 2.0, true)
	var cp := StickFeel.points(key)
	for i in 4:
		var q := _to_px(cp[i])
		draw_circle(q, 8.0 if i == _drag else 6.0, Color(0.08, 0.08, 0.09, 0.9))
		draw_arc(q, 8.0 if i == _drag else 6.0, 0, TAU, 24, CREAM, 1.5, true)
	var f := ThemeDB.fallback_font
	draw_string(f, Vector2(b.position.x, size.y - 4), "push →", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(CREAM.r, CREAM.g, CREAM.b, 0.6))
	if _try >= 0.0:
		var out := StickFeel.f(key, _try)
		var q := _to_px(Vector2(_try, out))
		draw_line(Vector2(q.x, b.end.y), q, Color(CREAM.r, CREAM.g, CREAM.b, 0.5), 1.0)
		draw_string(f, Vector2(b.end.x - 120, size.y - 4), "%d%% push → %d%%" % [roundi(_try * 100.0), roundi(out * 100.0)], HORIZONTAL_ALIGNMENT_RIGHT, 120, 11, CREAM)
