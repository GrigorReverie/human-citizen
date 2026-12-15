class_name Tactics
extends CanvasLayer
## TACTICS (Grigor 2026-12-14: "full screen so I can give better orders, have better details and more actions...
## almost XCOM"). Its own full-screen mode, opened from the TAC button by the squad faces; it left the mobiGlas.
## LIVE by default (Grigor 16:36Z, replaces the 15:08Z stop-time pick): the game keeps running and a new order takes
## over at once, mid-action. The LIVE / PLAN switch: PLAN pauses the game so you can chain waypoints for several
## people; LIVE plays them out. Contacts and getting hurt show a red banner but never pause by themselves.
##
## Plan: pick someone (their card, or their marker on the ground), pick an order, tap the ground.
##   MOVE / RUN  add a waypoint (tap again for the next one, numbered)
##   COVER       goes to the best shelter near where you tapped (shields show the cover round them: full / half)
##   OVERWATCH   faces where you tapped and watches a 60 degree cone; a contact walking into it stops time
##   FLANK       swings out to the side of where you tapped, then closes in on it
##   BREACH      stacks up at the spot and goes in on GO (no breachable doors on Halden yet: they stack and wait)
##   REGROUP     back to your side (no tap)          HOLD    stays put, clears the plan (no tap)
##   ON CALL     their plan waits on GO until you press SEND during play
## The world view stays (the fixed 3/4 corner camera), zoomed out to fit the squad; drag pans, pinch / wheel zooms.
## Line art on top: paths and numbered waypoints (blue), cover shields, overwatch cones (amber), contacts and the
## lines of sight to them (red). Look A: dark glass, cream hairlines, Barlow Condensed caps, amber for what matters.

const BLUE := Color("8fc3e8")
const RED := Color("e8664f")
const RED_TXT := Color("ff8a73")
const ORDERS := [["move", "Move"], ["run", "Run"], ["cover", "Cover"], ["watch", "Overwatch"], ["flank", "Flank"],
		["breach", "Breach"], ["regroup", "Regroup"], ["hold", "Hold"]]
const NO_TAP := ["regroup", "hold"]
const CONE := 30.0                 # half angle of an overwatch cone, degrees
const CONE_R := 22.0               # metres
const ARRIVE := 1.2

var main: Node3D
var is_open := false
var state := "play"                # play (LIVE) | plan (paused)
var banner := ""                   # why time stopped by itself ("" = you stopped it)
var units: Array = []              # [{who: Person or null (you), steps: [], on_call, released, i, started}]
var sel := 0
var mode := "move"
var board: Board
var ui_root: Control
var _title: Control
var _time: Pill
var _undo: Btn
var _close: Btn
var _roster_box: Container
var _roster_scroll: ScrollContainer
var _cards: Array = []
var _orders: Array = []
var _call: Btn
var _go: GoBtn
var _send: Btn
var _banner_box: PanelContainer
var _banner_lbl: Label
var _rig_target: Node3D
var _rig_goal := 72.0
var _known := {}                   # contacts already seen (watcher instance id / blip count)
var _blips_n := 0
var _health0 := 1.0
var _cover_cache := {}             # "x,z" key of the selected spot -> [[pos, full]]
var _cover_key := ""
var _banner_t := 0.0
var _test: Btn
var _tbtns: Array = []             # PLACE HOSTILE / CLEAR / FIRE on-off
var _test_open := false
var _arm_hostile := false


# ------------------------------------------------------------------ little icons (one hairline weight)
static func glyph(ci: CanvasItem, k: String, c: Vector2, s: float, col: Color, w := 1.6) -> void:
	match k:
		"move":
			ci.draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0.3 * s, -0.6 * s), c + Vector2(s, 0), c + Vector2(0.3 * s, 0.6 * s)]), col, w, true)
		"run":
			for o in [-0.45, 0.35]:
				ci.draw_polyline(PackedVector2Array([c + Vector2((o - 0.35) * s, -0.65 * s), c + Vector2((o + 0.35) * s, 0), c + Vector2((o - 0.35) * s, 0.65 * s)]), col, w, true)
		"cover", "half":
			var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(0.8 * s, -0.7 * s), c + Vector2(0.8 * s, 0), c + Vector2(0.55 * s, 0.55 * s),
					c + Vector2(0, s), c + Vector2(-0.55 * s, 0.55 * s), c + Vector2(-0.8 * s, 0), c + Vector2(-0.8 * s, -0.7 * s), c + Vector2(0, -s)])
			ci.draw_polyline(pts, col, w, true)
			if k == "half":
				ci.draw_line(c + Vector2(-0.8 * s, 0), c + Vector2(0.8 * s, 0), col, w, true)
		"watch":
			var top := PackedVector2Array()
			var bot := PackedVector2Array()
			for i in 13:
				var t := -1.0 + i / 6.0
				top.append(c + Vector2(t * s, -0.55 * s * (1.0 - t * t)))
				bot.append(c + Vector2(t * s, 0.55 * s * (1.0 - t * t)))
			ci.draw_polyline(top, col, w, true)
			ci.draw_polyline(bot, col, w, true)
			ci.draw_arc(c, 0.28 * s, 0, TAU, 14, col, w, true)
		"flank":
			ci.draw_arc(c + Vector2(0.9 * s, 0.9 * s), 1.5 * s, PI, PI * 1.5, 12, col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0.3 * s, -0.95 * s), c + Vector2(0.9 * s, -0.6 * s), c + Vector2(0.4 * s, -0.1 * s)]), col, w, true)
		"breach":
			ci.draw_rect(Rect2(c + Vector2(-0.45 * s, -s), Vector2(0.9 * s, 2.0 * s)), col, false, w)
			for d in [Vector2(-1, -0.5), Vector2(-1, 0.5), Vector2(1, -0.5), Vector2(1, 0.5)]:
				ci.draw_line(c + Vector2(d.x * 0.7 * s, d.y * s), c + Vector2(d.x * 1.05 * s, d.y * 1.3 * s), col, w, true)
		"regroup":
			ci.draw_arc(c, 0.25 * s, 0, TAU, 12, col, w, true)
			for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 1.3)]:
				ci.draw_line(c + d.normalized() * s, c + d.normalized() * 0.45 * s, col, w, true)
		"hold", "pause":
			ci.draw_line(c + Vector2(-0.35 * s, -0.8 * s), c + Vector2(-0.35 * s, 0.8 * s), col, w + 0.4, true)
			ci.draw_line(c + Vector2(0.35 * s, -0.8 * s), c + Vector2(0.35 * s, 0.8 * s), col, w + 0.4, true)
		"call":
			ci.draw_arc(c + Vector2(0, 0.1 * s), 0.85 * s, 0, TAU, 24, col, w, true)
			ci.draw_line(c + Vector2(0, 0.1 * s), c + Vector2(0, -0.4 * s), col, w, true)
			ci.draw_line(c + Vector2(0, 0.1 * s), c + Vector2(0.35 * s, 0.3 * s), col, w, true)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.6 * s, -0.8 * s), c + Vector2(0.8 * s, 0), c + Vector2(-0.6 * s, 0.8 * s)]), col)
		"x":
			ci.draw_line(c + Vector2(-0.6 * s, -0.6 * s), c + Vector2(0.6 * s, 0.6 * s), col, w, true)
			ci.draw_line(c + Vector2(0.6 * s, -0.6 * s), c + Vector2(-0.6 * s, 0.6 * s), col, w, true)
		"tac":
			ci.draw_arc(c, 0.62 * s, 0, TAU, 28, col, w, true)
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				ci.draw_line(c + d * 0.35 * s, c + d * 1.05 * s, col, w)


