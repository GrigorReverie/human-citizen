class_name WaypointArrow
extends Control
## The course arrow (Grigor 2026-12-16: "if I want to fly there myself, I want to see an arrow with distance, going
## around the screen with padding from the edge, showing the direction I need to go"). A waypoint set on the world
## map shows as an amber arrow that slides round the inner edge of the screen towards it, with the distance beside it.
## When it comes on screen it turns into a small ring marker on the spot. This overrides the old "no overlays in the
## live view" rule for waypoints only. The arrow ignores touches; the waypoint is cleared from the map (or on arrival).

const AMBER := MgStyle.AMBER
const CREAM := MgStyle.CREAM

var main: Node3D
var _label_at := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 5


func _process(_d: float) -> void:
	var on: bool = _target() != Vector2.INF and not main.hud.card_open and not main.hud.device_open() and not main.ui.open
	visible = on
	if on:
		queue_redraw()


## the waypoint in local metres (x, z), or INF
func _target() -> Vector2:
	if main == null or not main.has_method("waypoint_local"):
		return Vector2.INF
	return main.waypoint_local()


## the screen offset (points) from the middle of the view to a point `d` metres away (x, z): the camera looks at its
## focus and is orthographic, so this is a straight projection
func screen_offset(d: Vector2) -> Vector2:
	var cam: Camera3D = main.rig.camera
	var vs := get_viewport_rect().size
	var ppm: float = vs.y / maxf(cam.size, 0.01)
	var w := Vector3(d.x, 0.0, d.y)
	return Vector2(w.dot(cam.global_transform.basis.x), -w.dot(cam.global_transform.basis.y)) * ppm


## the rectangle the arrow lives in: padded from every edge, clear of the MENU / mobiGlas row and the flight buttons
func inner_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var sa: Rect2 = main.hud.safe_rect if main.hud.safe_rect.size.x > 0.0 else Rect2(Vector2.ZERO, vs)
	var pad := 40.0
	return Rect2(sa.position + Vector2(pad, 74.0), sa.size - Vector2(pad * 2.0, 74.0 + 150.0))


func dist_text(m: float) -> String:
	return "%d m" % roundi(m) if m < 1000.0 else ("%.1f km" % (m / 1000.0) if m < 100000.0 else "%d km" % roundi(m / 1000.0))


func _draw() -> void:
	var t := _target()
	if t == Vector2.INF:
		return
	var vs := get_viewport_rect().size
	var focus: Vector3 = main.rig._focus
	var d := t - Vector2(focus.x, focus.z)
	var dist := d.length()
	var mid := vs * 0.5
	var off := screen_offset(d)
	var r := inner_rect()
	var p := mid + off
	var col := AMBER
	if r.has_point(p):
		# on screen: a ring marker on the spot, the distance under it
		draw_arc(p, 11.0, 0, TAU, 28, Color(0.05, 0.05, 0.06, 0.55), 4.0, true)
		draw_arc(p, 11.0, 0, TAU, 28, col, 2.0, true)
		draw_circle(p, 2.5, col)
		_text(p + Vector2(0, 28), dist_text(dist))
		return
	# off screen: where the line from the middle meets the padded edge
	var dirv := off.normalized() if off.length() > 0.001 else Vector2.UP
	var k := 1e9
	if absf(off.x) > 0.001:
		k = minf(k, ((r.end.x if off.x > 0.0 else r.position.x) - mid.x) / off.x)
	if absf(off.y) > 0.001:
		k = minf(k, ((r.end.y if off.y > 0.0 else r.position.y) - mid.y) / off.y)
	var q := mid + off * k
	var ang := dirv.angle()
	var tip := q + dirv * 12.0
	var n := Vector2(-dirv.y, dirv.x)
	var pts := PackedVector2Array([tip, q - dirv * 10.0 + n * 11.0, q - dirv * 4.0, q - dirv * 10.0 - n * 11.0])
	var dark := PackedVector2Array()
	for v in pts:
		dark.append(v)
	draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.95))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color(0.05, 0.05, 0.06, 0.8), 1.8, true)
	# the distance sits just inside the arrow, centred on its line, kept on the screen
	var lp := q - dirv * 34.0
	_text(lp, dist_text(dist))


func _text(p: Vector2, s: String) -> void:
	var font := MgStyle.font(2, true)
	var sz := 15
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var vs := get_viewport_rect().size
	var q := Vector2(clampf(p.x - w * 0.5, 8.0, vs.x - w - 8.0), p.y + sz * 0.35)
	draw_string_outline(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0.05, 0.05, 0.06, 0.8))
	draw_string(font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(CREAM.r, CREAM.g, CREAM.b, 0.98))
