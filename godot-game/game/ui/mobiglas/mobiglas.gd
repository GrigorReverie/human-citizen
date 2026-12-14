class_name MobiGlas
extends CanvasLayer
## The captain's wrist device (approved layouts + Look A "Clean glass", Grigor 2026-12-13/14).
## One frame for every app: the game stays visible but dimmed around it, apps sit in a rail on the left, the app on
## the right. It comes up when you swipe up from the bottom edge (his C3x pick), and a tap outside closes it
## (project rule). It opens on the app the situation needs (Lili): Comms when the radio just called, Body when the
## character icon glows, otherwise Home. While Tactical is open the game runs at a fifth of its speed.
## Keys on a computer: Tab or M opens / closes, Esc closes.
## Each app is its own script under ui/mobiglas/ (Gale: built one at a time). Round 1: Home, Body, Tactical real;
## Comms shows the radio log; Map, Journal, Jobs, Bag, Ship and People are empty panels for later rounds.

const APPS := ["home", "body", "comms", "map", "journal", "jobs", "bag", "ship", "people", "tac"]
const NAMES := {"home": "HOME", "body": "BODY", "comms": "COMMS", "map": "MAP", "journal": "JOURNAL", "jobs": "JOBS",
		"bag": "BAG", "ship": "SHIP", "people": "PEOPLE", "tac": "TACTICAL"}
const SCRIPTS := {"home": "res://ui/mobiglas/app_home.gd", "body": "res://ui/mobiglas/app_body.gd",
		"comms": "res://ui/mobiglas/app_comms.gd", "tac": "res://ui/mobiglas/app_tac.gd"}
const RAIL_W := 54.0
const ICON := 36.0
const HEAD_H := 44.0
const SLOW := 0.2                 # Tactical: game speed while open (Grigor: time slows to about 1/5)
const SWIPE_ZONE := 72.0          # a swipe must start this close to the bottom edge (points)
const SWIPE_UP := 54.0            # and travel this far up
const OPEN_S := 0.22
const SWIPE_MS := 1200            # a slow, deliberate swipe still counts; so does one over at most 8 frames
								  # (a busy phone delivers the drag late); holding the walk stick up does not

var main: Node3D
var is_open := false
var current := "home"
var veil: ColorRect
var frame: Control
var rail_box: VBoxContainer
var rail_scroll: ScrollContainer
var rail: Array = []
var title: Label
var close_btn: Control
var content: Control
var apps := {}
var frame_rect := Rect2()         # where the frame sits when fully up (tests read it)
var _anim := 0.0                  # 0 down .. 1 up
var _slowed := false
var _swipe := {}                  # pointer id -> [start pos, start ms]


# ------------------------------------------------------------------ rail icon
class RailIcon extends Control:
	signal tapped
	var app := ""
	var lit := false
	var badge := false
	var dia := MobiGlas.ICON
	var _down := {}

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(MobiGlas.RAIL_W, MobiGlas.ICON + 2.0)

	func _gui_input(ev: InputEvent) -> void:
		var id := -99
		var pressed := false
		var pos := Vector2.ZERO
		if ev is InputEventScreenTouch:
			id = ev.index
			pressed = ev.pressed
			pos = ev.position
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			id = -1
			pressed = ev.pressed
			pos = ev.position
		if id == -99:
			return
		if pressed:
			_down[id] = pos
		elif _down.has(id):
			# a drag that scrolled the rail is not a tap
			if pos.distance_to(_down[id]) < 14.0:
				tapped.emit()
			_down.erase(id)

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var r := dia * 0.5
		var col := MgStyle.AMBER if lit else MgStyle.a(MgStyle.CREAM, 0.72)
		draw_circle(c, r, Color(0.09, 0.09, 0.10, 0.6 if lit else 0.35))
		draw_arc(c, r - 0.5, 0, TAU, 40, MgStyle.a(col, 0.95 if lit else 0.5), 1.25, true)
		MobiGlas.glyph(self, app, c, 8.0 * dia / MobiGlas.ICON, col)
		if badge:
			draw_circle(c + Vector2(r * 0.72, -r * 0.72), 4.0, MgStyle.AMBER)