static func glass(r := 12) -> StyleBoxFlat:
	var sb := MgStyle.box(Color(0.07, 0.07, 0.08, 0.86), MgStyle.a(MgStyle.CREAM, 0.30), 1, r)
	return sb


# ------------------------------------------------------------------ buttons
class Btn extends Control:
	signal tapped
	var key := ""
	var text := ""
	var lit := false
	var main_btn := false          # amber fill
	var round := false
	var col_override := Color(0, 0, 0, 0)
	var _down := {}

	func _init(k := "", t := "") -> void:
		key = k
		text = t
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP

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
		accept_event()
		if pressed:
			_down[id] = true
		elif _down.has(id):
			_down.erase(id)
			if Rect2(Vector2.ZERO, size).grow(8.0).has_point(pos):
				tapped.emit()
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		var pressed := not _down.is_empty()
		var accent := col_override if col_override.a > 0.0 else MgStyle.AMBER
		if main_btn:
			sb.bg_color = accent.darkened(0.15) if pressed else accent
			sb.border_color = accent
		else:
			sb.bg_color = Color(0.17, 0.13, 0.06, 0.95) if lit else Color(0.07, 0.07, 0.08, 0.86 if not pressed else 0.95)
			sb.border_color = accent if lit else MgStyle.a(MgStyle.CREAM, 0.30)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(int(size.y * 0.5) if round else 12)
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		var col: Color = MgStyle.INK if main_btn else (accent if lit else MgStyle.CREAM)
		var f := MgStyle.font(2, true)
		var fs := 10 if size.x < 56.0 else (11 if size.x < 62.0 else 12)
		if key != "" and text != "":
			Tactics.glyph(self, key, Vector2(size.x * 0.5, size.y * 0.5 - 8.0), 8.5, col)
			draw_string(f, Vector2(0, size.y * 0.5 + 16.0), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)
		elif key != "":
			Tactics.glyph(self, key, size * 0.5, 7.0, col)
		else:
			draw_string(f, Vector2(0, size.y * 0.5 + 5.0), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, col)


class GoBtn extends Btn:
	func _draw() -> void:
		var c := size * 0.5
		var R := minf(size.x, size.y) * 0.5
		var accent := col_override if col_override.a > 0.0 else MgStyle.AMBER
		draw_circle(c, R + 4.0, MgStyle.a(accent, 0.22))
		draw_circle(c, R, accent.darkened(0.15) if not _down.is_empty() else accent)
		Tactics.glyph(self, key, c + Vector2(0, -9.0), 9.0, MgStyle.INK)
		draw_string(MgStyle.font(2, true), Vector2(0, c.y + 15.0), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15 if text.length() <= 4 else 12, MgStyle.INK)


class Pill extends Control:
	var text := ""
	var col := Color.WHITE
	var icon := ""

	func _get_minimum_size() -> Vector2:
		var f := MgStyle.font(2, true)
		return Vector2(f.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + (40.0 if icon != "" else 24.0), 32)

	func _draw() -> void:
		var sb := Tactics.glass(16)
		sb.border_color = col
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var x := 12.0
		if icon != "":
			Tactics.glyph(self, icon, Vector2(20, size.y * 0.5), 6.0, col)
			x = 32.0
		draw_string(MgStyle.font(2, true), Vector2(x, size.y * 0.5 + 5.0), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)


