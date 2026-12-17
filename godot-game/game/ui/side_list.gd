class_name SideList
extends Control
## A list of options that opens beside a menu bar (Grigor 2026-12-17: "the menus would pop up only at tap and hold,
## the options that come out should appear as a list beside the squad menus"). Rows are an icon plus a short word;
## a row that opens more options carries a chevron, and a long list folds into those branches (FIRE / MOVE / ORDERS)
## like the radial menu does, with a BACK row. A tap outside closes it. Look A: dark glass, cream hairlines, amber.

signal picked(label: String)

const ROW_H := 44.0
const W := 176.0

var _all: Array = []            # [[label, callable, main(, glyph)]]
var _anchor := Rect2()          # the bar it sits beside
var _side := "right"            # which side of the bar the list opens on
var _panel: PanelContainer
var _col: VBoxContainer
var _title := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", MgStyle.box(MgStyle.GLASS, MgStyle.a(MgStyle.CREAM, MgStyle.LINE_A), 1, 10))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var pad := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + s, 6)
	_panel.add_child(pad)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 2)
	pad.add_child(_col)


func open(title: String, items: Array, anchor: Rect2, side: String) -> void:
	_title = title
	_all = items
	_anchor = anchor
	_side = side
	visible = true
	_show(_top())


func close() -> void:
	visible = false


func labels() -> Array:
	return _all.map(func(it): return it[0])


## pick a row by its words, wherever it sits in the branches (tests)
func pick_label(label: String) -> bool:
	for it in _all:
		if it[0] == label:
			close()
			it[1].call()
			return true
	return false


func _gui_input(ev: InputEvent) -> void:
	var down := false
	if ev is InputEventScreenTouch and ev.pressed:
		down = true
	elif ev is InputEventMouseButton and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
		down = true
	if down:
		accept_event()
		close()


## the first level: everything when short, else loose rows plus one chevron row per branch
func _top() -> Array:
	if _all.size() <= 6:
		return _all
	var buckets := {}
	for it in _all:
		var g := Glyphs.group_of(String(it[0]))
		if g != "":
			if not buckets.has(g):
				buckets[g] = []
			buckets[g].append(it)
	for g in buckets.keys():
		if buckets[g].size() < 2:
			buckets.erase(g)
	var top := []
	var done := {}
	for it in _all:
		var g := Glyphs.group_of(String(it[0]))
		if g != "" and buckets.has(g):
			if not done.has(g):
				done[g] = true
				var kids: Array = buckets[g].duplicate()
				kids.append(["BACK", func(): _show(_top()), false, "back", true])
				top.append([g, func(): _show(kids), false, String(Glyphs.GROUPS[g]), true])
		else:
			top.append(it)
	return top


func _show(items: Array) -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	if _title != "":
		var t := MgStyle.label(_title.to_upper(), 11, MgStyle.AMBER, 1, true)
		t.custom_minimum_size = Vector2(W - 12.0, 20.0)
		_col.add_child(t)
	for it in items:
		_col.add_child(_row(it))
	_place()


func _row(it: Array) -> Control:
	var label := String(it[0])
	var nav: bool = it.size() > 4 and it[4] == true          # opens a branch (or goes back): the list stays open
	var more: bool = nav and label != "BACK"
	var glyph: String = String(it[3]) if it.size() > 3 and String(it[3]) != "" else Glyphs.for_label(label)
	var main: bool = it.size() > 2 and it[2] == true
	var r := SideRow.new(label, glyph, more, main)
	r.custom_minimum_size = Vector2(W - 12.0, ROW_H)
	r.tapped.connect(func():
		if nav:
			it[1].call()
		else:
			close()
			it[1].call())
	return r


## beside the bar: on the open side when it fits, else the other; vertically centred on it, kept on screen
func _place() -> void:
	_panel.reset_size()
	await get_tree().process_frame
	if not visible:
		return
	_panel.reset_size()
	var vs := get_viewport().get_visible_rect().size
	var ps := _panel.get_combined_minimum_size()
	_panel.size = ps
	if _side == "up":                       # a bar along the bottom: the list stands above it
		var ux := clampf(_anchor.get_center().x - ps.x * 0.5, 6.0, vs.x - ps.x - 6.0)
		_panel.position = Vector2(ux, maxf(40.0, _anchor.position.y - 8.0 - ps.y))
		return
	var x := _anchor.end.x + 8.0 if _side == "right" else _anchor.position.x - 8.0 - ps.x
	if x + ps.x > vs.x - 6.0:
		x = _anchor.position.x - 8.0 - ps.x
	if x < 6.0:
		x = clampf(_anchor.end.x + 8.0, 6.0, vs.x - ps.x - 6.0)
	var y := _anchor.get_center().y - ps.y * 0.5
	y = clampf(y, 40.0, maxf(40.0, vs.y - ps.y - 40.0))
	_panel.position = Vector2(x, y)


class SideRow extends Control:
	signal tapped
	var label := ""
	var glyph := ""
	var more := false
	var lit := false
	var _down := false

	func _init(l: String, g: String, m: bool, is_main: bool) -> void:
		label = l
		glyph = g
		more = m
		lit = is_main
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func _gui_input(ev: InputEvent) -> void:
		var id_ok := false
		var pressed := false
		var pos := Vector2.ZERO
		if ev is InputEventScreenTouch:
			id_ok = true
			pressed = ev.pressed
			pos = ev.position
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			id_ok = true
			pressed = ev.pressed
			pos = ev.position
		if not id_ok:
			return
		accept_event()
		if pressed:
			_down = true
		elif _down:
			_down = false
			if Rect2(Vector2.ZERO, size).grow(8.0).has_point(pos):
				tapped.emit()
		queue_redraw()

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.08, 0.09, 0.85 if _down else 0.35)
		sb.border_color = MgStyle.AMBER if lit else MgStyle.a(MgStyle.CREAM, 0.3)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var col := MgStyle.AMBER if lit else MgStyle.CREAM
		if glyph != "":
			Glyphs.draw_on(self, glyph, Vector2(24, size.y * 0.5), col, 1.0)
		var f := MgStyle.font(1, true)
		draw_string(f, Vector2(46, size.y * 0.5 + 5.0), Glyphs.caption(label), HORIZONTAL_ALIGNMENT_LEFT, size.x - 70.0, 13, col)
		if more:
			var c := Vector2(size.x - 16.0, size.y * 0.5)
			draw_polyline(PackedVector2Array([c + Vector2(-3, -6), c + Vector2(3, 0), c + Vector2(-3, 6)]), MgStyle.AMBER, 2.0, true)
