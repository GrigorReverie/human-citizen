extends Control
## SHIP (mobiGlas round 3, Tim): the Brask and her crew on one screen. State and who has the controls, the hull
## with any damaged parts by name, then each crew member: role, where they are and what they are doing.
## Tap someone to talk to them or radio them (it opens Comms with them picked).

var mg: MobiGlas
var main: Node3D
var _scroll: ScrollContainer
var _col: VBoxContainer
var _state: Label
var _hull: Array
var _dmg: Label
var _crew: VBoxContainer
var _t := 0.0
var _rows := {}


class Row extends Control:
	signal tapped
	var p: Person
	var line := ""
	var _down := {}

	func _init(person: Person) -> void:
		p = person
		custom_minimum_size = Vector2(200, 44)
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
		var c := Vector2(18, size.y * 0.5)
		draw_circle(c, 15.0, Color(p.color.r, p.color.g, p.color.b, 0.9))
		draw_arc(c, 15.0, 0, TAU, 28, MgStyle.a(MgStyle.CREAM, 0.6), 1.0, true)
		draw_string(MgStyle.font(2, true), c + Vector2(-15, 5), p.first.substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, 30, 14, Color("fff6e2"))
		draw_string(MgStyle.font(2), Vector2(44, 18), "%s · %s" % [p.first, p.role], HORIZONTAL_ALIGNMENT_LEFT, size.x - 60.0, 15, MgStyle.CREAM)
		draw_string(MgStyle.font(0), Vector2(44, 36), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 60.0, 14, MgStyle.a(MgStyle.CREAM, 0.65))
		draw_string(MgStyle.font(1), Vector2(0, size.y * 0.5 + 6.0), "›", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4.0, 18, MgStyle.a(MgStyle.CREAM, 0.5))
		draw_line(Vector2(44, size.y - 0.5), Vector2(size.x, size.y - 0.5), MgStyle.a(MgStyle.CREAM, 0.12), 1.0)


func build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 8)
	_scroll.add_child(_col)
	_state = MgStyle.label("", 16, MgStyle.CREAM, 1)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_state)
	_hull = MgStyle.bar_row("Hull")
	_col.add_child(_hull[0])
	_dmg = MgStyle.label("", 14, MgStyle.a(MgStyle.CREAM, 0.7), 0)
	_dmg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_dmg)
	_col.add_child(MgStyle.head("CREW"))
	_crew = VBoxContainer.new()
	_crew.add_theme_constant_override("separation", 2)
	_col.add_child(_crew)
	for p in main.people.crew:
		var r := Row.new(p)
		var who: Person = p
		r.tapped.connect(func():
			mg.show_app("comms")
			var cm = mg.apps.get("comms")
			if cm:
				cm._sel = who
				cm._faces_key = ""
				cm.tick(0.0))
		_crew.add_child(r)
		_rows[p.id] = r
	tick(1.0)


func opened() -> void:
	mg.header("SHIP · BRASK")
	_t = 0.0
	tick(0.0)


func relayout(sz: Vector2) -> void:
	_scroll.position = Vector2.ZERO
	_scroll.size = sz
	_col.custom_minimum_size = Vector2(sz.x - 6.0, 0)


func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.5
	var fl: Flight = main.flight
	var cap = main.captain
	var state := "Parked, ramp down" if fl.phase == "parked" and fl.ramp > 0.9 else ("Parked" if fl.phase == "parked" else ("Taking off" if fl.phase == "prep" else "Flying · %d m · %03d°" % [roundi(fl.alt), fl.heading_deg()]))
	var pilot := "you" if cap.mode == "seat" else ("Ines" if fl.airborne() else "nobody")
	var aboard := 0
	for p in main.people.crew:
		if p.mode == "ship":
			aboard += 1
	_state.text = "%s · at the controls: %s · %d of %d crew aboard" % [state, pilot, aboard, main.people.crew.size()]
	var h: float = mg.ship_hull()
	_hull[1].value = h
	_hull[1].warn = h < 0.7
	_hull[1].queue_redraw()
	_hull[2].text = "%d %%" % roundi(h * 100.0)
	var hurt := []
	var ship: Brask = main.ship
	for z in ship.levels:
		var lv := int(ship.levels[z])
		if lv > 0:
			hurt.append("%s %s" % [String(z).replace("_", " "), ["", "scuffed", "damaged", "wrecked"][clampi(lv, 0, 3)]])
	_dmg.text = "Every part sound." if hurt.is_empty() else ", ".join(hurt).capitalize()
	for p in main.people.crew:
		var r: Row = _rows.get(p.id)
		if r == null:
			continue
		var ln := "%s · %s" % [main.people._where(p), p.act if p.act != "" else "on watch"]
		if main.people.squad.has(p):
			ln = "with you · " + (p.act if p.act != "" else "following")
		if r.line != ln:
			r.line = ln
			r.queue_redraw()