## a roster card: face, name, what they will do, health
class Card extends Control:
	signal tapped
	var t
	var u: Dictionary
	var _down := {}

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP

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
		var on: bool = t.units.find(u) == t.sel
		var sb := Tactics.glass(12)
		if on:
			sb.border_color = MgStyle.AMBER
			sb.set_border_width_all(2)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var col: Color = t.unit_color(u)
		var c := Vector2(20, 20)
		draw_circle(c, 12.0, col)
		draw_arc(c, 12.0, 0, TAU, 24, MgStyle.AMBER if on else MgStyle.a(MgStyle.CREAM, 0.7), 1.4, true)
		draw_string(MgStyle.font(2, true), c + Vector2(-12, 5), t.unit_letter(u), HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Color("fff6e2"))
		draw_string(MgStyle.font(2, true), Vector2(38, 25), t.unit_name(u).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 64.0, 14, MgStyle.AMBER if on else MgStyle.CREAM)
		var k: String = t.unit_order(u)
		if k != "":
			Tactics.glyph(self, k, Vector2(size.x - 15.0, 20.0), 6.5, MgStyle.AMBER if on else MgStyle.CREAM)
		var hp: float = t.unit_health(u)
		var br := Rect2(10, 38, size.x - 20.0, 5)
		draw_rect(br, MgStyle.a(MgStyle.CREAM, 0.16))
		draw_rect(Rect2(br.position, Vector2(br.size.x * hp, br.size.y)), MgStyle.BLOOD if hp < 0.5 else Color("9fc27a"))
		draw_string(MgStyle.font(1), Vector2(10, 59), t.unit_line(u), HORIZONTAL_ALIGNMENT_LEFT, size.x - 20.0, 12, MgStyle.a(MgStyle.CREAM, 0.75))
		if u.get("on_call", false):
			Tactics.glyph(self, "call", Vector2(size.x - 34.0, 20.0), 6.0, BLUE)


# ------------------------------------------------------------------ the board: the world view under the buttons
class Board extends Control:
	var t
	var _ptr := {}
	var _pinch := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				t.zoom(0.88)
				accept_event()
				return
			if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				t.zoom(1.0 / 0.88)
				accept_event()
				return
		if ev is InputEventMagnifyGesture:
			t.zoom(1.0 / ev.factor)
		elif ev is InputEventScreenTouch:
			_press(ev.index, ev.position, ev.pressed)
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			_press(-1, ev.position, ev.pressed)
		elif ev is InputEventScreenDrag:
			_move(ev.index, ev.position)
		elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and _ptr.has(-1):
			_move(-1, ev.position)
		accept_event()

	func _press(id: int, pos: Vector2, down: bool) -> void:
		if down:
			_ptr[id] = {"start": pos, "pos": pos, "moved": false}
			if _ptr.size() == 2:
				var ps: Array = _ptr.values()
				_pinch = ps[0]["pos"].distance_to(ps[1]["pos"])
			return
		if not _ptr.has(id):
			return
		var pt: Dictionary = _ptr[id]
		_ptr.erase(id)
		if _pinch > 0.0:
			if _ptr.is_empty():
				_pinch = 0.0
			return
		if not pt["moved"]:
			t.tap(pos)

	func _move(id: int, pos: Vector2) -> void:
		if not _ptr.has(id):
			return
		var pt: Dictionary = _ptr[id]
		var last: Vector2 = pt["pos"]
		pt["pos"] = pos
		if _ptr.size() == 2 and _pinch > 0.0:
			var ps: Array = _ptr.values()
			var d: float = ps[0]["pos"].distance_to(ps[1]["pos"])
			if d > 10.0:
				t.zoom(_pinch / d)
				_pinch = d
			return
		if not pt["moved"] and pos.distance_to(pt["start"]) > 10.0:
			pt["moved"] = true
		if pt["moved"]:
			t.pan(pos - last)

	func _dashed(a: Vector2, b: Vector2, col: Color, w := 2.2) -> void:
		var L := a.distance_to(b)
		if L < 1.0:
			return
		var k := 0.0
		while k < L:
			draw_line(a.lerp(b, k / L), a.lerp(b, minf(k + 8.0, L) / L), col, w, true)
			k += 13.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.10, 0.14, 0.30))
		t.draw_overlay(self)


# ------------------------------------------------------------------ build
func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	board = Board.new()
	board.t = self
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.visible = false
	add_child(board)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.visible = false
	add_child(ui_root)
	_title = Pill.new()
	_title.text = "Tactics"
	_title.icon = "tac"
	_title.col = MgStyle.AMBER
	ui_root.add_child(_title)
	_time = Pill.new()
	_time.icon = "pause"
	ui_root.add_child(_time)
	_undo = Btn.new("", "Undo")
	_undo.round = true
	_undo.tapped.connect(undo)
	ui_root.add_child(_undo)
	_test = Btn.new("", "Test")
	_test.round = true
	_test.tapped.connect(func():
		_test_open = not _test_open
		_arm_hostile = false)
	ui_root.add_child(_test)
	for tb in [["Place hostile", func():
			_arm_hostile = true
			_test_open = false
			banner = "Tap the ground to place a hostile."
			_banner_t = 6.0],
			["Clear hostiles", func():
			main.combat.clear_hostiles()
			_test_open = false],
			["Hostiles fire", func():
			main.combat.fire_on = not main.combat.fire_on
			main.ui.toast("Hostiles fire: " + ("on" if main.combat.fire_on else "off"))]]:
		var tbtn := Btn.new("", String(tb[0]))
		tbtn.round = true
		tbtn.tapped.connect(tb[1])
		ui_root.add_child(tbtn)
		_tbtns.append(tbtn)
	_close = Btn.new("x", "")
	_close.round = true
	_close.tapped.connect(close)
	ui_root.add_child(_close)
	_roster_scroll = ScrollContainer.new()
	_roster_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_root.add_child(_roster_scroll)
	for o in ORDERS:
		var b := Btn.new(o[0], o[1])
		var k: String = o[0]
		b.tapped.connect(func(): pick_order(k))
		ui_root.add_child(b)
		_orders.append(b)
	_call = Btn.new("call", "On call")
	_call.tapped.connect(toggle_call)
	ui_root.add_child(_call)
	_go = GoBtn.new("play", "Go")
	_go.tapped.connect(go_or_stop)
	ui_root.add_child(_go)
	_send = Btn.new("call", "Send")
	_send.main_btn = true
	_send.col_override = BLUE
	_send.tapped.connect(release_call)
	ui_root.add_child(_send)
	_banner_box = PanelContainer.new()
	var bsb := glass(14)
	bsb.border_color = RED
	bsb.set_border_width_all(2)
	_banner_box.add_theme_stylebox_override("panel", bsb)
	_banner_lbl = MgStyle.label("", 16, MgStyle.CREAM, 1)
	_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_box.add_child(_banner_lbl)
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(_banner_box)


