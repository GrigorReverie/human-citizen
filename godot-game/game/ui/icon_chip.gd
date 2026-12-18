class_name IconChip
extends MgStyle.Chip
## A square icon button with a one-word caption under the line icon (Grigor 2026-12-17: "make most things be icons, and
## if there is a submenu, show there are more options"). `more` draws a small chevron on the corner: tapping it opens
## another set of choices. Look A: dark glass, cream hairline, amber when lit.

var glyph := ""
var more := false
var art: Texture2D = null       # a picture instead of the line icon (item pictures)


func _init(g := "", cap := "", is_lit := false, has_more := false) -> void:
	super._init(cap, is_lit)
	glyph = g
	more = has_more


var w := 58.0


func _get_minimum_size() -> Vector2:
	return Vector2(w, 54.0)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.85 if not _down.is_empty() else 0.45)
	sb.border_color = MgStyle.AMBER if lit else MgStyle.a(MgStyle.CREAM, 0.45)
	sb.set_border_width_all(2 if lit else 1)
	sb.set_corner_radius_all(10)
	sb.anti_aliasing = true
	draw_style_box(sb, rect)
	var col := MgStyle.AMBER if lit else MgStyle.CREAM
	if art != null:
		draw_texture_rect(art, Rect2(size.x * 0.5 - 14.0, 5.0, 28.0, 28.0), false)
	elif glyph != "":
		Glyphs.draw_on(self, glyph, Vector2(size.x * 0.5, 19.0), col, 1.0)
	var f := MgStyle.font(1, true)
	draw_string(f, Vector2(2, size.y - 7.0), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x - 4.0, 10, col)
	if more:                                  # "there is more behind this": a small chevron on the top-right corner
		var c := Vector2(size.x - 9.0, 9.0)
		draw_polyline(PackedVector2Array([c + Vector2(-2.5, -3.5), c + Vector2(1.5, 0), c + Vector2(-2.5, 3.5)]), MgStyle.AMBER, 1.6, true)
