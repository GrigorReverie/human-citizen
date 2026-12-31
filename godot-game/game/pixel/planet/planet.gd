class_name Planet
extends RefCounted
## The whole planet in play (12-31, Grigor: "expand the map to a whole planet"): where he is on it, and the ground
## there. Nothing is loaded as he flies: the ground anywhere comes from one small baked picture of the globe (heights and
## lands, PlanetRecipe, 2 km a cell) plus two tiles of relief that repeat every 16 km, worked out the same way here and in
## pixel/land.gdshaderinc (change both). Round home the hand-made map (WideMap) takes over, across its last JOIN metres.
##
## Where he is: the game's own x, z stay small, or a phone could not place things to the centimetre. Home is always at its
## own x, z. Far from home the game jumps back by whole steps of STEP into a field FAR_X east of home, and `origin` says how
## much was taken off (planet = x, z + origin). Every pattern of the ground repeats with STEP, so a jump cannot be seen.
## Flying straight on in any direction brings him home again after ROUND metres.

const STEP := 65536
const TURNS := 11                              # STEP x TURNS along both x and z = once round, corner to corner
const D := STEP * TURNS
const ROUND := D * 1.4142135623730951           # 1,019.5 km
const R2 := 0.7071067811865476
const CE := ROUND / PlanetRecipe.N              # metres per cell, east
const CN := ROUND / (PlanetRecipe.M * 2)        # and north
const JOIN := 2400.0
const HOME_OUT := 40960.0                      # so far from home the first jump comes, and nearer than HOME_IN she is home again
const HOME_IN := 36864.0
const SLACK := 4096.0
const T_TEX := 32.0                            # the relief tiles: metres a texel; hills and ridges 512, dunes and steps 256
const T_N := 512
const T2_N := 256
const AT := Vector2i(1024, 768)                 # where they lie in the ground's two pictures (the room beside the wide land)

var id := "tessaly"
var origin := Vector2i.ZERO
var home_c := 0.0                              # home's own cell, east and south
var home_r := 0.0
var h := PackedFloat32Array()                  # the globe, border included
var ix := PackedByteArray()
var _t1 := PackedByteArray()                   # hills, ridges
var _t2 := PackedByteArray()                   # dunes, steps
var _sh := []                                  # per land: Vector4 of its shape, metres
var _raw: Image

const W := PlanetRecipe.N + 2


func _init(planet := "tessaly") -> void:
	id = planet
	var home: Vector2 = PlanetRecipe.WORLDS[id]["home"]
	home_c = (home.y + 180.0) / 360.0 * PlanetRecipe.N
	home_r = (90.0 - home.x) / 180.0 * PlanetRecipe.M
	_raw = Image.new()
	_raw.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://pixel/planet/%s.bin" % id))
	_raw.convert(Image.FORMAT_RGB8)
	var b := _raw.get_data()
	var n := b.size() / 3
	h.resize(n)
	ix.resize(n)
	for i in n:
		h[i] = PlanetRecipe.H0 + (b[i * 3] * 256 + b[i * 3 + 1]) * PlanetRecipe.HQ
		ix[i] = b[i * 3 + 2]
	for l in PlanetRecipe.LANDS:
		var s: Array = l["shape"]
		_sh.append(Vector4(s[0], s[1], s[2], s[3]))
	_tiles()


## the relief: four patterns that repeat without a seam, made once at the start (the same on every planet; the shapes differ)
func _tiles() -> void:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = 11
	n.frequency = 1.0 / 44.0
	n.fractal_octaves = 4
	var hills := n.get_seamless_image(T_N, T_N, false, false, 0.12).get_data()
	n.seed = 23
	n.frequency = 1.0 / 70.0
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var ridges := n.get_seamless_image(T_N, T_N, false, false, 0.12).get_data()
	_t1.resize(T_N * T_N * 2)
	for i in T_N * T_N:
		var r := ridges[i] / 255.0
		_t1[i * 2] = hills[i]
		_t1[i * 2 + 1] = int(r * r * 255.0)
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 2
	n.seed = 5
	n.frequency = 1.0 / 60.0
	var bend := n.get_seamless_image(T2_N, T2_N, false, false, 0.15).get_data()
	_t2.resize(T2_N * T2_N * 2)
	for j in T2_N:
		for i in T2_N:
			var k := j * T2_N + i
			var q := bend[k] / 255.0
			# long crests across the wind, steep on the lee side; tables in four levels with wide floors
			var f := fposmod((i * 11.0 + j * 27.0) / T2_N + q * 5.0, 1.0)
			_t2[k * 2] = int(smoothstep(0.0, 0.68, f) * (1.0 - smoothstep(0.68, 1.0, f)) * 255.0)
			var lv := clampf((q - 0.18) * 1.55, 0.0, 0.999) * 4.0
			_t2[k * 2 + 1] = int((floorf(lv) + smoothstep(0.80, 0.98, lv - floorf(lv))) / 4.0 * 255.0)