# ------------------------------------------------------------------ open / close
func open() -> void:
	if is_open:
		return
	if main.captain.mode == "seat":
		main.ui.toast("Tactics is for on foot. Stand up first.")
		return
	var mg = main.get("mobiglas")
	if mg and mg.is_open:
		mg.close()
	if main.hud:
		main.hud.close_ring()
		main.hud.close_card()
	if main.touch:
		main.touch._end_stick()
	is_open = true
	state = "play"
	banner = ""
	sel = 0
	mode = "move"
	_make_units()
	for u in units:
		u["released"] = true
	_learn_contacts()
	_health0 = main.vitals.health if main.get("vitals") else 1.0
	# the view: same camera, zoomed out to fit everyone, panned by hand from here on
	var rig = main.rig
	_rig_target = rig.target
	_rig_goal = rig._goal
	rig.target = null
	rig.process_mode = Node.PROCESS_MODE_ALWAYS
	rig.camera.h_offset = 0.0
	rig.camera.v_offset = 0.0
	_fit()
	board.visible = true
	ui_root.visible = true
	_rebuild_roster()
	get_tree().paused = false
	main.hud._step_back()
	_layout()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_test_open = false
	_arm_hostile = false
	get_tree().paused = false
	board.visible = false
	ui_root.visible = false
	var rig = main.rig
	rig.target = _rig_target if _rig_target else main.captain
	rig._goal = _rig_goal
	rig.process_mode = Node.PROCESS_MODE_INHERIT
	# orders already under way carry on in real time; plans nobody started are dropped
	for u in units:
		if not u["started"]:
			u["steps"].clear()
	main.hud.refresh_squad()


func _make_units() -> void:
	units.clear()
	units.append(_unit(null))
	for p in main.people.squad:
		units.append(_unit(p))


func _unit(p: Person) -> Dictionary:
	return {"who": p, "steps": [], "on_call": false, "released": false, "i": 0, "started": false, "busy": false}


## where a unit stands now (world x z)
func unit_pos(u: Dictionary) -> Vector2:
	var p: Person = u["who"]
	if p == null:
		return SquadIntel.flat(main.captain.global_position)
	return SquadIntel.flat(p.world_pos())


func unit_name(u: Dictionary) -> String:
	var p: Person = u["who"]
	return "You" if p == null else p.first


func unit_letter(u: Dictionary) -> String:
	return unit_name(u).substr(0, 1)


func unit_color(u: Dictionary) -> Color:
	var p: Person = u["who"]
	return Color(0.48, 0.42, 0.32) if p == null else Color(p.color.r, p.color.g, p.color.b, 0.95)


func unit_health(u: Dictionary) -> float:
	var p: Person = u["who"]
	if p == null:
		return main.vitals.health if main.get("vitals") else 1.0
	return float(p.get_meta("hp", 1.0))       # no wounds for crew in the slice yet: full


func unit_order(u: Dictionary) -> String:
	var st: Array = u["steps"]
	if st.is_empty():
		return ""
	return String(st[-1]["k"])


func unit_line(u: Dictionary) -> String:
	var st: Array = u["steps"]
	if st.is_empty():
		var p: Person = u["who"]
		if p != null and p.act != "":
			return p.act.capitalize()
		return "No orders"
	var names := []
	for s in st.slice(u["i"]):
		var n: String = {"move": "move", "run": "run", "cover": "cover", "watch": "overwatch", "flank": "flank", "breach": "breach", "regroup": "regroup", "hold": "hold"}[s["k"]]
		if names.is_empty() or names[-1] != n:
			names.append(n)
	return " > ".join(names).capitalize() if not names.is_empty() else "Done"


# ------------------------------------------------------------------ camera
func _fit() -> void:
	var c := Vector2.ZERO
	for u in units:
		c += unit_pos(u)
	c /= float(units.size())
	var far := 12.0
	for u in units:
		far = maxf(far, unit_pos(u).distance_to(c))
	var rig = main.rig
	rig._focus = Vector3(c.x, main.ground_height(c.x, c.y) + 1.0, c.y)
	rig._goal = clampf(far * 3.0 + 30.0, 45.0, 120.0)


func zoom(k: float) -> void:
	main.rig._goal = clampf(main.rig._goal * k, 20.0, 160.0)


func pan(d: Vector2) -> void:
	var cam: Camera3D = main.rig.camera
	var vs := get_viewport().get_visible_rect().size
	var mpp: float = cam.size / maxf(vs.y, 1.0)
	var right := cam.global_transform.basis.x
	var up := cam.global_transform.basis.y
	# screen up on the ground: the camera's up flattened (it looks down 35 degrees, so ground moves faster)
	var fwd := Vector3(up.x, 0.0, up.z).normalized()
	var k := 1.0 / sin(deg_to_rad(35.0))
	main.rig._focus += -right * d.x * mpp + fwd * d.y * mpp * k


