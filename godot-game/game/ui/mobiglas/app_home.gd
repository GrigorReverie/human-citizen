extends Control
## Home: one glance at who, where, how you are and what needs you (approved layout).
## Cards: CAPTAIN, NEEDS YOU (amber while anything does), SHIP, CREDITS, HERE, SETTINGS.

const PURSE := 2340               # starting purse (economy is parked: Grigor 2026-11-30)
const CLOCK := ["08:10", "12:40", "14:20", "18:30", "23:10"]   # local time for each light preset

var mg: MobiGlas
var main: Node3D
var _scroll: ScrollContainer
var _grid: GridContainer
var _cards := {}
var _cap_where: Label
var _bars := {}
var _needs_box: VBoxContainer
var _needs_card: PanelContainer
var _needs_key := ""
var _ship_lines: Label
var _ship_bar: MgStyle.Bar
var _here_lines: Label
var _t := 0.0


class LinkRow extends Control:
	signal tapped
	var text := ""
	var warn := true
	var _down := {}

	func _init(t: String, w := true) -> void:
		text = t
		warn = w
		custom_minimum_size = Vector2(120, 32)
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
		var d := Vector2(5, size.y * 0.5)
		var col := MgStyle.AMBER if warn else MgStyle.CREAM
		draw_colored_polygon(PackedVector2Array([d + Vector2(0, -4), d + Vector2(4, 0), d + Vector2(0, 4), d + Vector2(-4, 0)]), MgStyle.a(col, 0.9))
		draw_string(MgStyle.font(1), Vector2(16, size.y * 0.5 + 6.0), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 30.0, 17, MgStyle.CREAM)
		draw_string(MgStyle.font(1), Vector2(0, size.y * 0.5 + 6.0), "›", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 2.0, 18, MgStyle.a(MgStyle.CREAM, 0.5))


func build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	# CAPTAIN
	var c: Array = MgStyle.card("Captain")
	c[1].add_child(MgStyle.label("Captain", 19, MgStyle.CREAM, 1))
	_cap_where = MgStyle.label("", 13, MgStyle.a(MgStyle.CREAM, 0.7), 0)
	_cap_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c[1].add_child(_cap_where)
	for k in ["Health", "Water", "Rest"]:
		var br: Array = MgStyle.bar_row(k)
		c[1].add_child(br[0])
		_bars[k] = br
	_add("captain", c[0])
	# NEEDS YOU
	var n: Array = MgStyle.card("Needs you", true)
	_needs_card = n[0]
	_needs_box = n[1]
	_add("needs", n[0])
	# SHIP
	var s: Array = MgStyle.card("Ship")
	s[1].add_child(MgStyle.label("Brask", 19, MgStyle.CREAM, 1))
	_ship_lines = MgStyle.label("", 13, MgStyle.a(MgStyle.CREAM, 0.75), 0)
	_ship_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s[1].add_child(_ship_lines)
	var hb: Array = MgStyle.bar_row("Hull")
	s[1].add_child(hb[0])
	_ship_bar = hb[1]
	_bars["Hull"] = hb
	var go_ship := LinkRow.new("Ship app", false)
	go_ship.tapped.connect(func(): mg.show_app("ship"))
	s[1].add_child(go_ship)
	_add("ship", s[0])
	# CREDITS
	var cr: Array = MgStyle.card("Credits")
	cr[1].add_child(MgStyle.label("%s cr" % _thousands(PURSE), 19, MgStyle.CREAM, 1))
	cr[1].add_child(MgStyle.label("Trade comes in a later round.", 12, MgStyle.a(MgStyle.CREAM, 0.55), 0))
	_add("credits", cr[0])
	# HERE
	var h: Array = MgStyle.card("Here")
	h[1].add_child(MgStyle.label("Halden Flats", 19, MgStyle.CREAM, 1))
	_here_lines = MgStyle.label("", 13, MgStyle.a(MgStyle.CREAM, 0.75), 0)
	_here_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h[1].add_child(_here_lines)
	_add("here", h[0])
	# SETTINGS
	var st: Array = MgStyle.card("Settings")
	var menu := MgStyle.Chip.new("Open menu")
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.tapped.connect(func():
		mg.close()
		main.ui.show_panel(true))
	st[1].add_child(menu)
	st[1].add_child(MgStyle.label("Places, ships, sticks, weather, speed.", 12, MgStyle.a(MgStyle.CREAM, 0.55), 0))
	_add("settings", st[0])
	tick(1.0)