## fills the free room beside the wide land in the ground's two pictures
func into(ah: Image, ak: Image) -> void:
	var rg := _raw.duplicate() as Image
	rg.convert(Image.FORMAT_RG8)
	ah.blit_rect(rg, Rect2i(0, 0, W, 256), AT)
	ah.blit_rect(Image.create_from_data(T_N, T_N, false, Image.FORMAT_RG8, _t1), Rect2i(0, 0, T_N, T_N), AT + Vector2i(0, 256))
	ah.blit_rect(Image.create_from_data(T2_N, T2_N, false, Image.FORMAT_RG8, _t2), Rect2i(0, 0, T2_N, T2_N), AT + Vector2i(0, 768))
	var kinds := PackedByteArray()
	var cols := PackedByteArray()
	var shape := PackedByteArray()
	var lk := []
	for l in PlanetRecipe.LANDS:
		var c := Color(String(l["col"]))
		var k: Array = l["kinds"]
		lk.append([[int(k[0] * 255.0), 255 if l["id"] == "snow" else 0, int(k[1] * 255.0), int((k[2] * 0.5 + 0.5) * 250.0) + 5], [c.r8, c.g8, c.b8, int(float(l["paint"]) * 255.0)],
			(l["shape"] as Array).map(func(v): return int(v / PlanetRecipe.SHAPE_M * 255.0))])
	for i in ix.size():
		var e: Array = lk[ix[i]]
		kinds.append_array(e[0])
		cols.append_array(e[1])
		shape.append_array(e[2])
	var q := 0
	for d in [kinds, cols, shape]:
		ak.blit_rect(Image.create_from_data(W, 256, false, Image.FORMAT_RGBA8, d), Rect2i(0, 0, W, 256), AT + Vector2i(0, q))
		q += 256


## the globe for the wrist map: one texel a cell, colour, and how high (a; under 0.25 = sea, deeper is less)
func globe_image() -> Image:
	var d := PackedByteArray()
	d.resize(ix.size() * 4)
	for i in ix.size():
		var c := Color(String(PlanetRecipe.LANDS[ix[i]]["map"]))
		d[i * 4] = c.r8
		d[i * 4 + 1] = c.g8
		d[i * 4 + 2] = c.b8
		var y := h[i] - PlanetRecipe.SEA_Y
		d[i * 4 + 3] = int(clampf(0.25 + (y / 400.0 * 0.75 if y > 0.0 else y / 60.0 * 0.25), 0.0, 1.0) * 255.0) if y != 0.0 else 64
	return Image.create_from_data(W, 256, false, Image.FORMAT_RGBA8, d)


# ------------------------------------------------------------------ where
## what the shader needs to know: home's cell seen from the game's x, z = 0 now (the rest is constant)
func uv() -> Vector2:
	var c := _cell(0.0, 0.0)
	return Vector2(fposmod(c[0], PlanetRecipe.N), fposmod(c[1], PlanetRecipe.M * 2))


## [cell east, cell south], neither wrapped yet
func _cell(x: float, z: float) -> Array:
	var px := x + origin.x
	var pz := z + origin.y
	return [home_c + (px + pz) * R2 / CE, home_r - (px - pz) * R2 / CN]


## latitude, longitude of a spot (degrees)
func lat_lon(x: float, z: float) -> Vector2:
	var c := _cell(x, z)
	var r := fposmod(c[1], PlanetRecipe.M * 2)
	var e: float = c[0]
	if r > PlanetRecipe.M:
		r = PlanetRecipe.M * 2 - r
		e += PlanetRecipe.N * 0.5
	return Vector2(90.0 - r * 180.0 / PlanetRecipe.M, fposmod(e / PlanetRecipe.N * 360.0, 360.0) - 180.0)


