extends RefCounted
## Phone budget (12-21 stability round): the HUD draws through this stand-in for its canvas. Every shape (circles,
## arcs, lines, panels) is collected into ONE triangle array; pictures (icons) and words are kept in order and drawn
## after the shapes. flush() sends it all: about one draw for the shapes, one per icon picture, a few for the words,
## where drawing straight onto the canvas cost a draw per change of kind (~30 in flight).
## Same method names and arguments as CanvasItem for what the HUD uses, so the HUD code reads the same.
## Order: within one flush, shapes are under every icon and word. The HUD flushes before anything that must cover
## what came before (the hold ring, the toast, the big centre line).

var ci: CanvasItem
var _p := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var _later: Array = []               # [kind, args...] icons, then words, in the order they came


func _init(target: CanvasItem) -> void:
	ci = target


func flush() -> void:
	if not _i.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _i, _p, _c)
	_p.clear()
	_c.clear()
	_i.clear()
	# icons first (they sit on shapes), then the words
	for pass_k in ["tex", "str"]:
		for e in _later:
			if e[0] != pass_k:
				continue
			match String(e[1]):
				"texture_rect":
					ci.draw_texture_rect(e[2], e[3], e[4], e[5])
				"region":
					ci.draw_texture_rect_region(e[2], e[3], e[4], e[5])
				"style":
					ci.draw_style_box(e[2], e[3])
				"string":
					ci.draw_string(e[2], e[3], e[4], e[5], e[6], e[7], e[8])
				"multiline":
					ci.draw_multiline_string(e[2], e[3], e[4], e[5], e[6], e[7], e[8], e[9])
				"outline":
					ci.draw_string_outline(e[2], e[3], e[4], e[5], e[6], e[7], e[8], e[9])
	_later.clear()


