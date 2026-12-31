class_name WideMap
extends RefCounted
## The land round the valley ("Grow the map", Grigor 12-29: "I want the map to start increasing so we can start playing
## around with the size as well"). One coarse picture of 24.6 km x 24.6 km, 24 m a texel, centred on Sennet pad; the
## valley keeps its own fine pictures (ValleyMap) and this one takes over at the valley's edge. Near the valley it is
## baked from ValleyMap's own functions, so the two meet; the shader and the CPU blend over the valley's last JOIN metres.
## SIZES only says how far he may go: the land itself is always all there, so a size is changed in play at no cost.
## Regions (Wren), as seen on his map (north = screen up = world +x -z):
##   the forest runs on north-east to Long Water, and climbs to the Shoulder, bare rock highlands
##   the dune sea lies north-west, the Pale Flats (salt) south-west, the Red Steps (terraced canyon land) south-east
## Baked by tools/bake_wide.gd. Metres: x east, z south, y up.

const SPAN := 24576.0
const X0 := -12288.0
const Z0 := -12288.0
const TEX := 24.0
const N := 1024
const H0 := -10.0
const H1 := 400.0
const Q := 0.125                 # height steps (m): the picture packs small, slopes stay smooth
const JOIN := 48.0                # the last metres inside the valley where the two pictures cross over
## lossless WebP under a plain name, so it goes into the game as it is (0.8 MB together) and is read once at the start
const H_BIN := "res://pixel/wide/wide_h.bin"
const K_BIN := "res://pixel/wide/wide_k.bin"

## how much of the land is charted: id -> [label, half side (m); 0 = the valley alone, as before]
const SIZES := {"3": ["3 km", 0.0], "6": ["6 km", 3000.0], "12": ["12 km", 6000.0], "24": ["24 km", 12000.0]}
const DEFAULT := "12"

const SALT := Vector2(-6200, 2600)
const LAKE := Vector2(5300, -1500)
const TARN_X := 2440.0            # the creek's spring, just past the valley's east edge

## places out there: id -> {name, kind, at, see, r (levelled ground, m), start (known from the start)};
## a generated place may add flat, flat_r (levelled ground off its middle, for its landing field) and in ("forest": trees
## stand all round it, whatever the land there would have grown)
## (V3World.PLACES takes the first four as they are)
const PLACES := {
	"w_tarn": {"name": "Sennet Tarn", "kind": "water", "at": Vector2(2566, 154), "see": 260.0, "r": 46.0},
	"w_mill": {"name": "Tarrow Mill", "kind": "camp", "at": Vector2(3500, -620), "see": 200.0, "r": 52.0, "start": true, "flat": Vector2(0, 30), "flat_r": 80.0, "in": "forest"},
	"w_longwater": {"name": "Long Water", "kind": "water", "at": Vector2(5080, -1098), "see": 700.0, "r": 46.0},
	"w_giant": {"name": "The Fallen Giant", "kind": "view", "at": Vector2(4300, 1500), "see": 180.0, "r": 30.0},
	"w_shoulder": {"name": "Shoulder relay", "kind": "camp", "at": Vector2(5600, -5150), "see": 420.0, "r": 60.0, "start": true, "flat": Vector2(0, 30), "flat_r": 80.0},
	"w_dunewreck": {"name": "The lost Brask", "kind": "wreck", "at": Vector2(-900, -4300), "see": 420.0, "r": 60.0},
	"w_ring": {"name": "The buried ring", "kind": "view", "at": Vector2(-2600, -2300), "see": 260.0, "r": 44.0},
	"w_dunecamp": {"name": "Duneside camp", "kind": "camp", "at": Vector2(1500, -2600), "see": 200.0, "r": 50.0, "flat": Vector2(0, 28), "flat_r": 78.0},
	"w_saltworks": {"name": "Pale Flats saltworks", "kind": "camp", "at": Vector2(-5200, 2100), "see": 420.0, "r": 60.0, "start": true, "flat": Vector2(0, 30), "flat_r": 80.0},
	"w_cave_root": {"name": "Quietreach", "kind": "cave", "at": Vector2(3120, -330), "see": 26.0, "r": 18.0, "flat": Vector2(7, -26), "flat_r": 44.0, "in": "forest"},
	"w_cave_salt": {"name": "Embervault", "kind": "cave", "at": Vector2(-5620, 2560), "see": 30.0, "r": 18.0, "flat": Vector2(7, -26), "flat_r": 44.0},
	"w_pylons": {"name": "The dead line", "kind": "view", "at": Vector2(-2500, 700), "see": 320.0, "r": 40.0},
	"w_geode": {"name": "Glass garden", "kind": "view", "at": Vector2(-8900, 5200), "see": 160.0, "r": 40.0},
	"w_gate": {"name": "The Red Gate", "kind": "view", "at": Vector2(2300, 3700), "see": 420.0, "r": 56.0},
	"w_steps": {"name": "Steps lookout", "kind": "camp", "at": Vector2(2700, 5400), "see": 300.0, "r": 60.0, "start": true, "flat": Vector2(0, 30), "flat_r": 80.0},
	"w_oldtown": {"name": "Old Tessal", "kind": "view", "at": Vector2(-1700, 8300), "see": 320.0, "r": 60.0},
	"w_far": {"name": "Last beacon", "kind": "view", "at": Vector2(9800, 7600), "see": 420.0, "r": 46.0},
}