## the game's x, z of a latitude and longitude as things stand now (the nearest way round)
func here_of(ll: Vector2, from := Vector2.ZERO) -> Vector2:
	var a := lat_lon(from.x, from.y)
	var de := fposmod(ll.y - a.y + 180.0, 360.0) - 180.0
	var e := de / 360.0 * ROUND
	var n := (ll.x - a.x) / 360.0 * ROUND
	if fposmod(_cell(from.x, from.y)[1], PlanetRecipe.M * 2) > PlanetRecipe.M:
		n = -n                               # (he came over a pole: there the way to it runs the other way)
	return from + Vector2((e + n) * R2, (e - n) * R2)


## the jump to make now that she is at x, z (0, 0 = none): add it to everything that moves with him
func jump(at: Vector2) -> Vector2:
	if origin == Vector2i.ZERO:
		if maxf(absf(at.x), absf(at.y)) <= HOME_OUT:
			return Vector2.ZERO
	else:
		var hm := home_at()
		if maxf(absf(at.x - hm.x), absf(at.y - hm.y)) < HOME_IN:
			origin = Vector2i.ZERO
			return -hm
		if at.x > STEP * 0.5 - SLACK and at.x < STEP * 1.5 + SLACK and absf(at.y) < STEP * 0.5 + SLACK:
			return Vector2.ZERO
	var k := Vector2i(floori((at.x - STEP * 0.5) / STEP), floori((at.y + STEP * 0.5) / STEP)) * STEP
	origin += k
	origin = -Vector2i(home_at())            # (however often he goes round, the numbers stay small)
	return -Vector2(k)


## home's x, z in today's numbers: the nearest of the ways round (0, 0 while he is near home)
func home_at() -> Vector2:
	if origin == Vector2i.ZERO:
		return Vector2.ZERO
	var best := Vector2(-origin)
	var here := Vector2(STEP, 0)
	var out := best
	for a in range(-2, 3):
		for b in range(-2, 3):
			var q := best + Vector2((a + b) * D, (a - b) * D)
			if q.distance_squared_to(here) < out.distance_squared_to(here):
				out = q
	return out


## the large cities of this planet (PlanetRecipe.WORLDS)
func cities() -> Array:
	return PlanetRecipe.WORLDS[id].get("cities", [])


## 0 on the hand-made map, 1 out on the planet, crossing over in the map's last metres
static func weight(x: float, z: float) -> float:
	return 1.0 - smoothstep(0.0, JOIN, -WideMap.X0 - maxf(absf(x), absf(z)))


