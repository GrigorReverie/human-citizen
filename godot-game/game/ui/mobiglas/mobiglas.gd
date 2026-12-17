class_name MobiGlas
extends CanvasLayer
## The captain's wrist device, round 3 (Grigor 2026-12-14: "takes too much of the screen... too many menus").
## A HALF SHEET (his pick on the sketch canvas, 15:10Z): upright it slides up from the bottom over about half the
## screen, sideways it slides in from the right as the right half. The game stays bright and moving around it, and
## the view eases over so the captain stays in sight. FIVE apps in one row of tabs, one screen each, nothing inside
## a menu (Tim): YOU (was Home + Body + Bag), COMMS (+ People), MAP, JOBS (+ Journal), SHIP (+ crew).
## Tactical left the device: TAC is a switch on the normal view (ui/tactics.gd), from the button by the squad faces.
## Opens on the app the situation needs (Lili): Comms when the radio just called, else You.
## Closes on a tap outside, a drag down on the tabs (sideways: a drag right), Esc; Tab or M toggles on a computer.

const APPS := ["you", "comms", "map", "jobs", "ship"]
const NAMES := {"you": "YOU", "comms": "COMMS", "map": "MAP", "jobs": "JOBS", "ship": "SHIP"}
## old app names (links, rings, tests) land on the app that took them in
const ALIAS := {"home": "you", "body": "you", "bag": "you", "people": "comms", "journal": "jobs"}
const SCRIPTS := {"you": "res://ui/mobiglas/app_you.gd", "comms": "res://ui/mobiglas/app_comms.gd",
		"map": "res://ui/mobiglas/app_map.gd", "jobs": "res://ui/mobiglas/app_jobs.gd", "ship": "res://ui/mobiglas/app_ship.gd"}
const TAB_H := 54.0
const HANDLE_H := 14.0
const SHEET_A := 0.90             # the sheet's glass: a little more solid than a card so the HUD under it never shows
const SWIPE_ZONE := 72.0          # a swipe must start this close to the bottom edge (points)
const SWIPE_UP := 54.0            # and travel this far up
const OPEN_S := 0.22
const SWIPE_MS := 1200            # a slow, deliberate swipe still counts; so does one over at most 8 frames
								  # (a busy phone delivers the drag late); holding the walk stick up does not
const SHUT_DRAG := 60.0           # drag the tabs this far down (sideways: right) and it closes

var main: Node3D
var is_open := false
var current := "you"
var header_text := ""             # what the open app says about itself (tests read it; the sheet shows tabs instead)
var veil: Control
var frame: Control
var tabs: Array = []
var content: Control
var apps := {}
var frame_rect := Rect2()         # where the sheet sits when fully up (tests read it)
var tall := true                  # upright phone: sheet from the bottom; sideways: from the right
var full := false                 # the sheet fills the whole screen (the MAP app: tap the map)
var _anim := 0.0                  # 0 down .. 1 up
var _swipe := {}                  # pointer id -> [start pos, start ms, frame]
var _shut := {}                   # pointer id -> start pos (a drag on the tabs that may close the sheet)
var _lift := Vector2.ZERO         # the view offset we last put on the camera (metres)


