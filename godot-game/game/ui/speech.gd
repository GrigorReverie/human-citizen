class_name Speech
extends Control
## Who is talking (Wren, approved layouts 2026-12-13, Look A):
##  - in person (the speaker is near the captain and on screen): a dark glass bubble over their head with a small
##    tail, name in amber caps, the line in cream. It follows them and fades after a few seconds.
##  - by radio (out of sight, far away, or the ship's intercom while the captain flies): the radio pill at the top
##    edge, "RADIO · INES" with the line under it for a few seconds, then just the pill, then it goes. Tap it to
##    open the mobiGlas on Comms.
##  - the captain himself: his spoken lines get the same bubble over his head, named YOU; a person's reply waits
##    until his line is up (so the two read in order). His inner thoughts (tap him) get a quieter thought bubble:
##    see-through glass, rounder, no name, two small dots instead of a tail, never logged as heard.
## The HUD gives this Control the free world area each frame (world_rect) and the things it must not cover
## (avoid: the captain, the HUD pieces); bubbles are pushed clear of them.

const MAXW := 230.0
const NAME_FS := 12
const LINE_FS := 15
const NEAR := 10.0                  # metres: closer than this and on screen = in person
const REPLY_WAIT := 0.85            # seconds a reply waits after the captain's own line

var main: Node3D
var world_rect := Rect2()
var avoid: Array[Rect2] = []
var bubbles: Array = []             # {who, person, line, t, life, node}
var heard: Array = []           # {who, line, radio, at}: the Comms app reads it
var pill: RadioPill
var unread_radio := 0
var _cap_said_ms := -100000         # when the captain last spoke out loud (a reply waits for it)


class Bubble extends Control:
	var who := ""
	var line := ""
	var col := Color("e0a43a")
	var tail_x := 0.5               # 0..1 along the bottom edge, where the tail leaves
	var tail_on := true
	var thought := false            # an inner thought: see-through, rounder, no name, dots for a tail
	var _para := TextParagraph.new()
	var _name_w := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(w: String, l: String) -> void:
		who = w.to_upper()
		line = l
		_para.clear()
		_para.add_string(line, MgStyle.font(0 if thought else 1), Speech.LINE_FS)
		_para.width = Speech.MAXW - (28.0 if thought else 20.0)
		if thought:
			size = Vector2(minf(Speech.MAXW - 28.0, _para.get_size().x) + 28.0, _para.get_size().y + 18.0)
			return
		_name_w = MgStyle.font(2, true).get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, Speech.NAME_FS).x
		var tw := minf(Speech.MAXW - 20.0, maxf(_para.get_size().x, _name_w))
		size = Vector2(tw + 20.0, _para.get_size().y + 30.0)

	func _draw() -> void:
		if thought:
			var tb := MgStyle.box(Color(0.07, 0.07, 0.08, 0.52), MgStyle.a(MgStyle.CREAM, 0.20), 1, int(minf(size.y * 0.5, 16.0)))
			draw_style_box(tb, Rect2(Vector2.ZERO, size))
			if tail_on:
				var tx := clampf(size.x * tail_x, 14.0, size.x - 14.0)
				draw_circle(Vector2(tx, size.y + 5.0), 3.2, Color(0.07, 0.07, 0.08, 0.52))
				draw_arc(Vector2(tx, size.y + 5.0), 3.2, 0, TAU, 16, MgStyle.a(MgStyle.CREAM, 0.22), 1.0, true)
				draw_circle(Vector2(tx + 2.0, size.y + 12.0), 1.8, MgStyle.a(MgStyle.CREAM, 0.35))
			_para.draw(get_canvas_item(), Vector2(14, 9), MgStyle.a(MgStyle.CREAM, 0.88))
			return
		var sb := MgStyle.box(Color(0.07, 0.07, 0.08, 0.84), MgStyle.a(MgStyle.CREAM, 0.30), 1, 8)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		if tail_on:
			var tx := clampf(size.x * tail_x, 12.0, size.x - 12.0)
			var pts := PackedVector2Array([Vector2(tx - 7, size.y - 1), Vector2(tx + 7, size.y - 1), Vector2(tx, size.y + 8)])
			draw_colored_polygon(pts, Color(0.07, 0.07, 0.08, 0.84))
			draw_polyline(PackedVector2Array([pts[0], pts[2], pts[1]]), MgStyle.a(MgStyle.CREAM, 0.30), 1.0, true)
		draw_string(MgStyle.font(2, true), Vector2(10, 18), who, HORIZONTAL_ALIGNMENT_LEFT, -1, Speech.NAME_FS, col)
		_para.draw(get_canvas_item(), Vector2(10, 23), MgStyle.CREAM)


