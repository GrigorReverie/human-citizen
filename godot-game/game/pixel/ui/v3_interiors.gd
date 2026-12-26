class_name V3Interiors
extends RefCounted
## KIT look A, "inside the thing" (Grigor 12-22 06:23Z: "If it is a cargo box, the visual ui of its inventory should
## look like a box interior. And so on"; picked A 06:52Z). Each store's panel is drawn as its own inside: wood planks
## with steel corner brackets for the supply crates, deck plates for the hold, a ribbed steel bin for the rover's box,
## painted sheet steel with vents for the locker, canvas for his pack. Textures are made once in code as small
## tileable pixel pictures already at screen scale (every art pixel = PX game px, nearest), so nothing is loaded.

const W := 48                        # art pixels per tile, both ways (all tiles repeat cleanly at this size)

static var _cache := {}
static var _px := 3


## which inside a store is drawn as
static func look_of(key: String) -> String:
	match key:
		"pack", "odile":
			return "canvas"
		"brask_hold":
			return "deck"
		"brask_locker":
			return "locker"
		"rover_box":
			return "ribbed"
		"brask_supplies":
			return "crate"
	return "crate"


## stencilled word on the panel (painted on the inside wall)
static func stencil_of(key: String, title: String) -> String:
	match key:
		"brask_supplies":
			return "BRASK · SUPPLIES"
		"brask_hold":
			return "CARGO HOLD"
		"brask_locker":
			return "CREW LOCKER"
		"rover_box":
			return "BURRO · STOWAGE"
		"odile":
			return "O. MARR · CARGO"
	return title.to_upper()


static func clear() -> void:
	_cache.clear()


static func tex(look: String, px: int) -> ImageTexture:
	var k := "%s:%d" % [look, px]
	if _cache.has(k):
		return _cache[k]
	_px = maxi(1, px)
	var img: Image
	match look:
		"canvas":
			img = _canvas()
		"deck":
			img = _deck()
		"ribbed":
			img = _ribbed()
		"locker":
			img = _locker()
		_:
			img = _wood()
	img.resize(W * _px, W * _px, Image.INTERPOLATE_NEAREST)
	var t := ImageTexture.create_from_image(img)
	_cache[k] = t
	return t


# ------------------------------------------------------------------ small helpers
static func _h(x: int, y: int, s: int) -> float:
	# a cheap hash 0..1, wraps on the tile so every pattern repeats cleanly
	var n := (posmod(x, W) * 374761393 + posmod(y, W) * 668265263 + s * 2147483647) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n % 10007) / 10007.0


static func _img() -> Image:
	return Image.create(W, W, false, Image.FORMAT_RGBA8)


static func _shade(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1), 1.0)


# ------------------------------------------------------------------ the five insides
## supply crate: horizontal planks (8 px), each its own tone, grain streaks running along, dark gaps, a knot or two
static func _wood() -> Image:
	var im := _img()
	var base := Color(0.43, 0.30, 0.19)
	for y in W:
		var plank := y / 8
		var tone := 0.86 + _h(plank, 0, 11) * 0.24
		var off := int(_h(plank, 1, 12) * W)
		for x in W:
			var g := _h(x / 6 + off, y, 13) * 0.10 + sin(float(x + off) * TAU / W * 2.0 + float(y % 8) * 0.9) * 0.05
			var k := tone + g - 0.05
			if y % 8 == 0:
				k = 0.42                                  # the gap between planks
			elif y % 8 == 1:
				k = tone * 1.12                            # lit top edge of a plank
			elif y % 8 == 7:
				k = tone * 0.80
			im.set_pixel(x, y, _shade(base, k))
		# a knot now and then
		if _h(plank, 2, 14) > 0.55 and y % 8 == 4:
			var kx := int(_h(plank, 3, 15) * (W - 6)) + 3
			for dx in range(-2, 3):
				for dy in range(-1, 2):
					if absi(dx) + absi(dy) <= 2:
						im.set_pixel(posmod(kx + dx, W), y + dy, _shade(base, 0.58 + 0.08 * absi(dx)))
	return im


## pack: woven canvas (khaki-olive), a two-by-two weave and some wear
static func _canvas() -> Image:
	var im := _img()
	var base := Color(0.40, 0.38, 0.27)
	for y in W:
		for x in W:
			var weave := 1.06 if ((x / 2 + y / 2) % 2 == 0) else 0.92
			if x % 2 == 1 and y % 2 == 1:
				weave *= 0.94
			var k := weave + (_h(x, y, 21) - 0.5) * 0.08 + (_h(x / 8, y / 8, 22) - 0.5) * 0.10
			im.set_pixel(x, y, _shade(base, k))
	return im


