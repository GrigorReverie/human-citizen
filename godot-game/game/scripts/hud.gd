extends CanvasLayer
class_name HUD
## The play HUD of the slice, laid out for phone play (upright or sideways). Minimal on screen (project rule).
## Every piece has its own place, worked out each frame from the screen size, so nothing can overlap:
##
##   top band, left column   1 read-out line (flying only)   2 hint or toast line   3 what people say
##   top band, right column  TEST, and under it the small FLYING dial (standing inside a flying ship)
##   left thumb              the walk / fly stick appears where the thumb lands (no button there)
##   right thumb             one round context button (amber: SIT, TALK, TAKE OFF, LAND); up to two small round
##                           buttons beside it (STAND UP, TALK); while flying the UP / DOWN rocker above it
##   squad faces             upright: a column on the left edge, mid height; sideways: a row bottom centre
##   talk card               a sheet from the bottom (full width upright, bottom left sideways); while it is up
##                           the thumb buttons and faces step aside
## Units: on a phone one UI unit is one screen point (main._fit_resolution), so sizes below are real thumb sizes.
## Keys on a computer: E first action, T talk, F sit / stand, Space up, C down, L land, Esc close.

const CREAM := Color("efe6d4")
const AMBER := Color("e0a43a")
const GLASS := Color(0.07, 0.07, 0.08, 0.78)
const M := 12.0            # screen edge margin
const GAP := 10.0          # between pieces
const CTX := 72.0          # context button
const SEC := 54.0          # small round buttons
const ROCK := Vector2(58, 124)
const FACE := 44.0
const RIGHT_COL := 64.0    # MENU button and dial column
const MENU_H := 44.0       # Apple's smallest comfortable tap height

var main: Node3D
var ui: CanvasLayer
var _act_key := "-"
var _ctx: Round
var _sec: Array[Round] = []
var _rock: Rocker
var _read: Label
var _msg: Label
var _msg_text := ""
var _msg_t := 0.0
var _dial: Control
var _cap_panel: PanelContainer
var _cap_lbl: RichTextLabel
var _cap_t := 0.0
var _squad: Container
var _squad_col := false
var _veil: Control
var _btn_up := false
var _btn_down := false
var _press := {}                # pointer id -> [pos, time]
var card_open := false          # the talk card is gone (Grigor 2026-12-14: people by tap and hold); stays false
var cluster := Rect2()          # the right-thumb area in use this frame (tests read it)
var safe_rect := Rect2()        # the screen minus the phone's own edges (tests read it)
var ship_open := false          # the ship-controls panel (GEAR, ENGINES, AUTO) from the SHIP button in the chair
var _ship_panel: Control
var _pills: Array[Pill] = []
const PILL := Vector2(184, 46)
# round 18: the old game's flight screen. The ring round the ship, and between the sticks the HOVER / FLIGHT button
# with two small icon buttons above it: CPL / DEC (coupled / decoupled) and DIR / REL (directional / relative)
var ring: FlightRing
var _mode_btn: Round
var _cpl_btn: Round
var _dir_btn: Round
const MODE := 58.0
const ICON := 42.0
# mobiGlas round 1 (Look A): who talks (bubbles in the world, radio pill top centre), the character icon (top left,
# only while something needs him), the Tactical button (beside the squad faces, only while there is a squad), and the
# swipe-up grip at the bottom edge (glows amber when something waits in the device)
var speech: Speech
var thoughts: Thoughts
var _char: CharIcon
var _tac_btn: TacBtn
# tap mode round 2: the on-foot switch (bottom left) and the hold action menu
var _switch: MoveSwitch
var status_menu: StatusMenu
var side_list: SideList
var action_bar: ActionBar
var _row_hid: Array = []
var order_panel: OrderPanel
var use_markers: UseMarkers
var sight_lines: SightLines
var ring_menu: ActionRing
var _ring_items := []
const SW := 44.0
var _grip: Control
const CHAR := 44.0
const TAC := 54.0


## the mobiGlas button (top left, the ONLY way in besides a swipe up): a small device icon; amber pulse when the device has something for him
class CharIcon extends Control:
	signal tapped
	var _ids := {}

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = Vector2(44, 44)

	func _gui_input(ev: InputEvent) -> void:
		if (ev is InputEventScreenTouch and not ev.pressed) or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION):
			accept_event()
			tapped.emit()
		elif ev is InputEventScreenTouch or ev is InputEventMouseButton:
			accept_event()

	## glow = something needs him (amber pulse); otherwise a quiet cream ring
	var glow := false

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 20.0, Color(0.07, 0.07, 0.08, 0.62))
		var col := AMBER
		if glow:
			var pulse := 0.5 + 0.5 * absf(sin(Time.get_ticks_msec() * 0.004))
			draw_circle(c, 21.0 + pulse * 2.0, Color(AMBER.r, AMBER.g, AMBER.b, 0.10 + 0.12 * pulse))
		else:
			col = Color(0.937, 0.902, 0.831, 0.85)
		draw_arc(c, 20.0, 0, TAU, 40, Color(col.r, col.g, col.b, 0.95 if glow else 0.6), 1.6, true)
		# the wrist device: a slim rounded slab with a lit screen and a small bar under it
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = col
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		draw_style_box(sb, Rect2(c + Vector2(-8, -12), Vector2(16, 24)))
		draw_rect(Rect2(c + Vector2(-5, -8), Vector2(10, 12)), Color(col.r, col.g, col.b, 0.28 if not glow else 0.5))
		draw_line(c + Vector2(-3, 8), c + Vector2(3, 8), col, 1.6)


## the Tactical button: amber crosshair ring, TAC under it
class TacBtn extends Control:
	signal tapped
	var _held := false
	var lit := false:                # tactical view on: filled amber
		set(v):
			if v != lit:
				lit = v
				queue_redraw()

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = Vector2(54, 54)

	func _has_point(p: Vector2) -> bool:
		return p.distance_to(size * 0.5) <= size.x * 0.5 + 6.0

	func _gui_input(ev: InputEvent) -> void:
		var is_t: bool = ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION)
		if not is_t:
			return
		accept_event()
		if ev.pressed:
			_held = true
		elif _held:
			_held = false
			tapped.emit()
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5
		draw_circle(c, r, Color(0.08, 0.08, 0.09, 0.82 if _held else 0.62))
		if lit:
			draw_circle(c, r, Color(AMBER.r, AMBER.g, AMBER.b, 0.22))
		draw_arc(c, r - 0.75, 0, TAU, 56, Color(AMBER.r, AMBER.g, AMBER.b, 0.95), 3.0 if lit else 1.5, true)
		var k := c + Vector2(0, -5)
		draw_arc(k, 9.0, 0, TAU, 28, AMBER, 1.5, true)
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(k + d * 5.0, k + d * 13.0, AMBER, 1.5)
		draw_circle(k, 1.8, AMBER)
		draw_string(MgStyle.font(1, true), Vector2(0, size.y - 8.0), "TAC", HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(CREAM.r, CREAM.g, CREAM.b, 0.85))


## the swipe-up hint: a short line at the bottom edge, amber and breathing when the device has something for him
class Grip extends Control:
	var glow := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(56, 5)

	func _draw() -> void:
		var a := 0.32
		var col := CREAM
		if glow:
			col = AMBER
			a = 0.55 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.003))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r, col.g, col.b, a)
		sb.set_corner_radius_all(3)
		draw_style_box(sb, Rect2(Vector2(0, 1), Vector2(size.x, 3)))


# ------------------------------------------------------------------ round thumb buttons (drawn, design system colours)
## the on-foot switch (bottom left corner): footprints = tap mode, a stick = the floating stick. One tap flips it.
class MoveSwitch extends Control:
	signal tapped
	var tap_mode := true
	var _held := false

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = Vector2(44, 44)

	func _has_point(p: Vector2) -> bool:
		return p.distance_to(size * 0.5) <= size.x * 0.5 + 4.0

	func _gui_input(ev: InputEvent) -> void:
		var is_t: bool = ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION)
		if not is_t:
			return
		accept_event()
		if ev.pressed:
			_held = true
		elif _held:
			_held = false
			tapped.emit()
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var col := Color(CREAM.r, CREAM.g, CREAM.b, 0.8)
		draw_circle(c, 17.0, Color(0.08, 0.08, 0.09, 0.78 if _held else 0.45))
		draw_arc(c, 17.0, 0, TAU, 40, Color(CREAM.r, CREAM.g, CREAM.b, 0.45) if tap_mode else AMBER, 1.2 if tap_mode else 2.4, true)
		if tap_mode:
			# two boot prints, one ahead of the other
			for k in [[Vector2(-4.5, 3.5), -0.25], [Vector2(4.0, -3.5), 0.2]]:
				var o: Vector2 = c + k[0]
				var rot: float = k[1]
				var sole := PackedVector2Array()
				for i in 13:
					var a := TAU * i / 12.0
					sole.append(o + Vector2(cos(a) * 2.6, sin(a) * 4.2).rotated(rot))
				draw_polyline(sole, col, 1.3, true)
				draw_circle(o + Vector2(0, 6.4).rotated(rot), 1.5, col)
		else:
			# a stick: ring and knob (lit: Action mode is on)
			draw_arc(c, 9.0, 0, TAU, 32, AMBER, 1.3, true)
			draw_circle(c + Vector2(2.5, -2.5), 4.0, AMBER)


## the action menu (tap mode, press and hold still): round buttons in a ring round the spot. It stays open when the
## finger lifts (Grigor's rule: an action is a button you press, never a let-go); tap one, or tap outside to close.
class ActionRing extends Control:
	signal picked(i: int)
	signal closed
	var spot := Vector2.ZERO          # where the finger was (a small ring is drawn there)
	var centre := Vector2.ZERO        # the ring's middle (moved in from the edges when needed)
	var buttons: Array[Round] = []
	const R := 66.0                   # smaller round buttons, icons with a tiny caption (Grigor 2026-12-15)
	const B := 44.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func _gui_input(ev: InputEvent) -> void:
		if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION):
			accept_event()
			closed.emit()

	## avoid: the HUD pieces on screen (squad faces, thumb buttons, switch ...): the ring slides clear of them
	func build(items: Array, at: Vector2, room: Rect2, avoid: Array[Rect2] = []) -> void:
		for b in buttons:
			b.queue_free()
		buttons.clear()
		spot = at
		var n := items.size()
		# try the plain ring first, then turned a little and a little wider, until no button sits on a HUD piece
		# (a person by the screen edge next to the squad faces): the fewest overlaps, then the least moved, wins
		var best := {}
		for rad in [R, R + 14.0]:
			for k in 8:
				for flip in ([0.0, PI] if n <= 4 else [0.0]):
					var offs: Array = _offsets(n, rad, k * (TAU / maxf(n, 1.0)) / 8.0 if n > 4 else (k - 3.5) * 0.06, flip)
					var c: Vector2 = _settle(at, offs, room.grow(-(float(rad) + B * 0.5 + 2.0)), avoid)
					var hits := _hits(c, offs, avoid)
					var score: float = hits * 100000.0 + c.distance_to(at) + float(rad) * 0.5 + k * 0.4 + float(flip) * 20.0
					if best.is_empty() or score < best["score"]:
						best = {"score": score, "c": c, "offs": offs}
		centre = best["c"]
		var offs: Array = best["offs"]
		for i in n:
			var it: Array = items[i]
			var r := Round.new()
			r.size = Vector2(B, B)
			var gl := String(it[3]) if it.size() > 3 else Glyphs.for_label(String(it[0]))
			if gl != "":
				r.glyph = gl
				r.caption = Glyphs.caption(String(it[0]))
			else:
				r.text = String(it[0]).replace(" ", "\n")
			r.main_action = it[2]
			r.position = centre + offs[i] - r.size * 0.5
			var k := i
			r.tapped.connect(func(): picked.emit(k))
			add_child(r)
			buttons.append(r)
		queue_redraw()

	func _offsets(n: int, rad: float, turn: float, flip: float) -> Array:
		var arc := TAU if n > 4 else PI * 1.15
		var a0 := -PI * 0.5 - (arc * 0.5 if n <= 4 else 0.0) + turn + flip
		var out := []
		for i in n:
			var a := a0 + (arc * (i + 0.5) / n if n <= 4 else arc * i / n)
			if n == 1:
				a = -PI * 0.5 + flip
			out.append(Vector2(cos(a), sin(a)) * rad)
		return out

	func _settle(at: Vector2, offs: Array, inner: Rect2, avoid: Array[Rect2]) -> Vector2:
		var c := at
		for it2 in 40:
			c = Vector2(clampf(c.x, inner.position.x, maxf(inner.position.x, inner.end.x)), clampf(c.y, inner.position.y, maxf(inner.position.y, inner.end.y)))
			var push := Vector2.ZERO
			for o in offs:
				var br := Rect2(c + o - Vector2(B, B) * 0.5, Vector2(B, B)).grow(4.0)
				for av in avoid:
					if br.intersects(av):
						var d := (br.get_center() - av.get_center())
						push += d.normalized() * 6.0 if d.length() > 0.1 else Vector2(6, 0)
			if push == Vector2.ZERO:
				break
			c += push
		return Vector2(clampf(c.x, inner.position.x, maxf(inner.position.x, inner.end.x)), clampf(c.y, inner.position.y, maxf(inner.position.y, inner.end.y)))

	func _hits(c: Vector2, offs: Array, avoid: Array[Rect2]) -> int:
		var h := 0
		for o in offs:
			var br := Rect2(c + o - Vector2(B, B) * 0.5, Vector2(B, B)).grow(2.0)
			for av in avoid:
				if br.intersects(av):
					h += 1
		return h

	func _draw() -> void:
		draw_arc(spot, 9.0, 0, TAU, 28, Color(CREAM.r, CREAM.g, CREAM.b, 0.8), 1.5, true)
		draw_circle(spot, 2.0, Color(CREAM.r, CREAM.g, CREAM.b, 0.8))
		if spot.distance_to(centre) > 12.0:
			draw_line(spot, spot + (centre - spot).normalized() * (spot.distance_to(centre) - R + B * 0.5), Color(CREAM.r, CREAM.g, CREAM.b, 0.35), 1.0, true)


