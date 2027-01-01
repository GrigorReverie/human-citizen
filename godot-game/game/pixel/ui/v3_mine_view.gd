class_name V3MineView
extends RefCounted
## What lies on the glass while he cuts a rock (V3Mine): the power band over the rock, where no thumb hides it, the upright
## power slider on the right, the joystick on the left, the ring on the beam, DONE. Everything in phone points (times unit).

const INK := Color("1c2024")
const EDGE := Color("5c636b")
const PALE := Color("ece9e3")
const GOLD := Color("f4ac3c")
const HOT := Color("ffe2a0")
const RED := Color("ff6a4a")

var mine                             # V3Mine
var _stick_i := -999                 # which finger holds what
var _power_i := -999
var _done_i := -999
var _tap_i := -999
var _o := Vector2.ZERO               # the joystick's middle
var _p0 := 0.0
var _v0 := 0.0
var _gs := -1.0
var _told := 0.0
var _t := 0.0


func _init(m) -> void:
	mine = m


func _k() -> float:
	return V3Style.unit


func wide() -> bool:
	return mine.screen().x > mine.screen().y


func _edges() -> Vector2:
	return Vector2(mine.main.hud.safe_top, mine.main.hud.safe_bottom) / _k()


func _sideways() -> float:
	return mine.main.hud.side / _k()


func cutting() -> bool:
	return mine.on and mine.phase == "cut" and not mine.d.has("wreck")


## the slider: middle line x, bottom, length
func slider() -> Vector3:
	var s: Vector2 = mine.screen()
	var b := s.y - _edges().y - 108.0
	var l := clampf(b - s.y * V3Mine.VY - 110.0, 120.0, 190.0)
	if wide():
		l = clampf(b - _edges().x - 96.0, 110.0, 190.0)
	return Vector3(s.x - _sideways() - 54.0, b, l)


func rest() -> Vector2:
	var s: Vector2 = mine.screen()
	return Vector2(_sideways() + minf(s.x * 0.3, 150.0), s.y - _edges().y - 100.0)


func done_rect() -> Rect2:
	var s: Vector2 = mine.screen()
	return Rect2(s.x - _sideways() - 106.0, s.y - _edges().y - 62.0, 92.0, 46.0)


func band() -> Rect2:
	var s: Vector2 = mine.screen()
	var top := _edges().x + 64.0
	var mid: float = s.y * V3Mine.VY
	var y: float = maxf(top + 20.0, mid - maxf(165.0, mine.span().y * 0.55 + 84.0))
	var x0 := 34.0
	var l := s.x - 68.0
	if wide():
		l = minf(s.x * 0.5, 420.0)
		x0 = (s.x - l) * 0.5
		y = _edges().x + 26.0
	return Rect2(x0, y - 10.0, l, 20.0)


## what this takes of the screen, in game px (V3Hud.footprints)
func footprints() -> Array:
	var k := _k()
	var out := []
	if cutting():
		var b := band()
		out.append(["mine_band", Rect2((b.position - Vector2(12, 10)) * k, (b.size + Vector2(24, 20)) * k)])
		var z := slider()
		out.append(["mine_power", Rect2(Vector2(z.x - 31, z.y - z.z - 19) * k, Vector2(62, z.z + 38) * k)])
		out.append(["mine_stick", Rect2((rest() - Vector2(62, 62)) * k, Vector2(124, 124) * k)])
	out.append(["mine_done", Rect2(done_rect().position * k, done_rect().size * k)])
	return out


# ------------------------------------------------------------------ fingers (V3Hud hands them over while he cuts)
func down(i: int, at: Vector2) -> void:
	var p := at / _k()
	if done_rect().grow(5.0).has_point(p):
		_done_i = i
		return
	if mine.d.has("wreck"):
		_tap_i = i
		mine.tap(p)
		return
	var z := slider()
	if p.x > mine.screen().x * 0.56:
		if _power_i == -999:
			_power_i = i
			# near the knob it is taken as it is; on the track it comes to the finger; anywhere else on this side it is moved from afar
			if absf(p.x - z.x) < 38.0 and absf(p.y - (z.y - mine.power * z.z)) > 34.0 and p.y > z.y - z.z - 30.0 and p.y < z.y + 30.0:
				mine.power = clampf((z.y - p.y) / z.z, 0.0, 1.0)
			_p0 = p.y
			_v0 = mine.power
		return
	if _stick_i == -999:
		_stick_i = i
		_o = p


func move(i: int, at: Vector2) -> void:
	var p := at / _k()
	if i == _power_i:
		mine.power = clampf(_v0 + (_p0 - p.y) / slider().z, 0.0, 1.0)
	elif i == _stick_i:
		var v := p - _o
		if v.length() > V3Mine.JR:
			_o += v * (1.0 - V3Mine.JR / v.length())       # the base comes along
			v = p - _o
		mine.stick = v / V3Mine.JR