static func picture(path: String) -> Image:
	var img := Image.new()
	img.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
	return img


## the heights, unpacked: [bytes for the ground's picture (high, low, in steps of Q), metres per texel]. In the file each
## texel only holds how far it is off the plane through its three neighbours (in quarter metres, zigzag), which packs
## a third smaller than the heights themselves (the game's download is close to its limit).
static func heights() -> Array:
	var d := picture(H_BIN)
	d.convert(Image.FORMAT_RG8)
	var b := d.get_data()
	var v := PackedInt32Array()
	v.resize(N)
	var m := PackedFloat32Array()
	m.resize(N * N)
	var o := PackedByteArray()
	o.resize(N * N * 2)
	var k := 0
	for j in N:
		var left := 0
		var upleft := 0
		for i in N:
			var z := b[k * 2] * 256 + b[k * 2 + 1]
			var up := v[i]
			left = (z >> 1 if z & 1 == 0 else -((z + 1) >> 1)) + up + left - upleft
			upleft = up
			v[i] = left
			var q := left * 2
			o[k * 2] = q >> 8
			o[k * 2 + 1] = q & 255
			m[k] = H0 + q * Q
			k += 1
	return [o, m]


static func half(size_id: String) -> float:
	return float((SIZES.get(size_id, SIZES[DEFAULT]) as Array)[1])


## the charted land of a size: the valley's own rectangle, or a square round the pad (never less than the valley)
static func rect(size_id: String) -> Rect2:
	var v := Rect2(ValleyMap.X0, ValleyMap.Z0, ValleyMap.W, ValleyMap.D)
	var h := half(size_id)
	if h <= 0.0:
		return v
	return Rect2(-h, -h, h * 2.0, h * 2.0).merge(v)


static func in_valley(x: float, z: float) -> bool:
	return x >= ValleyMap.X0 and z >= ValleyMap.Z0 and x <= ValleyMap.X0 + ValleyMap.W and z <= ValleyMap.Z0 + ValleyMap.D


## how far outside the valley's rectangle (m; 0 inside)
static func outside(x: float, z: float) -> float:
	var dx := maxf(maxf(ValleyMap.X0 - x, x - (ValleyMap.X0 + ValleyMap.W)), 0.0)
	var dz := maxf(maxf(ValleyMap.Z0 - z, z - (ValleyMap.Z0 + ValleyMap.D)), 0.0)
	return sqrt(dx * dx + dz * dz)


# ------------------------------------------------------------------ the bake (tools/bake_wide.gd; not run in the game)
var _v: ValleyMap
var _a := FastNoiseLite.new()       # broad shapes
var _b := FastNoiseLite.new()       # hills
var _r := FastNoiseLite.new()       # ridges
var _r2 := FastNoiseLite.new()      # the washes' lines
var _flat := {}
var _hs := PackedFloat32Array()     # every texel's height, worked out first (the slopes read it)


