class_name ShipBenchView
extends RefCounted
## The window on one of her machines (ShipBench): dark glass in the middle, the opened-up machine in pixels at the top, its
## condition as a bar with what a repair would add, two things it does to her now and after, and what he can do as rows.
## Hands on, the picture grows downward by the bench his fingers work on. Upright first; sideways the picture stands on
## the left. A tap outside or the X is one step back (hands on, only the X: fingers wander).
## The picture is painted in a small viewport (Pix), at its own size, and shown in whole screen pixels. It exists only
## while the window is open.

const PAD := 12.0
const ROW := 52.0
const CHIP := 40.0
const MAX_W := 392.0

var b                                 # ShipBench
var pix := Pix.new()
var _vp: SubViewport
var _art: Node2D
var _on := {}                         # finger -> what it holds: "art", "x", "out", or a row / chip id
var _up := 0.0
var _r := {}                          # the rects of this frame


func _init(bench) -> void:
	b = bench


func hud():
	return b.w.main.hud


func fresh() -> void:
	b.job.g = pix
	_on.clear()


func shut() -> void:
	_on.clear()
	_up = 0.0
	pix._plates.clear()
	if _vp != null:
		_vp.queue_free()
		_vp = null
		_art = null


func tall() -> bool:
	return b.mode in ["work", "end"]


func wide() -> bool:
	var s: Vector2 = hud().vsize()
	return s.x > s.y


# ------------------------------------------------------------------ where everything stands (game px)
func _fs(v: float) -> int:
	return int(round(V3Style.pt(v * V3Style.text_scale)))


func _wrap(s: String, fs: int, width: float, weight := 400) -> PackedStringArray:
	return V3TalkWindow.wrap_words(V3Style.font(weight, 100.0, 0.0), s, fs, width)