class Round extends Control:
	signal down
	signal up
	signal tapped
	var text := ""
	var sub := ""
	var main_action := false
	var held := false
	var meter := -1.0          # 0..1: an amber arc round the ring (stance button: how hidden the captain is)
	var glyph := ""            # a line icon from ui/glyphs.gd instead of text (the hold menu)
	var caption := ""          # tiny label drawn just under a glyph button
	var _ids := {}

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _has_point(p: Vector2) -> bool:
		return p.distance_to(size * 0.5) <= size.x * 0.5 + 6.0

	func _gui_input(ev: InputEvent) -> void:
		var id := -99
		var pressed := false
		if ev is InputEventScreenTouch:
			id = ev.index
			pressed = ev.pressed
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			id = -1
			pressed = ev.pressed
		if id == -99:
			return
		accept_event()
		if pressed and not _ids.has(id):
			_ids[id] = true
			if not held:
				held = true
				down.emit()
				queue_redraw()
		elif not pressed and _ids.has(id):
			_ids.erase(id)
			if _ids.is_empty() and held:
				held = false
				up.emit()
				tapped.emit()
				queue_redraw()

	func release() -> void:
		if held:
			held = false
			_ids.clear()
			up.emit()
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5
		var fg := AMBER if main_action else CREAM
		draw_circle(c, r, Color(0.08, 0.08, 0.09, 0.82 if held else 0.62))
		draw_arc(c, r - 0.75, 0, TAU, 56, Color(fg.r, fg.g, fg.b, 0.95 if main_action else 0.6), 1.5, true)
		if held:
			draw_circle(c, r - 3.0, Color(fg.r, fg.g, fg.b, 0.18))
		if meter >= 0.0:
			draw_arc(c, r + 3.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(meter, 0.0, 1.0), 48, AMBER, 2.5, true)
		var f := ThemeDB.fallback_font
		if glyph != "":
			Glyphs.draw_on(self, glyph, c, fg, 0.95)
			if caption != "":
				var cw := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				draw_string(f, Vector2(c.x - cw * 0.5 + 0.7, size.y + 11.7), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.7))
				draw_string(f, Vector2(c.x - cw * 0.5, size.y + 11.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(CREAM.r, CREAM.g, CREAM.b, 0.95))
			return
		var fs := 15 if size.x >= 64.0 else 12
		var lines := text.split("\n")
		var lh := fs * 1.15
		var total := lh * lines.size() + (fs * 0.95 if sub != "" else 0.0)
		var y := c.y - total * 0.5 + fs * 0.85
		for l in lines:
			draw_string(f, Vector2(0, y), l, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, fg)
			y += lh
		if sub != "":
			draw_string(f, Vector2(0, y - lh * 0.15), sub, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(fs * 0.72), Color(CREAM.r, CREAM.g, CREAM.b, 0.8))


## UP / DOWN in one pill: hold the top half to climb, the bottom half to sink (two fingers: stick + rocker)
class Rocker extends Control:
	var up_on := false
	var down_on := false
	var _ids := {}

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
		elif ev is InputEventScreenDrag:
			if _ids.has(ev.index):
				_ids[ev.index] = ev.position.y < size.y * 0.5
				_sync()
			accept_event()
			return
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			id = -1
			pressed = ev.pressed
			pos = ev.position
		if id == -99:
			return
		accept_event()
		if pressed:
			_ids[id] = pos.y < size.y * 0.5
		else:
			_ids.erase(id)
		_sync()

	func _sync() -> void:
		up_on = _ids.values().has(true)
		down_on = _ids.values().has(false)
		queue_redraw()

	func release() -> void:
		_ids.clear()
		_sync()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.08, 0.09, 0.62)
		sb.border_color = Color(CREAM.r, CREAM.g, CREAM.b, 0.6)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(int(w * 0.5))
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		if up_on:
			draw_rect(Rect2(4, 4, w - 8, h * 0.5 - 6), Color(CREAM.r, CREAM.g, CREAM.b, 0.16))
		if down_on:
			draw_rect(Rect2(4, h * 0.5 + 2, w - 8, h * 0.5 - 6), Color(CREAM.r, CREAM.g, CREAM.b, 0.16))
		draw_line(Vector2(w * 0.25, h * 0.5), Vector2(w * 0.75, h * 0.5), Color(CREAM.r, CREAM.g, CREAM.b, 0.35), 1.0)
		var t := 9.0
		var cu := Vector2(w * 0.5, h * 0.25)
		draw_colored_polygon(PackedVector2Array([cu + Vector2(0, -t), cu + Vector2(t, t * 0.6), cu + Vector2(-t, t * 0.6)]), CREAM if up_on else Color(CREAM.r, CREAM.g, CREAM.b, 0.8))
		var cd := Vector2(w * 0.5, h * 0.75)
		draw_colored_polygon(PackedVector2Array([cd + Vector2(0, t), cd + Vector2(t, -t * 0.6), cd + Vector2(-t, -t * 0.6)]), CREAM if down_on else Color(CREAM.r, CREAM.g, CREAM.b, 0.8))
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(0, h * 0.25 + 26), "UP", HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color(CREAM.r, CREAM.g, CREAM.b, 0.7))
		draw_string(f, Vector2(0, h * 0.75 - 16), "DOWN", HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color(CREAM.r, CREAM.g, CREAM.b, 0.7))


## one row of the ship-controls panel: NAME on the left, the state on the right (amber = the order), tap to switch
class Pill extends Control:
	signal tapped
	var text := ""
	var value := ""
	var lit := false
	var busy := false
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
		accept_event()
		if pressed:
			_down[id] = true
		elif _down.has(id):
			_down.erase(id)
			if Rect2(Vector2.ZERO, size).grow(8.0).has_point(pos):
				tapped.emit()
		queue_redraw()

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.08, 0.09, 0.82 if not _down.is_empty() else 0.66)
		sb.border_color = Color(CREAM.r, CREAM.g, CREAM.b, 0.55)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(int(size.y * 0.5))
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var f := ThemeDB.fallback_font
		var y := size.y * 0.5 + 5.0
		# diamond marker, then the name
		var d := Vector2(18, size.y * 0.5)
		var col := AMBER if lit else CREAM
		draw_colored_polygon(PackedVector2Array([d + Vector2(0, -4.5), d + Vector2(4.5, 0), d + Vector2(0, 4.5), d + Vector2(-4.5, 0)]), Color(col.r, col.g, col.b, 0.9))
		draw_string(f, Vector2(30, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CREAM)
		var vc := AMBER if lit else Color(CREAM.r, CREAM.g, CREAM.b, 0.85)
		if busy:
			vc.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.006))
		draw_string(f, Vector2(0, y), value, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 18.0, 13, vc)


func _shadowed(l: Label) -> Label:
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 3)
	return l


func _ready() -> void:
	layer = 2
	ui = main.ui
	StickFeel.load_once()
	ring = FlightRing.new()
	ring.main = main
	add_child(ring)
	var wa := WaypointArrow.new()        # the course arrow round the screen edge (ui/waypoint_arrow.gd)
	wa.main = main
	add_child(wa)
	_read = _shadowed(ui._label("", 14))
	_read.autowrap_mode = TextServer.AUTOWRAP_OFF
	_read.clip_text = true
	add_child(_read)
	_msg = _shadowed(ui._label("", 13))
	_msg.max_lines_visible = 2
	add_child(_msg)
	_dial = Control.new()
	_dial.size = Vector2(RIGHT_COL, 74)
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial.draw.connect(_draw_dial)
	add_child(_dial)
	_cap_panel = PanelContainer.new()
	_cap_panel.add_theme_stylebox_override("panel", ui._box(Color(0.07, 0.07, 0.08, 0.7), Color(CREAM.r, CREAM.g, CREAM.b, 0.25), 1, 6))
	_cap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap_panel.visible = false
	_cap_lbl = RichTextLabel.new()
	_cap_lbl.bbcode_enabled = true
	_cap_lbl.fit_content = true
	_cap_lbl.scroll_active = false
	_cap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap_lbl.add_theme_font_size_override("normal_font_size", 14)
	_cap_lbl.add_theme_font_size_override("bold_font_size", 14)
	_cap_lbl.add_theme_color_override("default_color", CREAM)
	_cap_panel.add_child(_cap_lbl)
	add_child(_cap_panel)
	_squad = HBoxContainer.new()
	add_child(_squad)
	_ctx = Round.new()
	_ctx.main_action = true
	_ctx.size = Vector2(CTX, CTX)
	_ctx.tapped.connect(func(): _tap_slot(0))
	add_child(_ctx)
	for i in 2:
		var r := Round.new()
		r.size = Vector2(SEC, SEC)
		var k := i + 1
		r.tapped.connect(func(): _tap_slot(k))
		add_child(r)
		_sec.append(r)
	_rock = Rocker.new()
	_rock.size = ROCK
	add_child(_rock)
	_mode_btn = Round.new()
	_mode_btn.size = Vector2(MODE, MODE)
	_mode_btn.tapped.connect(func(): press("mode"))
	add_child(_mode_btn)
	_cpl_btn = Round.new()
	_cpl_btn.size = Vector2(ICON, ICON)
	_cpl_btn.tapped.connect(func(): press("cpl"))
	add_child(_cpl_btn)
	_dir_btn = Round.new()
	_dir_btn.size = Vector2(ICON, ICON)
	_dir_btn.tapped.connect(func(): press("dir"))
	add_child(_dir_btn)
	for b in [_mode_btn, _cpl_btn, _dir_btn]:
		b.visible = false
	_veil = Control.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.visible = false
	_veil.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			close_ship_panel())
	add_child(_veil)
	_ship_panel = Control.new()
	_ship_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ship_panel.visible = false
	_ship_panel.size = Vector2(PILL.x, PILL.y * 3.0 + 8.0 * 2.0)
	for i in 3:
		var pl := Pill.new()
		pl.size = PILL
		pl.position = Vector2(0, i * (PILL.y + 8.0))
		var k := i
		pl.tapped.connect(func(): _ship_tap(k))
		_ship_panel.add_child(pl)
		_pills.append(pl)
	add_child(_ship_panel)
	main.flight.warn.connect(func(t): ui.toast(t))
	main.flight.said.connect(func(who, t): caption(who, t, Color(0.45, 0.55, 0.72) if who == "Ines" else CREAM))
	# the veil (tap outside closes) lies under the thumb buttons, so the rocker still works with the panel open
	move_child(_veil, _ctx.get_index())
	speech = Speech.new()
	speech.main = main
	add_child(speech)
	move_child(speech, _ctx.get_index())        # bubbles under the buttons and cards
	speech.pill.tapped.connect(func(): main.mobiglas.open("comms"))
	thoughts = Thoughts.new(main)
	_char = CharIcon.new()
	_char.visible = false
	_char.tapped.connect(func(): main.mobiglas.open())
	add_child(_char)
	_tac_btn = TacBtn.new()
	_tac_btn.visible = false
	_tac_btn.tapped.connect(func(): main.tactics.toggle())
	add_child(_tac_btn)
	_grip = Grip.new()
	add_child(_grip)
	_switch = MoveSwitch.new()
	_switch.tapped.connect(func():
		main.touch.set_scheme("action" if main.touch.scheme != "action" else "tap")
		action_bar.close_row()
		ui.toast("Chill: tap to walk, double tap to run, hold still for actions." if main.touch.scheme == "tap" else "Action: left stick walks, right stick looks, the bar below holds stance, items and orders."))
	add_child(_switch)
	action_bar = ActionBar.new()
	action_bar.main = main
	action_bar.hud = self
	add_child(action_bar)
	sight_lines = SightLines.new()
	sight_lines.main = main
	add_child(sight_lines)
	move_child(sight_lines, 0)
	status_menu = StatusMenu.new()
	status_menu.main = main
	ring_menu = ActionRing.new()
	ring_menu.visible = false
	ring_menu.picked.connect(_ring_pick)
	ring_menu.closed.connect(close_ring)
	use_markers = UseMarkers.new()
	use_markers.main = main
	use_markers.hud = self
	add_child(use_markers)
	add_child(ring_menu)
	add_child(status_menu)
	side_list = SideList.new()
	add_child(side_list)
	order_panel = OrderPanel.new()
	order_panel.main = main
	order_panel.hud = self
	add_child(order_panel)
	style_menu_button()


