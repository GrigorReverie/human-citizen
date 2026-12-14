extends CanvasLayer
## Phone controls, minimal on screen:
##  - on foot: put a finger anywhere on the left 2/3 and drag: a stick appears under it (push far to run)
##  - flying (in the seat, in the air): TWO floating sticks, the old game's twin sticks. Each appears where its thumb
##    lands in the lower 60% of the screen: the left half is the move stick (a round pad), the right half the height
##    stick (a tall slider that leans sideways). Stick feel (Menu > PLAY > STICK FEEL) can swap them.
##  - two fingers: pinch to zoom (flying: both fingers in the upper part of the screen)
## On a computer: WASD or arrows to walk, Shift to run, mouse wheel or +/- to zoom. Flying: WASD = move stick,
## arrows = height stick, Space / C climb and sink.

var main: Node3D
var stick := Vector2.ZERO        # left / walk stick (screen: x right, y down), raw
var stick_r := Vector2.ZERO      # right stick, raw
var r_held := false
var _stick_id := -1
var _r_id := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _r_origin := Vector2.ZERO
var _r_knob := Vector2.ZERO
var _touches := {}
var _pinch_dist := 0.0
var _draw: Control
const RADIUS := 55.0
const STICK_TOP := 0.4           # flying: sticks start below this fraction of the screen height


func _ready() -> void:
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)


func radius() -> float:
	return StickFeel.radius


## flying from a seat: twin sticks
func twin() -> bool:
	if main == null:
		return false
	var t2: Variant = main.get("t20")
	if t2 != null and t2.flying and t2.phase != "parked":
		return true
	return main.captain.mode == "seat" and main.flight.phase == "air"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_touches[event.index] = event.position
		var vs := get_viewport().get_visible_rect().size
		if twin():
			if main.ui.blocks_walk() or event.position.y < vs.y * STICK_TOP:
				_maybe_pinch()
			elif event.position.x < vs.x * 0.5:
				if _stick_id == -1:
					_stick_id = event.index
					_origin = event.position
					_knob = event.position
			elif _r_id == -1:
				_r_id = event.index
				_r_origin = event.position
				_r_knob = event.position
				r_held = true
		elif _touches.size() == 2:
			_end_stick()
			_maybe_pinch()
		elif _stick_id == -1 and not main.ui.blocks_walk() and event.position.x < vs.x * 0.66:
			_stick_id = event.index
			_origin = event.position
			_knob = event.position
		_draw.queue_redraw()


func _maybe_pinch() -> void:
	var free := []
	for k in _touches:
		if k != _stick_id and k != _r_id:
			free.append(_touches[k])
	if free.size() == 2:
		_pinch_dist = free[0].distance_to(free[1])


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not event.pressed:
			_touches.erase(event.index)
			if event.index == _stick_id:
				_end_stick()
			if event.index == _r_id:
				_end_r()
			_draw.queue_redraw()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		var R := radius()
		if event.index == _stick_id:
			var v: Vector2 = event.position - _origin
			if v.length() > R:
				v = v.normalized() * R
			_knob = _origin + v
			stick = v / R
			_draw.queue_redraw()
		elif event.index == _r_id:
			# the slider: up / down along its length (1.3 x the stick), sideways leans it
			var v: Vector2 = event.position - _r_origin
			var ry := clampf(v.y / (R * 1.3), -1.0, 1.0)
			var rx := clampf(v.x / R, -1.0, 1.0)
			_r_knob = _r_origin + Vector2(rx * R, ry * R * 1.3)
			stick_r = Vector2(rx, ry)
			_draw.queue_redraw()
		else:
			var free := []
			for k in _touches:
				if k != _stick_id and k != _r_id:
					free.append(_touches[k])
			if free.size() >= 2:
				var d: float = free[0].distance_to(free[1])
				if _pinch_dist > 10.0 and d > 10.0:
					main.rig.zoom_by(_pinch_dist / d)
				_pinch_dist = d


func _end_stick() -> void:
	_stick_id = -1
	stick = Vector2.ZERO
	_draw.queue_redraw()


func _end_r() -> void:
	_r_id = -1
	stick_r = Vector2.ZERO
	r_held = false
	_draw.queue_redraw()


func _process(_delta: float) -> void:
	# leaving the seat or landing drops a held flying stick
	if _r_id != -1 and not twin():
		_end_r()


const LINE := Color(0.94, 0.9, 0.83, 0.55)
const FILL := Color(0.94, 0.9, 0.83, 0.35)
const RIM := Color(0.94, 0.9, 0.83, 0.8)


func _on_draw() -> void:
	var R := radius()
	if _stick_id != -1:
		_draw.draw_arc(_origin, R, 0, TAU, 48, LINE, 1.5, true)
		_draw.draw_circle(_knob, R * 0.4, FILL)
		_draw.draw_arc(_knob, R * 0.4, 0, TAU, 32, RIM, 1.5, true)
	if _r_id != -1:
		# the height slider: a tall capsule that leans from its bottom towards the thumb
		var lean := stick_r.x * 0.55
		var half := R * 1.3
		var bottom := _r_origin + Vector2(0, half)
		var dir := Vector2(0, -1).rotated(lean)
		var top := bottom + dir * half * 2.0
		var w := R * 0.42
		var nrm := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array()
		for i in 13:
			var a := PI * i / 12.0
			pts.append(top + (nrm * cos(a) + dir * sin(a)) * w)
		for i in 13:
			var a := PI + PI * i / 12.0
			pts.append(bottom + (nrm * cos(a) + dir * sin(a)) * w)
		pts.append(pts[0])
		_draw.draw_polyline(pts, LINE, 1.5, true)
		var mid := bottom + dir * half
		_draw.draw_line(mid - nrm * w * 0.6, mid + nrm * w * 0.6, Color(LINE.r, LINE.g, LINE.b, 0.4), 1.0, true)
		var k := mid + dir * (-stick_r.y) * half
		_draw.draw_circle(k, R * 0.36, FILL)
		_draw.draw_arc(k, R * 0.36, 0, TAU, 32, RIM, 1.5, true)