# ------------------------------------------------------------------ the ground
## height, slope along x, slope along z, depth of the water over it (all metres; the height is the water's where there is some)
func ground(x: float, z: float) -> Vector4:
	var c := _cell(x, z)
	var cx: float = fposmod(c[0], PlanetRecipe.N)
	var cy: float = fposmod(c[1], PlanetRecipe.M * 2)
	var sg := 1.0
	if cy >= PlanetRecipe.M:
		cy = PlanetRecipe.M * 2 - cy
		cx = fposmod(cx + PlanetRecipe.N * 0.5, PlanetRecipe.N)
		sg = -1.0
	var i := floori(cx)
	var j := mini(floori(cy), PlanetRecipe.M - 1)
	# the globe's own height: a soft curve through 3 x 3 cells
	var fx := cx - i - 0.5
	var fy := cy - j - 0.5
	var wx := Vector3(0.5 * (0.5 - fx) * (0.5 - fx), 0.75 - fx * fx, 0.5 * (0.5 + fx) * (0.5 + fx))
	var wy := Vector3(0.5 * (0.5 - fy) * (0.5 - fy), 0.75 - fy * fy, 0.5 * (0.5 + fy) * (0.5 + fy))
	var dx := Vector3(fx - 0.5, -2.0 * fx, fx + 0.5)
	var dy := Vector3(fy - 0.5, -2.0 * fy, fy + 0.5)
	var y := 0.0
	var gc := 0.0
	var gr := 0.0
	for b in 3:
		var o := (j + b) * W + i
		var v := Vector3(h[o], h[o + 1], h[o + 2])
		var r := v.dot(wx)
		y += r * wy[b]
		gc += v.dot(dx) * wy[b]
		gr += r * dy[b]
	var sx := (gc / CE - sg * gr / CN) * R2
	var sz := (gc / CE + sg * gr / CN) * R2
	# the shape of the land here, between four cells
	var tx := cx + 0.5
	var ty := cy + 0.5
	var a := floori(tx)
	var bb := floori(ty)
	tx -= a
	ty -= bb
	var k := bb * W + a
	var s: Vector4 = (_sh[ix[k]] as Vector4).lerp(_sh[ix[k + 1]], tx).lerp((_sh[ix[k + W]] as Vector4).lerp(_sh[ix[k + W + 1]], tx), ty)
	var ux := x / T_TEX - 0.5
	var uz := z / T_TEX - 0.5
	var ti := floori(ux)
	var tj := floori(uz)
	var f := ux - ti
	var g := 1.0 - f
	var w4 := Vector4(g * g * g, 3.0 * f * f * f - 6.0 * f * f + 4.0, 3.0 * g * g * g - 6.0 * g * g + 4.0, f * f * f) / 6.0
	var d4 := Vector4(-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f)
	f = uz - tj
	g = 1.0 - f
	var v4 := Vector4(g * g * g, 3.0 * f * f * f - 6.0 * f * f + 4.0, 3.0 * g * g * g - 6.0 * g * g + 4.0, f * f * f) / 6.0
	var e4 := Vector4(-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f)
	var two := s.z + s.w > 0.05
	for q in 4:
		var r1 := ((tj - 1 + q) & 511) * T_N
		var r2 := ((tj - 1 + q) & 255) * T2_N
		var rv := 0.0
		var rd := 0.0
		for p in 4:
			var o := (r1 + ((ti - 1 + p) & 511)) * 2
			var v := ((_t1[o] / 255.0 - 0.5) * 2.0 * s.x + _t1[o + 1] / 255.0 * s.y)
			if two:
				o = (r2 + ((ti - 1 + p) & 255)) * 2
				v += _t2[o] / 255.0 * s.z + _t2[o + 1] / 255.0 * s.w
			rv += v * w4[p]
			rd += v * d4[p]
		y += rv * v4[q]
		sx += rd * v4[q] / T_TEX
		sz += rv * e4[q] / T_TEX
	if y < PlanetRecipe.SEA_Y:
		return Vector4(PlanetRecipe.SEA_Y, 0.0, 0.0, 0.0 if snow_at(x, z) > 0.5 else PlanetRecipe.SEA_Y - y)      # (in the snow the sea is frozen)
	return Vector4(y, sx, sz, 0.0)


## one of the relief tiles' two patterns between four texels, at a spot measured in texels (as pl_tile in land.gdshaderinc)
func _tile(u: float, v: float) -> Vector2:
	u -= 0.5
	v -= 0.5
	var i := floori(u)
	var j := floori(v)
	var fx := u - i
	var fy := v - j
	var a := ((j & 511) * T_N + (i & 511)) * 2
	var b := ((j & 511) * T_N + ((i + 1) & 511)) * 2
	var c := (((j + 1) & 511) * T_N + (i & 511)) * 2
	var d := (((j + 1) & 511) * T_N + ((i + 1) & 511)) * 2
	return Vector2(lerpf(lerpf(_t1[a], _t1[b], fx), lerpf(_t1[c], _t1[d], fx), fy), lerpf(lerpf(_t1[a + 1], _t1[b + 1], fx), lerpf(_t1[c + 1], _t1[d + 1], fx), fy)) / 255.0