## the MENU button (top right, quiet): restyled again whenever a place swaps in its own panel
func style_menu_button() -> void:
	var tb: Button = ui._test_btn
	tb.icon = null
	tb.text = "MENU"
	tb.custom_minimum_size = Vector2(RIGHT_COL, MENU_H)
	tb.size = tb.custom_minimum_size
	tb.add_theme_font_size_override("font_size", 13)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		tb.add_theme_color_override(c, Color(CREAM.r, CREAM.g, CREAM.b, 0.8))
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		tb.add_theme_stylebox_override(st, ui._box(Color(0.08, 0.08, 0.09, 0.5), Color(CREAM.r, CREAM.g, CREAM.b, 0.4), 1, 6))
	tb.set_anchors_preset(Control.PRESET_TOP_LEFT)


## the action bar (and its two sticks) show in Action mode, on foot, with no card or device over the game
func action_on() -> bool:
	if main.touch == null or main.touch.scheme != "action":
		return false
	var t2 = main.get("t20")
	if t2 != null and t2.flying:
		return false
	return main.captain.mode != "seat" and not card_open and not ship_open and not ui.open and not device_open()


func blocks_walk() -> bool:
	return card_open or device_open() or ring_menu.visible or status_menu.visible or side_list.visible


func device_open() -> bool:
	var mg = main.get("mobiglas")
	var inv = main.get("inventory")
	return (mg != null and mg.blocks_walk()) or (inv != null and inv.is_open)


## a screen point on one of the HUD's buttons (the swipe-up gesture must not start there)
func point_on_button(p: Vector2) -> bool:
	for c in [_ctx, _sec[0], _sec[1], _rock, _mode_btn, _cpl_btn, _dir_btn, _tac_btn, _char, speech.pill, ui._test_btn, _switch]:
		if c.is_visible_in_tree() and Rect2(c.global_position, c.size).grow(4.0).has_point(p):
			return true
	if _squad.visible and Rect2(_squad.global_position, _squad.size).grow(4.0).has_point(p):
		return true
	return false


# ------------------------------------------------------------------ ship controls (SHIP button in the chair)
func open_ship_panel() -> void:
	if card_open:
		return
	ship_open = true
	_veil.visible = true
	_ship_panel.visible = true
	_ship_sync()
	_act_key = ""


func close_ship_panel() -> void:
	if not ship_open:
		return
	ship_open = false
	_ship_panel.visible = false
	_veil.visible = card_open
	_act_key = ""


func _ship_tap(i: int) -> void:
	var fl: Flight = main.flight
	match i:
		0:
			fl.set_gear(not fl.gear_up)
		1:
			fl.set_pods(not fl.pods_hover)
		2:
			fl.set_auto(not fl.auto)
	_ship_sync()


func _ship_sync() -> void:
	var fl: Flight = main.flight
	var gw := fl.gear_word()
	var pw := fl.pods_word()
	_pills[0].text = "GEAR"
	_pills[0].value = gw
	_pills[0].busy = gw == "RAISING" or gw == "LOWERING"
	_pills[0].lit = fl.gear_up
	_pills[1].text = "ENGINES"
	_pills[1].value = pw
	_pills[1].busy = pw == "SWINGING"
	_pills[1].lit = not fl.pods_hover
	_pills[2].text = "AUTO"
	_pills[2].value = "ON" if fl.auto else "OFF"
	_pills[2].busy = false
	_pills[2].lit = fl.auto
	for pl in _pills:
		pl.queue_redraw()


func portrait() -> bool:
	var vs := get_viewport().get_visible_rect().size
	return vs.y > vs.x


## every piece in its own place; runs each frame (cheap), so rotation and text changes never make two meet
func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var tall := vs.y > vs.x
	# the phone's own edges (Dynamic Island / notch, home bar) stay clear: margins grow by the safe-area insets
	var sa: Vector4 = main.safe
	var mt := M + sa.x
	var mr := M + sa.y
	var mb0 := maxf(M, sa.z)
	var mb := mb0 + (ActionBar.BAR_H + GAP if action_on() else 0.0)
	var ml := M + sa.w
	action_bar.area = Rect2(ml, 0, vs.x - ml - mr, vs.y - mb0)
	safe_rect = Rect2(ml, mt, vs.x - ml - mr, vs.y - mt - mb)
	# right column: MENU, then the dial
	var tb: Button = ui._test_btn
	tb.position = Vector2(vs.x - mr - RIGHT_COL, mt)
	_dial.position = Vector2(vs.x - mr - RIGHT_COL, mt + MENU_H + GAP)
	# top left: the character icon (always; amber while something needs him); the text column starts right of it
	var lx := ml
	_char.position = Vector2(ml, mt)
	if _char.visible:
		lx = ml + CHAR + GAP
	# radio pill: top centre, between the icon and the MENU column; the text rows start under it
	var y := mt
	var pill: Control = speech.pill
	if pill.visible:
		pill.set_max(vs.x - mr - RIGHT_COL - GAP - lx)
		var px := (vs.x - pill.size.x) * 0.5
		px = clampf(px, lx, maxf(lx, vs.x - mr - RIGHT_COL - GAP - pill.size.x))
		pill.position = Vector2(px, mt)
		y = mt + pill.size.y + GAP
	elif _char.visible:
		y = mt
	# left column of the top band: read-out, hint / toast; each row starts under the one before
	var colw := vs.x - lx - mr - RIGHT_COL - GAP
	_read.position = Vector2(lx, y + 6.0)
	_read.size = Vector2(colw, 0)
	if _read.visible:
		y = _read.position.y + _read.get_combined_minimum_size().y + 4.0
	var tst: Label = ui._toast
	tst.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tst.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tst.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tst.max_lines_visible = 2
	tst.position = Vector2(lx, y)
	tst.size = Vector2(colw, 0)
	_msg.position = Vector2(lx, y)
	_msg.size = Vector2(colw, 0)
	var row := 0.0
	if tst.modulate.a > 0.02 and tst.text != "":
		row = tst.get_combined_minimum_size().y
	elif _msg.visible and _msg.text != "":
		row = _msg.get_combined_minimum_size().y
	if row > 0.0:
		y += row + GAP
	_cap_lbl.custom_minimum_size = Vector2(minf(colw - 16.0, 460.0), 0)
	_cap_panel.size = Vector2.ZERO
	_cap_panel.position = Vector2(ml, y)
	var top_band := y + (_cap_panel.get_combined_minimum_size().y + GAP if _cap_panel.visible else 0.0)
	if _char.visible:
		top_band = maxf(top_band, mt + CHAR + GAP)
	if _dial.visible:
		top_band = maxf(top_band, _dial.position.y + _dial.size.y + GAP)
	# right thumb: context button in the corner, small ones to its left, rocker above it
	var cx := vs.x - mr - CTX
	var cy := vs.y - mb - CTX
	_ctx.position = Vector2(cx, cy)
	cluster = Rect2(_ctx.position, _ctx.size) if _ctx.visible else Rect2(vs.x - mr, vs.y - mb, 0, 0)
	var sx := cx - GAP
	for r in _sec:
		if not r.visible:
			continue
		sx -= SEC
		r.position = Vector2(sx, vs.y - mb - SEC)
		sx -= GAP
		cluster = cluster.merge(Rect2(r.position, r.size))
	_rock.position = Vector2(cx + (CTX - ROCK.x) * 0.5, cy - GAP - ROCK.y)
	if _rock.visible:
		cluster = cluster.merge(Rect2(_rock.position, _rock.size))
	# ship-controls panel: its bottom row sits where the small buttons were, right edge by the rocker / context button
	if ship_open:
		var right := (_rock.position.x if _rock.visible else cx) - GAP
		_ship_panel.position = Vector2(maxf(ml, right - _ship_panel.size.x), vs.y - mb - _ship_panel.size.y)
		cluster = cluster.merge(Rect2(_ship_panel.position, _ship_panel.size))
	# flight buttons: HOVER / FLIGHT between the sticks, just under their middle; CPL and DIR side by side above it
	var fb_top := vs.y
	if _mode_btn.visible:
		var mx := vs.x * 0.5
		_mode_btn.position = Vector2(mx - MODE * 0.5, vs.y - mb - MODE - 6.0)
		# upright phones: the thumb buttons fill the bottom row, so the flight buttons sit just above them
		if Rect2(_mode_btn.position, _mode_btn.size).grow(GAP * 0.5).intersects(cluster):
			_mode_btn.position.y = cluster.position.y - GAP - MODE
		fb_top = _mode_btn.position.y
		if _cpl_btn.visible:
			_cpl_btn.position = Vector2(mx - ICON - 5.0, fb_top - GAP - ICON)
			_dir_btn.position = Vector2(mx + 5.0, fb_top - GAP - ICON)
			fb_top = _cpl_btn.position.y
	# the on-foot switch: bottom left corner
	_switch.position = Vector2(ml, vs.y - mb - SW)
	# TAC: bottom left, just above the footprints switch; the squad faces and team buttons grow from it
	var n := _squad.get_child_count()
	var want_col := tall
	var row_w := n * FACE + maxf(0.0, n - 1.0) * 8.0
	var tac_base := (_switch.position.y - GAP) if _switch.visible else (vs.y - mb)
	var tac_p := Vector2(ml, tac_base - TAC)
	var tac_w := (GAP + TAC) if _tac_btn.visible else 0.0
	if not tall and ml + tac_w + row_w > cluster.position.x - GAP and cluster.size.x > 0.0:
		want_col = true
	if want_col != _squad_col or not is_instance_valid(_squad):
		_squad_col = want_col
		refresh_squad()
		return
	_squad.reset_size()
	var ss := _squad.get_combined_minimum_size()
	_tac_btn.position = tac_p
	if _squad_col:
		_squad.position = Vector2(ml, maxf(top_band, tac_p.y - GAP - ss.y))
	else:
		_squad.position = Vector2(ml + tac_w, tac_p.y + (TAC - ss.y) * 0.5)
	# the TAC team buttons: in the bottom row, right of TAC; they step up just clear of the right thumb buttons
	var show_team: bool = _tac_btn.visible and main.tactics.is_open
	if show_team:
		var tx := tac_p.x + TAC + GAP
		var ty := tac_p.y + (TAC - ActionBar.BAR_H) * 0.5
		var need := 4.0 * 50.0 + 3.0 * 6.0
		if cluster.size.x > 0.0 and tx + need > cluster.position.x - GAP:
			ty = minf(ty, cluster.position.y - GAP - ActionBar.BAR_H)
		action_bar.place_team(true, Vector2(tx, ty), minf(need, maxf(vs.x - mr - tx, 4.0 * 44.0 + 18.0)))
	else:
		action_bar.place_team(false, Vector2.ZERO, 0.0)
	action_bar.place_row(0.0)
	# swipe-up grip: bottom centre, inside the bottom margin (under everything else)
	_grip.position = Vector2((vs.x - _grip.size.x) * 0.5, vs.y - mb * 0.5 - 3.0 if mb > 14.0 else vs.y - 7.0)
	# speech bubbles: in the world area, never over the captain or a HUD piece
	speech.world_rect = Rect2(ml, top_band, vs.x - ml - mr, vs.y - mb - top_band)
	var av: Array[Rect2] = []
	for c in [_ctx, _sec[0], _sec[1], _rock, _mode_btn, _cpl_btn, _dir_btn, _tac_btn, _char, pill, _ship_panel, ui._test_btn, _switch]:
		if c.visible:
			av.append(Rect2(c.position, c.size).grow(6.0))
	if _squad.visible:
		av.append(Rect2(_squad.position, _squad.get_combined_minimum_size()).grow(6.0))
	var cap_r := captain_rect()
	if cap_r.size.x > 0.0:
		av.append(cap_r)
	speech.avoid = av