func setup_bake() -> void:
	_v = ValleyMap.new()
	_v.height(0, 0)
	_a.seed = 21
	_a.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_a.frequency = 1.0 / 2600.0
	_a.fractal_octaves = 2
	_b.seed = 34
	_b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_b.frequency = 1.0 / 520.0
	_b.fractal_octaves = 3
	_r.seed = 55
	_r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_r.frequency = 1.0 / 1500.0
	_r.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_r.fractal_octaves = 4
	_r2.seed = 89
	_r2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_r2.frequency = 1.0 / 3400.0
	_r2.fractal_octaves = 3
	for id in PLACES:
		var at: Vector2 = PLACES[id]["at"]
		_flat[id] = [at + PLACES[id].get("flat", Vector2.ZERO), float(PLACES[id].get("flat_r", PLACES[id]["r"])), _open(at.x, at.y), PLACES[id].get("in", "")]


## region weights at a point, 0..1 each: x forest, y highland, z dunes, w salt; red separately
func _regions(x: float, z: float) -> Dictionary:
	# (bent hard, broad and fine, so no region reads as a disc)
	var wx := x + _a.get_noise_2d(x + 9000.0, z) * 2600.0 + _b.get_noise_2d(x * 0.6 + 700.0, z * 0.6) * 520.0
	var wz := z + _a.get_noise_2d(x, z - 7000.0) * 2600.0 + _b.get_noise_2d(x * 0.6, z * 0.6 - 1300.0) * 520.0
	var fd := Vector2((wx - 5600.0) / 4600.0, (wz + 300.0) / 3600.0).length()
	var forest := 1.0 - smoothstep(0.75, 1.05, fd)
	var hd := Vector2((wx - 8200.0) / 5200.0, (wz + 6400.0) / 4200.0).length()
	var high := 1.0 - smoothstep(0.45, 1.1, hd)
	var dd := Vector2((wx + 2200.0) / 5200.0, (wz + 6600.0) / 3900.0).length()
	var dune := 1.0 - smoothstep(0.7, 1.05, dd)
	var salt := 1.0 - smoothstep(0.62, 1.0, Vector2((wx - SALT.x) / 3600.0, (wz - SALT.y) / 2700.0).length())
	var cd := Vector2((wx - 2600.0) / 5800.0, (wz - 7000.0) / 4400.0).length()
	var red := 1.0 - smoothstep(0.7, 1.05, cd)
	return {"forest": forest, "high": high, "dune": dune * (1.0 - high), "salt": salt, "red": red * (1.0 - salt)}


## the open land (no valley, no levelled places)
func _open(x: float, z: float) -> float:
	var g := _regions(x, z)
	var west := 1.0 - smoothstep(-4500.0, -500.0, x)
	var y := lerpf(76.0, 26.0, west) + _a.get_noise_2d(x, z) * 22.0 + _b.get_noise_2d(x, z) * 9.0
	# dry washes wind down from the high ground: wide shallow beds with a cut bank
	var ws := absf(_r2.get_noise_2d(x, z))
	y -= (1.0 - smoothstep(0.012, 0.045, ws)) * 5.0
	# lone tables standing out of the open desert
	var mk := smoothstep(0.52, 0.60, _b.get_noise_2d(x * 0.42 - 8000.0, z * 0.42 + 2500.0)) * (1.0 - float(g["salt"])) * (1.0 - float(g["forest"])) * (1.0 - float(g["dune"]))
	y += mk * 46.0
	# the highlands: ridges of bare rock with long shoulders
	var rg := clampf(_r.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
	y += float(g["high"]) * (70.0 + 175.0 * rg * rg)
	# the forest rolls
	y += float(g["forest"]) * (6.0 + _b.get_noise_2d(x * 1.3 + 500.0, z * 1.3) * 12.0)
	# dunes: long crests across the wind, steeper on the lee side, bending and breaking up
	var dk: float = g["dune"]
	if dk > 0.0:
		var ph := (x * 0.36 + z * 0.93) / 210.0 + _b.get_noise_2d(x * 0.7, z * 0.7) * 1.5
		var f := ph - floorf(ph)
		var crest := smoothstep(0.0, 0.68, f) * (1.0 - smoothstep(0.68, 1.0, f))
		y = lerpf(y, 62.0 + _a.get_noise_2d(x, z) * 14.0 + crest * (9.0 + 8.0 * _b.get_noise_2d(x * 0.4, z * 0.4 + 900.0)), dk)
	# the Red Steps: flat-topped tables in four levels with steep walls and wide floors between them
	var rk: float = g["red"]
	if rk > 0.0:
		var f2 := clampf(_b.get_noise_2d(x * 0.27 + 4000.0, z * 0.27) * 0.95 + 0.50 + _a.get_noise_2d(x, z) * 0.25, 0.0, 0.999) * 4.0
		var lv := floorf(f2) + smoothstep(0.86, 0.97, f2 - floorf(f2))
		y = lerpf(y, 42.0 + lv * 36.0 + _b.get_noise_2d(x * 2.0, z * 2.0) * 3.0, rk)
	# the Pale Flats: dead level
	y = lerpf(y, 6.0 + _b.get_noise_2d(x, z) * 0.5, float(g["salt"]))
	return y


func _lake(x: float, z: float) -> float:
	# 1 in the middle of the water, 0 at the shore, < 0 outside (Long Water, a bent lake; the creek's tarn)
	var p := Vector2(x, z) - LAKE
	p.y += 190.0 * sin(p.x / 420.0)
	var a := 1.0 - Vector2(p.x / 900.0, p.y / 260.0).length() + _b.get_noise_2d(x * 1.5, z * 1.5) * 0.12
	var t := 1.0 - Vector2(x - TARN_X, z - ValleyMap.creek_z(TARN_X)).length() / 125.0 + _b.get_noise_2d(x * 3.0, z * 3.0) * 0.1
	return maxf(a, t)


const LAKE_Y := 78.0

## the timber track: from the open ground north of the valley through Sennet Forest to Tarrow Mill and on to Long Water
## (the forest is 4 km of trees; a sawmill in it has a road, and it's the way the rover goes)
const TRACK := [Vector2(820, -830), Vector2(1240, -930), Vector2(1700, -880), Vector2(2150, -980), Vector2(2620, -900), Vector2(3050, -700),
	Vector2(3500, -620), Vector2(3960, -700), Vector2(4400, -900), Vector2(4760, -960), Vector2(5080, -1098)]


## metres from the track's middle (it winds a little between its points)
func _track(x: float, z: float) -> float:
	if x < 700.0 or x > 5200.0 or z < -1250.0 or z > -450.0:
		return INF
	var p := Vector2(x, z)
	var best := INF
	for i in TRACK.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, TRACK[i], TRACK[i + 1])))
	return best



