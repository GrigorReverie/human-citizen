extends CanvasLayer
class_name HUD
## The play HUD of the slice. Minimal on screen (project rule): nothing while you just walk.
##  - action buttons bottom right, only when there is something to do: SIT, TALK, TAKE OFF, LAND, UP, DOWN,
##    STAND UP (design system: dark glass, cream hairline, caps, diamond marker, main action amber)
##  - flight chips (height, heading, speed) and one status line, only while flying or in the chair
##  - the small FLYING dial while you stand inside a flying ship (the real direction of flight)
##  - a caption line for what people say (voices, never markers over the world)
##  - the talk card (closes on a tap outside) and the squad bar of faces (only when the squad is not empty)
## Keys on a computer: E first action, T talk, F sit / stand, Space up, C down, L land, Esc close.

const CREAM := Color("efe6d4")
const AMBER := Color("e0a43a")
const GLASS := Color(0.07, 0.07, 0.08, 0.78)

var main: Node3D
var ui: CanvasLayer
var _actions: VBoxContainer
var _act_key := ""
var _chips: HFlowContainer
var _chip_lbl := {}
var _msg: Label
var _dial: Control
var _cap_panel: PanelContainer
var _cap_lbl: RichTextLabel
var _cap_t := 0.0
var _squad: HBoxContainer
var _card: PanelContainer
var _card_body: VBoxContainer
var _veil: Control
var _btn_up := false
var _btn_down := false
var _press := {}                # pointer id -> [pos, time]
var card_open := false


func _ready() -> void:
	layer = 2
	ui = main.ui
	_chips = HFlowContainer.new()
	_chips.position = Vector2(10, 10)
	_chips.add_theme_constant_override("h_separation", 6)
	_chips.add_theme_constant_override("v_separation", 5)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips)
	for k in ["HEIGHT", "HEADING", "SPEED", "LAND HDG"]:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", ui._box(GLASS, Color(CREAM.r, CREAM.g, CREAM.b, 0.4), 1, 6))
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l: Label = ui._label(k, 12)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		pc.add_child(l)
		_chips.add_child(pc)
		_chip_lbl[k] = l
	_msg = ui._label("", 12)
	_msg.position = Vector2(12, 44)
	_msg.size = Vector2(470, 40)
	_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_msg.add_theme_constant_override("shadow_offset_x", 1)
	_msg.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_msg)
	_dial = Control.new()
	_dial.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_dial.position = Vector2(-84, 56)
	_dial.size = Vector2(72, 76)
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
	_cap_lbl.custom_minimum_size = Vector2(420, 0)
	_cap_lbl.add_theme_font_size_override("normal_font_size", 13)
	_cap_lbl.add_theme_font_size_override("bold_font_size", 13)
	_cap_lbl.add_theme_color_override("default_color", CREAM)
	_cap_panel.add_child(_cap_lbl)
	add_child(_cap_panel)
	_squad = HBoxContainer.new()
	_squad.add_theme_constant_override("separation", 8)
	add_child(_squad)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 6)
	_actions.alignment = BoxContainer.ALIGNMENT_END
	_actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_actions.offset_right = -12
	_actions.offset_bottom = -14
	add_child(_actions)
	_veil = Control.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.visible = false
	_veil.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			close_card())
	add_child(_veil)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", ui._box(GLASS, CREAM, 1, 10))
	_card.custom_minimum_size = Vector2(340, 0)
	_card.visible = false
	_card_body = VBoxContainer.new()
	_card_body.add_theme_constant_override("separation", 5)
	_card.add_child(_card_body)
	add_child(_card)
	get_viewport().size_changed.connect(_layout)
	_layout()


func blocks_walk() -> bool:
	return card_open


func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	# narrow (upright phone): chips wrap beside the TEST button, the status line sits under them, captions and card fit the width
	_chips.size = Vector2(vs.x - 124, 0)
	_msg.size = Vector2(minf(470, vs.x - 24), 40)
	_cap_lbl.custom_minimum_size = Vector2(minf(420, vs.x - 44), 0)
	_card.custom_minimum_size = Vector2(minf(340, vs.x - 24), 0)
	_cap_panel.reset_size()
	_cap_panel.position = Vector2((vs.x - _cap_panel.size.x) * 0.5, vs.y - 118 - _cap_panel.size.y * 0.5)
	_squad.reset_size()
	_squad.position = Vector2((vs.x - _squad.get_combined_minimum_size().x) * 0.5, vs.y - 56)