func to_screen(w: Vector2) -> Vector2:
	return main.rig.camera.unproject_position(Vector3(w.x, main.ground_height(w.x, w.y), w.y))


func to_world(sp: Vector2) -> Vector2:
	var cam: Camera3D = main.rig.camera
	var o := cam.project_ray_origin(sp)
	var n := cam.project_ray_normal(sp)
	var y: float = main.ground_height(main.rig._focus.x, main.rig._focus.z)
	for _i in 3:
		if absf(n.y) < 0.001:
			break
		var t: float = (y - o.y) / n.y
		var hit: Vector3 = o + n * t
		y = main.ground_height(hit.x, hit.z)
	var t2: float = (y - o.y) / n.y
	var h: Vector3 = o + n * t2
	return Vector2(h.x, h.z)


# ------------------------------------------------------------------ planning
func select(i: int) -> void:
	sel = clampi(i, 0, units.size() - 1)
	_cover_key = ""
	_refresh()


func pick_order(k: String) -> void:
	mode = k
	if k in NO_TAP:
		var u: Dictionary = units[sel]
		_live_reset(u)
		if k == "hold":
			u["steps"] = [{"k": "hold", "p": _end_of(u)}]
			u["i"] = 0
			u["busy"] = false
		else:
			u["steps"].append({"k": "regroup", "p": SquadIntel.flat(main.captain.global_position)})
		mode = "move"
	_refresh()


## LIVE: a new order takes over at once (the old plan is dropped); PLAN: it chains on as the next waypoint
func _live_reset(u: Dictionary) -> void:
	if state != "play" or mode == "watch":
		return
	u["steps"].clear()
	u["i"] = 0
	u["busy"] = false
	u["started"] = false
	u["released"] = not u["on_call"]
	if u["who"] == null:
		main.captain.stop_route()


func toggle_call() -> void:
	if units.is_empty():
		return
	var u: Dictionary = units[sel]
	u["on_call"] = not u["on_call"]
	if not u["started"]:
		u["released"] = not u["on_call"]
	_refresh()


func undo() -> void:
	var u: Dictionary = units[sel]
	var st: Array = u["steps"]
	if not st.is_empty():
		st.pop_back()
	if u["i"] > st.size():
		u["i"] = st.size()
		u["busy"] = false
	_refresh()


## where a unit's plan ends (or where they stand)
func _end_of(u: Dictionary) -> Vector2:
	var st: Array = u["steps"]
	for i in range(st.size() - 1, -1, -1):
		if st[i]["k"] != "watch":
			return st[i]["p"]
	return unit_pos(u)


func tap(sp: Vector2) -> void:
	if _arm_hostile:
		_arm_hostile = false
		var hw := to_world(sp)
		main.combat.place_hostile(hw.x, hw.y)
		banner = ""
		return
	if _test_open:
		_test_open = false
		return
	# a marker first: tap someone to pick them
	for i in units.size():
		if to_screen(unit_pos(units[i])).distance_to(sp + Vector2(0, 14)) < 26.0:
			select(i)
			return
	var w := to_world(sp)
	var u: Dictionary = units[sel]
	_live_reset(u)
	var from := _end_of(u)
	match mode:
		"move", "run":
			u["steps"].append({"k": mode, "p": w})
		"cover":
			var best := _best_cover(w)
			u["steps"].append({"k": "cover", "p": best[0], "full": best[1]})
		"watch":
			var d := (w - from)
			if d.length() < 0.5:
				return
			# one overwatch per plan: a new tap turns it
			var st: Array = u["steps"]
			if not st.is_empty() and st[-1]["k"] == "watch":
				st.pop_back()
			u["steps"].append({"k": "watch", "p": from, "dir": d.normalized()})
		"flank":
			var d2 := w - from
			if d2.length() < 3.0:
				return
			var side := Vector2(-d2.y, d2.x).normalized()
			# swing out to whichever side has the better shelter near the target
			var a := w + side * clampf(d2.length() * 0.45, 6.0, 16.0) - d2.normalized() * 4.0
			var b := w - side * clampf(d2.length() * 0.45, 6.0, 16.0) - d2.normalized() * 4.0
			var wide := a if _shelter(a.x, a.y) >= _shelter(b.x, b.y) else b
			var mid := from.lerp(wide, 0.55) + (wide - w).normalized() * 4.0
			u["steps"].append({"k": "flank", "p": mid})
			u["steps"].append({"k": "flank", "p": wide})
		"breach":
			u["steps"].append({"k": "breach", "p": w})
	_cover_key = ""
	_refresh()


func _shelter(x: float, z: float) -> float:
	return main.shelter_at(x, z) if main.has_method("shelter_at") else 0.0


## [spot, full cover?] near a tap: the most sheltered spot within 6 m, else the tap itself
func _best_cover(w: Vector2) -> Array:
	var best := w
	var bs := _shelter(w.x, w.y)
	for r in [1.5, 3.0, 4.5, 6.0]:
		for k in 10:
			var p: Vector2 = w + Vector2(r, 0).rotated(TAU * k / 10.0)
			var v := _shelter(p.x, p.y)
			if v > bs + 0.05:
				bs = v
				best = p
	return [best, bs >= 0.8]


## shelter spots round the selected person's plan end (shown while planning: full and half cover)
func cover_spots() -> Array:
	if units.is_empty():
		return []
	var c := _end_of(units[sel])
	var key := "%d,%d" % [roundi(c.x / 3.0), roundi(c.y / 3.0)]
	if key == _cover_key:
		return _cover_cache.get(key, [])
	_cover_key = key
	var out := []
	if main.has_method("shelter_at"):
		var R := 24.0
		var g := 3.0
		var x := -R
		while x <= R:
			var z := -R
			while z <= R:
				if x * x + z * z <= R * R:
					var p := c + Vector2(x, z)
					var v := _shelter(p.x, p.y)
					if v >= 0.55:
						out.append([p, v >= 0.8])
				z += g
			x += g
	_cover_cache = {key: out}
	return out