# ------------------------------------------------------------------ one tab
class Tab extends Control:
	signal tapped
	var app := ""
	var lit := false
	var badge := false
	var _down := {}

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_PASS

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
			if pos.distance_to(_down[id]) < 14.0:
				tapped.emit()
			_down.erase(id)

	func _draw() -> void:
		var col := MgStyle.AMBER if lit else MgStyle.a(MgStyle.CREAM, 0.80)
		var c := Vector2(size.x * 0.5, 19.0)
		MobiGlas.glyph(self, app, c, 9.0, col)
		var f := MgStyle.font(2, true)
		draw_string(f, Vector2(0, 42.0), String(MobiGlas.NAMES.get(app, app)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, col)
		if lit:
			draw_line(Vector2(size.x * 0.5 - 11.0, 49.0), Vector2(size.x * 0.5 + 11.0, 49.0), MgStyle.AMBER, 2.0, true)
		if badge:
			draw_circle(c + Vector2(13.0, -9.0), 4.0, MgStyle.AMBER)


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
		"you":
			ci.draw_arc(c + Vector2(0, -0.42 * s), 0.36 * s, 0, TAU, 20, col, w, true)
			ci.draw_arc(c + Vector2(0, 1.05 * s), 0.95 * s, PI * 1.12, PI * 1.88, 18, col, w, true)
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


# ------------------------------------------------------------------ the sheet
class Sheet extends Control:
	var tall := true
	var full := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		accept_event()          # taps on the sheet never reach the game

	func _draw() -> void:
		var sb := MgStyle.box(MgStyle.a(MgStyle.GLASS, MobiGlas.SHEET_A), MgStyle.a(MgStyle.CREAM, 0.30), 1, 18)
		var r := Rect2(Vector2.ZERO, size)
		if full:
			sb.set_corner_radius_all(0)
			sb.set_border_width_all(0)
			draw_style_box(sb, r)
		elif tall:
			sb.corner_radius_bottom_left = 0
			sb.corner_radius_bottom_right = 0
			sb.border_width_bottom = 0
			r.size.y += 2.0
			draw_style_box(sb, r)
			draw_line(Vector2(size.x * 0.5 - 20.0, 7.0), Vector2(size.x * 0.5 + 20.0, 7.0), MgStyle.a(MgStyle.CREAM, 0.35), 4.0, true)
		else:
			sb.corner_radius_top_right = 0
			sb.corner_radius_bottom_right = 0
			sb.border_width_right = 0
			r.size.x += 2.0
			draw_style_box(sb, r)
		var y: float = MobiGlas.TAB_H + (MobiGlas.HANDLE_H if tall and not full else float(get_meta("top", 0.0)))
		draw_line(Vector2(14, y), Vector2(size.x - 14.0 - float(get_meta("right", 0.0)), y), MgStyle.a(MgStyle.CREAM, 0.20), 1.0)


func _ready() -> void:
	layer = 6
	veil = Control.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.visible = false
	veil.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION) or (ev is InputEventScreenTouch and ev.pressed):
			close())
	add_child(veil)
	frame = Sheet.new()
	frame.visible = false
	frame.gui_input.connect(_sheet_input)
	add_child(frame)
	for id in APPS:
		var t := Tab.new()
		t.app = id
		var k: String = id
		t.tapped.connect(func(): show_app(k))
		frame.add_child(t)
		tabs.append(t)
	content = Control.new()
	content.clip_contents = true
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.add_child(content)


func _app(id: String) -> Control:
	if apps.has(id):
		return apps[id]
	var a: Control = load(SCRIPTS[id]).new()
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
	return "you"


func open(id := "") -> void:
	if id == "tac" or id == "tactical":
		if main.get("tactics"):
			main.tactics.toggle()
		return
	id = ALIAS.get(id, id)
	if id == "" or not SCRIPTS.has(id):
		id = situation_app()
	if main.hud:
		main.hud.close_card()
		main.hud.close_ship_panel()
		main.hud.close_ring()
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


## the sheet over the whole screen (or back to the half sheet)
func set_full(on: bool) -> void:
	if full == on:
		return
	full = on
	_layout()


func close() -> void:
	if not is_open:
		return
	is_open = false
	full = false
	_shut.clear()
	if main.has_method("note_closed"):
		main.note_closed()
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
	id = ALIAS.get(id, id)
	if not SCRIPTS.has(id):
		return
	current = id
	for k in apps:
		apps[k].visible = k == id
	var a := _app(id)
	a.visible = true
	if a.has_method("opened"):
		a.opened()
	for t in tabs:
		t.lit = t.app == id
		t.queue_redraw()
	_layout()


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
	header_text = t


func blocks_walk() -> bool:
	return is_open or _anim > 0.01


## how much of the screen the sheet covers when up (0..1, tests + Pip's budget)
func cover_share() -> float:
	var vs := get_viewport().get_visible_rect().size
	return frame_rect.size.x * minf(frame_rect.size.y, vs.y - frame_rect.position.y) / (vs.x * vs.y)


# ------------------------------------------------------------------ layout + animation (real time, not game time)
func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	var goal := 1.0 if is_open else 0.0
	_anim = move_toward(_anim, goal, real / OPEN_S)
	if not is_open and _anim <= 0.0:
		veil.visible = false
		frame.visible = false
	_lift_view()
	# badges: Comms when there is radio you have not read, You while the character icon glows
	var sp = main.hud.speech if main.hud else null
	for t in tabs:
		var b := false
		if t.app == "comms" and sp:
			b = sp.unread_radio > 0
		elif t.app == "you" and main.get("vitals"):
			b = main.vitals.alert_key() != ""
		if b != t.badge:
			t.badge = b
			t.queue_redraw()
	if frame.visible:
		_layout()
		var a: Control = apps.get(current)
		if a and a.has_method("tick"):
			a.tick(real)


