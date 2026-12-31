class_name V3TestMenu
extends Control
## The testing menu's sheet (12-31). What is in it and what it does lives in pixel/play/v3_testing.gd; this only lays the
## rows out, draws them in V3Style and turns fingers into press(id). Upright it takes the lower part of the screen, sideways
## the right side, so that the weather, the light or the message it changed stays in view.

const TAB_PT := 54.0
const HEAD_PT := 44.0
const ROW_PT := 46.0
const CHIP_PT := 44.0
const SEC_PT := 32.0
const GAP := 6.0

var hud
var main
var open := false
var tab := "go"
var scroll := 0.0
var _list: Control
var _rows: Array = []                  # [{e, r}] in the list's own coordinates
var _h := 0.0                          # how tall they are together
var _fresh := 0.0
var _down_at := Vector2.ZERO
var _last := Vector2.ZERO
var _drag := false
var _hot := ""                         # the thing under the finger
var _glide := 0.0


func setup(h) -> void:
	hud = h
	main = h.main
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	_list = Control.new()
	_list.clip_contents = true
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.draw.connect(_draw_list)
	add_child(_list)


func t() -> V3Testing:
	return main.play.testing if main.get("play") != null else null


## is the wrench on the screen now?
func offered() -> bool:
	return t() != null and t().on


func show_it() -> void:
	if not offered():
		return
	hud.close_ring()
	hud.release_all()
	open = true
	visible = true
	scroll = 0.0
	_glide = 0.0
	t().opened()
	_build()


func hide_it() -> void:
	open = false
	visible = false


func wide() -> bool:
	var vs: Vector2 = hud.vsize()
	return vs.x > vs.y


func sheet() -> Rect2:
	var vs: Vector2 = hud.vsize()
	var pt := V3Style.pt(1)
	if wide():
		var w := minf(vs.x * 0.5, pt * 400)
		return Rect2(Vector2(vs.x - w - pt * 10, pt * 8), Vector2(w, vs.y - pt * 22))
	var h := vs.y * 0.6
	return Rect2(Vector2(pt * 8, vs.y - h - hud.safe_bottom), Vector2(vs.x - pt * 16, h))


func _tab_rect(i: int) -> Rect2:
	var s := sheet()
	var w := (s.size.x - V3Style.pt(8)) / V3Testing.TABS.size()
	return Rect2(s.position + Vector2(V3Style.pt(4) + w * i, V3Style.pt(HEAD_PT)), Vector2(w, V3Style.pt(TAB_PT)))


func _close_rect() -> Rect2:
	var s := sheet()
	return Rect2(Vector2(s.end.x - V3Style.pt(48), s.position.y), Vector2(V3Style.pt(48), V3Style.pt(HEAD_PT)))


func list_rect() -> Rect2:
	var s := sheet()
	var top := V3Style.pt(HEAD_PT + TAB_PT)
	return Rect2(s.position + Vector2(V3Style.pt(12), top), Vector2(s.size.x - V3Style.pt(24), s.size.y - top - V3Style.pt(8)))


func _process(delta: float) -> void:
	if not open:
		return
	if not offered():
		hide_it()
		return
	_fresh -= delta
	if _fresh <= 0.0:
		_build()
	if absf(_glide) > 1.0 and not _drag:
		scroll += _glide * delta
		_glide = move_toward(_glide * exp(-4.0 * delta), 0.0, V3Style.pt(20) * delta)
	scroll = clampf(scroll, 0.0, max_scroll())
	var lr := list_rect()
	_list.position = lr.position
	_list.size = lr.size
	queue_redraw()
	_list.queue_redraw()


func max_scroll() -> float:
	return maxf(0.0, _h - list_rect().size.y)