class RadioPill extends Control:
	signal tapped
	var who := ""
	var line := ""
	var t := 0.0                    # seconds left with the line showing
	var hold := 0.0                 # then seconds as a bare pill
	var _para := TextParagraph.new()
	var _down := {}
	var max_w := 320.0              # the room the HUD has for it this frame
	const H := 40.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		visible = false

	func show_line(w: String, l: String) -> void:
		who = w.to_upper()
		line = l
		t = 3.2 + l.length() * 0.05
		hold = 6.0
		visible = true
		_fit()

	func _fit() -> void:
		var head := "RADIO · " + who
		var hw := minf(MgStyle.font(1, true).get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 58.0, max_w)
		if t > 0.0 and line != "":
			var tw := clampf(max_w - 30.0, 120.0, 250.0)
			_para.clear()
			_para.add_string(line, MgStyle.font(1), 14)
			_para.width = tw
			size = Vector2(minf(max_w, maxf(hw, minf(_para.get_size().x, tw) + 30.0)), H + _para.get_size().y + 8.0)
		else:
			size = Vector2(hw, H)

	func set_max(w: float) -> void:
		if absf(w - max_w) > 0.5:
			max_w = w
			_fit()

	func expanded() -> bool:
		return t > 0.0

	func step(dt: float) -> void:
		if not visible:
			return
		var was := t > 0.0
		if t > 0.0:
			t -= dt
		elif hold > 0.0:
			hold -= dt
		else:
			visible = false
		if was != (t > 0.0):
			_fit()
		queue_redraw()

	func _has_point(p: Vector2) -> bool:
		return Rect2(Vector2.ZERO, size).grow(6.0).has_point(p)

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
		if pressed:
			_down[id] = true
		elif _down.has(id):
			_down.erase(id)
			tapped.emit()

	func _draw() -> void:
		var sb := MgStyle.box(Color(0.07, 0.07, 0.08, 0.80), MgStyle.a(MgStyle.CREAM, 0.34), 1, int(H * 0.5) if t <= 0.0 else 12)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		# the radio mark: a ring with a pulsing dot (amber while the line is up)
		var c := Vector2(H * 0.5 + 2.0, H * 0.5)
		var pulse := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.005))
		var col := MgStyle.AMBER if t > 0.0 else MgStyle.a(MgStyle.CREAM, 0.8)
		draw_arc(c, 11.0, 0, TAU, 32, MgStyle.a(col, 0.9), 1.5, true)
		draw_circle(c, 4.0, MgStyle.a(col, pulse if t > 0.0 else 0.8))
		draw_string(MgStyle.font(1, true), Vector2(H + 6.0, H * 0.5 + 5.0), "RADIO · " + who, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.CREAM)
		if t > 0.0 and line != "":
			_para.draw(get_canvas_item(), Vector2(15, H - 2.0), MgStyle.a(MgStyle.CREAM, 0.95))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	pill = RadioPill.new()
	add_child(pill)


## a line from someone: picks bubble or radio. person may be null (the ship, the T-20 computer)
func say(who: String, line: String, person: Node = null, col := MgStyle.AMBER) -> void:
	var radio := not in_person(person)
	heard.append({"who": who, "line": line, "radio": radio, "at": Time.get_ticks_msec()})
	if heard.size() > 40:
		heard.pop_front()
	if radio:
		pill.show_line(who, line)
		unread_radio += 1
		var intel = main.get("intel")
		if intel and person:
			intel.radio_fix(person)
		return
	# one bubble per speaker: a new line replaces their old one
	for b in bubbles:
		if b["person"] == person:
			b["node"].queue_free()
	bubbles = bubbles.filter(func(b): return b["person"] != person)
	var n := Bubble.new()
	n.col = col.lightened(0.25) if col != MgStyle.AMBER else col
	n.setup(who, line)
	add_child(n)
	# a reply right after the captain's own line waits until his is up
	var wait := maxf(0.0, REPLY_WAIT - (Time.get_ticks_msec() - _cap_said_ms) / 1000.0)
	bubbles.append({"who": who, "person": person, "line": line, "t": -wait, "life": 3.0 + line.length() * 0.055, "node": n})
	_trim()


## the captain's own words (spoken: a YOU bubble, logged as heard) or an inner thought (quiet bubble, not logged)
func say_self(line: String, thought := false) -> void:
	var cap = main.captain
	if not thought:
		_cap_said_ms = Time.get_ticks_msec()
		heard.append({"who": "You", "line": line, "radio": false, "at": _cap_said_ms})
		if heard.size() > 40:
			heard.pop_front()
	for b in bubbles:
		if b["person"] == cap:
			b["node"].queue_free()
	bubbles = bubbles.filter(func(b): return b["person"] != cap)
	var n := Bubble.new()
	n.thought = thought
	n.col = MgStyle.CREAM
	n.setup("You", line)
	add_child(n)
	bubbles.append({"who": "You", "person": cap, "line": line, "t": 0.0, "life": (3.4 if thought else 2.6) + line.length() * 0.055, "node": n, "thought": thought})
	_trim()


