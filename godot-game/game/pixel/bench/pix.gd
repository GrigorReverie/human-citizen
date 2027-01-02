class_name Pix
extends RefCounted
## Small pixel pictures drawn in whole art pixels, light from the upper left: bevelled steel plates with grain, grime and
## rust, bolts, pipes, cables, gauges, lamps, and the ship's spare parts. Made for what he sees when he opens a machine
## (ShipJob), free for anything drawn close up. `ci` is the canvas item that is drawing; it lives in a small viewport
## (ShipBenchView), so its pixels are the art's pixels.

var ci: CanvasItem
var _plates := {}                     # the plates on show, each painted once
static var _masks := {}


static func tint(c: Color, k: float) -> Color:
	return Color(c.r * (1.0 + k), c.g * (1.0 + k), c.b * (1.0 + k), c.a) if k < 0.0 else Color(lerpf(c.r, 1.0, k), lerpf(c.g, 1.0, k), lerpf(c.b, 1.0, k), c.a)


static func fade(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


static func turn(a: float) -> float:
	return wrapf(a, -PI, PI)


func box(x: float, y: float, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


static func _mask(r: int, hole: int) -> Texture2D:
	var k := r * 1000 + hole + 1
	if not _masks.has(k):
		var n := r * 2 + 1
		var im := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := (x - r) * (x - r) + (y - r) * (y - r)
				if d <= r * r + r * 0.6 and (hole < 0 or d > hole * hole + hole * 0.6):
					im.set_pixel(x, y, Color.WHITE)
		_masks[k] = ImageTexture.create_from_image(im)
	return _masks[k]


func disc(x: float, y: float, r: float, c: Color) -> void:
	var q := maxi(0, int(roundf(r)))
	ci.draw_texture(_mask(q, -1), Vector2(roundf(x) - q, roundf(y) - q), c)


func ring(x: float, y: float, r: float, t: float, c: Color) -> void:
	var q := maxi(1, int(roundf(r)))
	ci.draw_texture(_mask(q, maxi(0, q - maxi(1, int(roundf(t))))), Vector2(roundf(x) - q, roundf(y) - q), c)


func line(x0: float, y0: float, x1: float, y1: float, c: Color, w := 1.0) -> void:
	if w <= 1.0:
		ci.draw_line(Vector2(roundf(x0) + 0.5, roundf(y0) + 0.5), Vector2(roundf(x1) + 0.5, roundf(y1) + 0.5), c, -1.0)
	else:
		ci.draw_line(Vector2(x0 + 0.5, y0 + 0.5), Vector2(x1 + 0.5, y1 + 0.5), c, w)


func arc(x: float, y: float, r: float, a0: float, a1: float, c: Color, w := 2.0) -> void:
	ci.draw_arc(Vector2(x + 0.5, y + 0.5), r, a0, a1, maxi(4, int(absf(a1 - a0) * 7.0)), c, w)


func poly(p: PackedVector2Array, c: Color) -> void:
	ci.draw_colored_polygon(p, c)


## a steel plate; wear 0..1 = rust and chips, seed = which one
func plate(x: float, y: float, w: float, h: float, c: Color, wear := 0.0, seed := 1, sunk := false) -> void:
	var k := "%d.%d.%s.%d.%d.%s" % [int(w), int(h), c.to_html(), int(wear * 12.0), seed, sunk]
	if not _plates.has(k):
		if _plates.size() > 90:
			_plates.clear()
		_plates[k] = _paint(int(w), int(h), c, wear, seed, sunk)
	ci.draw_texture(_plates[k], Vector2(roundf(x), roundf(y)))


static func _paint(w: int, h: int, c: Color, wear: float, seed: int, sunk: bool) -> Texture2D:
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	im.fill(c)
	var r := RandomNumberGenerator.new()
	r.seed = seed * 977 + w * 13 + h * 7
	for i in int(w * h / 26.0):
		im.fill_rect(Rect2i(int(r.randf() * w), int(r.randf() * h), 2 if r.randf() < 0.3 else 1, 1), tint(c, -0.07 if r.randf() < 0.5 else 0.05))
	for j in range(int(h * 0.6), h):
		if r.randf() < (float(j) / h - 0.6) * 1.3:
			im.fill_rect(Rect2i(int(r.randf() * w * 0.8), j, 3 + int(r.randf() * w * 0.2), 1), tint(c, -0.08))
	for i in int(wear * w * h / 34.0):
		var px := int(r.randf() * w)
		if r.randf() < 0.6:
			px = int(r.randf() * 5.0) if r.randf() < 0.5 else w - 1 - int(r.randf() * 5.0)
		var py := int(r.randf() * h)
		im.fill_rect(Rect2i(px, py, 1 + int(r.randf() * 2.0), 1), Color("7a4a30") if r.randf() < 0.5 else Color("54382c"))
		if r.randf() < 0.25:
			im.fill_rect(Rect2i(px, py + 1, 1, 2 + int(r.randf() * 5.0)), Color("6b4430"))
	var hi := tint(c, -0.38 if sunk else 0.22)
	var lo := tint(c, 0.22 if sunk else -0.38)
	im.fill_rect(Rect2i(0, 0, w, 1), hi)
	im.fill_rect(Rect2i(0, 0, 1, h), hi)
	im.fill_rect(Rect2i(0, h - 1, w, 1), lo)
	im.fill_rect(Rect2i(w - 1, 0, 1, h), lo)
	return ImageTexture.create_from_image(im)


func bolt(x: float, y: float, a := 0.6, c := Color("8d949a")) -> void:
	disc(x + 1, y + 1, 3, Color("22272b"))
	disc(x, y, 3, c)
	disc(x - 1, y - 1, 1, tint(c, 0.35))
	var u := cos(a) * 2.0
	var v := sin(a) * 2.0
	line(x - u, y - v, x + u, y + v, Color("2c3136"))


func pipe(x0: float, y0: float, x1: float, y1: float, w: int, c: Color) -> void:
	var n := w >> 1
	# five bands of light, not one line per pixel
	var at := 0
	for e in [[0.2, -0.1], [0.42, 0.3], [0.7, 0.0], [1.01, -0.35]]:
		var to := at
		while to < w and float(to) / (w - 1) < e[0]:
			to += 1
		if to > at:
			if x0 == x1:
				box(x0 - n + at, minf(y0, y1), to - at, absf(y1 - y0) + 1, tint(c, e[1]))
			else:
				box(minf(x0, x1), y0 - n + at, absf(x1 - x0) + 1, to - at, tint(c, e[1]))
		at = to


## a band round a pipe that stands up or lies
func collar(x: float, y: float, w: int, upright: bool, c := Color("8a9096")) -> void:
	if upright:
		pipe(x, y - 2, x, y + 2, w, c)
	else:
		pipe(x - 2, y, x + 2, y, w, c)


func cable(x0: float, y0: float, x1: float, y1: float, s: float, c: Color) -> void:
	var p := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		p.append(Vector2(lerpf(x0, x1, t) + 0.5, lerpf(y0, y1, t) + sin(t * PI) * s + 0.5))
	var q := p.duplicate()
	for i in q.size():
		q[i].y += 1.0
	ci.draw_polyline(q, tint(c, -0.5), 3.0)
	ci.draw_polyline(p, c, 2.0)


func lamp(x: float, y: float, c: Color, on: bool) -> void:
	if on:
		disc(x, y, 6, fade(c, 0.22))
	disc(x, y, 2, c if on else Color("2a2f34"))
	if on:
		box(x - 1, y - 1, 1, 1, Color.WHITE)


func glow(x: float, y: float, r: float, c: Color, a: float) -> void:
	for i in [3, 2, 1]:
		disc(x, y, r * i / 3.0, fade(c, a / i))


func dial(x: float, y: float, r: float, v: float, lo := -1.0, hi := -1.0) -> void:
	disc(x + 1, y + 2, r + 2, Color("14171a"))
	disc(x, y, r + 2, Color("767d83"))
	ring(x, y, r + 2, 1, Color("a5abb0"))
	disc(x, y, r, Color("e4dfd2"))
	arc(x, y, r - 3, PI * 0.8, PI * 2.2, Color("b9b3a4"), 2)
	if hi >= 0.0:
		arc(x, y, r - 3, PI * (0.8 + 1.4 * lo), PI * (0.8 + 1.4 * hi), Color("3b9a8f"), 3)
	var a := PI * (0.8 + 1.4 * clampf(v, 0.0, 1.0))
	line(x, y, x + cos(a) * (r - 3), y + sin(a) * (r - 3), Color("b8332b"), 2)
	disc(x, y, 2, Color("2b2f33"))


## the shiny things a finger takes hold of
func grip(x: float, y: float, w: float, h: float, c := Color("f4ac3c")) -> void:
	box(x - w / 2 + 1, y - h / 2 + 2, w, h, Color("101316"))
	plate(x - w / 2, y - h / 2, w, h, c, 0.0, 4)


func rail(x: float, y: float, h: float) -> void:
	box(x - 3, y, 7, h, Color("111417"))
	box(x - 1, y, 3, h, Color("2c3237"))
	for i in int(h / 8.0) + 1:
		box(x + 6, y + i * 8, 3, 1, Color("5c636b"))


# ------------------------------------------------------------------ the spare parts (Items ids), about 30 by 30 round their middle; old = tired
func part(id: String, x: float, y: float, old := false) -> void:
	match id:
		"coil":
			var c := Color("6e4632") if old else Color("d0793c")
			box(x - 4, y - 14, 9, 29, Color("3a4046"))
			box(x - 3, y - 14, 2, 29, Color("5a6168"))
			for i in range(-9, 10, 3):
				box(x - 10, y + i, 21, 2, c)
				box(x - 10, y + i, 6, 1, tint(c, 0.35))
				box(x + 6, y + i, 5, 2, tint(c, -0.3))
			plate(x - 9, y - 14, 19, 4, Color("9aa1a7"))
			plate(x - 9, y + 11, 19, 4, Color("9aa1a7"))
			if old:
				box(x - 6, y - 4, 9, 6, Color("2a1d18"))
				box(x - 2, y - 7, 3, 3, Color("1a1412"))
		"fuse":
			plate(x - 11, y - 13, 23, 27, Color("4a5258"))
			for i in 3:
				var px := x - 7 + i * 7
				var dead := old and i == 1
				box(px - 2, y - 10, 5, 21, Color("2b2422") if dead else Color("d9c27a"))
				box(px - 2, y - 10, 2, 21, Color("3a2f2b") if dead else Color("f2e3a8"))
				box(px - 2, y - 10, 5, 3, Color("a9afb4"))
				box(px - 2, y + 8, 5, 3, Color("a9afb4"))
		"filter":
			plate(x - 13, y - 13, 27, 27, Color("7c848a"))
			for i in 7:
				box(x - 10 + i * 3, y - 10, 2, 21, (Color("4d4436") if i % 2 else Color("5e5342")) if old else (Color("dfe3de") if i % 2 else Color("f5f6f1")))
			if old:
				for i in 22:
					box(x - 9 + i * 17 % 19, y - 9 + i * 29 % 19, 2, 1, Color("2f2a22"))
		"coolant":
			var c := Color("5d6f74") if old else Color("3aa6c4")
			box(x - 4, y - 15, 9, 4, Color("8d949a"))
			pipe(x, y - 11, x, y + 13, 19, c)
			box(x - 9, y - 3, 19, 9, Color("9c9384") if old else Color("eee9dc"))
			box(x - 5, y, 11, 2, c)
			if old:
				box(x + 3, y + 6, 4, 8, Color("40332a"))
				box(x - 9, y + 12, 19, 2, Color("40332a"))
		"clamp":
			var c := Color("7d5540") if old else Color("a7aeb4")
			ring(x, y, 12, 5, tint(c, -0.3))
			ring(x - 1, y - 1, 11, 3, c)
			box(x + 6, y - 4, 10, 9, tint(c, -0.15))
			box(x + 6, y - 4, 10, 2, tint(c, 0.3))
			bolt(x + 11, y + 1, 0.5, tint(c, 0.1))
			if old:
				line(x - 12, y - 3, x - 7, y + 2, Color("2b1b14"))
				line(x - 7, y + 2, x - 9, y + 7, Color("2b1b14"))
		"seal":
			var c := Color("4a3a30") if old else Color("34383c")
			ring(x, y, 13, 5, tint(c, -0.35))
			ring(x, y - 1, 13, 4, c)
			ring(x, y - 1, 12, 1, tint(c, 0.3))
			if old:
				line(x + 7, y - 11, x + 11, y - 5, Color("8f7a55"))
				line(x - 12, y + 2, x - 8, y + 6, Color("15100d"))
		"battery":
			plate(x - 11, y - 13, 23, 28, Color("4b443d") if old else Color("3f5f8c"))
			box(x - 11, y - 13, 23, 7, Color("3a342f") if old else Color("2b4468"))
			box(x - 7, y - 17, 5, 5, Color("b0b6bb"))
			box(x + 3, y - 17, 5, 5, Color("c6803c"))
			box(x - 7, y - 2, 15, 8, Color("6e6455") if old else Color("dfe3e6"))
			box(x - 5, y + 1, 4 if old else 11, 2, Color("b8332b") if old else Color("3b9a8f"))
			if old:
				disc(x + 5, y - 15, 3, Color("7fb5a0"))
				disc(x + 8, y - 13, 2, Color("a9d0bf"))
		"patch":
			if old:
				return
			plate(x - 27, y - 19, 55, 39, Color("a9a796"))
			for e in [[-23, -15], [0, -15], [23, -15], [-23, 15], [0, 15], [23, 15]]:
				bolt(x + e[0], y + e[1])


## the place a part sits in
func slot(x: float, y: float, id: String, old: bool, out := false) -> void:
	plate(x - 19, y - 21, 39, 43, Color("59616a"), 0.0, 9)
	plate(x - 16, y - 18, 33, 37, Color("1b1f23"), 0.0, 3, true)
	if not out:
		part(id, x, y, old)
	for e in [[-17, -19], [17, -19], [-17, 19], [17, 19]]:
		box(x + e[0], y + e[1], 2, 2, Color("2a2f34"))