func up(i: int, at: Vector2) -> void:
	if i == _power_i:
		_power_i = -999
	elif i == _stick_i:
		_stick_i = -999
		mine.stick = Vector2.ZERO
	elif i == _done_i:
		_done_i = -999
		if done_rect().grow(14.0).has_point(at / _k()):
			mine.finish()
	elif i == _tap_i:
		_tap_i = -999


func let_go() -> void:
	_stick_i = -999
	_power_i = -999
	_done_i = -999
	_tap_i = -999
	mine.stick = Vector2.ZERO


# ------------------------------------------------------------------ drawing
func _round(c, r: Rect2, col: Color, rad: float, line := Color(0, 0, 0, 0), lw := 0.0) -> void:
	c.draw_style_box(V3Style.box(col, line, rad, maxf(lw, 1.0)), Rect2(r.position * _k(), r.size * _k()))


func _bar(c, x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(Vector2(x, y) * _k(), Vector2(w, h) * _k()), col)


func _ring(c, p: Vector2, r: float, col: Color, w: float) -> void:
	c.draw_arc(p * _k(), r * _k(), 0.0, TAU, 28, col, w * _k())


func _disc(c, p: Vector2, r: float, col: Color) -> void:
	c.draw_circle(p * _k(), r * _k(), col)


func _words(c, x: float, y: float, s: String, size: float, col: Color, w := 300.0) -> void:
	var at := Vector2(x - w * 0.5, y) * _k()
	var tw: float = V3Style.text_size(s, size, 600).x / _k() + 24.0
	_round(c, Rect2(x - tw * 0.5, y - size - 5.0, tw, size + 15.0), Color(INK, 0.78 * col.a), 8.0)
	V3Style.text(c, at, s, size, col, HORIZONTAL_ALIGNMENT_CENTER, w * _k(), 600)


func draw(c, delta: float) -> void:
	_t += delta
	var s: Vector2 = mine.screen()
	if mine.phase != "stow":
		var r := done_rect()
		_round(c, r, Color(INK, 0.9 if _done_i == -999 else 1.0), 8.0, EDGE, 1.0)
		V3Style.caps(c, Vector2(r.position.x, r.position.y + 28.0) * _k(), "Done", 13, PALE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * _k(), 600)
	if mine.d.has("wreck"):
		_salvage(c)
		_say(c, s, _edges().x + 92.0)
		return
	if not cutting():
		_gs = -1.0
		return
	if mine.over <= 0.0:
		_stick(c)
		_slider(c)
	elif int(mine.d["left"]) <= 0 and mine.fx.boom_at == mine.play.ore.pos3(mine.d):
		_say(c, s, band().end.y + 10.0)          # it blew up: nothing left to measure
		return
	_band(c)


func _say(c, s: Vector2, y: float) -> void:
	if mine.msg_t > 0.0:
		_words(c, s.x * 0.5, y, mine.msg, 15, Color(PALE, minf(1.0, mine.msg_t * 3.0)), s.x - 30.0)
		return
	var tip := ""
	if mine.d.has("wreck"):
		tip = "Tap a joint when its spark is out." if _told < 7.0 else ""
	elif float(mine.d["st"]) > 0.7:
		tip = "It is about to blow!"
	elif _told < 9.0:
		tip = "Steer the cut. Keep the power in the gold."
	if tip != "":
		_told += mine.get_process_delta_time()
		_words(c, s.x * 0.5, y, tip, 14, RED if tip.begins_with("It is") else PALE, s.x - 30.0)


## the band: how strong the beam is, and where it should be
func _band(c) -> void:
	var m = mine
	var b := band()
	var h: float = m.half()
	_gs = h if _gs < 0.0 else lerpf(_gs, h, 0.2)
	var x := b.position.x
	var y := b.position.y
	var l := b.size.x
	var bad: bool = m.wrong()
	var live: bool = m.sweet > 0.0 and m.moving > 0.0
	_round(c, Rect2(x - 12, y - 10, l + 24, 40), Color(INK, 0.86), 10.0)
	_bar(c, x, y, l, 20, Color("b83228") if bad else Color("5a2c28"))
	var a: float = x + (m.spot - _gs) * l
	var w := _gs * 2.0 * l
	_bar(c, a, y, w, 20, Color("ff7a3a") if m.good_rock() < 0.4 else GOLD)
	_bar(c, a + w * 0.27, y, w * 0.46, 20, HOT)
	if bad:
		var f := Color(1, 1, 1, 0.55 + 0.35 * sin(_t * 26.0))
		_bar(c, a - 3, y - 4, 4, 28, f)
		_bar(c, a + w - 1, y - 4, 4, 28, f)
	var n: float = x + m.power * l
	_bar(c, n - 5, y - 8, 10, 36, INK)
	_bar(c, n - 3, y - 6, 6, 32, Color.WHITE if live else RED if bad else PALE)
	# what this piece will be worth: ten lumps for the rover, one that fills up by hand
	var col: Color = V3Ore.COL[m.d["ore"]]
	var mid := x + l * 0.5
	if m.by_rover:
		for i in 10:
			_lump(c, Vector2(mid - 108 + i * 24, y + 47), 9.0, clampf(m.got * 10.0 - i, 0.0, 1.0), col)
	else:
		_lump(c, Vector2(mid, y + 50), 14.0, clampf(m.got / V3Mine.CLEAN, 0.0, 1.0), col)
	_say(c, m.screen(), y + 90.0)