## the captain's thought bubble showing now (tests, the HUD)
func thought_now() -> String:
	for b in bubbles:
		if b.get("thought", false) and is_instance_valid(b["node"]):
			return b["line"]
	return ""


func _trim() -> void:
	while bubbles.size() > 3:
		bubbles[0]["node"].queue_free()
		bubbles.pop_front()


## near the captain, in the same space, and on screen
func in_person(p: Node) -> bool:
	var cap = main.captain
	if p != null and p == cap:
		return cap.visible and _on_screen(_head(cap))
	if p == null or not (p is Person) or not p.visible:
		return false
	var fl = main.flight
	# flying from the chair the view is outside the hull: the crew are heard over the intercom
	if cap.mode == "seat" and (fl.airborne() or fl.inside < 0.5):
		return false
	var cap_aboard: bool = cap.mode != "world"
	if cap_aboard != (p.mode == "ship"):
		return false
	var head: Vector3 = p.world_pos() + Vector3(0, 2.0, 0)
	if head.distance_to(cap.global_position) > NEAR:
		return false
	return _on_screen(head)


func _on_screen(head: Vector3) -> bool:
	var cam: Camera3D = main.rig.camera
	if cam.is_position_behind(head):
		return false
	var sp := cam.unproject_position(head)
	return get_viewport().get_visible_rect().grow(-20.0).has_point(sp)


## where a speaker's bubble hangs: over a person's head, or the captain's
func _head(p: Node) -> Vector3:
	if p == main.captain:
		return p.global_position + Vector3(0, 2.0, 0)
	return p.world_pos() + Vector3(0, 2.05, 0)


## per frame (from the HUD's layout): age, follow the speaker, keep clear of the captain and the HUD
func place(dt: float, hide_all: bool) -> void:
	pill.step(dt)
	var cam: Camera3D = main.rig.camera
	var keep := []
	for b in bubbles:
		b["t"] = float(b["t"]) + dt
		var n: Bubble = b["node"]
		var p = b["person"]
		if float(b["t"]) > float(b["life"]) or not is_instance_valid(p) or not in_person(p):
			n.queue_free()
			continue
		keep.append(b)
		n.visible = not hide_all and float(b["t"]) > 0.0
		n.modulate.a = clampf((float(b["life"]) - float(b["t"])) / 0.5, 0.0, 1.0) * clampf(float(b["t"]) / 0.15, 0.0, 1.0)
		var head: Vector3 = _head(p)
		var sp := cam.unproject_position(head)
		var want := Vector2(sp.x - n.size.x * 0.5, sp.y - n.size.y - 10.0)
		n.position = _clear_spot(want, n.size, n)
		n.tail_x = clampf((sp.x - n.position.x) / maxf(n.size.x, 1.0), 0.0, 1.0)
		n.tail_on = absf((n.position.y + n.size.y + 10.0) - sp.y) < 4.0
		n.queue_redraw()
	bubbles = keep


## the nearest free spot to want: inside the world area, off the avoid rects and the other bubbles
func _clear_spot(want: Vector2, sz: Vector2, me: Control) -> Vector2:
	var blocks: Array[Rect2] = avoid.duplicate()
	for b in bubbles:
		var o: Control = b["node"]
		if o != me and is_instance_valid(o) and o.visible and o.get_index() < me.get_index():
			blocks.append(Rect2(o.position, o.size).grow(4.0))
	var tries := [Vector2.ZERO]
	for k in range(1, 9):
		var d := k * 18.0
		tries.append_array([Vector2(0, -d), Vector2(d, -d * 0.5), Vector2(-d, -d * 0.5), Vector2(d, 0), Vector2(-d, 0), Vector2(0, d)])
	for off in tries:
		var r := Rect2(_inside(want + off, sz), sz)
		var ok := true
		for bl in blocks:
			if r.intersects(bl):
				ok = false
				break
		if ok:
			return r.position
	return _inside(want, sz)


func _inside(p: Vector2, sz: Vector2) -> Vector2:
	if world_rect.size.x <= 0.0:
		return p
	return Vector2(clampf(p.x, world_rect.position.x, maxf(world_rect.position.x, world_rect.end.x - sz.x)),
			clampf(p.y, world_rect.position.y, maxf(world_rect.position.y, world_rect.end.y - sz.y - 8.0)))


func visible_bubbles() -> Array:
	var out := []
	for b in bubbles:
		if b["node"].visible and b["node"].modulate.a > 0.05:
			out.append(b["node"])
	return out
