class_name PlanetRecipe
extends RefCounted
## A whole planet from a few numbers (12-31, Grigor: "expand the map to a whole planet with all its variety of bioms").
## WORLDS holds one entry per planet (seed, sea, warmth, where home lies); LANDS says what each land looks like and how
## its ground is shaped. tools/bake_globe.gd bakes an entry into two small pictures the game reads (pixel/planet/planet.gd).
## Another planet = another entry and one run of the tool. The climate rules are the plan page's own ("Tessaly planet plan").
## Baked grid: N x M cells over the globe (about 2 km each on Tessaly), with a border so that it wraps without a seam.

const N := 510
const M := 254

const WORLDS := {
	# sea: how much of the globe lies under water; home: latitude, longitude of the game's first map, whose lands are set by hand
	"tessaly": {"name": "Tessaly", "seed": 7, "sea": 0.2, "warm": 31.0, "cold": 46.0, "home": Vector2(25, 12), "home_r": 7.0,
		"home_lands": [["high", Vector2(0.5, 4.0), 1.9], ["forest", Vector2(1.7, 1.6), 1.8], ["dunes", Vector2(-2.4, 1.2), 1.7],
			["salt", Vector2(-1.0, -2.3), 1.3], ["canyon", Vector2(2.5, -1.4), 1.9]], "home_else": "desert",
		# the large cities: everybody knows where they are, so they are on the globe and the map from the start (Grigor 12-31).
		# at: latitude, longitude, on level ground of its land; what: one line about it; built: true once something stands there.
		# A city moves or gets its real name here, nothing has to be baked again.
		"cities": [
			{"id": "redstair", "name": "Redstair", "at": Vector2(28.3255, -7.2752), "what": "city in the cliffs"},
			{"id": "saltmere", "name": "Saltmere", "at": Vector2(41.5739, 45.7721), "what": "city on the bay"},
			{"id": "anchorhold", "name": "Anchorhold", "at": Vector2(-16.5242, 36.5249), "what": "desert city, at the elevator"},
			{"id": "stillwater", "name": "Stillwater", "at": Vector2(-8.2758, 81.4776), "what": "city in the delta"},
			{"id": "highdam", "name": "Highdam", "at": Vector2(53.4019, -133.1491), "what": "city in the snow valley"},
			{"id": "ringwold", "name": "Ringwold", "at": Vector2(-40.5752, -171.6770), "what": "city on the plain"},
		],
		# the great natural sights (01-01, Grigor: "unique geological places ... like the Niagara Falls", "I want there to be
		# a volcano"). at: latitude, longitude of the middle; what each looks like: blender/pixel_sights/wonders.py and
		# pixel/sights/sights.json. They wait to be found. stand: where the testing menu sets
		# him down, in shares of its size. Small sights need no list: PlanetSights deals them out
		"wonders": [
			{"id": "old_ember", "at": Vector2(13.8, 24.4), "stand": Vector2(-0.16, 0.16)},
			{"id": "thunder", "at": Vector2(13.1, -0.4), "stand": Vector2(-0.032, -0.163)},
			{"id": "serpent", "at": Vector2(28.0, -3.2)},
		],
		# a good spot to see a land from (latitude, longitude), where its widest stretch isn't it: the testing menu's jump
		"looks": {"coast": Vector2(10.39544, -19.17206)}},
}

