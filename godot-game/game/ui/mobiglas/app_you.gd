extends Control
## YOU (mobiGlas round 3, Tim): everything about the captain on one screen, nothing behind a menu. It took in the
## old Home, Body and Bag apps. Top: what needs you, with the fix right there (DRINK, REST). Then the bars, stance,
## the body outline (wet, mud, dust, wounds), effects, what he wears and carries, and where and when he is.

const OUTFIT := [["Clothes", "Bomber jacket, blue shirt, charcoal cargo pants, boots"],
		["Suit", "None on (white spacesuit in the Brask suit locker)"], ["Armour", "None"]]
const CLOCK := ["08:10", "12:40", "14:20", "18:30", "23:10"]   # local time for each light preset

var mg: MobiGlas
var main: Node3D
var _scroll: ScrollContainer
var _col: VBoxContainer
var _where: Label
var _need_box: PanelContainer
var _need_lbl: Label
var _need_btn: MgStyle.Chip
var _need_act := ""
var _bars := {}
var _grid: GridContainer
var _stance: Array = []
var _lower: MgStyle.ArrowChip
var _rise: MgStyle.ArrowChip
var _drink: MgStyle.Chip
var _rest: MgStyle.Chip
var _fig: BodyFig
var _fx_flow: HFlowContainer
var _fx_key := "-"
var _carry: Label
var _here: Label
var _t := 0.0