## the little line icons (Tim: one hairline weight, 16 pt box)
static func glyph(ci: CanvasItem, app: String, c: Vector2, s: float, col: Color) -> void:
	var w := 1.4
	match app:
		"home":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s, -0.1 * s), c + Vector2(0, -s), c + Vector2(s, -0.1 * s)]), col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.7 * s, -0.3 * s), c + Vector2(-0.7 * s, 0.85 * s), c + Vector2(0.7 * s, 0.85 * s), c + Vector2(0.7 * s, -0.3 * s)]), col, w, true)
			ci.draw_line(c + Vector2(-0.2 * s, 0.85 * s), c + Vector2(-0.2 * s, 0.25 * s), col, w)
			ci.draw_line(c + Vector2(0.2 * s, 0.25 * s), c + Vector2(0.2 * s, 0.85 * s), col, w)
			ci.draw_line(c + Vector2(-0.2 * s, 0.25 * s), c + Vector2(0.2 * s, 0.25 * s), col, w)
		"body":
			ci.draw_arc(c + Vector2(0, -0.62 * s), 0.3 * s, 0, TAU, 20, col, w, true)
			ci.draw_line(c + Vector2(0, -0.3 * s), c + Vector2(0, 0.35 * s), col, w)
			ci.draw_line(c + Vector2(-0.6 * s, -0.1 * s), c + Vector2(0.6 * s, -0.1 * s), col, w)
			ci.draw_line(c + Vector2(0, 0.35 * s), c + Vector2(-0.4 * s, s), col, w)
			ci.draw_line(c + Vector2(0, 0.35 * s), c + Vector2(0.4 * s, s), col, w)
		"comms":
			ci.draw_circle(c + Vector2(0, 0.25 * s), 0.16 * s, col)
			ci.draw_arc(c + Vector2(0, 0.25 * s), 0.55 * s, -PI * 0.8, -PI * 0.2, 12, col, w, true)
			ci.draw_arc(c + Vector2(0, 0.25 * s), 0.95 * s, -PI * 0.8, -PI * 0.2, 16, col, w, true)
		"map":
			var pts := PackedVector2Array([c + Vector2(-s, -0.7 * s), c + Vector2(-0.33 * s, -s), c + Vector2(0.33 * s, -0.7 * s), c + Vector2(s, -s),
					c + Vector2(s, 0.7 * s), c + Vector2(0.33 * s, s), c + Vector2(-0.33 * s, 0.7 * s), c + Vector2(-s, s), c + Vector2(-s, -0.7 * s)])
			ci.draw_polyline(pts, col, w, true)
			ci.draw_line(c + Vector2(-0.33 * s, -s), c + Vector2(-0.33 * s, 0.7 * s), col, 1.0)
			ci.draw_line(c + Vector2(0.33 * s, -0.7 * s), c + Vector2(0.33 * s, s), col, 1.0)
		"journal":
			ci.draw_rect(Rect2(c + Vector2(-0.7 * s, -s), Vector2(1.4 * s, 2.0 * s)), col, false, w)
			ci.draw_line(c + Vector2(-0.4 * s, -s), c + Vector2(-0.4 * s, s), col, 1.0)
			for k in 3:
				ci.draw_line(c + Vector2(-0.15 * s, (-0.45 + k * 0.4) * s), c + Vector2(0.5 * s, (-0.45 + k * 0.4) * s), col, 1.0)
		"jobs":
			ci.draw_rect(Rect2(c + Vector2(-0.75 * s, -0.8 * s), Vector2(1.5 * s, 1.8 * s)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-0.3 * s, -s), Vector2(0.6 * s, 0.35 * s)), col, false, 1.0)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.35 * s, 0.15 * s), c + Vector2(-0.05 * s, 0.45 * s), c + Vector2(0.45 * s, -0.2 * s)]), col, w, true)
		"bag":
			ci.draw_rect(Rect2(c + Vector2(-0.7 * s, -0.55 * s), Vector2(1.4 * s, 1.55 * s)), col, false, w)
			ci.draw_arc(c + Vector2(0, -0.55 * s), 0.35 * s, PI, TAU, 10, col, w, true)
			ci.draw_line(c + Vector2(-0.7 * s, 0.05 * s), c + Vector2(0.7 * s, 0.05 * s), col, 1.0)
		"ship":
			ci.draw_polyline(PackedVector2Array([c + Vector2(s, 0), c + Vector2(0.2 * s, -0.45 * s), c + Vector2(-s, -0.45 * s), c + Vector2(-0.75 * s, 0),
					c + Vector2(-s, 0.45 * s), c + Vector2(0.2 * s, 0.45 * s), c + Vector2(s, 0)]), col, w, true)
		"people":
			ci.draw_arc(c + Vector2(-0.38 * s, -0.35 * s), 0.27 * s, 0, TAU, 16, col, w, true)
			ci.draw_arc(c + Vector2(0.42 * s, -0.45 * s), 0.27 * s, 0, TAU, 16, col, w, true)
			ci.draw_arc(c + Vector2(-0.38 * s, 0.75 * s), 0.55 * s, PI * 1.1, PI * 1.9, 12, col, w, true)
			ci.draw_arc(c + Vector2(0.42 * s, 0.65 * s), 0.55 * s, PI * 1.1, PI * 1.9, 12, col, w, true)
		"tac":
			ci.draw_arc(c, 0.62 * s, 0, TAU, 28, col, w, true)
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				ci.draw_line(c + d * 0.35 * s, c + d * 1.05 * s, col, w)
			ci.draw_circle(c, 0.12 * s, col)


