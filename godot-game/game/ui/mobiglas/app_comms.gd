extends Control
## COMMS (mobiGlas round 3, Tim): the people and the radio on one screen (it took in the old People app).
## Top: a face for each of your crew (squad first). Tap a face and that person's actions show right under it,
## the same list as holding on them in the world (talk when near; walk up, radio report, radio "with me" when far;
## look). Below: the radio log, newest first, with lines heard in person listed quieter.

var mg: MobiGlas
var main: Node3D
var _scroll: ScrollContainer
var _col: VBoxContainer
var _faces: HFlowContainer
var _acts: HFlowContainer
var _who_lbl: Label
var _list: VBoxContainer
var _sel: Person
var _n := -1
var _faces_key := ""


class Face extends Control:
	signal tapped
	var p: Person
	var lit := false
	var far := false
	var _down := {}

	func _init(person: Person) -> void:
		p = person
		custom_minimum_size = Vector2(58, 62)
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
		var c := Vector2(size.x * 0.5, 21.0)
		draw_circle(c, 19.0, Color(p.color.r, p.color.g, p.color.b, 0.9 if not far else 0.45))
		draw_arc(c, 19.0, 0, TAU, 32, MgStyle.AMBER if lit else MgStyle.a(MgStyle.CREAM, 0.6), 2.4 if lit else 1.2, true)
		var f := MgStyle.font(2, true)
		draw_string(f, c + Vector2(-19, 6), p.first.substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, 38, 16, Color("fff6e2"))
		draw_string(MgStyle.font(1, true), Vector2(0, 56), p.first.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11,
				MgStyle.AMBER if lit else MgStyle.a(MgStyle.CREAM, 0.8))


func build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 10)
	_scroll.add_child(_col)
	var call := MgStyle.Chip.new("CALL AWAY TEAM", true)
	call.tapped.connect(func():
		main.hud.call_away_team()
		_n = -1)
	_col.add_child(call)
	_faces = HFlowContainer.new()
	_faces.add_theme_constant_override("h_separation", 4)
	_faces.add_theme_constant_override("v_separation", 4)
	_col.add_child(_faces)
	_who_lbl = MgStyle.label("", 14, MgStyle.a(MgStyle.CREAM, 0.75), 0)
	_who_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_who_lbl)
	_acts = HFlowContainer.new()
	_acts.add_theme_constant_override("h_separation", 6)
	_acts.add_theme_constant_override("v_separation", 4)
	_col.add_child(_acts)
	_col.add_child(MgStyle.head("RADIO"))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_col.add_child(_list)


func opened() -> void:
	mg.header("COMMS")
	main.hud.speech.unread_radio = 0
	_n = -1
	_faces_key = ""
	tick(0.0)


func closed() -> void:
	_sel = null


func relayout(sz: Vector2) -> void:
	_scroll.position = Vector2.ZERO
	_scroll.size = sz
	_col.custom_minimum_size = Vector2(sz.x - 6.0, 0)


## your crew, the squad first
func _people() -> Array:
	var out: Array = []
	for p in main.people.squad:
		out.append(p)
	for p in main.people.crew:
		if not out.has(p):
			out.append(p)
	return out


func tick(_dt: float) -> void:
	var list := _people()
	var key := ""
	for p in list:
		key += p.id + ("*" if p == _sel else "") + ("+" if main.people._can_talk(p) else "") + ","
	if key != _faces_key:
		_faces_key = key
		for c in _faces.get_children():
			c.queue_free()
		for p in list:
			var f := Face.new(p)
			f.lit = p == _sel
			f.far = not main.people.squad.has(p) and p.mode != main.captain.mode
			var who: Person = p
			f.tapped.connect(func(): _pick(who))
			_faces.add_child(f)
		_fill_acts()
	var heard: Array = main.hud.speech.heard
	if heard.size() == _n:
		return
	_n = heard.size()
	main.hud.speech.unread_radio = 0
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	if heard.is_empty():
		_list.add_child(MgStyle.label("Quiet so far.", 15, MgStyle.a(MgStyle.CREAM, 0.6), 0))
		return
	for i in range(heard.size() - 1, maxi(-1, heard.size() - 15), -1):
		var h: Dictionary = heard[i]
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		var tag := ("RADIO · " if h["radio"] else "HEARD · ") + String(h["who"]).to_upper()
		row.add_child(MgStyle.head(tag, MgStyle.a(MgStyle.AMBER, 0.9) if h["radio"] else MgStyle.a(MgStyle.CREAM, 0.5)))
		var l := MgStyle.label(h["line"], 15, MgStyle.CREAM if h["radio"] else MgStyle.a(MgStyle.CREAM, 0.7), 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
		_list.add_child(row)


func _pick(p: Person) -> void:
	_sel = null if _sel == p else p
	_faces_key = ""
	tick(0.0)


func _fill_acts() -> void:
	for c in _acts.get_children():
		c.queue_free()
	if _sel == null:
		_who_lbl.text = "Tap a face for what you can do with them."
		return
	var p := _sel
	_who_lbl.text = "%s · %s" % [p.pname, main.people._where(p)]
	for it in main.hud.radio_items(p):
		var ch := MgStyle.Chip.new(String(it[0]).capitalize(), it[2])
		var fn: Callable = it[1]
		var label: String = it[0]
		ch.tapped.connect(func():
			# walking up to someone leaves the device; talking and radio stay so the answer shows here
			if label in ["WALK UP", "RUN UP"]:
				mg.close()
			fn.call()
			_n = -1)
		_acts.add_child(ch)