# ------------------------------------------------------------------ rows
func _build() -> void:
	_fresh = 0.25
	_rows = []
	var pt := V3Style.pt(1)
	var w := list_rect().size.x
	var y := pt * 6
	var col := 0
	for e in t().rows(tab):
		var k := String(e["k"])
		if k == "chip":
			var cw := (w - pt * GAP) * 0.5
			_rows.append({"e": e, "r": Rect2(Vector2(col * (cw + pt * GAP), y), Vector2(cw, pt * CHIP_PT))})
			col += 1
			if col == 2:
				col = 0
				y += pt * (CHIP_PT + GAP)
			continue
		if col == 1:
			col = 0
			y += pt * (CHIP_PT + GAP)
		var h := pt * ROW_PT
		if k == "sec":
			h = pt * SEC_PT
		elif k == "note":
			h = _note_size(String(e["label"]), w).y + pt * 12
		_rows.append({"e": e, "r": Rect2(Vector2(0, y), Vector2(w, h))})
		y += h + (0.0 if k == "sec" else pt * GAP)
	if col == 1:
		y += pt * (CHIP_PT + GAP)
	_h = y + pt * 6


func _note_size(s: String, w: float) -> Vector2:
	return V3Style.font(400, 100.0, 0.0).get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, _fs(12))


static func _fs(size_pt: float) -> int:
	return int(round(V3Style.pt(V3Style.size_of(size_pt))))


## - and + of a step row
func _steps(r: Rect2) -> Array:
	var s := V3Style.pt(44)
	return [Rect2(Vector2(r.end.x - s * 2 - V3Style.pt(54), r.get_center().y - s * 0.5), Vector2(s, s)),
		Rect2(Vector2(r.end.x - s, r.get_center().y - s * 0.5), Vector2(s, s))]


## what a finger at p is on: "x", "tab:<id>", a row's id, "" = the sheet itself, "out" = beside it
func at(p: Vector2) -> String:
	if not sheet().has_point(p):
		return "out"
	if _close_rect().has_point(p):
		return "x"
	for i in V3Testing.TABS.size():
		if _tab_rect(i).has_point(p):
			return "tab:" + V3Testing.TABS[i][0]
	var lr := list_rect()
	if not lr.has_point(p):
		return ""
	var q := p - lr.position + Vector2(0, scroll)
	for row in _rows:
		var r: Rect2 = row["r"]
		if not r.has_point(q):
			continue
		var e: Dictionary = row["e"]
		if e["k"] in ["sec", "note"]:
			return ""
		if e["k"] == "step":
			var st := _steps(r)
			return String(e["id"]) + (":-1" if st[0].has_point(q) else ":1") if st[0].has_point(q) or st[1].has_point(q) else ""
		return String(e["id"])
	return ""


## where on the screen a row's thing is, scrolled into view (tests)
func spot(id: String) -> Vector2:
	for i in V3Testing.TABS.size():
		if id == "tab:" + V3Testing.TABS[i][0]:
			return _tab_rect(i).get_center()
	_build()
	for row in _rows:
		var e: Dictionary = row["e"]
		var r: Rect2 = row["r"]
		var c := r.get_center()
		if e["k"] == "step" and id.begins_with(String(e["id"]) + ":"):
			c = _steps(r)[0 if id.ends_with(":-1") else 1].get_center()
		elif String(e.get("id", "")) != id:
			continue
		scroll = clampf(c.y - list_rect().size.y * 0.5, 0.0, max_scroll())
		return list_rect().position + c - Vector2(0, scroll)
	return Vector2(-1, -1)


# ------------------------------------------------------------------ fingers (V3Hud hands them over, role "test")
func finger_down(p: Vector2) -> void:
	_down_at = p
	_last = p
	_drag = false
	_glide = 0.0
	_hot = at(p)


func finger_move(p: Vector2) -> void:
	if not _drag and absf(p.y - _down_at.y) > V3Style.pt(9) and list_rect().has_point(_down_at):
		_drag = true
		_hot = ""
	if _drag:
		var dy := _last.y - p.y
		scroll = clampf(scroll + dy, 0.0, max_scroll())
		_glide = lerpf(_glide, dy / maxf(get_process_delta_time(), 0.008), 0.4)
	_last = p