func _lump(c, p: Vector2, r: float, k: float, col: Color) -> void:
	_disc(c, p, r, Color(INK, 0.55))
	if k <= 0.0:
		return
	var pts := PackedVector2Array()
	for e in [[-0.75, 0.35], [-0.55, -0.45], [0.05, -0.8], [0.65, -0.4], [0.8, 0.3], [0.2, 0.7], [-0.4, 0.68]]:
		pts.append((p + Vector2(e[0], e[1]) * r) * _k())
	if k < 0.999:                                          # it fills from below
		var y := (p.y + r * (0.7 - 1.5 * k)) * _k()
		var low := PackedVector2Array([Vector2(p.x - r, 0) * _k(), Vector2(p.x + r, 0) * _k(), Vector2(p.x + r, 0) * _k(), Vector2(p.x - r, 0) * _k()])
		low[0].y = y
		low[1].y = y
		low[2].y = (p.y + r) * _k()
		low[3].y = (p.y + r) * _k()
		for q in Geometry2D.intersect_polygons(pts, low):
			c.draw_colored_polygon(q, col)
		return
	c.draw_colored_polygon(pts, col)
	c.draw_colored_polygon(PackedVector2Array([(p + Vector2(-0.5, -0.4) * r) * _k(), (p + Vector2(0.05, -0.75) * r) * _k(), (p + Vector2(0.1, -0.1) * r) * _k()]), col.lightened(0.45))


func _slider(c) -> void:
	var m = mine
	var z := slider()
	var h: float = m.half()
	var live: bool = m.sweet > 0.0 and m.moving > 0.0
	_round(c, Rect2(z.x - 19, z.y - z.z - 19, 38, z.z + 38), Color(INK, 0.82), 19.0, EDGE, 1.0)
	_bar(c, z.x - 7, z.y - z.z, 14, z.z, Color("7a3129"))
	var lo := clampf(m.spot - h, 0.0, 1.0)
	var hi := clampf(m.spot + h, 0.0, 1.0)
	_bar(c, z.x - 7, z.y - hi * z.z, 14, (hi - lo) * z.z, GOLD)
	var y: float = z.y - m.power * z.z
	_round(c, Rect2(z.x - 31, y - 15, 62, 30), HOT if live else PALE, 9.0, INK, 2.0)
	for k in [-5, 0, 5]:
		_bar(c, z.x - 11, y + k - 1, 22, 2, INK)


func _stick(c) -> void:
	var m = mine
	var held := _stick_i != -999
	var col := RED if m.off_line and (m.moving > 0.0 or m.sliding) else Color("ffd27a") if m.moving > 0.0 and m.sweet > 0.0 else PALE
	var o := _o if held else rest()
	var a := 1.0 if held else 0.75
	_disc(c, o, V3Mine.JR + 6.0, Color(INK, 0.72 * a))
	_ring(c, o, V3Mine.JR + 6.0, Color(EDGE, a), 2.0)
	var kn: Vector2 = o + (m.stick as Vector2).limit_length(1.0) * V3Mine.JR
	_disc(c, kn, 27.5, Color(INK, a))
	_disc(c, kn, 25.0, Color(col, a))
	if m.wait > 0.0:
		return
	# where the beam is, and where the seam ends
	var p: Vector2 = m.S(m.cur)
	if m.moving <= 0.0:
		var k := fposmod(_t * 1.1, 1.0)
		_ring(c, p, 10.0 + k * 18.0, Color(1, 1, 1, 1.0 - k), 3.0)
	_ring(c, p, 10.0, Color(INK, 0.69), 6.0)
	_ring(c, p, 10.0, col, 3.0)
	if m.at_i < 54:
		var e: Vector2 = m.S(m.seam[m.N])
		_ring(c, e, 9.0, INK, 5.0)
		_ring(c, e, 9.0, Color.WHITE, 2.0)


func _salvage(c) -> void:
	for j in mine.joints:
		var p: Vector2 = mine.S(j["uv"])
		if int(j["ok"]) != 0:
			_bar(c, p.x - 9, p.y - 3, 18, 6, INK)
			continue
		var hot: bool = mine.live(j)
		_disc(c, p, 22.0, Color(INK, 0.7))
		_ring(c, p, 22.0, Color("9fdcff") if hot else GOLD, 3.0)
		if hot:
			var q := PackedVector2Array()
			for n in 7:
				q.append((p + Vector2(-14 + n * 4.7, randf_range(-9, 9))) * _k())
			c.draw_polyline(q, Color("dff4ff"), 2.5 * _k())
		else:
			_disc(c, p, 6.0 + 4.0 * sin(_t * 9.0), GOLD)