# ------------------------------------------------------------------ captions
## someone says a line: a bubble over them if they are beside the captain and on screen, else the radio pill
## (mobiGlas round 1 replaces the old caption box)
func caption(who: String, line: String, col: Color) -> void:
	var person: Person = null
	for p in main.people.everyone:
		if p.first == who:
			person = p
			break
	speech.say(who, line, person, AMBER)


## the captain on screen (bubbles keep off him)
func captain_rect() -> Rect2:
	var cap = main.captain
	if cap == null or not cap.visible:
		return Rect2()
	var cam: Camera3D = main.rig.camera
	var feet: Vector3 = cap.global_position
	var head: Vector3 = feet + Vector3(0, 1.9, 0)
	if cam.is_position_behind(head):
		return Rect2()
	var a := cam.unproject_position(head)
	var b := cam.unproject_position(feet)
	var h := maxf(absf(b.y - a.y), 12.0)
	return Rect2(Vector2(a.x - h * 0.4, a.y - 4.0), Vector2(h * 0.8, h + 8.0))


# ------------------------------------------------------------------ actions
## [label, id, main]: the first main one is the round context button, "up" / "down" the rocker, the rest small
func _actions_now() -> Array:
	var cap = main.captain
	var fl: Flight = main.flight
	var out := []
	if card_open or ui.open or ui.hit_mode:
		return out
	# the T-20 (MENU > PLAY > T-20, or walk to her crew door)
	var t2: T20Ship = main.get("t20")
	if t2 and t2.flying:
		if t2.phase == "parked":
			out.append(["TAKE OFF", "t20_up", true])
			out.append(["EXIT", "t20_exit", false])
		else:
			out.append(["LANDING" if t2.phase == "landing" else "LAND", "t20_land", true])
		var sy5 = main.get("systems")
		if sy5:
			out.append_array(sy5.flight_actions(t2))
		return out
	var sy = main.get("systems")
	if sy and cap.mode == "world":
		out.append_array(sy.actions())
	# (the T-20's ramp, doors, seat and crew options are floating icons now: marker_specs(), no bottom buttons)
	if ship_open:
		return out
	if cap.mode == "cave" and cap.cave:
		return cap.cave.actions()
	if cap.mode == "seat":
		if fl.phase == "parked":
			out.append(["TAKE OFF", "takeoff", true])
		elif fl.phase == "air":
			out.append(["LANDING" if fl.auto_land else "LAND", "land", true])
			var sy6 = main.get("systems")
			if sy6:
				out.append_array(sy6.flight_actions(fl))
		out.append(["STAND UP", "stand", false])
		if not ship_open:
			out.append(["SHIP", "ship", false])
		return out
	if cap.mode == "ship" and fl.inside >= 0.999 and cap.lp.distance_to(Interior.spot("chair")) < 2.0:
		out.append(["SIT", "sit", true])
	# the captain's weapon (Combat status): AIM turns him onto the nearest hostile; he fires by himself in a 20 degree cone
	var cb = main.get("combat")
	if cb != null and cap.mode == "world" and cb.gun_ready():
		if cb.is_aiming():
			out.append(["STOP AIM", "aim_off", true])
		elif cb.nearest_aimable() != null:
			out.append(["AIM", "aim", true])
	var p: Person = main.people.nearest_talkable()
	if p:
		out.append(["TALK · " + p.first.to_upper(), "talk", out.is_empty()])
	# aboard: walk me to the chair / walk me out (the thumb doesn't have to find the way through the decks)
	if cap.mode == "ship" and out.size() < 3:
		if cap.lp.distance_to(Interior.spot("chair")) >= 2.0 and cap.lp.x > -22.0:
			out.append(["TO CHAIR", "to_chair", false])
		if fl.parked_ready() and out.size() < 3:
			out.append(["LEAVE", "leave", false])
	# on foot: the stance button (stand / crouch / crawl), its ring shows how hidden he is. Stays in the lower right
	# (Grigor 2026-12-16: he only meant it out of the mobiGlas character screen); the hold ring MODE keeps the arrows too
	if cap.mode == "world" and main.has_method("cycle_stance") and not cap.swimming and out.size() < 3:
		out.append(["STANCE", "stance", false])
	return out


var _slots := ["", "", ""]


func _rebuild_actions(list: Array) -> void:
	_ctx.release()
	for r in _sec:
		r.release()
	_rock.release()
	_slots = ["", "", ""]
	var rest := []
	var rocker := false
	for a in list:
		var id: String = a[1]
		if id == "up" or id == "down":
			rocker = true
		elif a[2] and _slots[0] == "":
			_slots[0] = id
			_dress(_ctx, a[0])
		else:
			rest.append(a)
	# no main action: the first small one moves into the corner, so the thumb always finds it there
	if _slots[0] == "" and not rest.is_empty():
		var a: Array = rest.pop_front()
		_slots[0] = a[1]
		_dress(_ctx, a[0])
		_ctx.main_action = false
	else:
		_ctx.main_action = true
	for i in 2:
		if i < rest.size():
			_slots[i + 1] = rest[i][1]
			_dress(_sec[i], rest[i][0])
	_ctx.visible = _slots[0] != ""
	for i in 2:
		_sec[i].visible = _slots[i + 1] != ""
	_rock.visible = rocker
	for r in [_ctx] + _sec:
		r.queue_redraw()


func _dress(r: Round, label: String) -> void:
	r.sub = ""
	if label.begins_with("TALK · "):
		r.text = "TALK"
		r.sub = label.substr(7)
	elif label == "SHIP":
		r.text = "SHIP"
		r.sub = "AUTO" if main.flight.auto else "SET"
	elif label == "STANCE":
		r.text = String(main.get("status") if main.get("status") != null else "relaxed").to_upper()
		r.sub = ["STAND", "KNEEL", "CRAWL"][main.captain.stance]
	else:
		r.text = label.replace(" ", "\n")


## the status pop-out beside the button that shows it
func open_status() -> void:
	var btns: Array = [_ctx, _sec[0], _sec[1]]
	var r := Rect2(Vector2(get_viewport().get_visible_rect().size.x - 120.0, 300.0), Vector2(104, 40))
	for i in 3:
		if _slots[i] == "stance":
			r = Rect2(btns[i].position, btns[i].size)
	status_menu.open_at(r)
	move_child(status_menu, get_child_count() - 1)


func _tap_slot(i: int) -> void:
	if _slots[i] != "":
		press(_slots[i])


## a ship spot (locker, boxes, supplies shelf) asked for its store: show it on the inventory, box on top
func _open_store_if_asked(sy) -> void:
	if sy.life == null or sy.life.store_open == "":
		return
	var k: String = sy.life.store_open
	sy.life.store_open = ""
	var st: ShipState = sy.life.state
	var box: Items.Store = {"locker": st.locker, "hold": st.hold, "supplies": st.supplies}.get(k)
	if box != null:
		main.inventory.open(box, k == "hold")


func press(id: String) -> void:
	var cap = main.captain
	var fl: Flight = main.flight
	var sy = main.get("systems")
	if sy and sy.press(id):
		_act_key = ""
		_open_store_if_asked(sy)
		return
	if id.begins_with("cave_") and cap.cave:
		cap.cave.press(id)
		_act_key = ""
		return
	match id:
		"sit":
			cap.sit()
			main.people.on_captain_sat()
		"stand":
			cap.stand()
			main.people.on_captain_stood()
		"takeoff":
			var why := fl.take_off()
			if why != "":
				ui.toast(why)
		"land":
			fl.land()
		"ship":
			open_ship_panel()
		"talk":
			var p: Person = main.people.nearest_talkable()
			if p:
				main.captain.stop_route()
				speak_to(p, talk_id(p))
		"stance":
			open_status()
		"aim":
			main.combat.aim_at(main.combat.nearest_aimable())
		"aim_off":
			main.combat.stop_aim()
		"to_chair":
			cap.walk_to(Interior.spot("chair_side"))
		"leave":
			cap.walk_to(Vector2(Interior.FOOT_X + 0.3, 0.0), true)
		"t20_board":
			var t2: T20Ship = main.t20
			t2.board()
			cap.visible = false
			cap.set_physics_process(false)
			ui.toast("T-20: in the seat. TAKE OFF, then steer with the stick.")
		"mode":
			var t2m: T20Ship = main.get("t20")
			if t2m and t2m.flying:
				var w := t2m.toggle_mode()
				if w != "":
					ui.toast(w)
			else:
				fl.toggle_mode()
		"cpl":
			var c := _core()
			if c:
				c.set_coupled(not c.coupled)
				ui.toast("Coupled: let go and she settles, holds the spot and the height." if c.coupled else "Decoupled: she keeps her drift, climb and spin until you push against them.")
		"dir":
			var c := _core()
			if c:
				c.directional = not c.directional
				ui.toast("Directional: push the stick where you want her to go on screen." if c.directional else "Relative: stick up flies her ahead, sideways turns her; the height stick slides her.")
		"t20_toseat":
			var ts: T20Ship = main.t20
			var sp2: Vector3 = ts.global_transform * Vector3(6.3, 0.0, 0.0)
			cap.go_to("world", Vector2(sp2.x, sp2.z), false)
		"t20_ramp":
			main.t20.toggle_ramp()
		"t20_door":
			main.t20.toggle_door()
		"t20_crew_in":
			var nb: int = main.t20.board_crew(main.people.squad)
			ui.toast("%d in the hold. They walk up the ramp." % nb if nb > 0 else "Nobody to load: ask your crew to come with you first.")
		"t20_crew_out":
			main.t20.unload_crew()
			ui.toast("Crew out of the hold, following you.")
		"t20_up":
			main.t20.take_off()
		"t20_land":
			main.t20.land()
		"t20_exit":
			var w: Vector3 = main.t20.exit()
			cap.place_world(w)
			cap.visible = true
			cap.set_physics_process(true)
	_act_key = ""


## the HUD steps back while the mobiGlas sheet is up (it would show through the glass); the character icon stays
## for the sheet (its tab is lit)
func _step_back() -> void:
	var mg = main.get("mobiglas")
	var k: float = clampf(mg._anim, 0.0, 1.0) if mg != null else 0.0
	if absf(k - _back) < 0.001:
		return
	_back = k
	for c in get_children():
		if c is CanvasItem and c != ring_menu:
			(c as CanvasItem).modulate.a = 1.0 - k
	# the MENU button lives in the menu layer; it steps back with the rest (sideways the sheet covers it)
	var mg_tall: bool = mg == null or get_viewport().get_visible_rect().size.y >= get_viewport().get_visible_rect().size.x
	ui._test_btn.modulate.a = 1.0 - (k if not mg_tall else 0.0)
	ui._test_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE if (k > 0.5 and not mg_tall) else Control.MOUSE_FILTER_STOP


var _back := 0.0