func finger_up(p: Vector2) -> void:
	var was := _hot
	var dragged := _drag
	_hot = ""
	_drag = false
	if dragged or was == "" or at(p) != was:
		return
	if was in ["out", "x"]:
		hide_it()
	elif was.begins_with("tab:"):
		tab = was.substr(4)
		scroll = 0.0
		_build()
	else:
		press(was)


func wheel(p: Vector2, up: float) -> bool:
	if not open or not sheet().has_point(p):
		return false
	scroll = clampf(scroll - up * V3Style.pt(60), 0.0, max_scroll())
	return true


## do it, say what came of it, and make way when there is something to see
func press(id: String) -> void:
	var tt := t()
	if tt == null or not tt.on:
		return
	var shut := tt.closes(id)
	if shut:
		hide_it()
		if hud.device.is_open():
			hud.device.close()
	var said := tt.press(id)
	if said != "":
		hud.toast(said, 4.0)
	if open:
		_build()


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	if not open:
		return
	var pt := V3Style.pt(1)
	var s := sheet()
	V3Style.panel(self, s, V3Style.a(V3Style.SMOKE, V3Style.GLASS_SHEET), V3Style.HAIRLINE, 14)
	V3Style.icon(self, "wrench", s.position + Vector2(pt * 22, pt * HEAD_PT * 0.5), 14, V3Style.AMBER)
	V3Style.caps(self, s.position + Vector2(pt * 38, pt * (HEAD_PT * 0.5 + 5)), "Testing", 14, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 650)
	V3Style.icon(self, "close", _close_rect().get_center(), 14, V3Style.TEXT)
	for i in V3Testing.TABS.size():
		var tb: Array = V3Testing.TABS[i]
		var r := _tab_rect(i)
		var on: bool = tab == tb[0]
		if on or _hot == "tab:" + String(tb[0]):
			V3Style.panel(self, r.grow_individual(-pt * 2, 0, -pt * 2, -pt * 6), V3Style.a(V3Style.GLASS, 0.95), V3Style.AMBER if on else V3Style.HAIRLINE, 6)
		var col := V3Style.AMBER if on else V3Style.TEXT
		V3Style.icon(self, tb[1], Vector2(r.get_center().x, r.position.y + pt * 16), 14, col)
		V3Style.caps_fit(self, Vector2(r.position.x + pt * 4, r.position.y + pt * 38), tb[2], 10, col, r.size.x - pt * 8, 600)
	var ly := list_rect().position.y - pt * 2
	draw_line(Vector2(s.position.x + pt * 12, ly), Vector2(s.end.x - pt * 12, ly), V3Style.HAIRLINE, maxf(1.0, pt))
	var mx := max_scroll()
	if mx > 0.0:
		var lr := list_rect()
		var bh := lr.size.y * lr.size.y / _h
		var by := lr.position.y + (lr.size.y - bh) * scroll / mx
		draw_line(Vector2(s.end.x - pt * 5, by + pt * 3), Vector2(s.end.x - pt * 5, by + bh - pt * 3), V3Style.a(V3Style.TEXT, 0.45), maxf(1.0, pt * 2.5), true)


