extends CanvasLayer
## Phone controls, minimal on screen:
##  - on foot, TAP TO MOVE (round 1, the default; Grigor 2026-12-14 "Tap and hold I like"): nothing on screen.
##      tap the ground = he walks there (hud.world_tap), double tap = he runs there
##      drag anywhere = steer him directly, like the old stick but invisible (push far to run)
##      press and hold still (0.4 s) = the action menu round that spot (hud.open_ring); it stays open, tap an option
##      the corner switch (bottom left) flips to the old stick and back; remembered on the device (StickFeel.foot)
##      with squad faces selected: tap = send them; hold on a spot + drag = send them there in a line facing the drag
##      a faint ring where the tap landed, gone in half a second (no markers in the live view)
##  - on foot, OLD STICK (Menu > PLAY > SETTINGS, link move=stick): put a finger on the left 2/3 and drag: a stick
##    appears under it (push far to run)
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
const ACTION_TOP := 0.3          # Action mode: the sticks start below this fraction of the screen height
const STICK_TOP := 0.4           # flying: sticks start below this fraction of the screen height
const DRAG := 14.0               # tap to move: a finger that moves this far is a hold-drag, not a tap
const PING_S := 0.5
const HOLD_S := 0.4              # tap mode: a finger held still this long opens the action menu at that spot
var _f_ms := 0
var scheme := "tap"              # on foot: "tap" (tap to move + hold to steer) | "stick" (the old floating stick)
var _f_id := -1                  # tap to move: a finger down that is not yet a tap or a drag
var _f_start := Vector2.ZERO
var _arc := false                # squad hold-drag in progress
var _arc_gp := {}                # where it started: {m, p}
var _arc_to := Vector2.ZERO      # finger now (screen)
var _pend_gp := {}               # the staged order's spot (drawn while its panel is up)
var _ping := {}                  # {m, p, t}


func _ready() -> void:
	StickFeel.load_once()
	scheme = StickFeel.foot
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
		elif _touches.size() == 2 and not (scheme == "action" and (_stick_id != -1 or _r_id != -1)):
			_end_stick()
			_f_id = -1
			_arc = false
			_maybe_pinch()
		elif scheme == "action":
			# Action mode (Grigor 2026-12-18): left thumb walks, right thumb looks; taps on the world do nothing
			if not main.hud.action_on() or main.ui.blocks_walk() or main.just_closed() or event.position.y < vs.y * ACTION_TOP or event.position.y > action_floor():
				pass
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
		elif scheme == "tap":
			if _stick_id == -1 and _f_id == -1 and not main.blocks_walk() and not main.just_closed():
				_f_id = event.index
				_f_start = event.position
				_f_ms = Time.get_ticks_msec()
		elif _stick_id == -1 and not main.ui.blocks_walk() and not main.just_closed() and event.position.x < vs.x * 0.66:
			_stick_id = event.index
			_origin = event.position
			_knob = event.position
		_draw.queue_redraw()


## Action mode: the lowest screen y a stick may start at (the bar and its open row are HUD)
func action_floor() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ab: ActionBar = main.hud.action_bar
	return ab.area.end.y - ActionBar.BAR_H - ActionBar.GAP - (ActionBar.BAR_H + ActionBar.GAP if ab.cat != "" else 0.0) if ab != null else vs.y


## Action mode: the right stick is held and pushed far enough to turn him
func look_active() -> bool:
	return scheme == "action" and _r_id != -1 and stick_r.length() > 0.25 and not twin()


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
			if event.index == _f_id:
				_f_id = -1
				if _arc:
					_end_arc(true)
			if event.index == _stick_id:
				_end_stick()
			if event.index == _r_id:
				_end_r()
			_draw.queue_redraw()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		var R := radius()
		if event.index == _f_id and _stick_id == -1 and not _arc:
			_finger_moved(event.position)
		if event.index == _f_id and _arc:
			_arc_to = event.position
			_draw.queue_redraw()
		elif event.index == _stick_id:
			var v: Vector2 = event.position - _origin
			if v.length() > R:
				v = v.normalized() * R
			_knob = _origin + v
			stick = v / R
			_draw.queue_redraw()
		elif event.index == _r_id and scheme == "action" and not twin():
			var vl: Vector2 = event.position - _r_origin
			if vl.length() > R:
				vl = vl.normalized() * R
			_r_knob = _r_origin + vl
			stick_r = vl / R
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