## the front outline, tinted per body lane, with markers where he is hurt
class BodyFig extends Control:
	var lanes := {}
	var wounds: Array = []
	const POS := {"head": Vector2(0, 0.075), "torso": Vector2(0, 0.30), "hips": Vector2(0, 0.47),
		"uarm.L": Vector2(0.17, 0.29), "uarm.R": Vector2(-0.17, 0.29), "farm.L": Vector2(0.20, 0.42), "farm.R": Vector2(-0.20, 0.42),
		"hand.L": Vector2(0.21, 0.53), "hand.R": Vector2(-0.21, 0.53), "thigh.L": Vector2(0.07, 0.62), "thigh.R": Vector2(-0.07, 0.62),
		"shin.L": Vector2(0.075, 0.80), "shin.R": Vector2(-0.075, 0.80), "foot.L": Vector2(0.085, 0.955), "foot.R": Vector2(-0.085, 0.955)}

	func _init() -> void:
		custom_minimum_size = Vector2(140, 230)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _seg(pts: PackedVector2Array, lane: String) -> void:
		var v: Vector3 = lanes.get(lane, Vector3.ZERO)
		draw_colored_polygon(pts, Color(0.937, 0.902, 0.831, 0.07))
		# what is on the clothes: dust, then mud, then wet on top
		if v.z > 0.04:
			draw_colored_polygon(pts, MgStyle.a(MgStyle.DUST, clampf(v.z * 1.4, 0.0, 0.7)))
		if v.y > 0.04:
			draw_colored_polygon(pts, MgStyle.a(MgStyle.MUD, clampf(v.y * 1.4, 0.0, 0.75)))
		if v.x > 0.04:
			draw_colored_polygon(pts, MgStyle.a(MgStyle.WATER, clampf(v.x * 1.2, 0.0, 0.7)))
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, Color(0.937, 0.902, 0.831, 0.62), 1.2, true)

	func _draw() -> void:
		var h := size.y - 10.0
		var o := Vector2(size.x * 0.5, 5.0)
		var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * h
		# head
		draw_circle(P.call(0, 0.075), h * 0.062, Color(0.937, 0.902, 0.831, 0.07))
		var hv: Vector3 = lanes.get("trunk", Vector3.ZERO)
		if hv.x > 0.04:
			draw_circle(P.call(0, 0.075), h * 0.062, MgStyle.a(MgStyle.WATER, clampf(hv.x, 0.0, 0.6)))
		draw_arc(P.call(0, 0.075), h * 0.062, 0, TAU, 32, Color(0.937, 0.902, 0.831, 0.62), 1.2, true)
		# torso + hips
		_seg(PackedVector2Array([P.call(-0.13, 0.16), P.call(0.13, 0.16), P.call(0.11, 0.42), P.call(0.10, 0.50), P.call(-0.10, 0.50), P.call(-0.11, 0.42)]), "trunk")
		# arms (each: upper + fore + hand as one shape)
		for s in [-1.0, 1.0]:
			_seg(PackedVector2Array([P.call(s * 0.13, 0.165), P.call(s * 0.185, 0.19), P.call(s * 0.235, 0.50), P.call(s * 0.225, 0.565),
					P.call(s * 0.19, 0.565), P.call(s * 0.18, 0.50), P.call(s * 0.14, 0.24)]), "arms")
			_seg(PackedVector2Array([P.call(s * 0.005, 0.50), P.call(s * 0.10, 0.50), P.call(s * 0.105, 0.70), P.call(s * 0.11, 0.93),
					P.call(s * 0.13, 0.985), P.call(s * 0.035, 0.985), P.call(s * 0.04, 0.93), P.call(s * 0.03, 0.70)]), "legs")
		# wounds: amber ring and a word beside it
		var f := MgStyle.font(2, true)
		for w in wounds:
			var key: String = w[0]
			if not POS.has(key):
				continue
			var c: Vector2 = P.call(POS[key].x, POS[key].y)
			var col := MgStyle.BLOOD if w[1] == "BLEEDING" else MgStyle.AMBER
			draw_arc(c, 7.0, 0, TAU, 24, col, 2.0, true)
			var right: bool = POS[key].x >= 0.0
			var tx := c.x + 11.0 if right else c.x - 11.0 - f.get_string_size(w[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(f, Vector2(tx, c.y + 4.0), w[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)



func build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 12)
	_scroll.add_child(_col)
	_where = MgStyle.label("", 14, MgStyle.a(MgStyle.CREAM, 0.75), 1)
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_where)
	# what needs you, with the fix beside it
	_need_box = PanelContainer.new()
	_need_box.add_theme_stylebox_override("panel", MgStyle.box(MgStyle.a(MgStyle.AMBER, 0.12), MgStyle.a(MgStyle.AMBER, 0.6), 1, 10))
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 10)
	_need_lbl = MgStyle.label("", 16, MgStyle.AMBER, 2, true)
	_need_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_need_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_need_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nh.add_child(_need_lbl)
	_need_btn = MgStyle.Chip.new("", true)
	_need_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_need_btn.tapped.connect(func(): _act(_need_act))
	nh.add_child(_need_btn)
	_need_box.add_child(nh)
	_col.add_child(_need_box)
	# bars, two to a row
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 8)
	for k in ["Health", "Water", "Food", "Rest", "O2"]:
		var br: Array = MgStyle.bar_row(k)
		br[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(br[0])
		_bars[k] = br
	_col.add_child(_grid)
	# stance + the two things he can do for himself
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	for i in 3:
		var ch := MgStyle.Chip.new(["Relaxed", "Sneak", "Combat"][i])
		var k2 := i
		ch.tapped.connect(func():
			main.set_status(["relaxed", "sneak", "combat"][k2])
			_t = 0.0)
		row.add_child(ch)
		_stance.append(ch)
	_lower = MgStyle.ArrowChip.new(false)
	_lower.tapped.connect(func():
		main.captain.stance = clampi(main.captain.stance + 1, 0, 2)
		_t = 0.0)
	row.add_child(_lower)
	_rise = MgStyle.ArrowChip.new(true)
	_rise.tapped.connect(func():
		main.captain.stance = clampi(main.captain.stance - 1, 0, 2)
		_t = 0.0)
	row.add_child(_rise)
	_drink = MgStyle.Chip.new("Drink")
	_drink.tapped.connect(func(): _act("drink"))
	row.add_child(_drink)
	_rest = MgStyle.Chip.new("Rest")
	_rest.tapped.connect(func(): _act("rest"))
	row.add_child(_rest)
	_col.add_child(row)
	# the body outline beside effects + what he wears and carries
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	var figv := VBoxContainer.new()
	_fig = BodyFig.new()
	_fig.custom_minimum_size = Vector2(118, 200)
	figv.add_child(_fig)
	var key := HBoxContainer.new()
	key.add_theme_constant_override("separation", 6)
	for k in [["WET", MgStyle.WATER], ["MUD", MgStyle.MUD], ["DUST", MgStyle.DUST]]:
		var sw := ColorRect.new()
		sw.color = k[1]
		sw.custom_minimum_size = Vector2(8, 8)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_child(sw)
		key.add_child(MgStyle.label(k[0], 11, k[1], 1, true))
	figv.add_child(key)
	bh.add_child(figv)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(MgStyle.head("EFFECTS"))
	_fx_flow = HFlowContainer.new()
	_fx_flow.add_theme_constant_override("h_separation", 6)
	_fx_flow.add_theme_constant_override("v_separation", 6)
	right.add_child(_fx_flow)
	right.add_child(MgStyle.head("WEARING"))
	for o in OUTFIT:
		var l := MgStyle.label(o[1], 14, MgStyle.CREAM if o[0] == "Clothes" else MgStyle.a(MgStyle.CREAM, 0.6), 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(l)
	right.add_child(MgStyle.head("CARRYING"))
	_carry = MgStyle.label("", 14, MgStyle.CREAM, 0)
	_carry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_carry)
	bh.add_child(right)
	_col.add_child(bh)
	_here = MgStyle.label("", 14, MgStyle.a(MgStyle.CREAM, 0.7), 0)
	_here.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(_here)
	tick(1.0)


func opened() -> void:
	main.vitals.mark_seen()
	_fx_key = "-"
	_t = 0.0
	tick(0.0)


func relayout(sz: Vector2) -> void:
	_scroll.position = Vector2.ZERO
	_scroll.size = sz
	_col.custom_minimum_size = Vector2(sz.x - 6.0, 0)


func _act(k: String) -> void:
	match k:
		"drink":
			main.ui.toast(main.vitals.drink())
		"rest":
			main.ui.toast(main.vitals.start_rest())
		"ship":
			mg.show_app("ship")
	_t = 0.0
	tick(0.0)


func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.4
	var v: Vitals = main.vitals
	var cap = main.captain
	# where + when
	var where := "On foot on the pad"
	if cap.mode == "seat":
		where = "In the captain's chair"
	elif cap.mode == "ship":
		where = "Aboard the Brask, %s" % Interior.ROOM_NAMES.get(main.interior.room_at(cap.lp), "inside").trim_prefix("in the ").trim_prefix("on the ").trim_prefix("at the ")
	elif cap.global_position.length() > 60.0:
		where = "On foot, %d m from the pad" % roundi(Vector2(cap.global_position.x, cap.global_position.z).length())
	if cap.get("swimming"):
		where = "Swimming"
	_where.text = "%s · %s" % [where, ["standing", "kneeling", "crawling"][clampi(cap.stance, 0, 2)]]
	mg.header("YOU · %s" % where.to_upper())
	# what needs you first
	var need := ""
	var act := ""
	if v.water < 0.35:
		need = "Thirsty"
		act = "drink" if v.canteen > 0 else ""
	elif v.rest < 0.3:
		need = "Tired"
		act = "rest"
	elif mg.ship_hull() < 0.7:
		need = "Brask hull damaged"
		act = "ship"
	else:
		var ns: Array = v.needs_you()
		if not ns.is_empty():
			need = String(ns[0])
	_need_box.visible = need != ""
	_need_lbl.text = need.to_upper()
	_need_act = act
	_need_btn.visible = act != ""
	var bt: String = {"drink": "Drink", "rest": "Rest", "ship": "Ship"}.get(act, "")
	if _need_btn.text != bt:
		_need_btn.text = bt
		_need_btn.update_minimum_size()
		_need_btn.queue_redraw()
	_put("Health", v.health, v.health < 0.6)
	_put("Water", v.water, v.water < 0.35)
	_put("Food", v.food, v.food < 0.3)
	_put("Rest", v.rest, v.rest < 0.3)
	_put("O2", v.o2, v.o2 < 0.5)
	_bars["O2"][0].visible = v.o2 < 0.999
	for i in 3:
		var lit: bool = ["relaxed", "sneak", "combat"][i] == main.status
		if _stance[i].lit != lit:
			_stance[i].lit = lit
			_stance[i].queue_redraw()
	_rise.dim = cap.stance == 0
	_lower.dim = cap.stance == 2
	_rise.queue_redraw()
	_lower.queue_redraw()
	var dt2 := "Drink · %d" % v.canteen if v.canteen > 0 else "Canteen empty"
	if _drink.text != dt2:
		_drink.text = dt2
		_drink.update_minimum_size()
	_drink.lit = v.water < 0.35 and v.canteen > 0
	_drink.queue_redraw()
	_rest.lit = v.resting
	_rest.queue_redraw()
	_fig.lanes = v.lanes
	_fig.wounds = v.wounds.duplicate()
	_fig.queue_redraw()
	var key := str(v.effects)
	if key != _fx_key:
		_fx_key = key
		for c in _fx_flow.get_children():
			c.queue_free()
		for e in v.effects:
			var ch := MgStyle.Chip.new(e[0], e[1])
			ch.quiet = true
			_fx_flow.add_child(ch)
		if v.effects.is_empty():
			_fx_flow.add_child(MgStyle.label("Feeling fine.", 14, MgStyle.a(MgStyle.CREAM, 0.6), 0))
	_carry.text = "Canteen, %d drinks left" % v.canteen if v.canteen > 0 else "Empty canteen (the galley tap fills it)"
	var wx = main.get("weather")
	var wl := "Clear"
	var wind := 2.0
	if wx:
		wl = wx.label()
		wind = wx.wind_now
	var clock: String = CLOCK[clampi(main.sun_preset, 0, 4)]
	_here.text = "%s · %s · %d °C · wind %d m/s" % [clock, wl, roundi(v.air_temp if cap.mode == "world" else v._temp_outside()), roundi(wind)]


func _put(k: String, val: float, warn: bool) -> void:
	var br: Array = _bars[k]
	br[1].value = val
	br[1].warn = warn
	br[1].queue_redraw()
	br[2].text = "%d %%" % roundi(val * 100.0)
	br[2].add_theme_color_override("font_color", MgStyle.AMBER if warn else MgStyle.a(MgStyle.CREAM, 0.8))