# ------------------------------------------------------------------ the frame
class Frame extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		accept_event()          # taps on the frame never reach the game

	func _draw() -> void:
		var sb := MgStyle.box(MgStyle.GLASS, MgStyle.a(MgStyle.CREAM, 0.30), 1, 12)
		sb.corner_radius_bottom_left = 0
		sb.corner_radius_bottom_right = 0
		draw_style_box(sb, Rect2(Vector2.ZERO, size + Vector2(0, 2)))
		draw_line(Vector2(MobiGlas.RAIL_W + 8.0, 0), Vector2(MobiGlas.RAIL_W + 8.0, size.y), MgStyle.a(MgStyle.CREAM, 0.18), 1.0)


class CloseBtn extends Control:
	signal tapped

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = Vector2(44, 44)

	func _gui_input(ev: InputEvent) -> void:
		if (ev is InputEventScreenTouch and not ev.pressed) or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION):
			accept_event()
			tapped.emit()

	func _draw() -> void:
		var c := size * 0.5
		draw_arc(c, 11.0, 0, TAU, 32, MgStyle.a(MgStyle.CREAM, 0.6), 1.2, true)
		var k := 4.0
		draw_line(c + Vector2(-k, -k), c + Vector2(k, k), MgStyle.a(MgStyle.CREAM, 0.85), 1.3, true)
		draw_line(c + Vector2(k, -k), c + Vector2(-k, k), MgStyle.a(MgStyle.CREAM, 0.85), 1.3, true)


func _ready() -> void:
	layer = 6
	veil = ColorRect.new()
	veil.color = MgStyle.DIM
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.visible = false
	veil.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION) or (ev is InputEventScreenTouch and ev.pressed):
			close())
	add_child(veil)
	frame = Frame.new()
	frame.visible = false
	add_child(frame)
	rail_scroll = ScrollContainer.new()
	rail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	frame.add_child(rail_scroll)
	rail_box = VBoxContainer.new()
	rail_box.add_theme_constant_override("separation", 2)
	rail_scroll.add_child(rail_box)
	for id in APPS:
		var ri := RailIcon.new()
		ri.app = id
		var k: String = id
		ri.tapped.connect(func(): show_app(k))
		rail_box.add_child(ri)
		rail.append(ri)
	title = MgStyle.label("", 14, MgStyle.CREAM, 1, true)
	title.clip_text = true
	frame.add_child(title)
	close_btn = CloseBtn.new()
	close_btn.tapped.connect(close)
	frame.add_child(close_btn)
	content = Control.new()
	content.clip_contents = true
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.add_child(content)