## the order is kept in the baked picture: add at the end only. col = its plain ground seen close; map = on the globe;
## paint = how much of the ground's own sand the colour covers; shape = metres of [hills, ridges, dunes, steps];
## kinds = [green floor under the groves (its glades have a third of it), bare rock, tint (-1 red .. 1 salt)] as the ground
## shader knows them; feel = how the ground is close up, 0..1: [grass, mud (from 0.7 on pools stand in its hollows), cinder,
## leaf litter]; temp = how many degrees its air is warmer (or colder) than Halden's at the same hour. What grows there: pixel/library/land_kits.gd
const LANDS := [
	{"id": "desert", "name": "Stone desert", "map": "dba05a", "col": "dba46c", "paint": 0.0, "shape": [16, 0, 0, 0], "kinds": [0.0, 0.0, 0.0], "feel": [0.1, 0.0, 0.0, 0.0], "temp": 0.0},
	{"id": "dunes", "name": "Dune sea", "map": "f2c27c", "col": "ecc084", "paint": 0.55, "shape": [10, 0, 17, 0], "kinds": [0.0, 0.0, 0.0], "feel": [0.04, 0.0, 0.0, 0.0], "temp": 4.0},
	{"id": "salt", "name": "Salt flats", "map": "efdcd2", "col": "dcd8d2", "paint": 0.0, "shape": [1, 0, 0, 0], "kinds": [0.0, 0.0, 1.0], "feel": [0.0, 0.0, 0.0, 0.0], "temp": 2.0},
	{"id": "canyon", "name": "Red canyon", "map": "c4552d", "col": "b8694a", "paint": 0.25, "shape": [6, 0, 0, 90], "kinds": [0.0, 0.0, -1.0], "feel": [0.08, 0.0, 0.0, 0.0], "temp": 0.0},
	{"id": "high", "name": "Highlands", "map": "8f8c6c", "col": "8f8c70", "paint": 0.75, "shape": [22, 110, 0, 0], "kinds": [0.0, 0.0, 0.0], "feel": [0.75, 0.0, 0.0, 0.0], "temp": -11.0},
	{"id": "forest", "name": "Forest", "map": "52703a", "col": "5d7340", "paint": 0.8, "shape": [26, 24, 0, 0], "kinds": [0.95, 0.0, 0.0], "feel": [0.62, 0.12, 0.0, 0.85], "temp": -6.0},
	{"id": "grass", "name": "Grassland", "map": "a9a552", "col": "8e9054", "paint": 0.88, "shape": [18, 0, 0, 0], "kinds": [0.0, 0.0, 0.0], "feel": [1.0, 0.0, 0.0, 0.0], "temp": -3.0},
	{"id": "snow", "name": "Snow and ice", "map": "eef3f9", "col": "e4ebf4", "paint": 0.96, "shape": [16, 50, 0, 0], "kinds": [0.0, 0.0, 0.0], "feel": [0.0, 0.0, 0.0, 0.0], "temp": -32.0},
	{"id": "wetland", "name": "Wetland", "map": "4d8371", "col": "66795a", "paint": 0.9, "shape": [5, 0, 0, 0], "kinds": [0.60, 0.0, 0.0], "feel": [0.9, 1.0, 0.0, 0.25], "temp": -2.0},
	{"id": "coast", "name": "Open sea", "map": "2b6f94", "col": "c9b184", "paint": 0.8, "shape": [8, 0, 0, 0], "kinds": [0.0, 0.0, 0.0], "feel": [0.3, 0.0, 0.0, 0.0], "temp": -3.0},
	{"id": "jungle", "name": "Jungle", "map": "2c6b35", "col": "3f6a38", "paint": 0.9, "shape": [22, 16, 0, 0], "kinds": [1.0, 0.0, 0.0], "feel": [0.45, 0.5, 0.0, 1.0], "temp": 3.0},
	{"id": "lava", "name": "Lava fields", "map": "54403f", "col": "4a4044", "paint": 0.95, "shape": [12, 45, 0, 0], "kinds": [0.0, 0.25, 0.0], "feel": [0.06, 0.0, 1.0, 0.0], "temp": 9.0},
]
const SHAPE_M := 128.0            # metres that a full byte of a shape stands for

## heights in the baked picture: metres = H0 + v * HQ, v two bytes
const H0 := -100.0
const HQ := 0.125
const SEA_Y := 2.0                # sea level, metres (the game's own heights: Sennet pad is 0, the desert round it 26 to 80)

var _p := PackedInt32Array()
var _r := 7


static func land_ix(id: String) -> int:
	for i in LANDS.size():
		if LANDS[i]["id"] == id:
			return i
	return 0


func _rnd() -> float:
	_r = (_r * 16807) % 2147483647
	return float(_r) / 2147483647.0


func _shuffle(sd: int) -> void:
	_r = sd
	var p := PackedInt32Array()
	p.resize(256)
	for i in 256:
		p[i] = i
	for i in range(255, 0, -1):
		var j := int(_rnd() * (i + 1))
		var t := p[i]
		p[i] = p[j]
		p[j] = t
	_p.resize(513)
	for i in 513:
		_p[i] = p[i & 255]