# ------------------------------------------------------------------ captions
func caption(who: String, line: String, col: Color) -> void:
	_cap_lbl.text = "[b][color=#%s]%s[/color][/b]  %s" % [col.lightened(0.35).to_html(false), who.to_upper(), line]
	_cap_panel.visible = true
	_cap_panel.modulate.a = 1.0
	_cap_t = 3.0 + line.length() * 0.045
	_layout()
	if card_open:
		_build_card()


# ------------------------------------------------------------------ actions
func _actions_now() -> Array:
	var cap = main.captain
	var fl: Flight = main.flight
	var out := []
	if card_open or ui.open or ui.hit_mode:
		return out
	if cap.mode == "seat":
		if fl.phase == "parked":
			out.append(["TAKE OFF", "takeoff", true])
		elif fl.phase == "air":
			out.append(["LANDING" if fl.auto_land else "LAND", "land", true])
			out.append(["UP", "up", false])
			out.append(["DOWN", "down", false])
		out.append(["STAND UP", "stand", false])
		return out
	if cap.mode == "ship" and fl.inside >= 0.999 and cap.lp.distance_to(Interior.spot("chair")) < 2.0:
		out.append(["SIT", "sit", true])
	var p: Person = main.people.nearest_talkable()
	if p:
		out.append(["TALK · " + p.first.to_upper(), "talk", out.is_empty()])
	return out


func _rebuild_actions(list: Array) -> void:
	for c in _actions.get_children():
		c.queue_free()
	_btn_up = false
	_btn_down = false
	for a in list:
		var b: Button = ui._button(a[0], a[2])
		b.custom_minimum_size = Vector2(150, 42)
		b.add_theme_font_size_override("font_size", 14)
		var id: String = a[1]
		if id == "up" or id == "down":
			b.button_down.connect(func(): _hold(id, true))
			b.button_up.connect(func(): _hold(id, false))
		else:
			b.pressed.connect(func(): press(id))
		_actions.add_child(b)


func _hold(id: String, on: bool) -> void:
	if id == "up":
		_btn_up = on
	else:
		_btn_down = on


func press(id: String) -> void:
	var cap = main.captain
	var fl: Flight = main.flight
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
		"talk":
			var p: Person = main.people.nearest_talkable()
			if p:
				open_card(p)
	_act_key = ""


func _process(delta: float) -> void:
	var cap = main.captain
	var fl: Flight = main.flight
	# the chair flies the ship
	fl.seated = cap.mode == "seat"
	if card_open:
		# the card sits bottom left and grows upwards with what it holds
		_card.size = Vector2(_card.custom_minimum_size.x, 0)
		_card.position = Vector2(12, get_viewport().get_visible_rect().size.y - 14 - _card.size.y)
	_squad.visible = not card_open
	var st := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if main.touch.stick.length() > 0.05:
		st = main.touch.stick
	fl.stick = st if fl.seated and not card_open and not ui.open else Vector2.ZERO
	fl.up = _btn_up or Input.is_key_pressed(KEY_SPACE)
	fl.down = _btn_down or Input.is_key_pressed(KEY_C)
	var list := _actions_now()
	var key := ""
	for a in list:
		key += a[0] + "|"
	if key != _act_key:
		_act_key = key
		_rebuild_actions(list)
	# flight read-outs
	var flying := fl.seated or fl.phase != "parked"
	_chips.visible = flying
	_msg.position = Vector2(12, (_chips.position.y + _chips.size.y + 6.0) if flying else 12.0)
	_msg.visible = flying
	if flying:
		_chip_lbl["HEIGHT"].text = "HEIGHT  %d m" % roundi(fl.alt)
		_chip_lbl["HEADING"].text = "HEADING  %03d" % fl.heading_deg()
		_chip_lbl["SPEED"].text = "SPEED  %d m/s" % roundi(fl.speed())
		_chip_lbl["LAND HDG"].text = "LANDS AT  090"
		_chip_lbl["HEIGHT"].add_theme_color_override("font_color", AMBER if fl.airborne() and fl.alt < Flight.ALIGN_ALT else CREAM)
		_msg.text = _status()
	_dial.visible = fl.airborne() and not fl.seated
	if _dial.visible:
		_dial.queue_redraw()
	if _cap_t > 0.0:
		_cap_t -= delta
		_cap_panel.modulate.a = clampf(_cap_t / 0.6, 0.0, 1.0)
		if _cap_t <= 0.0:
			_cap_panel.visible = false