func _process(delta: float) -> void:
	var cap = main.captain
	var fl: Flight = main.flight
	_step_back()
	if cap.route_fail != "":
		ui.toast(cap.route_fail)
		cap.route_fail = ""
	# the chair flies the ship
	fl.seated = cap.mode == "seat"
	var sticks := _flight_sticks()
	var hands: bool = not card_open and not ui.open and not device_open()
	fl.stick = sticks[0] if fl.seated and hands else Vector2.ZERO
	fl.stick_r = sticks[1] if fl.seated and hands else Vector2.ZERO
	fl.r_held = sticks[2] and fl.seated and hands
	fl.up = _btn_up or _rock.up_on or Input.is_key_pressed(KEY_SPACE)
	fl.down = _btn_down or _rock.down_on or Input.is_key_pressed(KEY_C)
	var t2: T20Ship = main.get("t20")
	if t2:
		t2.stick = sticks[0] if t2.flying and hands else Vector2.ZERO
		t2.stick_r = sticks[1] if t2.flying and hands else Vector2.ZERO
		t2.r_held = sticks[2] and t2.flying and hands
		t2.up = t2.flying and fl.up
		t2.down = t2.flying and fl.down
	_flight_buttons()
	if ship_open:
		if cap.mode != "seat" or card_open:
			close_ship_panel()
		else:
			_ship_sync()
	var list := _actions_now()
	var key := ("A" if fl.auto else "M") + str(cap.stance) + String(main.get("status") if main.get("status") != null else "")
	for a in list:
		key += a[0] + "|"
	if key != _act_key:
		_act_key = key
		_rebuild_actions(list)
	# the squad tags show only while TAC is on (Grigor 2026-12-18); the TAC button itself shows whenever there is a squad
	_squad.visible = not card_open and _squad.get_child_count() > 0 and main.tactics.is_open
	_tac_btn.visible = not card_open and not main.people.squad.is_empty() and not ship_open
	_tac_btn.lit = main.tactics.is_open
	var vit = main.get("vitals")
	var glow_icon: bool = vit != null and vit.icon_glow() and not card_open and not device_open()
	# the character icon is the always-there way into the mobiGlas (swipe up works too)
	var show_icon: bool = not card_open and not device_open()
	if _char.visible != show_icon:
		_char.visible = show_icon
	# one button for the device: it pulses for radio too (the thin bottom line is gone; swiping up still opens it)
	var g: bool = glow_icon or speech.unread_radio > 0
	if _char.glow != g or g:
		_char.glow = g
		_char.queue_redraw()
	_grip.visible = false
	var on_foot: bool = cap.mode != "seat" and not card_open and not ship_open and not ui.open
	var t2s = main.get("t20")
	if t2s != null and t2s.flying:
		on_foot = false
	_switch.visible = on_foot
	if _switch.tap_mode != (main.touch.scheme != "action"):
		_switch.tap_mode = main.touch.scheme != "action"
		_switch.queue_redraw()
	var bar_on := action_on()
	if action_bar.is_bar_shown() != bar_on:
		action_bar.show_bar(bar_on)
		if not bar_on:
			action_bar.close_row()
	if bar_on:
		action_bar.refresh()
	# while a row of the bar is open it has the thumb zone to itself: the right-hand buttons and the switch step aside
	var row_open: bool = bar_on and action_bar.cat != ""
	if row_open:
		for c in [_ctx, _sec[0], _sec[1], _rock, _switch]:
			if c.visible:
				c.visible = false
				if not _row_hid.has(c):
					_row_hid.append(c)
	elif not _row_hid.is_empty():
		for c in _row_hid:
			c.visible = true
		_row_hid.clear()
	if ring_menu.visible and (cap.mode == "seat" or card_open):
		close_ring()
	# under an open device the game is only scenery: no buttons show through the glass
	var dev := device_open()
	if visible == dev:
		visible = not dev
		if ui._test_btn:
			ui._test_btn.visible = not dev
	# stance ring: how hidden the captain is from the nearest watcher (Halden cover)
	for i in 3:
		var r: Round = _ctx if i == 0 else _sec[i - 1]
		var m := -1.0
		if _slots[i] == "stance" and main.get("cover_now") is Dictionary and main.cover_now.has("seen"):
			m = 1.0 - float(main.cover_now["seen"])
		if absf(r.meter - m) > 0.01:
			r.meter = m
			r.queue_redraw()
	# flight read-out: one quiet line, only while flying or in the chair
	var flying := fl.seated or fl.phase != "parked"
	_read.visible = flying and not card_open and not (ring.visible and ring.alpha > 0.5)
	if not fl.seated and fl.airborne():
		_read.visible = false
	if t2 and t2.flying and not card_open and not ring.visible:
		_read.visible = true
		_read.text = "T-20   %d m   %d m/s" % [roundi(t2.alt), roundi(t2.core.ground_speed())]
		_read.add_theme_color_override("font_color", CREAM)
	elif _read.visible:
		var low := fl.airborne() and fl.alt < Flight.ALIGN_ALT
		_read.text = "%d m   %03d°   %d m/s   LANDS %03d" % [roundi(fl.alt), fl.heading_deg(), roundi(fl.core.ground_speed()), fl.land_deg()]
		_read.add_theme_color_override("font_color", AMBER if low else CREAM)
	# hint: shows when it changes, fades after a few seconds (the read-out stays)
	var s := _status() if flying and fl.seated else ""
	if s != _msg_text:
		_msg_text = s
		_msg.text = s
		_msg_t = 6.0 if s != "" else 0.0
	_msg_t = maxf(0.0, _msg_t - delta)
	_msg.visible = _msg_t > 0.0 and not card_open and not (ui._toast.modulate.a > 0.02)
	_msg.modulate.a = clampf(_msg_t / 0.8, 0.0, 1.0)
	_dial.visible = false      # Grigor 2026-12-13: no ship interface while he walks about; Ines flies her
	if _dial.visible:
		_dial.queue_redraw()
	if _cap_t > 0.0:
		_cap_t -= delta
		_cap_panel.modulate.a = clampf(_cap_t / 0.6, 0.0, 1.0)
		if _cap_t <= 0.0:
			_cap_panel.visible = false
	_cap_panel.visible = false
	_layout()
	speech.place(delta / maxf(Engine.time_scale, 0.01), card_open or device_open())


## the flight model flown from a seat now (Brask or T-20), or null
func _core() -> FlightCore:
	var t2: T20Ship = main.get("t20")
	if t2 and t2.flying:
		return t2.core
	if main.captain.mode == "seat":
		return main.flight.core
	return null


## [move stick, height stick, height stick held]: thumbs (shaped by Stick feel), keys on a computer
## (WASD move stick, arrows height stick). Screen axes: x right, y down. Directional hover shapes the move stick as
## one push (its length on the curve); otherwise each axis has its own curve.
func _flight_sticks() -> Array:
	var tc = main.touch
	var l: Vector2 = tc.stick
	var r: Vector2 = tc.stick_r
	var held: bool = tc.r_held
	if StickFeel.mirrored and tc.twin():
		var tmp := l
		l = r
		r = tmp
	var c := _core()
	var twin: bool = tc.twin()
	if twin:
		var kl := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		var kr := Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)), float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
		if l.length() < 0.02:
			l = kl.limit_length(1.0)
		if r.length() < 0.02 and kr != Vector2.ZERO:
			r = kr
			held = true
	else:
		var st := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if l.length() < 0.05:
			l = st
	if c and c.mode == "hover" and c.directional:
		l = StickFeel.radial("L", l)
	else:
		l = StickFeel.split("L", l)
	r = StickFeel.split("R", r)
	return [l, r, held]


## HOVER / FLIGHT between the sticks; CPL / DEC and DIR / REL above it (hover only)
func _flight_buttons() -> void:
	var c := _core()
	var on: bool = c != null and main.touch.twin() and not card_open and not ui.open and not ship_open
	_mode_btn.visible = on
	_cpl_btn.visible = on and c.mode == "hover" and not c.locked()
	_dir_btn.visible = _cpl_btn.visible
	if not on:
		return
	var t := "FLIGHT" if c.mode == "hover" else "HOVER"
	var sub := "TAP"
	var m := -1.0
	if c.locked():
		t = "FLIGHT" if c.ho_dir > 0 else "HOVER"
		sub = "…"
		var tot := FlightCore.PRE + FlightCore.SWING + FlightCore.POST
		var done := c.ho_t + (FlightCore.PRE if c.ho == "swing" else 0.0) + (FlightCore.PRE + FlightCore.SWING if c.ho == "post" else 0.0)
		m = clampf(done / tot, 0.0, 1.0)
	if _mode_btn.text != t or _mode_btn.sub != sub or absf(_mode_btn.meter - m) > 0.01:
		_mode_btn.text = t
		_mode_btn.sub = sub
		_mode_btn.meter = m
		_mode_btn.queue_redraw()
	var ct := "CPL" if c.coupled else "DEC"
	var dt := "DIR" if c.directional else "REL"
	if _cpl_btn.text != ct:
		_cpl_btn.text = ct
		_cpl_btn.queue_redraw()
	if _dir_btn.text != dt:
		_dir_btn.text = dt
		_dir_btn.queue_redraw()


func _status() -> String:
	var fl: Flight = main.flight
	if fl.want_inside or fl.dark > 0.0 or fl.inside > 0.0:
		if fl.want_inside:
			if fl.inside >= 1.0:
				return ""
			if fl.airborne() and fl.dark < 1.0:
				return "1 · Outside goes dark"
			if fl.frame != fl.land_frame():
				return "2 · The ship steps round to the interior view"
			return "3 · Interior"
		return "Sitting down…"
	match fl.phase:
		"parked":
			if fl.kneel < 0.999:
				return "Down. Kneeling…"
			if fl.ramp < 0.999:
				return "Kneeling. Ramp coming down…"
			return "Parked. Ramp down."
		"prep":
			if fl.ramp > 0.001:
				return "Ramp coming up…"
			return "Rising off the knees, pods swinging to hover…"
	var err := absf(rad_to_deg(angle_difference(fl.h, Flight.LAND_H)))
	if fl.alt >= Flight.ALIGN_ALT and fl.auto_land:
		return "Descending. Any heading above 30 m."
	var c: FlightCore = fl.core
	if c.locked():
		return "Hand-over to %s: sticks locked for a moment." % ("FLIGHT" if c.ho_dir > 0 else "HOVER")
	if c.mode == "flight":
		return "FLIGHT · right stick: throttle (stays put), slide · left stick: turn, nose (let go = level)."
	if fl.alt >= Flight.ALIGN_ALT or (not fl.auto_land and not fl.down and fl.stick_r.y <= 0.1):
		if c.directional:
			return "HOVER · left stick: where she goes · right stick: climb / sink, drift. FLIGHT button for speed."
		return "HOVER · left stick: ahead / back, turn · right stick: climb / sink, slide."

	if err > 1.0:
		return "Lining up: %d° to go%s" % [roundi(err), ", holding at 10 m" if fl.alt <= Flight.LINE_UP_HOLD + 0.2 else ""]
	return "Lined up%s. Hold DOWN or tap LAND." % (" over the pad" if fl.on_pad() else "")


func _draw_dial() -> void:
	var fl: Flight = main.flight
	var cam: Camera3D = main.rig.camera
	var c := Vector2(RIGHT_COL * 0.5, 28)
	_dial.draw_circle(c, 24, Color(0, 0, 0, 0.55))
	_dial.draw_arc(c, 24, 0, TAU, 40, Color(CREAM.r, CREAM.g, CREAM.b, 0.45), 1.0, true)
	var o: Vector3 = main.ship.global_position
	var n := Vector3(cos(fl.h), 0, -sin(fl.h))
	var d := (cam.unproject_position(o + n * 10.0) - cam.unproject_position(o)).normalized()
	_dial.draw_line(c - d * 8.0, c + d * 18.0, AMBER, 3.0, true)
	_dial.draw_circle(c + d * 18.0, 3.5, AMBER)
	var f := ThemeDB.fallback_font
	_dial.draw_string(f, Vector2(0, 70), "FLYING", HORIZONTAL_ALIGNMENT_CENTER, RIGHT_COL, 10, CREAM)