func height(x: float, z: float) -> float:
	var y := _open(x, z)
	for id in _flat:
		var e: Array = _flat[id]
		var d := (e[0] as Vector2).distance_to(Vector2(x, z))
		if d < e[1] + 170.0:
			y = lerpf(e[2], y, smoothstep(float(e[1]), float(e[1]) + 170.0, d))
	# Long Water lies in a basin, level
	var p := Vector2(x, z) - LAKE
	p.y += 190.0 * sin(p.x / 420.0)
	var a := 1.0 - Vector2(p.x / 900.0, p.y / 260.0).length()
	y = lerpf(y, LAKE_Y + 1.6 * (1.0 - smoothstep(-0.25, 0.0, a)), smoothstep(-0.9, -0.05, a))
	# the valley, and out from its edge the land its own rules give, easing into the open land over 700 m
	var o := outside(x, z)
	if o < 700.0:
		var vy := _v.height(x, z)
		var tx := ValleyMap.creek_z(TARN_X)
		var td := Vector2(x - TARN_X, z - tx).length()
		y = lerpf(vy, y, smoothstep(0.0, 700.0, o))
		if o > 0.0:
			var ty := _v.height(ValleyMap.X0 + ValleyMap.W, ValleyMap.creek_z(ValleyMap.X0 + ValleyMap.W)) + 0.3
			# (a level shore round the tarn; it eases in from the valley's edge, whose hills keep their height there)
			y = lerpf(y, lerpf(ty + 1.4 * smoothstep(112.0, 135.0, td), y, smoothstep(200.0, 340.0, td)), smoothstep(0.0, 150.0, o))
	return y