## Brask hold: steel deck plates (24 px), raised tread diamonds, seams, a rivet at every corner
static func _deck() -> Image:
	var im := _img()
	var base := Color(0.29, 0.31, 0.33)
	for y in W:
		for x in W:
			var px := x % 24
			var py := y % 24
			var plate := (x / 24) + (y / 24) * 2
			var k := 0.95 + _h(plate, 0, 31) * 0.10 + (_h(x, y, 32) - 0.5) * 0.05
			# tread: little diagonal bars, alternate rows lean the other way
			var tx := px % 6
			var ty := py % 6
			var lean := ((px / 6 + py / 6) % 2 == 0)
			if (lean and tx == ty) or (not lean and tx == 5 - ty):
				if tx > 0 and tx < 5:
					k = 1.25
			elif (lean and tx == ty + 1) or (not lean and tx == 4 - ty):
				if tx > 0 and tx < 5:
					k = 0.80
			if px == 0 or py == 0:
				k = 0.55                                 # seam
			elif px == 1 or py == 1:
				k = 1.18                                 # lit plate edge
			elif px == 23 or py == 23:
				k = 0.78
			if (px == 3 or px == 20) and (py == 3 or py == 20):
				k = 1.45                                 # rivet head
			elif (px == 4 or px == 21) and (py == 4 or py == 21):
				k = 0.65
			im.set_pixel(x, y, _shade(base, k))
	return im


## rover box: ribbed steel bin, painted olive grey, ribs 8 px, scuffs where things slid
static func _ribbed() -> Image:
	var im := _img()
	var base := Color(0.33, 0.35, 0.29)
	for y in W:
		for x in W:
			var rx := x % 8
			var k: float = [0.70, 1.22, 1.12, 1.02, 0.96, 0.92, 0.86, 0.78][rx]
			k += (_h(x, y / 3, 41) - 0.5) * 0.05
			if _h(x / 2, y, 42) > 0.985:
				k = 1.35                                 # bare metal scuff
			im.set_pixel(x, y, _shade(base, k))
	return im


## locker: painted blue-grey sheet steel, a fold every 24 px, fine speckle
static func _locker() -> Image:
	var im := _img()
	var base := Color(0.27, 0.32, 0.37)
	for y in W:
		for x in W:
			var px := x % 24
			var k := 1.0 + (_h(x, y, 51) - 0.5) * 0.06 + (_h(x / 6, y / 6, 52) - 0.5) * 0.05
			if px == 0:
				k = 0.62
			elif px == 1:
				k = 1.16
			im.set_pixel(x, y, _shade(base, k))
	return im