## the view eases over so the captain stays in the part of the screen the sheet leaves free (Tim)
func _lift_view() -> void:
	var rig = main.get("rig")
	if rig == null or rig.camera == null:
		return
	var vs := get_viewport().get_visible_rect().size
	var ease := 1.0 - pow(1.0 - _anim, 3.0)
	var mpp: float = rig.camera.size / maxf(vs.y, 1.0)       # metres per screen point
	var want := Vector2.ZERO
	if frame_rect.size != Vector2.ZERO and not full:
		if tall:
			want.y = -frame_rect.size.y * 0.5 * mpp * ease
		else:
			want.x = (vs.x - frame_rect.position.x) * 0.5 * mpp * ease
	if want.distance_to(_lift) > 0.001:
		_lift = want
		rig.camera.h_offset = want.x
		rig.camera.v_offset = want.y


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var sa: Vector4 = main.safe
	tall = vs.y >= vs.x
	frame.tall = tall and not full
	frame.full = full
	var r: Rect2
	if full:
		r = Rect2(Vector2.ZERO, vs)
	elif tall:
		var h := clampf(vs.y * 0.47, 330.0, 560.0)
		var w := minf(vs.x, 820.0)
		r = Rect2((vs.x - w) * 0.5, vs.y - h, w, h)
	else:
		var w2 := clampf(vs.x * 0.46, 330.0, 480.0) + sa.y
		r = Rect2(vs.x - w2, 0, w2, vs.y)
	frame_rect = r
	var ease := 1.0 - pow(1.0 - _anim, 3.0)
	if full:
		frame.position = r.position
	elif tall:
		frame.position = Vector2(r.position.x, r.position.y + (1.0 - ease) * (r.size.y + 12.0))
	else:
		frame.position = Vector2(r.position.x + (1.0 - ease) * (r.size.x + 12.0), r.position.y)
	frame.size = r.size
	frame.set_meta("top", sa.x + 6.0)
	frame.set_meta("right", sa.y if (full or not tall) else 0.0)
	var top := HANDLE_H if (tall and not full) else sa.x + 6.0
	var right := 10.0 + (sa.y if (full or not tall) else 0.0)
	var bottom := maxf(10.0, sa.z) + 4.0
	var tw := (r.size.x - 10.0 - right) / float(tabs.size())
	for i in tabs.size():
		var t: Tab = tabs[i]
		t.position = Vector2(10.0 + i * tw, top)
		t.size = Vector2(tw, TAB_H)
	content.position = Vector2(14.0, top + TAB_H + 10.0)
	content.size = Vector2(r.size.x - 14.0 - right - 4.0, r.size.y - top - TAB_H - 10.0 - bottom)
	var a: Control = apps.get(current)
	if a:
		a.position = Vector2.ZERO
		a.size = content.size
		if a.has_method("relayout"):
			a.relayout(content.size)
	frame.queue_redraw()


## a drag down on the tabs / handle closes the sheet (sideways: a drag to the right)
func _sheet_input(ev: InputEvent) -> void:
	var id := -99
	var pos := Vector2.ZERO
	var pressed := false
	var drag := false
	if ev is InputEventScreenTouch:
		id = ev.index
		pos = ev.position
		pressed = ev.pressed
	elif ev is InputEventScreenDrag:
		id = ev.index
		pos = ev.position
		drag = true
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
		id = -1
		pos = ev.position
		pressed = ev.pressed
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and _shut.has(-1):
		id = -1
		pos = ev.position
		drag = true
	if id == -99:
		return
	if drag:
		if _shut.has(id):
			var d: Vector2 = pos - _shut[id]
			if (tall and d.y > SHUT_DRAG and absf(d.x) < d.y) or (not tall and d.x > SHUT_DRAG and absf(d.y) < d.x):
				_shut.clear()
				close()
		return
	if full:
		return
	var top: float = HANDLE_H if tall else main.safe.x + 6.0
	if pressed and pos.y <= top + TAB_H:
		_shut[id] = pos
	elif not pressed:
		_shut.erase(id)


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