func layout() -> Dictionary:
	var pt := V3Style.unit
	var vs: Vector2 = hud().vsize()
	var top: float = hud().safe_top + pt * 8
	var room: float = vs.y - top - hud().safe_bottom - pt * 8
	var ph := maxf(V3Style.phys, 0.01)
	var pad := pt * PAD
	var w0 := minf(vs.x - pt * 16, pt * MAX_W)
	var o := {}
	var aw := float(ShipJob.W)
	var ah := float(ShipJob.ALL if tall() else ShipJob.TOP)
	var k := 1.0
	var tw := w0 - pad * 2.0                  # the words' width
	var side := wide()
	if side:
		tw = minf(pt * 330.0, (vs.x - pt * 60) * 0.5)
		k = floorf(minf((room - pad * 2.0) / ah, (vs.x - pt * 30 - hud().side * 2.0 - tw - pad * 3.0) / aw) * ph) / ph
	# the words first: how tall are they?
	var rows := []
	var y := 0.0
	var head := pt * 44
	if b.mode == "info":
		var fx: Array = b.effects()
		o["fx"] = fx
		o["bar_h"] = _fs(14) * 1.4 + pt * 16
		o["fx_h"] = _fs(12) * 1.55
		y = o["bar_h"] + fx.size() * o["fx_h"] + pt * 8
		if b.tell != "" or b.fine():
			o["tell"] = _wrap(b.tell if b.tell != "" else "Nothing to fix here. She thanks you.", _fs(12), tw)
			y += o["tell"].size() * _fs(12) * 1.35 + pt * 6
		for q in b.options():
			var gw := V3Style.font(600, 100.0, 0.0).get_string_size(q["gain"], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12)).x
			var inner := tw - pt * 52 - gw - (pt * 8 if gw > 0.0 else 0.0)
			var a := _wrap(q["label"], _fs(14), inner, 600)
			var s := _wrap(q["sub"], _fs(12), inner)
			var h := maxf(pt * ROW, a.size() * _fs(14) * 1.25 + s.size() * _fs(12) * 1.3 + pt * 12)
			rows.append({"o": q, "a": a, "s": s, "y": y, "h": h, "gw": gw})
			y += h + pt * 4
		o["chips_y"] = y + pt * 2
		y += pt * (CHIP + 4)
	else:
		o["say"] = _wrap(b.job.slip_says if b.warn > 0.0 else b.line if b.mode == "work" else b.verdict(), _fs(14), tw)
		y = (maxf(o["say"].size(), 2.0) if V3Style.text_scale > 1.0 or side else 1.0) * _fs(14) * 1.35 + pt * 8
		if b.mode == "end":
			o["say_y"] = _fs(20) * 1.3
	var end_h := pt * 84                       # kept free while he works too, so nothing jumps at the end
	if not side:
		var art_room: float = room - head - y - pad - (end_h if tall() else 0.0)
		k = maxf(1.0, floorf(minf(tw / aw, art_room / ah) * ph)) / ph
	var art := Vector2(aw, ah) * k
	o["k"] = k
	var card: Rect2
	if side:
		var h := maxf(art.y + pad * 2.0, head + y + pad)
		card = Rect2(Vector2((vs.x - art.x - tw - pad * 3.0) * 0.5, top + (room - h) * 0.5), Vector2(art.x + tw + pad * 3.0, h))
		o["art"] = Rect2(card.position + Vector2(pad, (h - art.y) * 0.5), art)
		o["tx"] = card.position.x + art.x + pad * 2.0
		o["ty"] = card.position.y + head
	else:
		var h := head + art.y + pt * 8 + y + (end_h if tall() else pt * 6)
		card = Rect2(Vector2((vs.x - w0) * 0.5, top + (room - h) * 0.5), Vector2(w0, h))
		o["art"] = Rect2(Vector2(vs.x * 0.5 - art.x * 0.5, card.position.y + head), art)
		o["tx"] = card.position.x + pad
		o["ty"] = o["art"].end.y + pt * 8
		if tall():                                # hands on: what to do stands above the picture, where no finger hides it
			o["ty"] = card.position.y + head
			o["art"].position.y = card.position.y + head + y
	o["art"].position = (o["art"].position * ph).round() / ph
	o["card"] = card
	o["tw"] = tw
	o["head"] = Rect2(Vector2(o["tx"] if side else card.position.x + pad, card.position.y), Vector2(tw, head))
	o["x"] = Rect2(Vector2(card.end.x - pt * 46, card.position.y), Vector2(pt * 46, head))
	for r in rows:
		r["r"] = Rect2(Vector2(o["tx"], o["ty"] + r["y"]), Vector2(tw, r["h"]))
	o["rows"] = rows
	var chips := []
	if b.mode == "info":
		var ex: Array = b.extras()
		var cw: float = (tw - pt * 6 * (ex.size() - 1)) / ex.size()
		for i in ex.size():
			chips.append({"id": ex[i][0], "words": ex[i][1], "icon": ex[i][2], "r": Rect2(Vector2(o["tx"] + i * (cw + pt * 6), o["ty"] + o["chips_y"]), Vector2(cw, pt * CHIP))})
	o["chips"] = chips
	if b.mode == "end":
		var by: float = card.end.y - pad - pt * 46
		o["done"] = Rect2(Vector2(o["tx"], by), Vector2(tw, pt * 46))
		if not side:
			o["ty"] = o["art"].end.y + pt * 6
			o["ty"] = card.position.y + head
	return o


func rect(what: String) -> Rect2:
	return layout().get(what, Rect2())


func footprints() -> Array:
	return [["bench", rect("card")]]


## a place in the picture, on the screen (tests)
func screen_of(p: Vector2) -> Vector2:
	var l := layout()
	return l["art"].position + p * l["k"]


# ------------------------------------------------------------------ fingers (V3Hud hands them over while it is open)
func _hit(p: Vector2, l: Dictionary) -> String:
	if V3Style.touch(l["x"]).has_point(p):
		return "x"
	var ids := []
	var rs := []
	for r in l["rows"]:
		if not r["o"]["off"]:
			ids.append(r["o"]["id"])
			rs.append(r["r"])
	for c in l["chips"]:
		ids.append(c["id"])
		rs.append(c["r"])
	if l.has("done"):
		ids.append("done")
		rs.append(l["done"])
	var k := V3Style.pick(rs, p)
	if k >= 0:
		return ids[k]
	return "" if l["card"].has_point(p) else "out"