## r forest, g water depth / 2, b rock, a tint (0 red land, 0.5 plain, 1 salt)
func kinds(x: float, z: float, y: float, sl: float) -> Color:
	var g := _regions(x, z)
	var rock := smoothstep(0.42, 0.75, sl)
	rock = maxf(rock, float(g["high"]) * smoothstep(195.0, 250.0, y + _b.get_noise_2d(x * 2.0, z * 2.0) * 22.0))
	var fo: float = g["forest"]
	fo = maxf(fo, float(g["high"]) * 0.8 * (1.0 - smoothstep(140.0, 185.0, y)))
	# open heaths and bogs in it, so the forest is never one wall
	fo *= smoothstep(-0.42, -0.12, _b.get_noise_2d(x * 0.8 - 3000.0, z * 0.8))
	var o := outside(x, z)
	if o < 500.0:
		fo = lerpf(_v.forest_k(x, z), fo, smoothstep(0.0, 500.0, o))
		if o <= 0.0:
			rock = _v.rock(x, z)
	fo *= 1.0 - rock
	var lk := _lake(x, z)
	var w := smoothstep(0.0, 0.30, lk) * 0.95 if o > 0.0 else clampf(_v.water(x, z) / 2.0, 0.0, 1.0)
	fo *= 1.0 - smoothstep(-0.12, 0.0, lk)
	for id in _flat:
		var pe: Array = _flat[id]
		if pe[3] == "forest":
			fo = maxf(fo, 0.85 * (1.0 - smoothstep(float(pe[1]) + 110.0, float(pe[1]) + 260.0, (pe[0] as Vector2).distance_to(Vector2(x, z)))) * (1.0 - rock))
		# (a clearing keeps the forest's green floor, just under where trees and the canopy begin)
		fo = minf(fo, lerpf(0.44, 1.0, smoothstep(float(pe[1]), float(pe[1]) + 40.0, (pe[0] as Vector2).distance_to(Vector2(x, z)))))
	if o > 0.0:
		var tk := _track(x, z)
		fo = minf(fo, lerpf(lerpf(0.31, 0.42, smoothstep(6.0, 22.0, tk)), 1.0, smoothstep(20.0, 52.0, tk)))      # the timber track: a ride cut through the trees
	var tint := 0.5 + 0.5 * float(g["salt"]) - 0.5 * float(g["red"])
	tint = lerpf(0.5, tint, smoothstep(0.0, 900.0, o))
	return Color(clampf(fo, 0.0, 1.0), w, rock, tint)


func _row(j: int, kb: Array) -> void:
	var k := PackedByteArray()
	k.resize(N * 4)
	var z := Z0 + (j + 0.5) * TEX
	for i in N:
		var x := X0 + (i + 0.5) * TEX
		var y := _hs[j * N + i]
		var sl := Vector2(_hs[j * N + mini(i + 1, N - 1)] - _hs[j * N + maxi(i - 1, 0)], _hs[mini(j + 1, N - 1) * N + i] - _hs[maxi(j - 1, 0) * N + i]).length() / (2.0 * TEX)
		var c := kinds(x, z, y, sl)
		# 32 steps: smooth to the eye once filtered, and the picture packs to a fraction
		k[i * 4] = int(roundf(c.r * 31.0) / 31.0 * 255.0)
		k[i * 4 + 1] = int(roundf(c.g * 31.0) / 31.0 * 255.0)
		k[i * 4 + 2] = int(roundf(c.b * 31.0) / 31.0 * 255.0)
		k[i * 4 + 3] = int(roundf(c.a * 30.0) / 30.0 * 250.0) + 5      # never 0: a PNG's clear texels lose their colour
	kb[j] = k


## writes metres per texel the way heights() reads them
static func save_heights(m: PackedFloat32Array, path: String) -> void:
	var out := PackedByteArray()
	out.resize(N * N * 3)
	var up := PackedInt32Array()          # the row above, in quarter metres
	up.resize(N)
	var k := 0
	for j in N:
		var left := 0
		var upleft := 0
		for i in N:
			var q := clampi(int(roundf((m[k] - H0) / (Q * 2.0))), 0, int((H1 - H0) / (Q * 2.0)))
			var r := q - left - up[i] + upleft
			var v := r * 2 if r >= 0 else -r * 2 - 1
			out[k * 3] = v >> 8
			out[k * 3 + 1] = v & 255
			left = q
			upleft = up[i]
			up[i] = q
			k += 1
	Image.create_from_data(N, N, false, Image.FORMAT_RGB8, out).save_webp(path, false)


func bake(path_h: String, path_k: String) -> void:
	setup_bake()
	var kb := []
	_hs.resize(N * N)
	for j in N:
		for i in N:
			_hs[j * N + i] = height(X0 + (i + 0.5) * TEX, Z0 + (j + 0.5) * TEX)
	kb.resize(N)
	for j in N:
		_row(j, kb)
	var kk := PackedByteArray()
	for j in N:
		kk.append_array(kb[j])
	save_heights(_hs, path_h)
	Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, kk).save_webp(path_k, false)