# ------------------------------------------------------------------ playing it out
func go_or_stop() -> void:
	if state == "plan":
		go()
	else:
		stop("")


func go() -> void:
	state = "play"
	banner = ""
	_banner_t = 0.0
	_learn_contacts()
	_health0 = main.vitals.health if main.get("vitals") else 1.0
	for u in units:
		if not u["started"]:
			u["released"] = not u["on_call"]
	get_tree().paused = false
	_refresh()


func stop(why: String) -> void:
	state = "plan"
	banner = why
	get_tree().paused = true
	_refresh()


func release_call() -> void:
	for u in units:
		if u["on_call"]:
			u["released"] = true
	_refresh()


func _process(_delta: float) -> void:
	if not is_open:
		return
	_layout()
	board.queue_redraw()
	if state != "play":
		return
	for u in units:
		var st: Array = u["steps"]
		if u["i"] >= st.size() or not u["released"]:
			continue
		_run_unit(u)
	# a new contact, or you got hurt: a red banner for a few seconds; the game never pauses by itself
	var why := _new_contact()
	if why == "" and main.get("vitals") and main.vitals.health < _health0 - 0.05:
		why = "You're hurt."
		_health0 = main.vitals.health
	if why != "":
		banner = why
		_banner_t = 4.0
	elif _banner_t > 0.0:
		_banner_t -= _delta
		if _banner_t <= 0.0:
			banner = ""
	# finished plans are cleared so the paths go away
	for u in units:
		if u["i"] >= u["steps"].size() and not u["steps"].is_empty() and not u["busy"]:
			u["steps"].clear()
			u["i"] = 0
			u["started"] = false


func _run_unit(u: Dictionary) -> void:
	var st: Array = u["steps"]
	var s: Dictionary = st[u["i"]]
	var p: Person = u["who"]
	var cap = main.captain
	var k: String = s["k"]
	if not u["busy"]:
		u["busy"] = true
		u["started"] = true
		var run := k in ["run", "flank", "breach"]
		match k:
			"watch":
				if p:
					p.order = "hold"
					p.path.clear()
					p.face(Vector3(s["p"].x + s["dir"].x * 10.0, 0, s["p"].y + s["dir"].y * 10.0))
					p.act = "on overwatch"
				else:
					cap.stop_route()
					cap.facing = s["dir"]
				_next(u)
				return
			"hold":
				if p:
					p.order = "hold"
					p.path.clear()
					p.act = "holding here"
				else:
					cap.stop_route()
				_next(u)
				return
			_:
				var to: Vector2 = s["p"]
				if k == "regroup":
					to = SquadIntel.flat(cap.global_position) + Vector2(1.4, 0).rotated(units.find(u) * 2.1)
				if p:
					if not p.go_to("world", to, run):
						u["i"] = st.size()          # can't get there: drop the rest
						main.ui.toast("%s can't get there." % p.first)
						return
					p.order = "goto"
					p.act = {"move": "moving up", "run": "moving up fast", "cover": "taking cover", "flank": "flanking",
							"breach": "stacking up to breach", "regroup": "regrouping on you"}[k]
				else:
					cap.go_to("world", to, run)
		return
	# under way: arrived?
	var here := unit_pos(u)
	var target: Vector2 = s["p"]
	if k == "regroup":
		target = SquadIntel.flat(cap.global_position)
	var done := false
	if p:
		done = p.arrived() or here.distance_to(target) < ARRIVE
	else:
		done = (cap.route.is_empty() and cap._want.is_empty() and here.distance_to(target) < 2.5) or here.distance_to(target) < ARRIVE * 0.8
		if cap.route.is_empty() and cap._want.is_empty() and here.distance_to(target) >= 2.5 and cap.route_fail != "":
			done = true
	if done:
		if k == "cover":
			if p:
				p.act = "in cover"
			else:
				cap.stance = 1
		elif k == "breach":
			if p:
				p.act = "stacked up at the breach"
		_next(u)


func _next(u: Dictionary) -> void:
	u["busy"] = false
	u["i"] += 1
	var p: Person = u["who"]
	if u["i"] >= u["steps"].size() and p and p.order == "goto":
		p.order = "hold"           # orders done: they stay where the plan left them


## contacts: someone (a watcher) newly in the squad's sight, or a fresh scanner blip
func _learn_contacts() -> void:
	_known.clear()
	for w in _watchers():
		if main.intel.in_sight(SquadIntel.flat(w.global_position)):
			_known[w.get_instance_id()] = true
	_blips_n = main.intel.blips.size()


func _new_contact() -> String:
	for w in _watchers():
		var id: int = w.get_instance_id()
		if _known.has(id):
			continue
		var wp := SquadIntel.flat(w.global_position)
		var seen: bool = main.intel.in_sight(wp)
		# an overwatch cone sees further than a glance
		for u in units:
			var st: Array = u["steps"]
			for s in st:
				if s["k"] == "watch" and _in_cone(s, wp):
					seen = true
		if seen:
			_known[id] = true
			return "Contact: %s." % String(w.title)
	# scanner pings are random and frequent: they never stop time (Sam)
	_blips_n = main.intel.blips.size()
	return ""


func _in_cone(s: Dictionary, wp: Vector2) -> bool:
	var d: Vector2 = wp - s["p"]
	return d.length() <= CONE_R * 1.6 and absf(rad_to_deg(d.angle_to(s["dir"]))) <= CONE