func _app(id: String) -> Control:
	if apps.has(id):
		return apps[id]
	var a: Control
	if SCRIPTS.has(id):
		a = load(SCRIPTS[id]).new()
	else:
		a = load("res://ui/mobiglas/app_empty.gd").new()
		a.set("app", id)
	a.set("mg", self)
	a.set("main", main)
	a.visible = false
	content.add_child(a)
	apps[id] = a
	if a.has_method("build"):
		a.build()
	return a


## the app the situation needs (Lili)
func situation_app() -> String:
	var sp = main.hud.speech if main.hud else null
	if sp and sp.pill.visible and sp.pill.expanded():
		return "comms"
	if main.get("vitals") and main.vitals.icon_glow():
		return "body"
	return "home"


func open(id := "") -> void:
	if id == "":
		id = situation_app()
	if main.hud:
		main.hud.close_card()
		main.hud.close_ship_panel()
	if main.ui and main.ui.open:
		main.ui.show_panel(false)
	if main.touch:
		main.touch._end_stick()
		if main.touch.has_method("_end_r"):
			main.touch._end_r()
	is_open = true
	veil.visible = true
	frame.visible = true
	show_app(id)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_set_slow(false)
	for a in apps.values():
		if a.has_method("closed"):
			a.closed()


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func show_app(id: String) -> void:
	if not is_open:
		return
	current = id
	for k in apps:
		apps[k].visible = k == id
	var a := _app(id)
	a.visible = true
	if a.has_method("opened"):
		a.opened()
	for ri in rail:
		ri.lit = ri.app == id
		ri.queue_redraw()
	_set_slow(id == "tac")
	_layout()


func _set_slow(on: bool) -> void:
	if on and not _slowed:
		_slowed = true
		Engine.time_scale = SLOW
	elif not on and _slowed:
		_slowed = false
		Engine.time_scale = 1.0


## the Brask's hull: 1 = clean, 0 = every zone wrecked
func ship_hull() -> float:
	var ship: Brask = main.ship
	var zs: Array = ship.model.zones.keys() if ship.model else []
	if zs.is_empty():
		return 1.0
	var tot := 0.0
	for z in zs:
		tot += float(ship.levels.get(z, 0))
	return 1.0 - tot / (3.0 * zs.size())


func header(t: String) -> void:
	title.text = t


func blocks_walk() -> bool:
	return is_open or _anim > 0.01