# ------------------------------------------------------------------ taps in the world
func _unhandled_input(event: InputEvent) -> void:
	var id := -99
	var pressed := false
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch:
		id = event.index
		pressed = event.pressed
		pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		id = -1
		pressed = event.pressed
		pos = event.position
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				var l := _actions_now()
				if not l.is_empty() and l[0][1] not in ["up", "down"]:
					press(l[0][1])
			KEY_T:
				press("talk")
			KEY_F:
				if main.captain.mode == "seat":
					press("stand")
				elif not _actions_now().is_empty() and _actions_now()[0][1] == "sit":
					press("sit")
			KEY_L:
				press("land")
			KEY_G:
				if main.captain.mode == "seat":
					main.flight.set_gear(not main.flight.gear_up)
			KEY_V:
				if main.captain.mode == "seat":
					main.flight.set_pods(not main.flight.pods_hover)
			KEY_ESCAPE:
				close_ring()
		return
	if id == -99:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			open_ring(event.position)      # a computer: right click = the action menu
		return
	# a finger that lands while a menu, card or the device is up (or on the tap that just closed one) is not a walk
	if pressed:
		var cf = main.ui.get("closed_frame")
		if main.blocks_walk() or main.just_closed() or int(cf if cf != null else -9) >= Engine.get_process_frames() - 1:
			_press.erase(id)
			return                      # this finger closed a menu: it is spent (no walk on its release)
		_press[id] = [pos, Time.get_ticks_msec()]
	elif _press.has(id):
		var p: Array = _press[id]
		_press.erase(id)
		if main.blocks_walk():
			return
		if pos.distance_to(p[0]) < 12.0 and Time.get_ticks_msec() - int(p[1]) < 450:
			main.world_tap(pos)