func down(i: int, p: Vector2) -> void:
	var l := layout()
	var what := _hit(p, l)
	if b.mode == "work":
		if what == "x":
			_on[i] = "x"
			return
		if "art" in _on.values() and not b.job.two_hands():
			return
		_on[i] = "art"
		b.down((p - l["art"].position) / l["k"], i)
		return
	_on[i] = what


func move(i: int, p: Vector2) -> void:
	if _on.get(i, "") == "art":
		var l := layout()
		b.move((p - l["art"].position) / l["k"])


func up(i: int, p: Vector2) -> void:
	var what: String = _on.get(i, "")
	_on.erase(i)
	if what == "art":
		b.up()
		return
	if what == "" or _hit(p, layout()) != what:
		return
	match what:
		"x":
			b.back()
		"out":
			if b.mode != "work":
				b.w._sound("ui_close")
				b.close()
		_:
			b.choose(what)


func let_go() -> void:
	if "art" in _on.values():
		b.up()
	_on.clear()


# ------------------------------------------------------------------ the picture
func _stage() -> void:
	if _vp == null:
		_vp = SubViewport.new()
		_vp.disable_3d = true
		_vp.transparent_bg = false
		_vp.gui_disable_input = true
		_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		_art = Node2D.new()
		_art.draw.connect(_paint)
		_vp.add_child(_art)
		hud().add_child(_vp)
	var sz := Vector2i(ShipJob.W, ShipJob.ALL if tall() else ShipJob.TOP)
	if _vp.size != sz:
		_vp.size = sz
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_art.queue_redraw()


func _paint() -> void:
	if b.job == null:
		return
	var g := pix
	g.ci = _art
	var j: ShipJob = b.job
	j.g = g
	j.draw()
	var at := j.slot_at()
	var sw: Dictionary = b.swap
	var inside := at != Vector2.ZERO
	if inside and sw.is_empty():
		g.slot(at.x, at.y, j.part, not (b.fit if j.live else b.fine()))
	if not sw.is_empty():
		var to: Vector2 = sw["to"]
		var pulled: bool = sw["st"] == 1 or sw["held"]
		j.deck()
		if inside:
			g.slot(to.x, to.y, j.part, true, pulled)
		g.plate(54, 126, 64, 66, Color("39424a"), 0.0, 8)
		if sw["st"] == 1:
			if not sw["held"]:
				g.part(j.part, 86, 159)
			var h := Vector2(16, 18) if inside else Vector2(27, 19)
			var c := Pix.fade(ShipJob.TEAL, 0.5 + 0.3 * sin(b.t * 5.0))
			g.box(to.x - h.x, to.y - h.y, h.x * 2, 1, c)
			g.box(to.x - h.x, to.y + h.y, h.x * 2, 1, c)
			g.box(to.x - h.x, to.y - h.y, 1, h.y * 2, c)
			g.box(to.x + h.x, to.y - h.y, 1, h.y * 2 + 1, c)
		elif not sw["held"]:
			g.ring(to.x, to.y, 20, 1, Pix.fade(ShipJob.AMBER, 0.55 + 0.3 * sin(b.t * 5.0)))
		if sw["held"]:
			g.part(j.part, sw["at"].x, sw["at"].y - 8, sw["st"] == 0)
	j.bits(_art.get_process_delta_time())
	if j.flash > 0.0:
		g.box(0, 0, ShipJob.W, ShipJob.ALL, Color(1.0, 0.35, 0.29, j.flash * 1.4))


# ------------------------------------------------------------------ the window
static func colour(v: float) -> Color:
	return V3Style.DANGER_LINE if v < 0.35 else V3Style.AMBER if v < 0.7 else V3Style.TEAL_LINE