func _draw_list() -> void:
	if not open:
		return
	var c := _list
	var pt := V3Style.pt(1)
	for row in _rows:
		var r: Rect2 = row["r"]
		r.position.y -= scroll
		if r.end.y < 0.0 or r.position.y > _list.size.y:
			continue
		var e: Dictionary = row["e"]
		var id := String(e.get("id", ""))
		var lb := String(e["label"])
		var val := String(e.get("value", ""))
		var mid := r.get_center().y
		match String(e["k"]):
			"sec":
				V3Style.caps(c, Vector2(pt * 2, r.end.y - pt * 9), lb, 12, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
			"note":
				c.draw_multiline_string(V3Style.font(400, 100.0, 0.0), Vector2(0, r.position.y + _fs(12) * 1.3), lb, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, _fs(12), -1, V3Style.DIM_TEXT)
			"chip":
				var on: bool = e.get("on", false)
				_plate(c, r, _hot == id, on)
				if val != "":                         # how many he has
					V3Style.text(c, Vector2(r.end.x - pt * 26, mid + pt * 4.5), val, 12, V3Style.AMBER, HORIZONTAL_ALIGNMENT_RIGHT, pt * 18, 600)
				var room := r.size.x - pt * (20 if val == "" else 38)
				_label(c, Vector2(r.position.x + pt * 10, mid + pt * 4.5), lb, room, V3Style.AMBER if on else V3Style.TEXT)
			"step":
				_plate(c, r, false, false)
				var st := _steps(r)
				_two(c, Rect2(r.position.x + pt * 12, r.position.y, st[0].position.x - r.position.x - pt * 14, r.size.y), lb, String(e.get("sub", "")))
				for j in 2:
					var hot := _hot == id + (":-1" if j == 0 else ":1")
					V3Style.icon(c, "minus" if j == 0 else "plus", st[j].get_center(), 13, V3Style.AMBER if hot else V3Style.TEXT)
				V3Style.text(c, Vector2(st[0].end.x, mid + pt * 4.5), val, 12, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, st[1].position.x - st[0].end.x, 600)
			_:
				var on2: bool = e.get("on", false)
				_plate(c, r, _hot == id, on2 and e["k"] == "row")
				V3Style.icon(c, String(e.get("icon", "more")), Vector2(r.position.x + pt * 20, mid), 14, V3Style.AMBER)
				var right := pt * 12
				if e["k"] == "flip":
					var sw := Rect2(Vector2(r.end.x - pt * 50, mid - pt * 11), Vector2(pt * 38, pt * 22))
					c.draw_style_box(V3Style.box(V3Style.AMBER if on2 else V3Style.SMOKE, V3Style.HAIRLINE, 20), sw)
					c.draw_circle(Vector2(sw.end.x - pt * 11 if on2 else sw.position.x + pt * 11, mid), pt * 7.5, V3Style.SMOKE if on2 else V3Style.DIM_TEXT, true, -1.0, true)
					right = pt * 58
				_two(c, Rect2(r.position.x + pt * 40, r.position.y, r.size.x - pt * 40 - right, r.size.y), lb, String(e.get("sub", "")))


func _plate(c, r: Rect2, hot: bool, on: bool) -> void:
	V3Style.panel(c, r, V3Style.a(V3Style.HAIRLINE if hot else V3Style.GLASS, 0.9), V3Style.AMBER if on else V3Style.a(V3Style.HAIRLINE, 0.9), 6)


## a label with a quieter line under it; both keep to their room, never cut
func _two(c, r: Rect2, lb: String, sub: String) -> void:
	var pt := V3Style.pt(1)
	var y := r.get_center().y + pt * (4.5 if sub == "" else -1.5)
	_label(c, Vector2(r.position.x, y), lb, r.size.x, V3Style.TEXT)
	if sub != "":
		var fs := _fs(12)
		for wd in [100.0, 88.0, 75.0, 62.0]:
			var f := V3Style.font(400, wd, 0.0)
			if f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= r.size.x or wd == 62.0:
				c.draw_string(f, Vector2(r.position.x, y + pt * 15), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, V3Style.DIM_TEXT)
				break


## plain words, left; a long one narrows instead of being cut
func _label(c, at_: Vector2, s: String, w: float, col: Color) -> void:
	var fs := _fs(12)
	for wd in [106.0, 95.0, 85.0, 75.0, 62.0]:
		var f := V3Style.font(550, wd, 0.0)
		if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w or wd == 62.0:
			c.draw_string(f, at_, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			return