static func _g(h: int, x: float, y: float, z: float) -> float:
	h &= 15
	var u := x if h < 8 else y
	var v := y if h < 4 else (x if h == 12 or h == 14 else z)
	return (-u if h & 1 else u) + (-v if h & 2 else v)


func _n3(x: float, y: float, z: float) -> float:
	var fx := floorf(x)
	var fy := floorf(y)
	var fz := floorf(z)
	x -= fx
	y -= fy
	z -= fz
	var xi := int(fx) & 255
	var yi := int(fy) & 255
	var zi := int(fz) & 255
	var u := x * x * x * (x * (x * 6.0 - 15.0) + 10.0)
	var v := y * y * y * (y * (y * 6.0 - 15.0) + 10.0)
	var w := z * z * z * (z * (z * 6.0 - 15.0) + 10.0)
	var a := _p[xi] + yi
	var b := _p[xi + 1] + yi
	var aa := _p[a & 511] + zi
	var ab := _p[(a + 1) & 511] + zi
	var ba := _p[b & 511] + zi
	var bb := _p[(b + 1) & 511] + zi
	return lerpf(
		lerpf(lerpf(_g(_p[aa & 511], x, y, z), _g(_p[ba & 511], x - 1, y, z), u), lerpf(_g(_p[ab & 511], x, y - 1, z), _g(_p[bb & 511], x - 1, y - 1, z), u), v),
		lerpf(lerpf(_g(_p[(aa + 1) & 511], x, y, z - 1), _g(_p[(ba + 1) & 511], x - 1, y, z - 1), u), lerpf(_g(_p[(ab + 1) & 511], x, y - 1, z - 1), _g(_p[(bb + 1) & 511], x - 1, y - 1, z - 1), u), v), w)


func _fb(x: float, y: float, z: float, f: float, o: int, s: float) -> float:
	var a := 1.0
	var t := 0.0
	var q := 0.0
	for i in o:
		t += a * _n3(x * f + s, y * f + s * 1.7, z * f - s)
		q += a
		a *= 0.52
		f *= 2.03
	return t / q