# ------------------------------------------------------------------ the panel: the inside + its frame
## draws the inside filling r, then what holds it together (plank frame and steel corners for a crate, a sill and
## rivets for steel, stitched hem and a strap for the pack) and the stencilled name. Returns the inner rect.
static func panel(c: CanvasItem, r: Rect2, key: String, title: String, px: int) -> Rect2:
	var look := look_of(key)
	var t := tex(look, px)
	c.draw_texture_rect(t, r, true)
	var p := float(px)
	var dark := Color(0.05, 0.04, 0.03, 0.55)
	# a soft inner shadow: deeper at the top (the lid/rim casts it), lighter at the sides
	for i in 4:
		var a := 0.20 - i * 0.045
		c.draw_rect(Rect2(r.position + Vector2(0, i * p * 2), Vector2(r.size.x, p * 2)), Color(0, 0, 0, a))
		c.draw_rect(Rect2(r.position + Vector2(i * p * 2, 0), Vector2(p * 2, r.size.y)), Color(0, 0, 0, a * 0.6))
		c.draw_rect(Rect2(Vector2(r.end.x - (i + 1) * p * 2, r.position.y), Vector2(p * 2, r.size.y)), Color(0, 0, 0, a * 0.6))
	match look:
		"crate":
			var fr := Color(0.30, 0.20, 0.12)
			var w := p * 4
			for e in [Rect2(r.position, Vector2(r.size.x, w)), Rect2(Vector2(r.position.x, r.end.y - w), Vector2(r.size.x, w)),
					Rect2(r.position, Vector2(w, r.size.y)), Rect2(Vector2(r.end.x - w, r.position.y), Vector2(w, r.size.y))]:
				c.draw_rect(e, fr)
				c.draw_rect(Rect2(e.position, Vector2(e.size.x, p)), _shade(fr, 1.35))
			# steel corner brackets with bolts
			var steel := Color(0.46, 0.47, 0.46)
			var L := p * 11
			for k in 4:
				var cx := r.position.x if k % 2 == 0 else r.end.x
				var cy := r.position.y if k < 2 else r.end.y
				var sx := 1.0 if k % 2 == 0 else -1.0
				var sy := 1.0 if k < 2 else -1.0
				var h1 := Rect2(Vector2(cx, cy), Vector2(L * sx, w * sy)).abs()
				var h2 := Rect2(Vector2(cx, cy), Vector2(w * sx, L * sy)).abs()
				c.draw_rect(h1, steel)
				c.draw_rect(h2, steel)
				c.draw_rect(Rect2(h1.position, Vector2(h1.size.x, p)), _shade(steel, 1.3))
				for b in [Vector2(cx + sx * p * 7.5, cy + sy * w * 0.5), Vector2(cx + sx * w * 0.5, cy + sy * p * 7.5)]:
					c.draw_rect(Rect2(b - Vector2(p, p), Vector2(p * 2, p * 2)), _shade(steel, 0.55))
					c.draw_rect(Rect2(b - Vector2(p, p), Vector2(p, p)), _shade(steel, 1.5))
		"deck", "ribbed", "locker":
			var rim := Color(0.20, 0.22, 0.23) if look != "ribbed" else Color(0.24, 0.26, 0.21)
			var w2 := p * 3
			for e in [Rect2(r.position, Vector2(r.size.x, w2)), Rect2(Vector2(r.position.x, r.end.y - w2), Vector2(r.size.x, w2)),
					Rect2(r.position, Vector2(w2, r.size.y)), Rect2(Vector2(r.end.x - w2, r.position.y), Vector2(w2, r.size.y))]:
				c.draw_rect(e, rim)
			c.draw_rect(Rect2(r.position + Vector2(0, w2), Vector2(r.size.x, p)), _shade(rim, 1.6))
			var step := p * 16
			var x := r.position.x + p * 6
			while x < r.end.x - p * 4:
				for yy in [r.position.y + w2 * 0.5, r.end.y - w2 * 0.5]:
					c.draw_rect(Rect2(Vector2(x, yy) - Vector2(p, p) * 0.5, Vector2(p, p)), _shade(rim, 2.0))
				x += step
			if look == "locker":
				# vent slots across the top, a hinge down the left
				var vx := r.position.x + r.size.x * 0.5 - p * 30
				for k in 8:
					var vr := Rect2(Vector2(vx + k * p * 8, r.position.y + p * 6), Vector2(p * 5, p * 2))
					c.draw_rect(vr, Color(0.06, 0.07, 0.08))
					c.draw_rect(Rect2(vr.position + Vector2(0, vr.size.y), Vector2(vr.size.x, p)), _shade(Color(0.27, 0.32, 0.37), 1.25))
				for k in 3:
					var hy := r.position.y + r.size.y * (0.2 + 0.3 * k)
					c.draw_rect(Rect2(Vector2(r.position.x + w2, hy), Vector2(p * 2, p * 7)), Color(0.42, 0.44, 0.45))
		"canvas":
			# stitched hem (dashes) and a webbing strap across the top
			var hem := Color(0.62, 0.58, 0.42, 0.85)
			var inset := p * 3
			var d := p * 3
			var x2 := r.position.x + inset
			while x2 < r.end.x - inset:
				c.draw_rect(Rect2(Vector2(x2, r.position.y + inset), Vector2(p * 2, p)), hem)
				c.draw_rect(Rect2(Vector2(x2, r.end.y - inset - p), Vector2(p * 2, p)), hem)
				x2 += d
			var y2 := r.position.y + inset
			while y2 < r.end.y - inset:
				c.draw_rect(Rect2(Vector2(r.position.x + inset, y2), Vector2(p, p * 2)), hem)
				c.draw_rect(Rect2(Vector2(r.end.x - inset - p, y2), Vector2(p, p * 2)), hem)
				y2 += d
			c.draw_rect(Rect2(r.position, Vector2(r.size.x, p)), Color(0.22, 0.21, 0.15))
	# the stencilled name, painted on (faded, slightly worn)
	var word := stencil_of(key, title)
	var paint := Color(0.94, 0.88, 0.68, 0.62) if look != "canvas" else Color(0.15, 0.14, 0.09, 0.75)
	V3Style.caps(c, r.position + Vector2(p * 7, p * 12.5), word, 9, paint, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	return Rect2(r.position + Vector2(p * 6, p * 17), r.size - Vector2(p * 12, p * 22))


## the look of a free space inside: a shallow dark recess with a lit lower lip (it reads as a place to put a thing)
static func slot(c: CanvasItem, r: Rect2, px: int, lit := false) -> void:
	var p := float(px)
	c.draw_rect(r, Color(0, 0, 0, 0.30))
	c.draw_rect(Rect2(Vector2(r.position.x, r.end.y - p), Vector2(r.size.x, p)), Color(1, 1, 1, 0.10))
	c.draw_rect(Rect2(r.position, Vector2(r.size.x, p)), Color(0, 0, 0, 0.25))
	if lit:
		c.draw_rect(r, V3Style.a(V3Style.AMBER, 0.75), false, maxf(1.0, p * 0.7))