## tap to move: the first finger has moved past DRAG. Which kind of drag is it?
func _finger_moved(pos: Vector2) -> void:
	var d := pos - _f_start
	if d.length() < DRAG:
		return
	var vs := get_viewport().get_visible_rect().size
	var safe_b: float = main.safe.z if main.get("safe") != null else 0.0
	var in_swipe := _f_start.y >= vs.y - MobiGlas.SWIPE_ZONE - safe_b and absf(_f_start.x - vs.x * 0.5) < vs.x * 0.26
	if in_swipe and -d.y > absf(d.x):
		_f_id = -1               # the device swipe from the bottom edge: leave it to the mobiGlas
		return
	if main.blocks_walk():
		_f_id = -1
		return
	if not main.people.selected().is_empty():
		_arc_gp = main.hud.ground_point(_f_start)
		if _arc_gp.is_empty():
			_f_id = -1
			return
		_arc = true
		_arc_to = pos
		_draw.queue_redraw()
		return
	if main.captain.mode == "seat":
		_f_id = -1
		return
	# steer: the invisible stick, centred where the finger first landed
	_stick_id = _f_id
	_origin = _f_start
	var v: Vector2 = pos - _origin
	if v.length() > radius():
		v = v.normalized() * radius()
	_knob = _origin + v
	stick = v / radius()


## the squad hold-drag ends: send them to where it started, facing the way it was dragged
func _end_arc(send: bool) -> void:
	_arc = false
	_draw.queue_redraw()
	if not send or _arc_gp.is_empty():
		return
	# the crew demo's staged order: the panel comes up and nothing moves until GO
	main.hud.order_panel.open(_arc_gp["m"], _arc_gp["p"], _arc_facing(), _arc_spacing())
	_pend_gp = _arc_gp.duplicate()
	_draw.queue_redraw()


## the drag direction on the ground (same space as the start point); zero when the drag was too short to mean a way
func _arc_facing() -> Vector2:
	var to: Dictionary = main.hud.ground_point(_arc_to)
	if to.is_empty():
		return Vector2.ZERO
	var a := _space_world(_arc_gp["m"], _arc_gp["p"])
	var b: Vector3 = _space_world("world", to["p"]) if to["m"] == "world" else _space_world("ship", to["p"])
	var w := Vector2(b.x - a.x, b.z - a.z)
	if w.length() < 0.6:
		return Vector2.ZERO
	if _arc_gp["m"] == "ship":
		var lv: Vector3 = main.ship.global_transform.basis.inverse() * Vector3(w.x, 0, w.y)
		return Vector2(lv.x, lv.z).normalized()
	return w.normalized()


## the longer the drag, the wider the line (Grigor 2026-12-15, from the tactics artifact): 1.2 m apart up to 6 m
func _arc_spacing() -> float:
	var to: Dictionary = main.hud.ground_point(_arc_to)
	if to.is_empty() or to["m"] != _arc_gp["m"]:
		return 1.2
	return clampf(((to["p"] as Vector2) - (_arc_gp["p"] as Vector2)).length() * 0.35, 1.2, 6.0)


func _space_world(m: String, p: Vector2) -> Vector3:
	if m == "ship":
		return main.interior.to_world(p)
	return Vector3(p.x, main.ground_height(p.x, p.y), p.y)


## the faint ring where a tap landed
func ping(m: String, p: Vector2) -> void:
	_ping = {"m": m, "p": p, "t": Time.get_ticks_msec()}
	_draw.queue_redraw()


func _ring_pts(centre: Vector3, r: float) -> PackedVector2Array:
	var cam: Camera3D = main.rig.camera
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(cam.unproject_position(centre + Vector3(cos(a) * r, 0.03, sin(a) * r)))
	return pts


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
	if _r_id != -1 and not twin() and scheme != "action":
		_end_r()
	if scheme == "action" and (_stick_id != -1 or _r_id != -1) and not main.hud.action_on():
		_end_stick()
		_end_r()
	# a card or the device coming up drops a tap-to-move drag
	if (_arc or _f_id != -1) and main.blocks_walk():
		_f_id = -1
		_end_arc(false)
	if not _ping.is_empty() or _arc or main.hud.order_panel.visible or scheme == "action":
		_draw.queue_redraw()
	# tap mode: held still = the action menu at that spot (the finger is then done; letting go leaves it open)
	if _f_id != -1 and _stick_id == -1 and not _arc and scheme == "tap" and Time.get_ticks_msec() - _f_ms >= int(HOLD_S * 1000.0):
		var now: Vector2 = _touches.get(_f_id, _f_start)
		if now.distance_to(_f_start) < DRAG:
			_f_id = -1
			main.hud.open_ring(_f_start)