# ------------------------------------------------------------------ shapes
func _quad(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var d := b - a
	if d.length_squared() < 0.0001 or col.a <= 0.002:
		return
	var n := Vector2(-d.y, d.x).normalized() * (maxf(w, 1.0) * 0.5)
	var i := _p.size()
	_p.append_array([a + n, b + n, b - n, a - n])
	_c.append_array([col, col, col, col])
	_i.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func _segs(r: float) -> int:
	return clampi(int(r * 0.6), 12, 40)


func draw_circle(pos: Vector2, radius: float, color: Color, filled := true, width := -1.0, _aa := false) -> void:
	if not filled:
		draw_arc(pos, radius, 0.0, TAU, _segs(radius), color, width)
		return
	if color.a <= 0.002:
		return
	var n := _segs(radius)
	var i := _p.size()
	_p.append(pos)
	_c.append(color)
	for k in n + 1:
		var a := TAU * k / n
		_p.append(pos + Vector2(cos(a), sin(a)) * radius)
		_c.append(color)
	for k in n:
		_i.append_array([i, i + 1 + k, i + 2 + k])


func draw_arc(center: Vector2, radius: float, start: float, end: float, point_count: int, color: Color, width := -1.0, _aa := false) -> void:
	if color.a <= 0.002 or point_count < 2:
		return
	var w := maxf(width, 1.0)
	var i := _p.size()
	for k in point_count:
		var a := lerpf(start, end, float(k) / (point_count - 1))
		var d := Vector2(cos(a), sin(a))
		_p.append(center + d * (radius + w * 0.5))
		_p.append(center + d * (radius - w * 0.5))
		_c.append(color)
		_c.append(color)
	for k in point_count - 1:
		var j := i + k * 2
		_i.append_array([j, j + 2, j + 1, j + 1, j + 2, j + 3])


func draw_line(from: Vector2, to: Vector2, color: Color, width := -1.0, _aa := false) -> void:
	_quad(from, to, color, width)


func draw_polyline(points: PackedVector2Array, color: Color, width := -1.0, _aa := false) -> void:
	for k in points.size() - 1:
		_quad(points[k], points[k + 1], color, width)


func draw_polyline_colors(points: PackedVector2Array, colors: PackedColorArray, width := -1.0, _aa := false) -> void:
	for k in points.size() - 1:
		_quad(points[k], points[k + 1], colors[mini(k, colors.size() - 1)], width)


func draw_rect(rect: Rect2, color: Color, filled := true, width := -1.0, _aa := false) -> void:
	if not filled:
		var q := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
		for k in 4:
			_quad(q[k], q[k + 1], color, width)
		return
	if color.a <= 0.002:
		return
	var i := _p.size()
	_p.append_array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	_c.append_array([color, color, color, color])
	_i.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func draw_colored_polygon(points: PackedVector2Array, color: Color, _uvs := PackedVector2Array(), _tex: Texture2D = null) -> void:
	if color.a <= 0.002 or points.size() < 3:
		return
	var tri := Geometry2D.triangulate_polygon(points)
	var i := _p.size()
	_p.append_array(points)
	for k in points.size():
		_c.append(color)
	for t in tri:
		_i.append(i + t)


## a polygon with a colour per point (fades)
func draw_polygon(points: PackedVector2Array, colors: PackedColorArray, _uvs := PackedVector2Array(), _tex: Texture2D = null) -> void:
	if points.size() < 3 or colors.size() != points.size():
		return
	var tri := Geometry2D.triangulate_polygon(points)
	var i := _p.size()
	_p.append_array(points)
	_c.append_array(colors)
	for t in tri:
		_i.append(i + t)


## a rounded panel (StyleBoxFlat as V3Style.box makes it): fill + border as shapes
func draw_style_box(sb: StyleBox, rect: Rect2) -> void:
	var f := sb as StyleBoxFlat
	if f == null:
		_later.append(["tex", "style", sb, rect])
		return
	var r := minf(float(f.corner_radius_top_left), minf(rect.size.x, rect.size.y) * 0.5)
	var outline := _round_rect(rect, r)
	if f.draw_center and f.bg_color.a > 0.002:
		var i := _p.size()
		var ctr := rect.get_center()
		_p.append(ctr)
		_c.append(f.bg_color)
		for q in outline:
			_p.append(q)
			_c.append(f.bg_color)
		for k in outline.size():
			_i.append_array([i, i + 1 + k, i + 1 + (k + 1) % outline.size()])
	var bw := float(f.border_width_top)
	if bw > 0.0 and f.border_color.a > 0.002:
		var inner := _round_rect(rect.grow(-bw * 0.5), maxf(r - bw * 0.5, 0.0))
		for k in inner.size():
			_quad(inner[k], inner[(k + 1) % inner.size()], f.border_color, bw)


func _round_rect(rect: Rect2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if r < 0.5:
		out.append_array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
		return out
	var n := 5
	var cs := [[Vector2(rect.end.x - r, rect.position.y + r), -PI * 0.5], [Vector2(rect.end.x - r, rect.end.y - r), 0.0],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5], [Vector2(rect.position.x + r, rect.position.y + r), PI]]
	for cc in cs:
		for k in n + 1:
			var a: float = float(cc[1]) + PI * 0.5 * k / n
			out.append((cc[0] as Vector2) + Vector2(cos(a), sin(a)) * r)
	return out


# ------------------------------------------------------------------ pictures and words (after the shapes)
func draw_texture_rect(texture: Texture2D, rect: Rect2, tile: bool, modulate := Color(1, 1, 1, 1), _transpose := false) -> void:
	_later.append(["tex", "texture_rect", texture, rect, tile, modulate])


func draw_texture_rect_region(texture: Texture2D, rect: Rect2, src: Rect2, modulate := Color(1, 1, 1, 1), _transpose := false, _clip := true) -> void:
	_later.append(["tex", "region", texture, rect, src, modulate])


func draw_string(font: Font, pos: Vector2, text: String, alignment := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font_size := 16, modulate := Color(1, 1, 1, 1),
		_jf := 3, _dir := 0, _ori := 0, _ox := 0.0) -> void:
	_later.append(["str", "string", font, pos, text, alignment, width, font_size, modulate])


func draw_multiline_string(font: Font, pos: Vector2, text: String, alignment := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font_size := 16, max_lines := -1,
		modulate := Color(1, 1, 1, 1), _brk := 3, _jf := 3, _dir := 0, _ori := 0, _ox := 0.0) -> void:
	_later.append(["str", "multiline", font, pos, text, alignment, width, font_size, max_lines, modulate])


func draw_string_outline(font: Font, pos: Vector2, text: String, alignment := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font_size := 16, size := 1,
		modulate := Color(1, 1, 1, 1), _jf := 3, _dir := 0, _ori := 0, _ox := 0.0) -> void:
	_later.append(["str", "outline", font, pos, text, alignment, width, font_size, size, modulate])
