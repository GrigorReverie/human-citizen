class_name MgStyle
extends RefCounted
## The design system (Look A "Clean glass", Grigor 2026-12-14): dark see-through glass, cream hairlines,
## Barlow Condensed caps, amber only for what matters. Shared by the mobiGlas, the speech bubbles and the radio pill.
## Barlow Condensed is SIL Open Font License (ui/fonts/OFL.txt).

const CREAM := Color("efe6d4")
const AMBER := Color("e0a43a")
const INK := Color(0.06, 0.06, 0.07)
const GLASS := Color(0.07, 0.07, 0.08, 0.80)       # the device frame
const CARD := Color(0.11, 0.11, 0.12, 0.55)        # a card inside it
const DIM := Color(0.02, 0.02, 0.03, 0.42)         # the game under an open device
const LINE_A := 0.32                               # hairline alpha
const WATER := Color(0.48, 0.62, 0.74)
const MUD := Color(0.55, 0.40, 0.28)
const DUST := Color(0.80, 0.68, 0.50)
const BLOOD := Color(0.78, 0.30, 0.24)

static var _fonts := {}


## weight: 0 regular, 1 medium, 2 semibold; caps text gets a little letter spacing (as on the look page)
static func font(weight := 1, spaced := false) -> Font:
	var key := "%d%s" % [weight, "s" if spaced else ""]
	if _fonts.has(key):
		return _fonts[key]
	var path: String = ["res://ui/fonts/BarlowCondensed-Regular.ttf", "res://ui/fonts/BarlowCondensed-Medium.ttf",
			"res://ui/fonts/BarlowCondensed-SemiBold.ttf"][clampi(weight, 0, 2)]
	var base: Font = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	var f: Font = base
	if spaced:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.spacing_glyph = 1
		f = fv
	_fonts[key] = f
	return f


static func a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, alpha)


static func box(bg: Color, line: Color, lw := 1, r := 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = line
	sb.set_border_width_all(lw)
	sb.set_corner_radius_all(r)
	sb.anti_aliasing = true
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func label(text: String, size := 14, col := CREAM, weight := 1, caps := false) -> Label:
	var l := Label.new()
	l.text = text.to_upper() if caps else text
	l.add_theme_font_override("font", font(weight, caps))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## a small caps heading inside a card ("CAPTAIN", "NEEDS YOU")
static func head(text: String, col := Color(0.937, 0.902, 0.831, 0.62)) -> Label:
	return label(text, 11, col, 1, true)


## a glass card with a heading; returns [card, body VBox]
static func card(title: String, amber := false) -> Array:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", box(CARD, a(AMBER, 0.9) if amber else a(CREAM, LINE_A), 1, 6))
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	if title != "":
		v.add_child(head(title, a(AMBER, 0.95) if amber else a(CREAM, 0.62)))
	return [pc, v]


## a thin bar (value 0..1), amber when low
class Bar extends Control:
	var value := 1.0
	var warn := false

	func _init() -> void:
		custom_minimum_size = Vector2(60, 4)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 0, size.x, 3), Color(0.937, 0.902, 0.831, 0.16))
		var col := Color("e0a43a") if warn else Color(0.937, 0.902, 0.831, 0.85)
		draw_rect(Rect2(0, 0, size.x * clampf(value, 0.0, 1.0), 3), col)


## a labelled bar row: NAME ........ 78 %
static func bar_row(name: String) -> Array:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := head(name)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	var val := label("", 12, a(CREAM, 0.8), 1)
	h.add_child(val)
	v.add_child(h)
	var b := Bar.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(b)
	return [v, b, val]


## a pill chip (orders, effects): amber outline when lit
class Chip extends Control:
	signal tapped
	var text := ""
	var lit := false
	var quiet := false            # effects chips: not tappable
	var _down := {}

	func _init(t := "", is_lit := false) -> void:
		text = t
		lit = is_lit
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _get_minimum_size() -> Vector2:
		var f := MgStyle.font(1, true)
		var w := f.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		return Vector2(w + 26.0, 26.0 if quiet else 38.0)

	func _gui_input(ev: InputEvent) -> void:
		if quiet:
			return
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
		var r := size.y * 0.5
		var h := minf(size.y, 30.0)
		var rect := Rect2(0, (size.y - h) * 0.5, size.x, h)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.08, 0.09, 0.85 if not _down.is_empty() else 0.45)
		var lc := Color("e0a43a") if lit else Color(0.937, 0.902, 0.831, 0.45)
		sb.border_color = lc
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(int(h * 0.5))
		sb.anti_aliasing = true
		draw_style_box(sb, rect)
		var f := MgStyle.font(1, true)
		var col := Color("e0a43a") if lit else Color("efe6d4")
		draw_string(f, Vector2(0, size.y * 0.5 + 4.5), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, col)

## Small round arrow button (stance: up = stand taller, down = lower). Dim at the end of the range.
class ArrowChip extends Chip:
	var up := true
	var dim := false

	func _init(is_up := true) -> void:
		super._init("")
		up = is_up

	func _get_minimum_size() -> Vector2:
		return Vector2(44.0, 38.0)

	func _draw() -> void:
		var h := 30.0
		var rect := Rect2((size.x - h) * 0.5, (size.y - h) * 0.5, h, h)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.08, 0.09, 0.85 if not _down.is_empty() else 0.45)
		sb.border_color = Color(0.937, 0.902, 0.831, 0.25 if dim else 0.45)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(15)
		sb.anti_aliasing = true
		draw_style_box(sb, rect)
		var c := rect.get_center()
		var d := -1.0 if up else 1.0
		var col := Color(0.937, 0.902, 0.831, 0.3 if dim else 1.0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -3.5 * d), c + Vector2(6, -3.5 * d), c + Vector2(0, 4.5 * d)]), col)