## the corner switch / Menu: tap mode or the floating stick; remembered on the device
func set_scheme(s: String) -> void:
	scheme = s
	StickFeel.foot = s
	StickFeel.save()
	_f_id = -1
	_arc = false
	_end_stick()
	_end_r()
	if main.captain:
		main.captain.stop_route()


const LINE := Color(0.94, 0.9, 0.83, 0.55)
const FILL := Color(0.94, 0.9, 0.83, 0.35)
const RIM := Color(0.94, 0.9, 0.83, 0.8)


func _on_draw() -> void:
	var R := radius()
	if not _ping.is_empty():
		var age := (Time.get_ticks_msec() - int(_ping["t"])) / 1000.0
		if age >= PING_S:
			_ping = {}
		else:
			var k := age / PING_S
			var c := _space_world(_ping["m"], _ping["p"])
			_draw.draw_polyline(_ring_pts(c, 0.25 + 0.35 * k), Color(LINE.r, LINE.g, LINE.b, 0.7 * (1.0 - k)), 1.5, true)
	if _arc:
		_draw_arc(_arc_gp, _arc_facing(), _arc_spacing(), main.people.selected().size(), OrderPanel.form)
	elif main.hud.order_panel.visible and not main.hud.order_panel.P.is_empty():
		var op: Dictionary = main.hud.order_panel.P
		_draw_arc({"m": op["m"], "p": op["p"]}, op["face"], op["sp"], op["sel"].size(), OrderPanel.form)
	if scheme == "action" and not twin():
		if main.hud.action_on():
			var vs2 := get_viewport().get_visible_rect().size
			var fl := action_floor()
			# idle: two faint rings show where the thumbs go; held: the stick where the thumb landed
			if _stick_id == -1:
				_draw.draw_arc(Vector2(vs2.x * 0.22, fl - 90.0), R, 0, TAU, 48, Color(LINE.r, LINE.g, LINE.b, 0.22), 1.2, true)
			if _r_id == -1:
				_draw.draw_arc(Vector2(vs2.x * 0.78, fl - 90.0), R, 0, TAU, 48, Color(LINE.r, LINE.g, LINE.b, 0.22), 1.2, true)
			if _stick_id != -1:
				_draw.draw_arc(_origin, R, 0, TAU, 48, LINE, 1.5, true)
				_draw.draw_circle(_knob, R * 0.4, FILL)
				_draw.draw_arc(_knob, R * 0.4, 0, TAU, 32, RIM, 1.5, true)
			if _r_id != -1:
				_draw.draw_arc(_r_origin, R, 0, TAU, 48, LINE, 1.5, true)
				_draw.draw_circle(_r_knob, R * 0.4, FILL)
				_draw.draw_arc(_r_knob, R * 0.4, 0, TAU, 32, RIM, 1.5, true)
		return
	if scheme == "tap" and not twin():
		if _stick_id != -1:
			# steering: only a faint dot where the finger first landed
			_draw.draw_arc(_origin, 7.0, 0, TAU, 20, Color(LINE.r, LINE.g, LINE.b, 0.35), 1.2, true)
		return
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


## squad hold-drag: a faint line from the spot the way they will face, and a small ring where each of them will stand
func _draw_arc(gp: Dictionary, face: Vector2, sp: float, n: int, form := "line") -> void:
	var cam: Camera3D = main.rig.camera
	var slots: Array = People.formation(gp["p"], face, n, sp, form)
	var col := Color(LINE.r, LINE.g, LINE.b, 0.6)
	var a := _space_world(gp["m"], gp["p"])
	var sa := cam.unproject_position(a)
	for q in slots:
		_draw.draw_polyline(_ring_pts(_space_world(gp["m"], q), 0.35), col, 1.2, true)
	if face != Vector2.ZERO:
		var fw: Vector3 = Vector3(face.x, 0, face.y)
		if gp["m"] == "ship":
			fw = main.ship.global_transform.basis * fw
		var tip := cam.unproject_position(a + fw * 2.2)
		_draw.draw_line(sa, tip, col, 1.5, true)
		var back := (sa - tip).normalized() * 9.0
		_draw.draw_line(tip, tip + back.rotated(0.5), col, 1.5, true)
		_draw.draw_line(tip, tip + back.rotated(-0.5), col, 1.5, true)
