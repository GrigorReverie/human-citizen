class_name Inventory
extends CanvasLayer
## The inventory screen (Grigor 2026-12-15, items only: no clothes or suits yet). The standing split-view sizes:
## the box (a ship store: supplies, locker, hold) on top, YOU (the pack) below, a 6-column grid, 24 px item icons.
## Tap an item to pick it, tap it again (or MOVE 1 / ALL) to send it across. A tap outside closes it.
## Data lives in systems/items.gd (Items.Store, Items.move), pack.gd and ship_state.gd. Items drawn in the items library
## show that picture (ui/item_art/<id>.png, 80 px, from library/items); the rest keep their line icon (Glyphs).

const CREAM := MgStyle.CREAM
const AMBER := MgStyle.AMBER
const COLS := 6
const ICON := 24.0
const ART := 40.0                    # a library picture, in points
static var _art := {}                # item id -> Texture2D or null (no picture yet)


## the picture of an item, or null: ui/item_art/<id>.png
static func art_of(id: String) -> Texture2D:
	if not _art.has(id):
		var path := "res://ui/item_art/%s.png" % id
		_art[id] = load(path) if ResourceLoader.exists(path) else null
	return _art[id]

## item id -> glyph (kind is the fallback)
const GLYPH := {"meal": "cup", "water": "drop", "medkit": "medkit", "o2can": "can", "rope": "rope", "lamp": "light",
	"scanner": "scan", "crate": "crate", "sample": "crate", "ammo": "mag", "sidearm": "gun", "chalk": "chalk",
	"beacon": "beacon", "wrench": "wrench", "driver": "driver", "sealant": "gun", "pry": "pry", "cutter": "cutter",
	"multitool": "wrench", "patch": "part", "coil": "part", "seal": "part", "filter": "part"}
const KIND_GLYPH := {"food": "cup", "water": "drop", "tool": "wrench", "air": "can", "part": "part", "cargo": "crate", "gear": "suit"}

var main: Node3D
var is_open := false

var box: Items.Store = null           # the other store (null = only the pack is shown)
var box_strap := false                # the box has cargo straps (the hold)
var sel_store: Items.Store = null     # which store the picked item sits in
var sel_id := ""
var msg := ""

var _veil: Tap
var _panel: PanelContainer
var _scroll: ScrollContainer
var _col: VBoxContainer
var _vs := Vector2.ZERO
var _avail := 600.0


## a tappable area that fires on release (touch or a real mouse; not the mouse a touch emulates)
class Tap extends Control:
	signal tapped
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


## one grid cell: an item icon with its count, or an empty slot
class Cell extends Tap:
	var id := ""
	var count := 0
	var picked := false

	func _init() -> void:
		super._init()
		custom_minimum_size = Vector2(0, 52)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.08, 0.09, 0.78 if not _down.is_empty() else (0.5 if id != "" else 0.22))
		sb.border_color = AMBER if picked else Color(CREAM.r, CREAM.g, CREAM.b, 0.38 if id != "" else 0.14)
		sb.set_border_width_all(2 if picked else 1)
		sb.set_corner_radius_all(6)
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		if id == "":
			return
		var g: String = GLYPH.get(id, KIND_GLYPH.get(Items.kind_of(id), "crate"))
		var c := Vector2(size.x * 0.5, size.y * 0.5 - 3.0)
		var tex := Inventory.art_of(id)
		if tex != null:
			draw_texture_rect(tex, Rect2(c - Vector2(ART, ART) * 0.5 + Vector2(0, -1), Vector2(ART, ART)), false)
		else:
			Glyphs.draw_on(self, g, c, AMBER if picked else CREAM, Glyphs.fit_scale(g, ICON))
		if count > 1:
			draw_string(MgStyle.font(2, true), Vector2(0, size.y - 5.0), "x%d" % count, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5.0, 11, Color(CREAM.r, CREAM.g, CREAM.b, 0.9))


func _ready() -> void:
	layer = 7
	visible = false
	_veil = Tap.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.tapped.connect(close)
	add_child(_veil)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", MgStyle.box(MgStyle.GLASS, MgStyle.a(CREAM, 0.4), 1, 10))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 8)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_col)
	get_viewport().size_changed.connect(_layout)


func _unhandled_key_input(ev: InputEvent) -> void:
	if is_open and ev is InputEventKey and ev.pressed and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_I):
		close()
		get_viewport().set_input_as_handled()


## open with the other store on top (or null: only what he carries)
func open(other: Items.Store = null, straps := false) -> void:
	box = other
	box_strap = straps
	sel_store = null
	sel_id = ""
	msg = ""
	is_open = true
	visible = true
	_layout()
	_refresh()


func close() -> void:
	is_open = false
	visible = false


func pack() -> Pack:
	var sy = main.get("systems") if main else null
	return sy.pack if sy else null


func _layout() -> void:
	_vs = get_viewport().get_visible_rect().size
	var sa: Vector4 = main.safe if main and main.get("safe") != null else Vector4.ZERO
	var ml := 8.0 + sa.w
	var mr := 8.0 + sa.y
	var mt := 12.0 + sa.x + 44.0 + 8.0
	var mb := maxf(8.0, sa.z)
	var w := minf(_vs.x - ml - mr, 440.0)
	_panel.anchor_left = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = (_vs.x - w) * 0.5
	_panel.offset_right = (_vs.x + w) * 0.5
	_panel.offset_top = mt
	_avail = _vs.y - mb - mt
	_fit()