## canvas position -> 3D viewport position
func _to_view(p: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * p if false else p


func screen_of(w: Vector3) -> Vector2:
	return main.rig.camera.unproject_position(w)


## a tap in the world (tap-to-move round 1). In order:
##   a person            their talk card when near, otherwise the captain walks up to them (TALK then shows)
##   the captain         with crew selected: hands the finger back to him (selection clears); otherwise stops him
##   crew selected       they go to the spot (selection stays)
##   anything else       the captain walks there; a double tap runs
var _last_tap := [Vector2(-999, -999), 0]


## the person under a screen point, or null
func person_at(vp: Vector2) -> Person:
	var cam: Camera3D = main.rig.camera
	var best: Person = null
	var bd := INF
	var px_per_m: float = get_viewport().get_visible_rect().size.y / main.rig.size
	for p in main.people.everyone:
		if not p.visible:
			continue
		var sp := cam.unproject_position(p.world_pos() + Vector3(0, 0.9, 0))
		var d := sp.distance_to(vp)
		if d < maxf(24.0, px_per_m * 1.1) and d < bd:
			bd = d
			best = p
	return best


func world_tap(pos: Vector2) -> void:
	if order_panel.visible:
		order_panel.cancel()              # a tap elsewhere drops a staged order (the demo's rule)
		return
	var cam: Camera3D = main.rig.camera
	var vp := _to_view(pos)
	var people: People = main.people
	var cap: CharacterBody3D = main.captain
	var best: Person = person_at(vp)
	var px_per_m: float = get_viewport().get_visible_rect().size.y / main.rig.size
	var on_cap: bool = cap.mode != "seat" and cam.unproject_position(cap.global_position + Vector3(0, 0.9, 0)).distance_to(vp) < maxf(24.0, px_per_m * 0.9)
	if on_cap and (best == null or not people.selected().is_empty()):
		if not people.selected().is_empty() and main.specialty.order_selected(cap):
			people.clear_selection()
			return
		if not people.selected().is_empty():
			people.clear_selection()
			ui.toast("Back to you.")
		else:
			cap.stop_route()
			think()
		return
	if best:
		_tap_person_crew(best)
		return
	var gp := ground_point(vp)
	if gp.is_empty():
		return
	if people.selected().is_empty() and main.get("combat") != null and main.combat.gun_ready():
		var tgt = _hostile_at(vp)
		if tgt != null:
			main.combat.aim_at(tgt)             # tap a hostile = aim (he fires by himself inside the 20 degree cone)
			return
	if not people.selected().is_empty():
		var hostile = _hostile_at(vp)
		if hostile != null:
			_pin(hostile)
			return
		if people.send(gp["m"], gp["p"]):
			main.touch.ping(gp["m"], gp["p"])
		else:
			ui.toast("They can't get there.")
		return
	if main.touch.scheme != "tap" or cap.mode == "seat":
		return
	var now := Time.get_ticks_msec()
	var double: bool = now - int(_last_tap[1]) < 380 and pos.distance_to(_last_tap[0]) < 48.0
	_last_tap = [pos, now]
	cap.go_to(gp["m"], gp["p"], double or (cap.route_run and cap.routing()))
	main.touch.ping(gp["m"], gp["p"])


## the walkable spot under a screen point: {m: "ship", p: deck-local} when the decks are showing, else
## {m: "world", p: ground x, z} (the ground height is followed over the hills); {} when nothing is there
func ground_point(vp: Vector2) -> Dictionary:
	var cam: Camera3D = main.rig.camera
	var o := cam.project_ray_origin(vp)
	var dir := cam.project_ray_normal(vp)
	var inter: Interior = main.interior
	if main.flight.inside >= 0.999:
		# the deck he is looking at first (on the main deck the upper deck is peeled away)
		for f in ([Interior.F1, Interior.F2] if inter.deck_shown == "main" else [Interior.F2, Interior.F1]):
			var y: float = main.ship.global_position.y + f
			var hit: Vector3 = o + dir * ((y - o.y) / dir.y)
			var l := inter.ship_local(hit)
			if inter.walkable(l) and absf(inter.height_at(l) - f) < 0.3:
				return {"m": "ship", "p": l}
	if absf(dir.y) < 0.01:
		return {}
	var g := 0.0
	var hit2: Vector3 = o
	for i in 4:
		hit2 = o + dir * ((g - o.y) / dir.y)
		g = main.ground_height(hit2.x, hit2.z)
	return {"m": "world", "p": Vector2(hit2.x, hit2.z)}


## what floats an icon over the world: [{key, pos (world), icon, r (how near he must be), items [[label, press id, main]]}]
func marker_specs() -> Array:
	var out := []
	var cap = main.captain
	var fl: Flight = main.flight
	if cap == null or cap.mode == "seat" or ui.hit_mode:
		return out
	var t2: T20Ship = main.get("t20")
	if t2 and cap.mode == "world" and not t2.flying and t2.phase == "parked":
		var rf := t2.ramp_foot()
		out.append({"key": "t20_ramp", "pos": Vector3(rf.x, main.ground_height(rf.x, rf.y) + 1.2, rf.y), "icon": "ramp", "r": 9.0,
			"items": [["RAMP UP" if t2.ramp > 0.5 else "RAMP DOWN", "t20_ramp", true]]})
		var dw := t2.door_world()
		var its := []
		if t2.can_board(cap.global_position):
			its.append(["FLY T-20", "t20_board", true])
		its.append(["CLOSE DOOR" if t2.door_is_open() else "OPEN DOOR", "t20_door", its.is_empty()])
		if not main.people.squad.is_empty() and t2.passengers.size() < main.people.squad.size():
			its.append(["BOARD CREW", "t20_crew_in", false])
		if t2.aboard_count() > 0 or t2.boarding_count() > 0:
			its.append(["UNLOAD CREW", "t20_crew_out", false])
		out.append({"key": "t20_door", "pos": dw + Vector3(0, 2.2, 0), "icon": "door", "r": 7.0, "items": its})
	# inside the T-20: the cockpit door, the pilot's seat and the cabin spots (galley, bunk, panels ...)
	if t2 and cap.mode == "world" and not t2.flying and t2.phase == "parked" and t2.inside:
		var seat_its := []
		if t2.can_board(cap.global_position):
			seat_its.append(["FLY T-20", "t20_board", true])
		else:
			seat_its.append(["TO THE SEAT", "t20_toseat", true])
		out.append({"key": "t20_seat", "pos": t2.global_transform * Vector3(6.3, T20Ship.FLOOR_H + 1.9, 0.0), "icon": "seat", "r": 12.0, "items": seat_its})
		out.append({"key": "t20_cab_door", "pos": t2.global_transform * Vector3(5.5, T20Ship.FLOOR_H + 1.5, 0.0), "icon": "door", "r": 4.5,
			"items": [["CLOSE DOOR" if t2.door_is_open() else "OPEN DOOR", "t20_door", true]]})
		var sy = main.get("systems")
		if sy and sy.life:
			out.append_array(sy.life.markers())
	# the Brask's chair, from anywhere aboard
	if cap.mode == "ship" and fl.inside >= 0.999:
		var cs: Vector3 = main.interior.to_world(Interior.spot("chair"))
		var its2 := []
		if cap.lp.distance_to(Interior.spot("chair")) < 2.0:
			its2.append(["SIT", "sit", true])
		else:
			its2.append(["TO CHAIR", "to_chair", true])
		if fl.parked_ready():
			its2.append(["LEAVE", "leave", false])
		out.append({"key": "brask_chair", "pos": cs + Vector3(0, 1.6, 0), "icon": "seat", "r": 14.0, "items": its2})
	return out


## the crew demo's person taps. Nobody selected: a squad member is selected (tap again to talk to them);
## crew selected: tapping a selected one deselects them (or talks, when they are the only one), tapping anyone
## else opens the orders between the two. Everyone else: the plain talk / walk-up tap.
func _tap_person_crew(p: Person) -> void:
	var people: People = main.people
	var sel := people.selected()
	if people.squad.has(p) and p.hp > 0.0:
		if sel.is_empty():
			p.set_meta("sel", true)
			refresh_squad()
			ui.toast("%s selected. Tap a spot to send them, hold and drag to set facing." % p.first)
			return
		if sel.has(p):
			if sel.size() == 1:
				tap_person(p)
			else:
				p.set_meta("sel", false)
				refresh_squad()
			return
	if not sel.is_empty():
		var vp := get_viewport().get_visible_rect().get_center()
		var sp := screen_of(p.world_pos() + Vector3(0, 0.9, 0))
		open_ring_with(pair_items(sel, p), sp if sp.x == sp.x else vp)
		return
	tap_person(p)


## orders between the selected crew and one other person (the demo's pair menu)
func pair_items(sel: Array, other: Person) -> Array:
	var people: People = main.people
	var out := []
	var m: String = other.mode
	for sp in sel:
		var jb: String = main.specialty.job_for(sp, other)
		if jb != "":
			var spp: Person = sp
			out.append([("%s %s" % [main.specialty.JOBS[jb]["label"], other.first]).to_upper(), func():
				main.specialty.order(spp, other, jb)
				main.people.clear_selection(), true])
	out.append(["GO TO " + other.first.to_upper(), func():
		if people.send(m, other.lp + Vector2(1.2, 0.6)):
			main.touch.ping(m, other.lp), true])
	out.append(["GUARD " + other.first.to_upper(), func():
		if people.send(m, other.lp + Vector2(1.5, 0.0)):
			for p in sel:
				p.set_meta("then", "guard")
			main.touch.ping(m, other.lp), false])
	out.append(["COVER " + other.first.to_upper(), func():
		if people.send(m, other.lp + Vector2(-1.5, 0.0)):
			for p in sel:
				p.set_meta("then", "cover")
			main.touch.ping(m, other.lp), false])
	out.append(["CLEAR", func(): people.clear_selection(), false])
	return out


## the nearest alive hostile under a screen point (selected crew tap one to pin it down)
func _hostile_at(vp: Vector2):
	var c = main.get("combat")
	if c == null:
		return null
	var best = null
	var bd := 34.0
	for h in c.alive_hostiles():
		var d := screen_of(h.global_position + Vector3(0, 0.9, 0)).distance_to(vp)
		if d < bd:
			bd = d
			best = h
	return best


## the selected crew face the hostile, hold, and fire at will: pinned down (the demo's PIN)
func _pin(h) -> void:
	var people: People = main.people
	var sel := people.selected()
	for p in sel:
		p.face(h.global_position)
		p.order = "hold"
		p.path.clear()
		p.status = "combat"
		p.roe = "will"
		p.act = "pinning the hostile down"
	if not sel.is_empty():
		people.say(sel[0], "Pinning it down.")
	people.clear_selection()


func tap_person(p: Person) -> void:
	var people: People = main.people
	if people._can_talk(p):
		main.captain.stop_route()
		speak_to(p, talk_id(p))
	elif main.touch.scheme == "tap" and main.captain.mode != "seat":
		main.captain.go_to(p.mode, p.lp, false, p)
		main.touch.ping(p.mode, p.lp)
	else:
		ui.toast("%s is too far to talk to. Walk closer." % p.first)


# ------------------------------------------------------------------ the hold action menu (tap mode)
## what can be done at a screen point: [[label, callable, main]]. Squad selected = their orders; a person = walk up,
## or near: talk and their orders; the parked ship from outside = board / to the chair; aboard = to the chair, leave;
## the ground = walk, run, sneak there, or look that way.
func ring_items(vp: Vector2) -> Array:
	var people: People = main.people
	var cap = main.captain
	var fl: Flight = main.flight
	var out := []
	if on_captain(vp) and person_at(vp) == null:
		return self_items()
	var gp := ground_point(vp)
	var who := person_at(vp)
	var sel := people.selected()
	if not sel.is_empty() and not gp.is_empty() and (who == null or sel.has(who)):
		out.append(["GO HERE", func(): people.send(gp["m"], gp["p"]), true])
		out.append(["COVER HERE", func(): _squad_at(gp, "cover"), false])
		out.append(["SCAN HERE", func(): _squad_at(gp, "scan"), false])
		out.append(["FACE HERE", func(): _squad_face(gp), false])
		out.append(["COME BACK", func():
			for p in people.selected():
				people.do(p, "follow"), false])
		out.append(["CLEAR", func():
			people.clear_selection(), false])
		return out
	if who != null and people.squad.has(who) and sel.is_empty():
		for q in people.squad:
			if q.hp > 0.0:
				q.set_meta("sel", true)
		refresh_squad()
		ui.toast("Squad selected. Tap or hold a spot; drag to face and spread them.")
		return out
	if who != null:
		return person_items(who)
	if gp.is_empty() or cap.mode == "seat":
		return out
	var ship_hit := false
	if not cap.aboard() and fl.parked_ready():
		var cam: Camera3D = main.rig.camera
		ship_hit = main.ship.hit_zone(cam.project_ray_origin(vp), cam.project_ray_normal(vp)) != ""
	if ship_hit:
		out.append(["BOARD", func(): _walk(Interior.spot("hold_mid"), "ship", false), true])
		out.append(["TO THE CHAIR", func(): _walk(Interior.spot("chair_side"), "ship", false), false])
		out.append(["WALK HERE", func(): _walk(gp["p"], gp["m"], false), false])
		return out
	out.append(["WALK HERE", func(): _walk(gp["p"], gp["m"], false), true])
	out.append(["RUN HERE", func(): _walk(gp["p"], gp["m"], true), false])
	out.append(["SNEAK HERE", func():
		cap.stance = maxi(cap.stance, 1)
		_walk(gp["p"], gp["m"], false), false])
	if gp["m"] == "world" and main.get("combat") != null:
		out.append(["PLACE HOSTILE", func(): main.combat.place_hostile(gp["p"].x, gp["p"].y), false])
		if not main.combat.hostiles.is_empty():
			out.append(["CLEAR HOSTILES", func(): main.combat.clear_hostiles(), false])
			out.append(["HOSTILES FIRE", func():
				main.combat.fire_on = not main.combat.fire_on
				ui.toast("Hostiles fire: " + ("on" if main.combat.fire_on else "off")), false])
	var sy2 = main.get("systems")
	if sy2:
		out.append_array(sy2.ground_items(gp))
	out.append(["LOOK", func():
		var w: Vector3 = main.interior.to_world(gp["p"]) if gp["m"] == "ship" else Vector3(gp["p"].x, 0, gp["p"].y)
		var d: Vector3 = w - cap.global_position
		cap.stop_route()
		if Vector2(d.x, d.z).length() > 0.2:
			cap.facing = Vector2(d.x, d.z).normalized(), false])
	if cap.aboard():
		out.append(["TO THE CHAIR", func(): _walk(Interior.spot("chair_side"), "ship", false), false])
		if fl.parked_ready():
			out.append(["LEAVE SHIP", func():
				var w2: Vector3 = main.ship.global_transform * Vector3(Interior.FOOT_X - 4.0, 0, 0)
				_walk(Vector2(w2.x, w2.z), "world", false), false])
	return out


## hold on a person (or tap a lit squad face): everything there is to do with them, on the ring. Near (or squad,
## by radio): TALK first, then what the old talk card offered; far: walk or run up, crew answer the radio; LOOK last.
func person_items(who: Person) -> Array:
	var people: People = main.people
	var cap = main.captain
	var out := []
	if people._can_talk(who):
		out.append(["TALK", func():
			cap.stop_route()
			speak_to(who, talk_id(who)), true])
		for ch in people.card(who)["chips"]:
			if ch[1] in ["talk", "small"]:
				continue
			var id: String = ch[1]
			out.append([ch[0], func():
				speak_to(who, id)
				if id == "follow":
					cap.stop_route(), false])
	else:
		out.append(["WALK UP", func():
			cap.go_to(who.mode, who.lp, false, who)
			main.touch.ping(who.mode, who.lp), true])
		out.append(["RUN UP", func():
			cap.go_to(who.mode, who.lp, true, who)
			main.touch.ping(who.mode, who.lp), false])
		# crew out of reach answer the radio (squad members are in reach by radio: the branch above)
		if who.kind == "crew":
			out.append(["RADIO REPORT", func(): speak_to(who, "report"), false])
			out.append(["RADIO WITH ME", func(): speak_to(who, "follow"), false])
	# combat status: the squad's fire rule, cover and overwatch (the old crew demo's Fire menu)
	if people.squad.has(who) and main.get("status") == "combat" and who.hp > 0.0:
		for r in [["HOLD FIRE", "hold", "Holding fire."], ["RETURN FIRE", "return", "Only if they shoot first."], ["FIRE AT WILL", "will", "Weapons free."]]:
			var rk: String = r[1]
			var rs: String = r[2]
			out.append([r[0], func():
				who.roe = rk
				people.say(who, rs), who.roe == rk])
		out.append(["TAKE COVER", func(): _take_cover(who), false])
		out.append(["OVERWATCH", func(): _overwatch(who), false])
	var sy4 = main.get("systems")
	if sy4:
		out.append_array(sy4.person_items(who))
	out.append(["LOOK", func(): look_at_person(who), false])
	return out


## go to the most sheltered spot within 12 m of where they stand
func _take_cover(who: Person) -> void:
	var best: Vector2 = who.lp
	var bs: float = main.shelter_at(who.lp.x, who.lp.y)
	for r in [3.0, 6.0, 9.0, 12.0]:
		for i in 12:
			var q: Vector2 = who.lp + Vector2(r, 0).rotated(i * TAU / 12.0)
			var s: float = main.shelter_at(q.x, q.y)
			if s > bs + 0.05:
				bs = s
				best = q
	if best == who.lp or not who.go_to("world", best, true):
		main.people.say(who, "No cover near, Captain.")
		return
	who.order = "goto"
	who.act = "taking cover"
	main.people.say(who, "Finding cover!")


## turn toward the nearest known hostile (or the way the captain faces) and hold there
func _overwatch(who: Person) -> void:
	var wp: Vector3 = who.world_pos()
	var tgt: Vector3 = wp + Vector3(main.captain.facing.x, 0, main.captain.facing.y) * 10.0
	var bd := 1e9
	for h in main.combat.alive_hostiles():
		var d := wp.distance_to(h.global_position)
		if d < bd:
			bd = d
			tgt = h.global_position
	who.face(tgt)
	who.order = "hold"
	who.path.clear()
	who.act = "on overwatch"
	main.people.say(who, "On overwatch.")


## COMMS: everybody from the crew (squad or not) who is away from the captain comes to him. Squad members follow again.
func call_away_team() -> void:
	var people: People = main.people
	var cp: Vector3 = main.captain.global_position
	var n := 0
	var all: Array = []
	for p in people.squad:
		all.append(p)
	for p in people.crew:
		if not all.has(p):
			all.append(p)
	for p in all:
		if p.hp <= 0.0 or people._near(p, cp) <= 5.0:
			continue
		if people.squad.has(p):
			people.do(p, "follow")
		else:
			people.do(p, "come")
		n += 1
	speech.say_self("All hands, to me.")
	ui.toast("Calling the away team: %d on the way." % n if n > 0 else "Everyone is already here.")


## COMMS (mobiGlas): crew answer the radio from anywhere, squad or not (Grigor 20:03Z); pad people have no radio
func radio_items(who: Person) -> Array:
	if who.kind != "crew" and not main.people.squad.has(who):
		return person_items(who)
	var people: People = main.people
	var out := []
	out.append(["RADIO TALK", func(): speak_to(who, "talk"), false])
	out.append(["REPORT", func(): speak_to(who, "report"), false])
	out.append(["COME TO ME", func(): speak_to(who, "come"), true])
	if not people.squad.has(who):
		out.append(["WITH ME", func(): speak_to(who, "follow"), false])
	else:
		if who.order == "follow":
			out.append(["HOLD", func(): speak_to(who, "hold"), false])
		else:
			out.append(["FOLLOW", func(): speak_to(who, "follow"), false])
		out.append(["BACK TO POST", func(): speak_to(who, "post"), false])
	if not people._can_talk(who):
		out.append(["WALK UP", func():
			main.captain.go_to(who.mode, who.lp, false, who)
			main.touch.ping(who.mode, who.lp), false])
	out.append(["LOOK", func(): look_at_person(who), false])
	return out


## what a plain tap (or TALK) says to someone: crew talk shop; pad people get a hello first, then small talk
func talk_id(p: Person) -> String:
	if p.kind == "crew":
		return "talk"
	return "greet" if not p.met else "small"


## the screen point is on the captain himself (tap = a thought, hold = his own ring)
func on_captain(vp: Vector2) -> bool:
	var cap = main.captain
	if cap == null or cap.mode == "seat" or not cap.visible:
		return false
	var cam: Camera3D = main.rig.camera
	var px_per_m: float = get_viewport().get_visible_rect().size.y / main.rig.size
	return cam.unproject_position(cap.global_position + Vector3(0, 0.9, 0)).distance_to(vp) < maxf(24.0, px_per_m * 0.9)


## hold on the captain: his own ring (Lili). Four open the mobiGlas on that app; the rest act at once.
## WAVE waits for a captain wave move (a render on the PC); DRINK and REST stand in for it.
func self_items() -> Array:
	var cap = main.captain
	var mg = main.mobiglas
	var v = main.get("vitals")
	var out := []
	out.append(["STATUS", func(): mg.open("you"), true])
	out.append(["MAP", func(): mg.open("map"), false])
	out.append(["JOURNAL", func(): mg.open("jobs"), false])
	out.append(["BAG", func(): main.inventory.open(null), false])
	out.append(["SHIP", func(): mg.open("ship"), false])
	out.append(["MODE", func(): open_status(), false])
	var sy3 = main.get("systems")
	if sy3:
		out.append_array(sy3.self_items())
	if v:
		out.append(["DRINK", func(): ui.toast(v.drink()), false])
		out.append(["REST", func():
			cap.stop_route()
			ui.toast(v.start_rest()), false])
	return out


## tap on the captain: one inner thought (Wren's lines, ui/thoughts.gd)
func think() -> void:
	speech.say_self(thoughts.think(), true)


## LOOK on a person: he turns to them and thinks what he knows of them
func look_at_person(p: Person) -> void:
	var cap = main.captain
	cap.stop_route()
	var d: Vector3 = p.world_pos() - cap.global_position
	if Vector2(d.x, d.z).length() > 0.2:
		cap.facing = Vector2(d.x, d.z).normalized()
	speech.say_self(thoughts.look(p), true)


## the captain says his line, then the person answers (their bubble waits for his)
func speak_to(p: Person, id: String) -> void:
	if main.people._near(p, main.captain.global_position) <= People.TALK_RANGE + 1.0:
		p.face(main.captain.global_position)
	var l := thoughts.line(id, p)
	if l != "":
		speech.say_self(l)
		p.set_meta("you_said", l)
		p.set_meta("you_pending", true)
	main.people.do(p, id)


func _walk(p: Vector2, m: String, run: bool) -> void:
	main.captain.go_to(m, p, run)
	main.touch.ping(m, p)


## the selected squad turn toward a spot and stay where they are, then deselect (an order deselects)
func _squad_face(gp: Dictionary) -> void:
	var people: People = main.people
	var sel := people.selected()
	var w: Vector3 = main.interior.to_world(gp["p"]) if gp["m"] == "ship" else Vector3(gp["p"].x, 0, gp["p"].y)
	for p in sel:
		p.face(w)
		p.order = "hold"
		p.path.clear()
		p.act = "facing where you pointed"
	if not sel.is_empty():
		people.say(sel[0], "Facing that way.")
	people.clear_selection()


## squad cover / scan at a spot: they go there, then do it
func _squad_at(gp: Dictionary, what: String) -> void:
	var people: People = main.people
	var sel := people.selected()
	if not people.send(gp["m"], gp["p"]):
		ui.toast("They can't get there.")
		return
	for p in sel:
		p.act = "moving up to cover the spot" if what == "cover" else "moving up to scan the ground"
	if not sel.is_empty():
		people.say(sel[0], "Moving to cover." if what == "cover" else "On my way to scan it.")


func open_ring(pos: Vector2) -> void:
	if blocks_walk() or ui.open:
		return
	open_ring_with(ring_items(_to_view(pos)), pos)


## a ring of given items at a screen point (a person's ring from their squad face)
## a crowded ring groups itself (Grigor 2026-12-15: "if it's a group, I can tap it, the rest of the circles disappear and
## new circles appear, expanding that branch"): at most six circles show; FIRE rules, MOVE and ORDERS options each fold
## into one group circle (with at least two options), and a leftover overflow folds into ORDERS. A branch shows its own
## circles plus a BACK circle that returns to the first ring.
func open_ring_with(items: Array, pos: Vector2) -> void:
	if items.is_empty():
		return
	_ring_all = items
	var shown := _grouped(items, pos)
	_open_ring_raw(shown, pos)


var _ring_all: Array = []          # every option of the open menu, groups unfolded (tests and keyboards)


func ring_labels() -> Array:
	return _ring_all.map(func(it): return it[0])


## pick an option by its words, wherever it sits in the groups
func ring_pick_label(label: String) -> bool:
	for it in _ring_all:
		if it[0] == label:
			close_ring()
			it[1].call()
			return true
	return false


func _grouped(items: Array, pos: Vector2) -> Array:
	if items.size() <= 6:
		return items
	var buckets := {}
	for it in items:
		var g := Glyphs.group_of(String(it[0]))
		if g != "":
			if not buckets.has(g):
				buckets[g] = []
			buckets[g].append(it)
	# a group needs two or more; a single one stays where it is
	for g in buckets.keys():
		if buckets[g].size() < 2:
			buckets.erase(g)
	var top := []
	var done := {}
	for it in items:
		var g := Glyphs.group_of(String(it[0]))
		if g != "" and buckets.has(g):
			if not done.has(g):
				done[g] = true
				top.append(_group_item(g, buckets[g], items, pos))
		else:
			top.append(it)
	# still more than six: the tail of the loose ones folds into ORDERS
	if top.size() > 6:
		var keep := []
		var tail := []
		for it in top:
			if keep.size() < 5 or it.size() > 3 and String(it[3]).begins_with("group_"):
				keep.append(it)
			else:
				tail.append(it)
		if tail.size() >= 2:
			if buckets.has("ORDERS"):
				for it in buckets["ORDERS"]:
					tail.append(it)
				keep = keep.filter(func(x): return not (x.size() > 3 and x[3] == "group_orders"))
			keep.append(_group_item("ORDERS", tail, items, pos))
			top = keep
	return top


func _group_item(g: String, kids: Array, all: Array, pos: Vector2) -> Array:
	var branch: Array = kids.duplicate()
	branch.append(["BACK", func(): _open_ring_raw(_grouped(all, pos), pos), false])
	return [g, func(): _open_ring_raw(branch, pos), false, String(Glyphs.GROUPS[g])]


func _open_ring_raw(items: Array, pos: Vector2) -> void:
	if items.is_empty():
		return
	_press.clear()                      # the finger that opened it is not a tap
	_ring_items = items
	ring_menu.visible = true
	var av: Array[Rect2] = []
	for c in [_ctx, _sec[0], _sec[1], _rock, _tac_btn, _char, speech.pill, ui._test_btn, _switch]:
		if c.visible:
			av.append(Rect2(c.position, c.size))
	if _squad.visible:
		av.append(Rect2(_squad.position, _squad.get_combined_minimum_size()))
	ring_menu.build(items, pos, safe_rect if safe_rect.size.x > 0.0 else get_viewport().get_visible_rect(), av)
	move_child(ring_menu, get_child_count() - 1)


func close_ring() -> void:
	ring_menu.visible = false
	_ring_items = []


func _ring_pick(i: int) -> void:
	var items := _ring_items
	close_ring()
	if i >= 0 and i < items.size():
		items[i][1].call()


func close_card() -> void:
	card_open = false


# ------------------------------------------------------------------ squad bar
func refresh_squad() -> void:
	var col := _squad_col
	if (col and not (_squad is VBoxContainer)) or (not col and not (_squad is HBoxContainer)):
		var nb: Container = VBoxContainer.new() if col else HBoxContainer.new()
		_squad.replace_by(nb)
		_squad.queue_free()
		_squad = nb
	_squad.add_theme_constant_override("separation", 8)
	for c in _squad.get_children():
		_squad.remove_child(c)
		c.queue_free()
	# the demo's ALL / A / B: tap = select that group, tap again = the group's order menu
	var n_sq: int = main.people.squad.size()
	if n_sq >= 2:
		for k in (["ALL"] if n_sq < 3 and not _any_assigned() else ["ALL", "A", "B"]):
			var tb := Button.new()
			tb.text = k
			tb.focus_mode = Control.FOCUS_NONE
			tb.custom_minimum_size = Vector2(FACE, FACE)
			tb.add_theme_font_size_override("font_size", 13)
			var members := _team(k)
			var lit: bool = not members.is_empty() and main.people.selected().size() == members.size() and members.all(func(q): return q.get_meta("sel", false))
			var tsb: StyleBoxFlat = ui._box(Color(0.1, 0.1, 0.11, 0.8), AMBER if lit else Color(CREAM.r, CREAM.g, CREAM.b, 0.6), 3 if lit else 1, int(FACE * 0.5))
			for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
				tb.add_theme_stylebox_override(st, tsb)
			for c in ["font_color", "font_hover_color", "font_pressed_color"]:
				tb.add_theme_color_override(c, AMBER if lit else CREAM)
			var key: String = k
			_hold_btn(tb, func(): _team_tap(key, tb), func(): _team_hold(key, tb))
			_squad.add_child(tb)
	for p in main.people.squad:
		var b := Button.new()
		b.text = p.first.substr(0, 1)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(FACE, FACE)
		b.add_theme_font_size_override("font_size", 17)
		var sel: bool = p.get_meta("sel", false)
		var sb: StyleBoxFlat = ui._box(Color(p.color.r, p.color.g, p.color.b, 0.9), AMBER if sel else Color(CREAM.r, CREAM.g, CREAM.b, 0.6), 3 if sel else 1, int(FACE * 0.5))
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color("fff6e2"))
		_hold_btn(b, func(): _face(p), func(): _face_hold(p, b))
		var ft := fteam(p)
		if ft != "" and (n_sq >= 3 or _any_assigned()):
			var tg := Label.new()
			tg.text = ft
			tg.add_theme_font_size_override("font_size", 11)
			tg.add_theme_color_override("font_color", AMBER)
			tg.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
			tg.add_theme_constant_override("outline_size", 4)
			tg.position = Vector2(FACE - 14.0, FACE - 18.0)
			tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(tg)
		_squad.add_child(b)