func draw(c, delta: float) -> void:
	_stage()
	_up = minf(1.0, _up + delta * 7.0)
	var al := _up
	var pt := V3Style.unit
	var l := layout()
	var vs: Vector2 = hud().vsize()
	var TX := V3Style.a(V3Style.DAY_TEXT, al)
	var DIM := V3Style.a(V3Style.DIM_TEXT, al)
	var f4 := V3Style.font(400, 100.0, 0.0)
	var f5 := V3Style.font(500, 100.0, 0.0)
	var f6 := V3Style.font(600, 100.0, 0.0)
	c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.02, 0.03, 0.45 * al))
	V3Style.panel(c, l["card"], V3Style.a(V3Style.SMOKE, V3Style.GLASS_SHEET * al), V3Style.a(V3Style.HAIRLINE, al), 14)
	# the head: what it is, the marks of the work, the X
	var hr: Rect2 = l["head"]
	var cy := hr.get_center().y
	V3Style.icon(c, String(b.s()["icon"]), Vector2(hr.position.x + pt * 9, cy), 16, V3Style.a(V3Style.DAY_TEXT, al))
	c.draw_string(f6, Vector2(hr.position.x + pt * 28, cy + _fs(14) * 0.36), String(b.s()["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(14), TX)
	if b.mode != "info":
		var st: Array = b.steps()
		for i in int(st[1]):
			var m := Vector2(l["x"].position.x - pt * (6 + (int(st[1]) - 1 - i) * 13), cy)
			var d := pt * 4.5
			var col := V3Style.TEAL_LINE if i < int(st[0]) or b.mode == "end" else V3Style.DAY_TEXT if i == int(st[0]) else V3Style.DAY_HAIRLINE
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -d), m + Vector2(d, 0), m + Vector2(0, d), m + Vector2(-d, 0)]), V3Style.a(col, al))
	var xc: Vector2 = l["x"].get_center()
	for q in [Vector2(6, 6), Vector2(6, -6)]:
		c.draw_line(xc - q * pt, xc + q * pt, V3Style.a(V3Style.DAY_TEXT, 0.85 * al), maxf(1.0, pt * 1.6), true)
	c.draw_texture_rect(_vp.get_texture(), l["art"], false, Color(1, 1, 1, al))
	hud()._flush(c)
	c.draw_rect(l["art"], V3Style.a(V3Style.HAIRLINE, al), false, maxf(1.0, pt))
	if b.mode == "info":
		_draw_info(c, l, al)
		return
	var bad: bool = b.warn > 0.0
	var at := Vector2(l["tx"], l["ty"])
	if b.mode == "end":
		var dn: Rect2 = l["done"]
		var y0 := (l["art"] as Rect2).end.y if not wide() else at.y
		var head := "%s, %d %%" % [b.WORDS[b.score], int(round(float(b.w.state.parts[b.id]) * 100.0))]
		c.draw_string(f6, at + Vector2(0, _fs(14)), head, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(14), V3Style.a(V3Style.TEAL_LINE, al))
		var vy := y0 + pt * 20 if not wide() else at.y + _fs(14) * 2.4
		for i in l["say"].size():
			c.draw_string(f4, Vector2(at.x, vy + i * _fs(12) * 1.35), l["say"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), TX)
		V3Style.panel(c, dn, V3Style.a(V3Style.AMBER_DOWN if "done" in _on.values() else V3Style.AMBER, al), Color(0, 0, 0, 0), 6)
		c.draw_string(f6, Vector2(dn.position.x, dn.get_center().y + _fs(14) * 0.36), "Done", HORIZONTAL_ALIGNMENT_CENTER, dn.size.x, _fs(14), V3Style.a(V3Style.SMOKE, al))
		return
	for i in l["say"].size():
		c.draw_string(f5, at + Vector2(0, _fs(14) * (0.95 + i * 1.35)), l["say"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(14), V3Style.a(V3Style.DANGER_LINE, al) if bad else TX)
	_draw_goal(c, l, al, bad)


## while he works: how good she will be, and what his slips have cost so far
func _draw_goal(c, l: Dictionary, al: float, bad: bool) -> void:
	var pt := V3Style.unit
	var x: float = l["tx"]
	var tw: float = l["tw"]
	var y: float = (l["art"] as Rect2).end.y + pt * 14
	if wide():
		y = l["ty"] + l["say"].size() * _fs(14) * 1.35 + pt * 22
	var now: float = b.w.eff(b.id)
	var aim: float = b.aim()
	var best: float = b.best()
	var col := V3Style.DANGER_LINE if bad else V3Style.TEAL_LINE
	c.draw_string(V3Style.font(400, 100.0, 0.0), Vector2(x, y + _fs(14)), "When you are done", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), V3Style.a(V3Style.DIM_TEXT, al))
	c.draw_string(V3Style.font(600, 100.0, 0.0), Vector2(x, y + _fs(14)), "%d %%" % int(round(aim * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, tw, _fs(14), V3Style.a(col, al))
	var bw := tw / 20.0
	for i in 20:
		var v := (i + 0.5) / 20.0
		var q := V3Style.a(V3Style.GLASS, al)
		if v < minf(now, aim):
			q = V3Style.a(V3Style.TEAL_LINE, al)
		elif v < aim:
			q = V3Style.a(V3Style.TEAL_LINE, (0.42 + 0.12 * sin(b.t * 3.0)) * al)
		elif v < best:
			q = V3Style.a(V3Style.DANGER_LINE, (1.0 if bad else 0.6) * al)
		c.draw_rect(Rect2(Vector2(x + i * bw, y + _fs(14) * 1.5), Vector2(bw - pt * 2, pt * 9)), q)


func _draw_info(c, l: Dictionary, al: float) -> void:
	var pt := V3Style.unit
	var f4 := V3Style.font(400, 100.0, 0.0)
	var f6 := V3Style.font(600, 100.0, 0.0)
	var TX := V3Style.a(V3Style.DAY_TEXT, al)
	var DIM := V3Style.a(V3Style.DIM_TEXT, al)
	var x: float = l["tx"]
	var y: float = l["ty"]
	var tw: float = l["tw"]
	var v: float = b.w.eff(b.id)
	var hurt: bool = b.w.faults.has(b.id)
	# what is wrong, on the picture
	if not b.fine():
		var s: String = String(V3ShipSys.FAULTS[b.id][0]) if hurt else b.job.bad() if v < 0.7 else "A little worn"
		var w := f6.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12)).x + pt * 14
		var ar: Rect2 = l["art"]
		var r := Rect2(Vector2(ar.end.x - w - pt * 6, ar.end.y - _fs(12) * 1.3 - pt * 12), Vector2(w, _fs(12) * 1.3 + pt * 6))
		V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, 0.9 * al), V3Style.a(V3Style.DANGER_LINE if hurt else colour(v), al), 6)
		c.draw_string(f6, Vector2(r.position.x + pt * 7, r.get_center().y + _fs(12) * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), TX)
	# how good it is, and what the best repair adds
	var fs := _fs(14)
	c.draw_string(f4, Vector2(x, y + fs), "Condition", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), DIM)
	var word := "%s, %d %%" % [b.w.word(v).capitalize() if not (b.w.word(v) == "worn" and v >= 0.7) else "Fine", int(round(v * 100.0))]
	c.draw_string(f6, Vector2(x, y + fs), word, HORIZONTAL_ALIGNMENT_RIGHT, tw, fs, V3Style.a(V3Style.DANGER_LINE if hurt else colour(v), al))
	var bw := tw / 20.0
	var aft: float = v if b.fine() else b.after()
	for i in 20:
		var on := i < int(round(v * 20.0))
		var soon := not on and i < int(round(aft * 20.0))
		var col := V3Style.a(V3Style.DANGER_LINE if hurt else colour(v), al) if on else V3Style.a(V3Style.TEAL_LINE, (0.3 + 0.12 * sin(b.t * 3.0)) * al) if soon else V3Style.a(V3Style.GLASS, al)
		c.draw_rect(Rect2(Vector2(x + i * bw, y + fs * 1.4), Vector2(bw - pt * 2, pt * 9)), col)
	y += l["bar_h"]
	for e in l["fx"]:
		y += l["fx_h"]
		c.draw_string(f4, Vector2(x, y - _fs(12) * 0.4), e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), DIM)
		var right := x + tw
		if e[2] != "":
			var w2 := f6.get_string_size(e[2], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12)).x
			c.draw_string(f6, Vector2(right - w2, y - _fs(12) * 0.4), e[2], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), V3Style.a(V3Style.TEAL_LINE, al))
			right -= w2 + pt * 18
			var m := Vector2(right + pt * 9, y - _fs(12) * 0.75)
			c.draw_line(m - Vector2(pt * 5, 0), m + Vector2(pt * 4, 0), DIM, maxf(1.0, pt * 1.2))
			c.draw_polyline(PackedVector2Array([m + Vector2(pt, -pt * 3), m + Vector2(pt * 4, 0), m + Vector2(pt, pt * 3)]), DIM, maxf(1.0, pt * 1.2))
		c.draw_string(f6, Vector2(x, y - _fs(12) * 0.4), e[1], HORIZONTAL_ALIGNMENT_RIGHT, right - x, _fs(12), TX)
	if l.has("tell"):
		y += pt * 4
		for s in l["tell"]:
			y += _fs(12) * 1.35
			c.draw_string(f4, Vector2(x, y - _fs(12) * 0.3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), V3Style.a(V3Style.TEAL_LINE, al))
	for q in l["rows"]:
		var o: Dictionary = q["o"]
		var r: Rect2 = q["r"]
		var hot: bool = o["id"] in _on.values()
		var main: bool = o.get("main", false)
		var off: bool = o["off"]
		var fill := (V3Style.AMBER_DOWN if hot else V3Style.AMBER) if main else V3Style.HAIRLINE if hot else V3Style.GLASS
		V3Style.panel(c, r, V3Style.a(fill, (0.4 if off else 1.0) * al), Color(0, 0, 0, 0), 6)
		var ink := V3Style.a(V3Style.SMOKE, al) if main else V3Style.a(V3Style.DIM_TEXT, 0.8 * al) if off else TX
		var ink2 := ink if main or off else DIM
		V3Style.icon(c, o["icon"], Vector2(r.position.x + pt * 21, r.get_center().y), 16, ink)
		var h: float = q["a"].size() * _fs(14) * 1.25 + q["s"].size() * _fs(12) * 1.3
		var ty := r.get_center().y - h * 0.5
		for s in q["a"]:
			c.draw_string(f6, Vector2(r.position.x + pt * 42, ty + _fs(14) * 0.98), s, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(14), ink)
			ty += _fs(14) * 1.25
		for s in q["s"]:
			c.draw_string(f4, Vector2(r.position.x + pt * 42, ty + _fs(12) * 0.98), s, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), ink2)
			ty += _fs(12) * 1.3
		if o["gain"] != "" and not off:
			c.draw_string(f6, Vector2(r.end.x - pt * 10 - q["gw"], r.get_center().y + _fs(12) * 0.36), o["gain"], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), ink if main else V3Style.a(V3Style.TEAL_LINE, al))
	for q in l["chips"]:
		var r: Rect2 = q["r"]
		V3Style.panel(c, r, V3Style.a(V3Style.GLASS, (1.0 if q["id"] in _on.values() else 0.35) * al), V3Style.a(V3Style.HAIRLINE, al), 6)
		var w := f6.get_string_size(q["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12)).x
		var x0 := r.get_center().x - (w + pt * 22) * 0.5
		V3Style.icon(c, q["icon"], Vector2(x0 + pt * 7, r.get_center().y), 14, TX)
		c.draw_string(f6, Vector2(x0 + pt * 22, r.get_center().y + _fs(12) * 0.36), q["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), TX)