# ------------------------------------------------------------------ layout + animation (real time, not game time)
func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	var goal := 1.0 if is_open else 0.0
	_anim = move_toward(_anim, goal, real / OPEN_S)
	if not is_open and _anim <= 0.0:
		veil.visible = false
		frame.visible = false
	veil.modulate.a = _anim
	# badges: Comms when there is radio you have not read, Body while the character icon glows
	var sp = main.hud.speech if main.hud else null
	for ri in rail:
		var b := false
		if ri.app == "comms" and sp:
			b = sp.unread_radio > 0
		elif ri.app == "body" and main.get("vitals"):
			b = main.vitals.alert_key() != ""
		if b != ri.badge:
			ri.badge = b
			ri.queue_redraw()
	if frame.visible:
		_layout()
		var a: Control = apps.get(current)
		if a and a.has_method("tick"):
			a.tick(real)


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var sa: Vector4 = main.safe
	var ml := 8.0 + sa.w
	var mr := 8.0 + sa.y
	var mt := 10.0 + sa.x
	var tall := vs.y > vs.x
	var w := minf(vs.x - ml - mr, 820.0)
	var top := mt + (36.0 if tall else 0.0)
	var r := Rect2((vs.x - w) * 0.5, top, w, vs.y - top)
	# keep clear of the notch in landscape: the centred frame must not reach into the side insets
	if r.position.x < ml:
		r.position.x = ml
	frame_rect = r
	var ease := 1.0 - pow(1.0 - _anim, 3.0)
	frame.position = Vector2(r.position.x, r.position.y + (1.0 - ease) * (vs.y - r.position.y + 10.0))
	frame.size = r.size
	var mb := maxf(10.0, sa.z)
	var inner_h := r.size.y - mb
	rail_scroll.position = Vector2(4, 6)
	rail_scroll.size = Vector2(RAIL_W, inner_h - 6.0)
	# ten icons: 36 pt when there is room, down to 32 on a short (sideways) phone, spread over the rail; else they scroll
	var icon := clampf((inner_h - 12.0) / float(rail.size()) - 2.0, 32.0, ICON)
	var need := rail.size() * (icon + 2.0)
	var gap := clampf((inner_h - 12.0 - need) / float(rail.size() - 1), 0.0, 14.0)
	rail_box.add_theme_constant_override("separation", int(gap))
	for ri in rail:
		if absf(ri.custom_minimum_size.y - icon - 2.0) > 0.5:
			ri.custom_minimum_size = Vector2(RAIL_W, icon + 2.0)
			ri.dia = icon
			ri.queue_redraw()
	var cx := RAIL_W + 18.0
	title.position = Vector2(cx, 12)
	title.size = Vector2(r.size.x - cx - 56.0, 22)
	close_btn.position = Vector2(r.size.x - 50.0, 2)
	content.position = Vector2(cx, HEAD_H + 4.0)
	content.size = Vector2(r.size.x - cx - 12.0, inner_h - HEAD_H - 8.0)
	var a: Control = apps.get(current)
	if a:
		a.position = Vector2.ZERO
		a.size = content.size
		if a.has_method("relayout"):
			a.relayout(content.size)


# ------------------------------------------------------------------ swipe up from the bottom edge
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB or event.physical_keycode == KEY_M:
			toggle()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_ESCAPE and is_open:
			close()
			get_viewport().set_input_as_handled()
		return
	if is_open:
		return
	var id := -99
	var pos := Vector2.ZERO
	var pressed := false
	var drag := false
	if event is InputEventScreenTouch:
		id = event.index
		pos = event.position
		pressed = event.pressed
	elif event is InputEventScreenDrag:
		id = event.index
		pos = event.position
		drag = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		id = -1
		pos = event.position
		pressed = event.pressed
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _swipe.has(-1):
		id = -1
		pos = event.position
		drag = true
	if id == -99:
		return
	var vs := get_viewport().get_visible_rect().size
	if drag:
		if _swipe.has(id):
			var s: Array = _swipe[id]
			var d: Vector2 = pos - s[0]
			var quick: bool = Time.get_ticks_msec() - int(s[1]) < SWIPE_MS or Engine.get_process_frames() - int(s[2]) <= 8
			if -d.y >= SWIPE_UP and absf(d.x) < -d.y * 0.8 and quick:
				_swipe.clear()
				open()
				get_viewport().set_input_as_handled()
		return
	if pressed:
		# start: near the bottom edge, middle half of the screen, not on a HUD button
		if pos.y >= vs.y - SWIPE_ZONE - main.safe.z and absf(pos.x - vs.x * 0.5) < vs.x * 0.26 and not main.hud.point_on_button(pos):
			_swipe[id] = [pos, Time.get_ticks_msec(), Engine.get_process_frames()]
	else:
		_swipe.erase(id)


## tests: the swipe recogniser on its own (start, end) in screen points
func test_swipe(a: Vector2, b: Vector2) -> bool:
	var vs := get_viewport().get_visible_rect().size
	if not (a.y >= vs.y - SWIPE_ZONE - main.safe.z and absf(a.x - vs.x * 0.5) < vs.x * 0.26 and not main.hud.point_on_button(a)):
		return false
	var d := b - a
	return -d.y >= SWIPE_UP and absf(d.x) < -d.y * 0.8