## ALL = everyone in the squad. A / B = the members you put in that fire team (hold their face > TEAM A / TEAM B / NO TEAM).
## Until you assign anybody the squad splits by halves (the demo's automatic fire teams); after that, anyone not assigned is in no team.
func _team(k: String) -> Array:
	var live := []
	for p in main.people.squad:
		if p.hp > 0.0:
			live.append(p)
	if k == "ALL":
		return live
	var out := []
	for p in live:
		if fteam(p, live) == k:
			out.append(p)
	return out


func _any_assigned() -> bool:
	for p in main.people.squad:
		if p.has_meta("fteam"):
			return true
	return false


## "A", "B" or "" (not in a fire team)
func fteam(p: Person, live: Array = []) -> String:
	if p.has_meta("fteam"):
		return String(p.get_meta("fteam"))
	if _any_assigned():
		return ""
	if live.is_empty():
		for q in main.people.squad:
			if q.hp > 0.0:
				live.append(q)
	var i := live.find(p)
	if i < 0:
		return ""
	return "A" if i < (live.size() + 1) / 2 else "B"


func set_fteam(p: Person, k: String) -> void:
	if not _any_assigned():                       # the first pick freezes the automatic split, so nobody else moves
		var live := []
		for q in main.people.squad:
			if q.hp > 0.0:
				live.append(q)
		for q in live:
			q.set_meta("fteam", fteam(q, live))
	p.set_meta("fteam", k)
	refresh_squad()
	ui.toast("%s: %s." % [p.first, ("team " + k) if k != "" else "no fire team"])


func _team_tap(k: String, _btn: Control) -> void:
	var members := _team(k)
	if members.is_empty():
		return
	var people: People = main.people
	var sel := people.selected()
	var same: bool = sel.size() == members.size() and members.all(func(q): return q.get_meta("sel", false))
	if same:                                       # tap a lit group again: they are let go
		people.clear_selection()
		refresh_squad()
		return
	for p in people.squad:
		p.set_meta("sel", members.has(p))
	refresh_squad()
	ui.toast("%s selected. Tap a spot to send them, hold for orders." % ("Squad" if k == "ALL" else "Team " + k))


## hold a group button: its orders as a list beside the squad bar
func _team_hold(k: String, btn: Control) -> void:
	var members := _team(k)
	if members.is_empty():
		return
	_open_side(("Squad" if k == "ALL" else "Team " + k), group_items(members), btn)


## a list of options beside the squad bar (it opens on the side with room)
func _open_side(title: String, items: Array, btn: Control) -> void:
	close_ring()
	var bar := Rect2(_squad.global_position, _squad.size)
	var anchor := Rect2(btn.global_position, btn.size) if _squad_col else bar
	side_list.open(title, items, anchor, "right" if _squad_col else "up")
	move_child(side_list, get_child_count() - 1)


## tap = pressed and let go inside; hold = held for HOLD_S without lifting (the list opens, the tap is dropped)
const HOLD_S := 0.4


func _hold_btn(b: Button, on_tap: Callable, on_hold: Callable) -> void:
	var st := {"id": 0, "fired": false}
	b.button_down.connect(func():
		st["id"] = int(st["id"]) + 1
		st["fired"] = false
		var my: int = st["id"]
		await get_tree().create_timer(HOLD_S).timeout
		if is_instance_valid(b) and my == int(st["id"]) and b.button_pressed and not st["fired"]:
			st["fired"] = true
			on_hold.call())
	b.pressed.connect(func():                  # a release inside the button, unless the hold already opened the list
		if not st["fired"]:
			on_tap.call())


## orders for a whole group (the demo's group menu): follow, hold, stance, fire rule
func group_items(members: Array) -> Array:
	var people: People = main.people
	var out := []
	out.append(["FOLLOW", func():
		for p in members:
			people.do(p, "follow"), true])
	out.append(["HOLD", func():
		for p in members:
			people.do(p, "hold"), false])
	for r in [["HOLD FIRE", "hold", "Holding fire."], ["RETURN FIRE", "return", "Only if they shoot first."], ["FIRE AT WILL", "will", "Weapons free."]]:
		var rk: String = r[1]
		var rs: String = r[2]
		out.append([r[0], func():
			for p in members:
				p.roe = rk
			people.say(members[0], rs), false])
	for st in [["SNEAK", "sneak"], ["COMBAT", "combat"]]:
		var sk: String = st[1]
		out.append([st[0], func():
			for p in members:
				p.status = sk
			people.say(members[0], "Sneaking." if sk == "sneak" else "Weapons ready."), false])
	out.append(["CLEAR", func(): people.clear_selection(), false])
	return out


## tap a face = select, tap it again = let them go; hold = their orders as a list beside the bar
func _face(p: Person) -> void:
	var on: bool = not p.get_meta("sel", false)
	p.set_meta("sel", on)
	refresh_squad()
	if on:
		ui.toast("%s selected. Tap a spot to send them, hold the face for orders." % p.first)


func _face_hold(p: Person, btn: Control) -> void:
	var items := person_items(p)
	if main.people.squad.has(p):
		var cur := fteam(p)
		for t in [["TEAM A", "A"], ["TEAM B", "B"], ["NO TEAM", ""]]:
			var tk: String = t[1]
			items.append([t[0] + (" (now)" if cur == tk else ""), func(): set_fteam(p, tk), false])
	_open_side(p.first, items, btn)