func _watchers() -> Array:
	var w = main.get("watchers")
	return w if w != null else []


# ------------------------------------------------------------------ drawing on the world
func draw_overlay(b: Board) -> void:
	var f := MgStyle.font(2, true)
	# cover shields round the selected person's plan end
	if true:
		for cs in cover_spots():
			var sp := to_screen(cs[0])
			glyph(b, "cover" if cs[1] else "half", sp + Vector2(0, -6), 6.0, MgStyle.a(MgStyle.CREAM, 0.85), 1.4)
	# overwatch cones
	for u in units:
		for s in u["steps"]:
			if s["k"] != "watch":
				continue
			var poly := PackedVector2Array([to_screen(s["p"])])
			for i in 9:
				var a: float = deg_to_rad(-CONE + i * CONE * 2.0 / 8.0)
				poly.append(to_screen(s["p"] + (s["dir"] as Vector2).rotated(a) * CONE_R))
			b.draw_colored_polygon(poly, MgStyle.a(MgStyle.AMBER, 0.16))
			poly.append(poly[0])
			b.draw_polyline(poly, MgStyle.a(MgStyle.AMBER, 0.7), 1.2, true)
	# paths + waypoints
	for ui in units.size():
		var u: Dictionary = units[ui]
		var st: Array = u["steps"]
		var at := to_screen(unit_pos(u))
		var n := 0
		for si in range(u["i"], st.size()):
			var s: Dictionary = st[si]
			if s["k"] in ["watch", "hold"]:
				continue
			var to: Vector2 = s["p"]
			if s["k"] == "regroup":
				to = SquadIntel.flat(main.captain.global_position)
			var sp := to_screen(to)
			var col := BLUE if ui == sel or state == "play" else MgStyle.a(BLUE, 0.55)
			b._dashed(at, sp, col, 2.4 if ui == sel else 1.6)
			n += 1
			b.draw_circle(sp, 11.0, Color(0.07, 0.07, 0.08, 0.88))
			b.draw_arc(sp, 11.0, 0, TAU, 24, col, 1.6, true)
			match s["k"]:
				"cover":
					glyph(b, "cover" if s.get("full", false) else "half", sp, 6.0, col, 1.4)
				"breach":
					glyph(b, "breach", sp, 5.5, col, 1.4)
				"regroup":
					glyph(b, "regroup", sp, 6.0, col, 1.4)
				_:
					b.draw_string(f, sp + Vector2(-11, 5), str(n), HORIZONTAL_ALIGNMENT_CENTER, 22, 13, col)
			at = sp
	# contacts + lines of sight
	for w in _watchers():
		var wp := SquadIntel.flat(w.global_position)
		var known: bool = _known.has(w.get_instance_id())
		var seen_by := Vector2.INF
		var bd := 1e9
		for u in units:
			var d := unit_pos(u).distance_to(wp)
			if d <= main.intel.sight() and d < bd:
				bd = d
				seen_by = unit_pos(u)
		if seen_by == Vector2.INF and not known:
			continue
		var sp2 := to_screen(wp)
		var dia := PackedVector2Array([sp2 + Vector2(0, -12), sp2 + Vector2(12, 0), sp2 + Vector2(0, 12), sp2 + Vector2(-12, 0)])
		b.draw_colored_polygon(dia, MgStyle.a(RED, 0.25))
		dia.append(dia[0])
		b.draw_polyline(dia, RED, 2.0, true)
		if seen_by != Vector2.INF:
			b._dashed(to_screen(seen_by), sp2, MgStyle.a(RED, 0.8), 1.3)
		b.draw_string(MgStyle.font(1, true), sp2 + Vector2(15, 5), String(w.title).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, RED_TXT)
	for bl in main.intel.blips:
		var al := clampf(1.0 - float(bl["t"]) / SquadIntel.BLIP_LIFE, 0.0, 1.0)
		var c := to_screen(bl["pos"])
		b.draw_arc(c, 10.0, 0, TAU, 20, MgStyle.a(RED, 0.8 * al), 1.4, true)
		b.draw_string(f, c + Vector2(-4, 5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.a(RED_TXT, al))
	# the people: a ring at the feet and a face above
	for i in units.size():
		var u: Dictionary = units[i]
		var c := to_screen(unit_pos(u))
		var on := i == sel
		var ring := MgStyle.AMBER if on else MgStyle.CREAM
		var pts := PackedVector2Array()
		for k in 25:
			var a := TAU * k / 24.0
			pts.append(c + Vector2(cos(a) * 15.0, sin(a) * 6.0))
		b.draw_polyline(pts, ring, 2.4 if on else 1.4, true)
		var fc := c + Vector2(0, -38)
		b.draw_line(c + Vector2(0, -4), fc + Vector2(0, 12), MgStyle.a(ring, 0.5), 1.0, true)
		b.draw_circle(fc, 12.0, unit_color(u))
		b.draw_arc(fc, 12.0, 0, TAU, 24, ring, 1.8, true)
		b.draw_string(f, fc + Vector2(-12, 5), unit_letter(u), HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Color("fff6e2"))
		if u["on_call"] and not u["released"]:
			glyph(b, "call", fc + Vector2(17, -10), 5.0, BLUE, 1.3)


# ------------------------------------------------------------------ the buttons' layout
func _rebuild_roster() -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	if _roster_box:
		_roster_box.queue_free()
	var vs := get_viewport().get_visible_rect().size
	var tall := vs.y >= vs.x
	_roster_box = HBoxContainer.new() if tall else VBoxContainer.new()
	_roster_box.add_theme_constant_override("separation", 6)
	_roster_scroll.add_child(_roster_box)
	_roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if tall else ScrollContainer.SCROLL_MODE_DISABLED
	_roster_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if tall else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_roster_box.set_meta("tall", tall)
	for i in units.size():
		var cd := Card.new()
		cd.t = self
		cd.u = units[i]
		cd.custom_minimum_size = Vector2(118 if tall else 122, 68)
		var k := i
		cd.tapped.connect(func(): select(k))
		_roster_box.add_child(cd)
		_cards.append(cd)


func _refresh() -> void:
	for c in _cards:
		c.queue_redraw()
	for b in _orders:
		var lit: bool = b.key == mode
		if b.lit != lit:
			b.lit = lit
		b.queue_redraw()
	if not units.is_empty():
		_call.lit = units[sel]["on_call"]
	_call.queue_redraw()
	board.queue_redraw()


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var sa: Vector4 = main.safe
	var tall := vs.y >= vs.x
	if _roster_box and bool(_roster_box.get_meta("tall", tall)) != tall:
		_rebuild_roster()
	var ml := 10.0 + sa.w
	var mr := 10.0 + sa.y
	var mt := 8.0 + sa.x
	var mb := 8.0 + maxf(sa.z, 4.0)
	# top row: title, time, undo, close
	_title.position = Vector2(ml, mt + 4)
	_title.update_minimum_size()
	_title.size = _title.get_combined_minimum_size()
	var playing := state == "play"
	_time.text = ("Live" if playing else ("Paused · planning" if not tall else "Paused"))
	_time.icon = "play" if playing else "pause"
	_time.col = RED_TXT if banner != "" else (MgStyle.CREAM if playing else BLUE)
	_time.position = Vector2(_title.position.x + _title.size.x + 8.0, mt + 4)
	_time.update_minimum_size()
	_time.size = _time.get_combined_minimum_size()
	_time.queue_redraw()
	_close.size = Vector2(40, 40)
	_close.position = Vector2(vs.x - mr - 40.0, mt + 0)
	_undo.size = Vector2(66, 34)
	_undo.position = Vector2(_close.position.x - 74.0, mt + 3)
	_undo.visible = not tall
	_test.size = Vector2(60, 34)
	_test.position = Vector2(_close.position.x - (74.0 if tall else 148.0), mt + 3)
	_test.lit = _test_open or _arm_hostile
	_test.queue_redraw()
	for i in _tbtns.size():
		var tb2: Btn = _tbtns[i]
		tb2.visible = _test_open
		tb2.size = Vector2(130, 34)
		tb2.position = Vector2(vs.x - mr - 130.0, mt + 50.0 + i * 40.0)
		tb2.queue_redraw()
	# roster
	var top := mt + 48.0
	if tall:
		_roster_scroll.position = Vector2(ml - 4.0, top)
		_roster_scroll.size = Vector2(vs.x - ml - mr + 8.0, 70)
	else:
		_roster_scroll.position = Vector2(ml, top)
		_roster_scroll.size = Vector2(122, vs.y - top - mb - 64.0)
	# orders + GO
	var bw := 66.0 if tall else 50.0
	var bh := 52.0
	var gap := 5.0 if tall else 4.0
	var go_d := 70.0
	for b in _orders:
		b.visible = true
	_call.visible = true
	_go.text = "Plan" if playing else "Live"
	_go.key = "pause" if playing else "play"
	_go.queue_redraw()
	var waiting := false
	for u in units:
		if u["on_call"] and not u["released"] and u["i"] < u["steps"].size():
			waiting = true
	_send.visible = waiting
	if tall:
		var x0 := ml
		var y0 := vs.y - mb - bh * 2.0 - gap
		for i in _orders.size():
			var b: Btn = _orders[i]
			b.size = Vector2(bw, bh)
			b.position = Vector2(x0 + (i % 4) * (bw + gap), y0 + int(i / 4) * (bh + gap))
		var gx := x0 + 4.0 * (bw + gap) + 4.0
		_go.size = Vector2(go_d, go_d)
		_go.position = Vector2(minf(gx, vs.x - mr - go_d), y0 - 6.0)
		_call.size = Vector2(go_d, bh - 6.0)
		_call.position = Vector2(_go.position.x, y0 + bh + gap + 3.0)
		_send.size = Vector2(110, 44)
		_send.position = Vector2(ml, y0 - 44.0 - 10.0)
	else:
		var x1 := ml + 122.0 + 8.0
		var y1 := vs.y - mb - bh
		for i in _orders.size():
			var b2: Btn = _orders[i]
			b2.size = Vector2(bw, bh)
			b2.position = Vector2(x1 + i * (bw + gap), y1)
		_call.size = Vector2(bw, bh)
		_call.position = Vector2(x1 + _orders.size() * (bw + gap) + 6.0, y1)
		_go.size = Vector2(go_d, go_d)
		_go.position = Vector2(vs.x - mr - go_d, vs.y - mb - go_d)
		_send.size = Vector2(110, 44)
		_send.position = Vector2(x1, y1 - 44.0 - 8.0)
	# the banner: why time stopped
	_banner_box.visible = banner != ""
	if _banner_box.visible:
		if _banner_lbl.text != banner:
			_banner_lbl.text = banner
		var w := minf(vs.x - ml - mr - (0.0 if tall else 150.0), 360.0)
		_banner_box.size = Vector2(w, 0)
		_banner_box.position = Vector2((vs.x - w) * 0.5, top + (80.0 if tall else 4.0))


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				close()
			KEY_SPACE, KEY_ENTER:
				go_or_stop()
			KEY_Z:
				undo()
			KEY_TAB:
				select((sel + 1) % units.size())
			_:
				var n: int = event.physical_keycode - KEY_1
				if n >= 0 and n < ORDERS.size():
					pick_order(ORDERS[n][0])
				return
		get_viewport().set_input_as_handled()