func _status() -> String:
	var fl: Flight = main.flight
	if fl.want_inside or fl.dark > 0.0 or fl.inside > 0.0:
		if fl.want_inside:
			if fl.inside >= 1.0:
				return "Standing inside. Ines flies her on; the dial shows where." if fl.airborne() else ""
			if fl.airborne() and fl.dark < 1.0:
				return "1 · Outside goes dark"
			if fl.frame != 0:
				return "2 · The ship steps round to the interior view"
			return "3 · Interior"
		return "Sitting down…"
	match fl.phase:
		"parked":
			if fl.kneel < 0.999:
				return "Down. Kneeling…"
			if fl.ramp < 0.999:
				return "Kneeling. Ramp coming down…"
			return "Parked on the landing heading, kneeling, ramp down."
		"prep":
			if fl.ramp > 0.001:
				return "Ramp coming up…"
			return "Rising off the knees, pods swinging to hover…"
	var err := absf(rad_to_deg(angle_difference(fl.h, Flight.LAND_H)))
	if fl.alt >= Flight.ALIGN_ALT:
		if fl.auto_land:
			return "Descending. Any heading above 30 m."
		return "Free flight. Push the stick where you want to go: she turns first, then moves. Below 30 m she lines up."
	if err > 1.0:
		return "Lining up: %d° to go%s" % [roundi(err), " · over the pad, drifting to its centre" if fl.on_pad() else ""]
	return "Lined up%s. DOWN or LAND to set her down." % (" over the pad" if fl.on_pad() else "")


func _draw_dial() -> void:
	var fl: Flight = main.flight
	var cam: Camera3D = main.rig.camera
	var c := Vector2(36, 30)
	_dial.draw_circle(c, 26, Color(0, 0, 0, 0.6))
	_dial.draw_arc(c, 26, 0, TAU, 40, Color(CREAM.r, CREAM.g, CREAM.b, 0.45), 1.0, true)
	var o: Vector3 = main.ship.global_position
	var n := Vector3(cos(fl.h), 0, -sin(fl.h))
	var d := (cam.unproject_position(o + n * 10.0) - cam.unproject_position(o)).normalized()
	_dial.draw_line(c - d * 8.0, c + d * 20.0, AMBER, 3.0, true)
	_dial.draw_circle(c + d * 20.0, 3.5, AMBER)
	var f := ThemeDB.fallback_font
	_dial.draw_string(f, Vector2(0, 72), "FLYING", HORIZONTAL_ALIGNMENT_CENTER, 72, 10, CREAM)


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
			KEY_ESCAPE:
				close_card()
		return
	if id == -99:
		return
	if pressed:
		_press[id] = [pos, Time.get_ticks_msec()]
	elif _press.has(id):
		var p: Array = _press[id]
		_press.erase(id)
		if pos.distance_to(p[0]) < 12.0 and Time.get_ticks_msec() - int(p[1]) < 450:
			main.world_tap(pos)


