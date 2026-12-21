class_name TownWear
extends RefCounted
## Grigor 12-21 NOTE (Halden at night): "the look of the city is good but it feels like it hasn't been walked or
## driven on. There should be tracks and foot paths". A fine wear picture over the town, made at start from the
## town's own plan: tyre ruts down both lanes of the road and out to the pad and the vehicle yard, and a packed foot
## path from every door to the road (wider at the step). The ground shader reads it: G = packed (paler, no wind
## ripples), R = pressed (darker ruts, boot-scuffed). 0.25 m texels, about 0.5 MB.

const M := 0.25                     # metres per texel


static func build(doors: Array, road_z: float, outpost: Rect2) -> Dictionary:
	var rect := outpost.grow(20.0)
	var w := int(rect.size.x / M)
	var h := int(rect.size.y / M)
	var img := Image.create(w, h, false, Image.FORMAT_RG8)
	var n := FastNoiseLite.new()
	n.seed = 77
	n.frequency = 0.05
	var rng := RandomNumberGenerator.new()
	rng.seed = 2209
	var ctx := {"img": img, "rect": rect, "w": w, "h": h}
	var x0 := 31.0
	var x1 := outpost.end.x + 14.0
	# the road: two lanes, a pair of ruts each (wheels 1.7 m apart), wandering a little, deeper where traffic bunches
	for lane in [-1.6, 1.6]:
		for wheel in [-0.85, 0.85]:
			var prev := Vector2.ZERO
			var x := x0
			while x <= x1:
				var zz: float = road_z + lane + wheel + n.get_noise_2d(x * 0.6, lane * 10.0) * 0.45
				var p := Vector2(x, zz)
				if x > x0:
					_line(ctx, prev, p, 0.22, 0, 0.55 + 0.3 * absf(n.get_noise_2d(x * 2.0, wheel * 20.0)))
					_line(ctx, prev, p, 0.55, 1, 0.55)
				prev = p
				x += 0.5
	# a turning loop of ruts on to the pad's east kerb and up to the vehicle yard (the garage's trucks)
	_curve(ctx, Vector2(31.0, road_z + 1.6), Vector2(24.0, road_z + 8.0), Vector2(22.0, road_z + 18.0), 0.22, 0, 0.5, 1.7)
	_curve(ctx, Vector2(outpost.end.x - 4.0, road_z - 1.6), Vector2(outpost.end.x + 6.0, road_z - 10.0), Vector2(outpost.end.x + 8.0, road_z - 26.0), 0.22, 0, 0.55, 1.7)
	# foot paths: every door to the road, curving towards the town's middle; a scuffed apron at the step
	var mid := outpost.get_center().x
	for d in doors:
		var a := Vector2(d.x, d.z)
		var to_road := road_z - a.y
		var b := Vector2(a.x + clampf((mid - a.x) * 0.12, -6.0, 6.0) + rng.randf_range(-2.0, 2.0), road_z - signf(to_road) * 2.8)
		var c := a.lerp(b, 0.5) + Vector2(rng.randf_range(-2.5, 2.5), 0.0)
		_curve(ctx, a, c, b, 0.65 + rng.randf_range(0.0, 0.25), 1, 0.8, 0.0)
		_curve(ctx, a, c, b, 0.35, 0, 0.18, 0.0)          # boots press the middle of it a little darker
		_disc(ctx, a + Vector2(0, 0.6), 1.6, 1, 0.85)
		_disc(ctx, a + Vector2(0, 0.6), 1.0, 0, 0.2)
	var tex := ImageTexture.create_from_image(img)
	return {"tex": tex, "rect": Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y)}


## a quadratic curve a -> c (via b); pair > 0 draws two parallel ruts that far apart instead of one line
static func _curve(ctx: Dictionary, a: Vector2, b: Vector2, c: Vector2, r: float, ch: int, v: float, pair: float) -> void:
	var prev := a
	var steps := maxi(int((a.distance_to(b) + b.distance_to(c)) / 0.4), 2)
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var p := a.lerp(b, t).lerp(b.lerp(c, t), t)
		if pair > 0.0:
			var d := (p - prev).normalized()
			var s := Vector2(-d.y, d.x) * pair * 0.5
			_line(ctx, prev + s, p + s, r, ch, v)
			_line(ctx, prev - s, p - s, r, ch, v)
			_line(ctx, prev, p, pair * 0.5 + r, 1, v * 0.8)
		else:
			_line(ctx, prev, p, r, ch, v)
		prev = p


static func _line(ctx: Dictionary, a: Vector2, b: Vector2, r: float, ch: int, v: float) -> void:
	var L := a.distance_to(b)
	var steps := maxi(int(L / (M * 0.7)), 1)
	for i in steps + 1:
		_disc(ctx, a.lerp(b, float(i) / steps), r, ch, v)


static func _disc(ctx: Dictionary, p: Vector2, r: float, ch: int, v: float) -> void:
	var img: Image = ctx["img"]
	var rect: Rect2 = ctx["rect"]
	var cx := (p.x - rect.position.x) / M
	var cy := (p.y - rect.position.y) / M
	var rr := r / M
	for j in range(int(floor(cy - rr)), int(ceil(cy + rr)) + 1):
		if j < 0 or j >= int(ctx["h"]):
			continue
		for i in range(int(floor(cx - rr)), int(ceil(cx + rr)) + 1):
			if i < 0 or i >= int(ctx["w"]):
				continue
			var d := Vector2(i + 0.5 - cx, j + 0.5 - cy).length() / maxf(rr, 0.01)
			if d > 1.0:
				continue
			var k := v * (1.0 - d * d * 0.6)
			var col := img.get_pixel(i, j)
			if ch == 0:
				col.r = maxf(col.r, k)
			else:
				col.g = maxf(col.g, k)
			img.set_pixel(i, j, col)