## the sheet is only as tall as its content (scrolls when the phone is too short)
func _fit() -> void:
	var need: float = _col.get_combined_minimum_size().y + 20.0
	_panel.offset_bottom = _panel.offset_top + clampf(need, 120.0, maxf(_avail, 120.0))


# ------------------------------------------------------------------ content
func _refresh() -> void:
	for c in _col.get_children():
		c.queue_free()
		_col.remove_child(c)
	var top := HBoxContainer.new()
	var t := MgStyle.label("INVENTORY", 15, CREAM, 2, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var x := MgStyle.Chip.new("CLOSE")
	x.tapped.connect(close)
	top.add_child(x)
	_col.add_child(top)
	if box != null:
		_col.add_child(_store_card(box, "", box_strap))
	var pk := pack()
	if pk != null:
		_col.add_child(_store_card(pk.store, "YOU", false, pk))
	_col.add_child(_detail())
	_fit.call_deferred()


func _store_card(st: Items.Store, tag: String, straps := false, pk: Pack = null) -> Control:
	var title := st.title.to_upper() if tag == "" else "%s  ·  %s" % [tag, st.title.to_upper()]
	var cb := MgStyle.card(title)
	var card: PanelContainer = cb[0]
	var body: VBoxContainer = cb[1]
	var info := "%d / %d used  ·  %.1f kg" % [st.used(), st.cap, pk.kg() if pk else st.kg()]
	if pk != null:
		info += "  ·  speed %d%%" % int(round(pk.speed_factor() * 100.0))
		if not pk.can_run():
			info += "  ·  TOO HEAVY TO RUN"
	var il := MgStyle.label(info, 12, MgStyle.a(CREAM, 0.75))
	body.add_child(il)
	var bar := MgStyle.Bar.new()
	bar.value = float(st.used()) / float(maxi(st.cap, 1))
	bar.warn = st.used() >= st.cap
	body.add_child(bar)
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	var list := st.list()
	list.sort_custom(func(a, b): return Items.kind_of(a[0]) + Items.name_of(a[0]) < Items.kind_of(b[0]) + Items.name_of(b[0]))
	var n := maxi(COLS, int(ceil(list.size() / float(COLS))) * COLS)
	for i in n:
		var c := Cell.new()
		if i < list.size():
			c.id = list[i][0]
			c.count = list[i][1]
			c.picked = sel_store == st and sel_id == c.id
			var id: String = c.id
			c.tapped.connect(func(): _tap_item(st, id))
		grid.add_child(c)
	body.add_child(grid)
	if straps:
		var ch := MgStyle.Chip.new("CARGO STRAPS ON: TAP TO RELEASE" if st.strapped else "CARGO STRAPS OFF: TAP TO STRAP", st.strapped)
		ch.tapped.connect(func():
			st.strapped = not st.strapped
			msg = "Cargo straps on: the boxes will not slide." if st.strapped else "Cargo straps off."
			_refresh())
		body.add_child(ch)
	return card


func _other_of(st: Items.Store) -> Items.Store:
	var pk := pack()
	if st == box:
		return pk.store if pk else null
	return box


func _detail() -> Control:
	var cb := MgStyle.card("")
	var card: PanelContainer = cb[0]
	var body: VBoxContainer = cb[1]
	if sel_id == "":
		var hint := "Tap an item to pick it, tap it again to send it across." if box != null else "Nothing to swap with here. Open a locker, the boxes or the supplies shelf aboard the ship."
		body.add_child(MgStyle.label(msg if msg != "" else hint, 13, CREAM if msg != "" else MgStyle.a(CREAM, 0.7)))
		return card
	body.add_child(MgStyle.label("%s  ·  size %d  ·  %.1f kg each  ·  %d in %s" % [Items.name_of(sel_id), Items.size_of(sel_id), Items.kg_of(sel_id), sel_store.count(sel_id), sel_store.title.to_upper()], 13, CREAM))
	if msg != "":
		body.add_child(MgStyle.label(msg, 12, AMBER))
	var dest := _other_of(sel_store)
	if dest != null:
		var dn := "YOU" if dest == (pack().store if pack() else null) else dest.title.to_upper()
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		var one := MgStyle.Chip.new("MOVE 1 TO " + dn, true)
		one.tapped.connect(func(): _move(1))
		row.add_child(one)
		if sel_store.count(sel_id) > 1:
			var all := MgStyle.Chip.new("MOVE ALL")
			all.tapped.connect(func(): _move(9999))
			row.add_child(all)
		body.add_child(row)
	return card


func _tap_item(st: Items.Store, id: String) -> void:
	if sel_store == st and sel_id == id:
		_move(1)
		return
	sel_store = st
	sel_id = id
	msg = ""
	_refresh()


func _move(n: int) -> void:
	var dest := _other_of(sel_store)
	if dest == null or sel_id == "":
		return
	var k := Items.move(sel_store, dest, sel_id, n)
	if k <= 0:
		if sel_store.strapped or dest.strapped:
			msg = "Cargo straps are on. Release them first."
		elif not dest.accepts(sel_id):
			msg = "%s does not take that." % dest.title
		else:
			msg = "No room in %s." % dest.title
	else:
		msg = "Moved %d %s." % [k, Items.name_of(sel_id)]
		if sel_store.count(sel_id) <= 0:
			sel_id = ""
			sel_store = null
	_refresh()
