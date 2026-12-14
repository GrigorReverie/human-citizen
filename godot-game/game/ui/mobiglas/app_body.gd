extends Control
## Body: the outline shows where his clothes are wet, muddy or dusty and where he is hurt; the bars in the middle;
## effects and the layers he wears on the right (approved layout). The character icon opens this.
## Everything is read live: the coat (captain_coat.gd) and health state from the captain sprite, the numbers from Vitals.

const OUTFIT := [["Under", "Base layer"], ["Clothes", "Bomber jacket, blue shirt, charcoal cargo pants, boots"],
		["Suit", "None on (white spacesuit in the Brask suit locker)"], ["Armour", "None"]]

var mg: MobiGlas
var main: Node3D
var _scroll: ScrollContainer
var _wrap: Container
var _cols: Array = []            # three column VBoxes
var _fig: BodyFig
var _bars := {}
var _temp: Label
var _drink: MgStyle.Chip
var _fx_flow: HFlowContainer
var _fx_key := "-"
var _wide := -1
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
	for i in 3:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cols.append(v)
	# figure
	var fc: Array = MgStyle.card("Body")
	_fig = BodyFig.new()
	fc[1].add_child(_fig)
	var key := HBoxContainer.new()
	key.add_theme_constant_override("separation", 8)
	for k in [["WET", MgStyle.WATER], ["MUD", MgStyle.MUD], ["DUST", MgStyle.DUST]]:
		var sw := ColorRect.new()
		sw.color = k[1]
		sw.custom_minimum_size = Vector2(9, 9)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_child(sw)
		key.add_child(MgStyle.label(k[0], 11, k[1], 1, true))
	fc[1].add_child(key)
	fc[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cols[0].add_child(fc[0])
	# vitals
	var vc: Array = MgStyle.card("Vitals")
	for k in ["Health", "Food", "Water", "O2", "Rest"]:
		var br: Array = MgStyle.bar_row(k)
		vc[1].add_child(br[0])
		_bars[k] = br
	_temp = MgStyle.label("", 14, MgStyle.a(MgStyle.CREAM, 0.8), 0)
	vc[1].add_child(_temp)
	_drink = MgStyle.Chip.new("Drink")
	_drink.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_drink.tapped.connect(func():
		main.ui.toast(main.vitals.drink())
		_t = 0.0
		tick(0.0))
	vc[1].add_child(_drink)
	vc[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cols[1].add_child(vc[0])
	# effects + wearing
	var ec: Array = MgStyle.card("Effects", true)
	_fx_flow = HFlowContainer.new()
	_fx_flow.add_theme_constant_override("h_separation", 6)
	_fx_flow.add_theme_constant_override("v_separation", 6)
	ec[1].add_child(_fx_flow)
	_cols[2].add_child(ec[0])
	var wc: Array = MgStyle.card("Wearing")
	for o in OUTFIT:
		wc[1].add_child(MgStyle.head(o[0]))
		var l := MgStyle.label(o[1], 14, MgStyle.CREAM, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wc[1].add_child(l)
	wc[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cols[2].add_child(wc[0])
	tick(1.0)


func opened() -> void:
	mg.header("BODY")
	main.vitals.mark_seen()
	_fx_key = "-"
	_t = 0.0


func relayout(sz: Vector2) -> void:
	_scroll.position = Vector2.ZERO
	_scroll.size = sz
	var wide := 1 if sz.x >= 470.0 else 0
	if wide != _wide:
		_wide = wide
		var nb: Container = HBoxContainer.new() if wide == 1 else VBoxContainer.new()
		nb.add_theme_constant_override("separation", 12)
		for c in _cols:
			if c.get_parent():
				c.get_parent().remove_child(c)
			nb.add_child(c)
		if _wrap:
			_wrap.queue_free()
		_wrap = nb
		_scroll.add_child(_wrap)
		_cols[0].size_flags_stretch_ratio = 0.8
	_wrap.custom_minimum_size = Vector2(sz.x - 2.0, sz.y - 2.0 if _wide == 1 else 0.0)
	_fig.custom_minimum_size = Vector2(140, clampf(sz.y - 70.0, 200.0, 300.0) if _wide == 1 else 240.0)


func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.4
	var v: Vitals = main.vitals
	_put_bar("Health", v.health, v.health < 0.6)
	_put_bar("Food", v.food, v.food < 0.3)
	_put_bar("Water", v.water, v.water < 0.35)
	_put_bar("O2", v.o2, v.o2 < 0.5)
	_put_bar("Rest", v.rest, v.rest < 0.3)
	var where := "outside" if main.captain.mode == "world" else "cabin"
	_temp.text = "Air %d °C (%s)" % [roundi(v.air_temp), where]
	var dt2 := "Drink · %d left" % v.canteen if v.canteen > 0 else "Canteen empty"
	if _drink.text != dt2:
		_drink.text = dt2
		_drink.lit = v.water < 0.35 and v.canteen > 0
		_drink.update_minimum_size()
		_drink.queue_redraw()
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
			_fx_flow.add_child(MgStyle.label("Feeling fine.", 15, MgStyle.a(MgStyle.CREAM, 0.6), 0))


func _put_bar(k: String, val: float, warn: bool) -> void:
	var br: Array = _bars[k]
	br[1].value = val
	br[1].warn = warn
	br[1].queue_redraw()
	br[2].text = "%d %%" % roundi(val * 100.0)
	br[2].add_theme_color_override("font_color", MgStyle.AMBER if warn else MgStyle.a(MgStyle.CREAM, 0.8))