## how much of the snow land a spot is, 0..1 (as land_snow in land.gdshaderinc: change both)
func snow_at(x: float, z: float) -> float:
	if _snow_ix < 0:
		_snow_ix = PlanetRecipe.land_ix("snow")
	var w := Planet.weight(x, z)
	if w <= 0.0:
		return 0.0
	var r := _tile(x / T_TEX, z / T_TEX)
	var c := _cell(x, z)
	var cx: float = fposmod(c[0], PlanetRecipe.N)
	var cy: float = fposmod(c[1], PlanetRecipe.M * 2)
	if cy >= PlanetRecipe.M:
		cy = PlanetRecipe.M * 2 - cy
		cx = fposmod(cx + PlanetRecipe.N * 0.5, PlanetRecipe.N)
	cx = fposmod(cx + (r.x - 0.5) * 1.3, PlanetRecipe.N) + 0.5
	cy = clampf(cy + (r.y - 0.3) * 1.1, 0.0, PlanetRecipe.M) + 0.5
	var i := floori(cx)
	var j := floori(cy)
	var k := j * W + i
	var fx := cx - i
	var fy := cy - j
	var on := lerpf(lerpf(float(ix[k] == _snow_ix), float(ix[k + 1] == _snow_ix), fx), lerpf(float(ix[k + W] == _snow_ix), float(ix[k + W + 1] == _snow_ix), fx), fy)
	return smoothstep(0.30, 0.75, on) * w

var _snow_ix := -1


## metres of snow lying on a spot, before anybody walked there: ankle deep on what the wind sweeps, to the waist where it
## drifts together (as snow_depth in land.gdshaderinc: change both). The land's height is the top of it: feet sink in below
const SNOW_MIN := 0.10
const SNOW_MAX := 1.0
func snow_depth(x: float, z: float) -> float:
	var s := snow_at(x, z)
	if s <= 0.01:
		return 0.0
	var a := _tile(x * 0.5, z * 0.5)
	var b := _tile(x * 4.0, z * 4.0)
	var t := smoothstep(0.30, 0.76, a.x * 0.62 + b.x * 0.38)
	var g := ground(x, z)
	t *= 1.0 - 0.85 * smoothstep(0.22, 0.60, sqrt(g.y * g.y + g.z * g.z))
	var d := lerpf(SNOW_MIN, SNOW_MAX, pow(t, 1.25)) * s
	if g.x <= PlanetRecipe.SEA_Y:
		d = minf(d, 0.10)                 # the wind keeps the ice nearly bare
	for q in packed:
		d = minf(d, lerpf(0.05, SNOW_MAX, smoothstep(q.z, q.z + 3.0, Vector2(x - q.x, z - q.y).length())))
	return d

## where the snow lies trodden or blown flat: under a landed ship, round a camp (x, z, radius), told to the ground too
var packed: Array[Vector3] = []


## which land a spot lies in (PlanetRecipe.LANDS), the nearest cell
func land_ix(x: float, z: float) -> int:
	var c := _cell(x, z)
	var q := PlanetRecipe.fold(floori(c[0]), floori(c[1]))
	return ix[(q.y + 1) * W + q.x + 1]


func land_at(x: float, z: float) -> Dictionary:
	return PlanetRecipe.LANDS[land_ix(x, z)]


## r green floor, g water depth / 2, b bare rock, a tint 0 red .. 0.5 plain .. 1 salt, as WideMap's own kinds
func kinds(x: float, z: float) -> Color:
	var k: Array = land_at(x, z)["kinds"]
	var g := ground(x, z)
	return Color(k[0] if g.w <= 0.0 else 0.0, clampf(g.w / 2.0, 0.0, 1.0), k[1], k[2] * 0.5 + 0.5)


## the middle of the widest stretch of a land, as latitude and longitude (nearer home wins between equals)
func heart(land: String) -> Vector2:
	var want := PlanetRecipe.land_ix(land)
	var best := Vector2(INF, 0)
	var top := -INF
	var n := PlanetRecipe.N
	for j in range(8, PlanetRecipe.M - 8, 3):
		for i in range(0, n, 3):
			if ix[(j + 1) * W + i + 1] != want:
				continue
			var c := 0.0
			for b in range(-4, 5, 2):
				for a in range(-4, 5, 2):
					c += 1.0 if ix[(j + b + 1) * W + posmod(i + a, n) + 1] == want else 0.0
			var d := Vector2(minf(absf(i - home_c), n - absf(i - home_c)), j - home_r).length()
			c -= d * 0.12
			if c > top:
				top = c
				best = Vector2(90.0 - (j + 0.5) * 180.0 / PlanetRecipe.M, (i + 0.5) * 360.0 / n - 180.0)
	return best