## [heights RGB8 (high, low byte, land id), sketch for the log]: the whole planet, borders included ((N + 2) x (M + 2))
func bake(id: String) -> Dictionary:
	var W: Dictionary = WORLDS[id]
	_shuffle(int(W["seed"]))
	var home: Vector2 = W["home"]
	var ch := cos(deg_to_rad(home.x))
	var E := PackedFloat32Array()
	var F := []                     # mountains, rain, warmth, fire, roughness
	E.resize(N * M)
	for i in 5:
		var a := PackedFloat32Array()
		a.resize(N * M)
		F.append(a)
	for j in M:
		var la := 90.0 - (j + 0.5) * 180.0 / M
		var cy := cos(deg_to_rad(la))
		var y := sin(deg_to_rad(la))
		for i in N:
			var lo := (i + 0.5) * 360.0 / N - 180.0
			var x := cy * cos(deg_to_rad(lo))
			var z := cy * sin(deg_to_rad(lo))
			var k := j * N + i
			var hd2 := pow((lo - home.y) * ch, 2.0) + pow(la - home.x, 2.0)
			E[k] = _fb(x, y, z, 1.7, 5, 3) + 0.42 * exp(-hd2 / 420.0)
			F[0][k] = smoothstep(0.02, 0.22, _fb(x, y, z, 1.9, 2, 40)) * maxf(0.0, 1.0 - absf(_fb(x, y, z, 5, 4, 60)) * 2.6)
			F[1][k] = _fb(x, y, z, 2.6, 4, 90)
			F[2][k] = _fb(x, y, z, 3.4, 3, 120)
			F[3][k] = _fb(x, y, z, 3.1, 2, 150) + 0.12 * _fb(x, y, z, 14, 2, 30)
			F[4][k] = _fb(x, y, z, 6.5, 3, 180)
	# sea level: as much of the globe as the entry says (each cell counts for the ground it covers)
	var smp := []
	for j in range(0, M, 2):
		var c := cos(deg_to_rad(90.0 - (j + 0.5) * 180.0 / M))
		for i in range(0, N, 2):
			if float((i * 7 + j * 13) % 97) / 97.0 < c:
				smp.append(E[j * N + i])
	smp.sort()
	var s0: float = smp[int(smp.size() * float(W["sea"]))]
	var out := PackedByteArray()
	out.resize((N + 2) * (M + 2) * 3)
	var count := PackedInt32Array()
	count.resize(LANDS.size())
	var land := PackedInt32Array()
	var hts := PackedFloat32Array()
	land.resize(N * M)
	hts.resize(N * M)
	for j in M:
		var la := 90.0 - (j + 0.5) * 180.0 / M
		for i in N:
			var k := j * N + i
			var lo := (i + 0.5) * 360.0 / N - 180.0
			var e := E[k] - s0
			var h: float = 0.0 if e < 0.0 else e * 1.6 + F[0][k] * 3.1 * smoothstep(0.0, 0.06, e)
			var t: float = float(W["warm"]) - float(W["cold"]) * pow(absf(la) / 90.0, 1.55) - 6.5 * h + F[2][k] * 9.0
			var w: float = 0.5 + 0.36 * cos(deg_to_rad(absf(la) * 6.0)) * (1.0 if absf(la) < 60.0 else 0.25) + F[1][k] * 0.95 + 0.16 * (1.0 - smoothstep(0.0, 0.12, e)) - (0.15 if absf(la) > 66.0 else 0.0)
			var b := _land_of(e, h, t, w, F[3][k], F[4][k], absf(la))
			var dx := (lo - home.y) * ch
			var dy := la - home.x
			if Vector2(dx, dy).length() < float(W["home_r"]) + F[2][k] * 6.0 and e > 0.0:
				b = W["home_else"]
				for q in W["home_lands"]:
					if Vector2(dx + F[1][k] * 3.0, dy + F[2][k] * 3.0).distance_to(q[1]) < float(q[2]):
						b = q[0]
						break
			land[k] = land_ix(b)
			count[land[k]] += 1
			# metres: a shelf by the shore, plains at 30 to 60 m, mountains to about 380
			hts[k] = SEA_Y + maxf(e * 420.0, -60.0) if e < 0.0 else SEA_Y + 34.0 * smoothstep(0.0, 0.10, e) + minf(h, 3.4) * 88.0 * smoothstep(0.0, 0.3, e)
			if b == "salt":
				hts[k] = SEA_Y + 5.0
	for j in range(-1, M + 1):
		for i in range(-1, N + 1):
			var q := fold(i, j)
			var k := q.y * N + q.x
			var v := clampi(roundi((hts[k] - H0) / HQ), 0, 65535)
			var o := ((j + 1) * (N + 2) + i + 1) * 3
			out[o] = v >> 8
			out[o + 1] = v & 255
			out[o + 2] = land[k]
	return {"img": Image.create_from_data(N + 2, M + 2, false, Image.FORMAT_RGB8, out), "count": count}


## a cell past the date line comes round; past a pole it comes down the other side
static func fold(i: int, j: int) -> Vector2i:
	j = posmod(j, M * 2)
	if j >= M:
		j = 2 * M - 1 - j
		i += N / 2
	return Vector2i(posmod(i, N), j)


static func _land_of(e: float, h: float, t: float, w: float, fire: float, rough: float, al: float) -> String:
	if e < 0.0:
		return "snow" if t < -7.0 else "coast"
	if t < -1.0 or h > 2.35:
		return "snow"
	if fire > 0.33 and h > 0.12:
		return "lava"
	if h > 1.05 and t < 21.0:
		return "high"
	if t < 9.0:
		return "forest" if w > 0.36 else "high"
	if t < 20.0:
		return "forest" if w > 0.52 else "grass" if w > 0.3 else "desert"
	if w > 0.74:
		return "jungle"
	if w > 0.58:
		return "wetland" if h < 0.34 or rough > 0.1 else "jungle"
	if w > 0.4:
		return "grass"
	if h > 0.72:
		return "canyon"
	if h < 0.2 and rough > 0.02:
		return "salt"
	return "dunes" if rough > 0.13 else "canyon" if rough < -0.2 else "desert"