func _add(key: String, card: Control) -> void:
	card.custom_minimum_size = Vector2(150, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(card)
	_cards[key] = card


func opened() -> void:
	_needs_key = "-"
	tick(1.0)


func relayout(sz: Vector2) -> void:
	_scroll.position = Vector2.ZERO
	_scroll.size = sz
	var cols := 3 if sz.x >= 470.0 else (2 if sz.x >= 330.0 else 1)
	if _grid.columns != cols:
		_grid.columns = cols
	_grid.custom_minimum_size = Vector2(sz.x - 2.0, 0)
	# the top row a little taller, like the sketch (captain, needs you, ship)
	var tall := 0.0 if cols == 1 else minf(200.0, sz.y * 0.56)
	for k in ["captain", "needs", "ship"]:
		_cards[k].custom_minimum_size.y = tall


func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.4
	var v: Vitals = main.vitals
	var cap = main.captain
	var fl: Flight = main.flight
	var clock: String = CLOCK[clampi(main.sun_preset, 0, 4)]
	mg.header("HOME · HALDEN FLATS · %s" % clock)
	# captain
	var where := "On foot on the pad"
	if cap.mode == "seat":
		where = "In the captain's chair"
	elif cap.mode == "ship":
		where = "Aboard the Brask, %s" % Interior.ROOM_NAMES.get(main.interior.room_at(cap.lp), "inside").trim_prefix("in the ").trim_prefix("on the ").trim_prefix("at the ")
	elif cap.global_position.length() > 60.0:
		where = "On foot, %d m from the pad" % roundi(Vector2(cap.global_position.x, cap.global_position.z).length())
	if cap.get("swimming"):
		where = "Swimming in the seep pond"
	_cap_where.text = where + " · " + ["standing", "crouched", "crawling"][clampi(cap.stance, 0, 2)]
	_set_bar("Health", v.health, v.health < 0.6)
	_set_bar("Water", v.water, v.water < 0.35)
	_set_bar("Rest", v.rest, v.rest < 0.3)
	# needs you
	var items := needs()
	var key := ""
	for it in items:
		key += it[0] + "|"
	if key != _needs_key:
		_needs_key = key
		for ch in _needs_box.get_children():
			if ch is LinkRow or (ch is Label and ch.get_meta("calm", false)):
				ch.queue_free()
		for it in items:
			var row := LinkRow.new(it[0], true)
			var app: String = it[1]
			row.tapped.connect(func(): mg.show_app(app))
			_needs_box.add_child(row)
		if items.is_empty():
			var calm := MgStyle.label("Nothing right now.", 15, MgStyle.a(MgStyle.CREAM, 0.6), 0)
			calm.set_meta("calm", true)
			_needs_box.add_child(calm)
		var lc := MgStyle.a(MgStyle.AMBER, 0.9) if not items.is_empty() else MgStyle.a(MgStyle.CREAM, MgStyle.LINE_A)
		_needs_card.add_theme_stylebox_override("panel", MgStyle.box(MgStyle.CARD, lc, 1, 6))
		var hd: Label = _needs_box.get_child(0)
		hd.add_theme_color_override("font_color", MgStyle.a(MgStyle.AMBER, 0.95) if not items.is_empty() else MgStyle.a(MgStyle.CREAM, 0.62))
	# ship
	var state := "Parked, ramp down" if fl.phase == "parked" and fl.ramp > 0.9 else ("Parked" if fl.phase == "parked" else ("Taking off" if fl.phase == "prep" else "Flying · %d m · %03d°" % [roundi(fl.alt), fl.heading_deg()]))
	var pilot := "You" if cap.mode == "seat" else ("Ines" if fl.airborne() else "nobody (parked)")
	var aboard := 0
	for p in main.people.crew:
		if p.mode == "ship":
			aboard += 1
	_ship_lines.text = "%s\nAt the controls: %s\nCrew aboard: %d of %d" % [state, pilot, aboard, main.people.crew.size()]
	_set_bar("Hull", hull(), hull() < 0.7)
	# here
	var wx = main.get("weather")
	var wl := "Clear"
	var wind := 2.0
	var sight := 1.0
	if wx:
		wl = wx.label()
		wind = wx.wind_now
		sight = wx.sight_factor()
	_here_lines.text = "%s · %d °C\nWind %d m/s · sight %d %%" % [wl, roundi(v.air_temp if cap.mode == "world" else v._temp_outside()), roundi(wind), roundi(sight * 100.0)]


## [text, app] for the NEEDS YOU card
func needs() -> Array:
	var out := []
	for e in main.vitals.needs_you():
		out.append([e, "body"])
	var sp: Speech = main.hud.speech
	if sp.unread_radio > 0 and not sp.heard.is_empty():
		var last: Dictionary = {}
		for i in range(sp.heard.size() - 1, -1, -1):
			if sp.heard[i]["radio"]:
				last = sp.heard[i]
				break
		if not last.is_empty():
			out.append(["%s on the radio" % String(last["who"]).capitalize(), "comms"])
	var intel: SquadIntel = main.intel
	for p in main.people.squad:
		var f: Dictionary = intel.fixes.get(p.id, {})
		if not f.is_empty() and not f.get("live", true):
			out.append(["%s out of sight" % p.first, "tac"])
	if hull() < 0.7:
		out.append(["Brask hull damaged", "ship"])
	return out.slice(0, 5)


func hull() -> float:
	return mg.ship_hull()


func _set_bar(k: String, v: float, warn: bool) -> void:
	var br: Array = _bars[k]
	br[1].value = v
	br[1].warn = warn
	br[1].queue_redraw()
	br[2].text = "%d %%" % roundi(v * 100.0)
	br[2].add_theme_color_override("font_color", MgStyle.AMBER if warn else MgStyle.a(MgStyle.CREAM, 0.8))


static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