## canvas position -> 3D viewport position
func _to_view(p: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * p if false else p


func screen_of(w: Vector3) -> Vector2:
	return main.rig.camera.unproject_position(w)


func world_tap(pos: Vector2) -> void:
	var cam: Camera3D = main.rig.camera
	var vp := _to_view(pos)
	var people: People = main.people
	var best: Person = null
	var bd := INF
	var px_per_m: float = get_viewport().get_visible_rect().size.y / main.rig.size
	for p in people.everyone:
		if not p.visible:
			continue
		var sp := cam.unproject_position(p.world_pos() + Vector3(0, 0.9, 0))
		var d := sp.distance_to(vp)
		if d < maxf(24.0, px_per_m * 1.1) and d < bd:
			bd = d
			best = p
	if best:
		tap_person(best)
		return
	if people.selected().is_empty():
		return
	var o := cam.project_ray_origin(vp)
	var dir := cam.project_ray_normal(vp)
	var inter: Interior = main.interior
	if main.flight.inside >= 0.999:
		for f in [Interior.F2, Interior.F1]:
			var y: float = main.ship.global_position.y + f
			var hit: Vector3 = o + dir * ((y - o.y) / dir.y)
			var l := inter.ship_local(hit)
			if inter.walkable(l) and absf(inter.height_at(l) - f) < 0.3:
				people.send("ship", l)
				return
	var g: float = main.ground_height(o.x, o.z)
	var hit2: Vector3 = o + dir * ((g - o.y) / dir.y)
	if not people.send("world", Vector2(hit2.x, hit2.z)):
		ui.toast("They can't get there.")


func tap_person(p: Person) -> void:
	var people: People = main.people
	if not people.selected().is_empty() and not people.squad.has(p):
		pass
	if people._can_talk(p):
		open_card(p)
	else:
		ui.toast("%s is too far to talk to. Walk closer." % p.first)


# ------------------------------------------------------------------ talk card
func open_card(p: Person) -> void:
	main.people.card_person = p
	card_open = true
	_veil.visible = true
	_card.visible = true
	p.face(main.captain.global_position)
	_build_card()


func close_card() -> void:
	if not card_open:
		return
	card_open = false
	main.people.card_person = null
	_veil.visible = false
	_card.visible = false


func _build_card() -> void:
	var p: Person = main.people.card_person
	if p == null:
		return
	for c in _card_body.get_children():
		c.queue_free()
	var d: Dictionary = main.people.card(p)
	var t: Label = ui._label(d["title"], 15, AMBER)
	_card_body.add_child(t)
	_card_body.add_child(ui._label(d["sub"], 11, Color(CREAM.r, CREAM.g, CREAM.b, 0.65)))
	_card_body.add_child(ui._label(d["status"], 12))
	if d["said"] != "":
		_card_body.add_child(ui._label("“%s”" % d["said"], 13, Color("fff6e2")))
	for l in d["lines"]:
		_card_body.add_child(ui._label(l, 11, Color(CREAM.r, CREAM.g, CREAM.b, 0.7)))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	for ch in d["chips"]:
		var b: Button = ui._button(ch[0], ch[2])
		b.custom_minimum_size = Vector2(0, 38)
		var id: String = ch[1]
		b.pressed.connect(func(): card_action(id))
		flow.add_child(b)
	_card_body.add_child(flow)
	_card.reset_size()


func card_action(id: String) -> void:
	var p: Person = main.people.card_person
	if p == null:
		return
	main.people.do(p, id)
	if id in ["follow", "hold", "post"]:
		close_card()
	else:
		_build_card()


# ------------------------------------------------------------------ squad bar
func refresh_squad() -> void:
	for c in _squad.get_children():
		c.queue_free()
	for p in main.people.squad:
		var b := Button.new()
		b.text = p.first.substr(0, 1)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(42, 42)
		b.add_theme_font_size_override("font_size", 16)
		var sel: bool = p.get_meta("sel", false)
		var sb: StyleBoxFlat = ui._box(Color(p.color.r, p.color.g, p.color.b, 0.9), AMBER if sel else Color(CREAM.r, CREAM.g, CREAM.b, 0.6), 3 if sel else 1, 21)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, sb)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color("fff6e2"))
		b.pressed.connect(func(): _face(p))
		_squad.add_child(b)
	_layout.call_deferred()


## tap a face = select; tap a selected face again = their card (orders), by radio
func _face(p: Person) -> void:
	if p.get_meta("sel", false):
		p.set_meta("sel", false)
		refresh_squad()
		open_card(p)
	else:
		p.set_meta("sel", true)
		refresh_squad()
		ui.toast("%s selected. Tap a spot to send them, or the face again for orders." % p.first)
