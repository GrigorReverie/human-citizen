class_name PlanetMap
extends RefCounted
## One generated world map, 1,000 x 1,000 km (x, z metres, home Halden Flats at 0,0, north = -z).
## Pure numbers, no art: height, temperature, rain -> biome -> the existing asset set that dresses it.
## Same fields serve the chart (planet_chart.gd) and, later, streamed ground chunks around the captain.
## Port of the old HTML game's land formulas (lndShape / lndClim): mountain belts, latitude + height
## temperature, rain bands, dry basins; the old 4,000 x 8,000 km scale is a constant away (SIZE).
##
##   var m := PlanetMap.new(7)
##   m.height(x, z)  m.temp(x, z)  m.rain(x, z)  m.biome(x, z)  m.assets(m.biome(x, z))
##   m.places()      # Halden Flats, towns, caves  (each {kind, name, pos, cave_seed})

const SIZE := 1_000_000.0
const HALF := 500_000.0
const HOME_FLAT_R := 3500.0      # Halden Flats keeps its hand-made ground inside this
const HOME_BLEND_R := 9000.0     # and blends into the generated land out to here
const WATER_LEVEL := 0.0

## Biome keys. Each maps to an asset set that already exists in the game (nothing new to render).
const BIOMES := {
	&"lake": {"label": "Lake", "col": Color("3f6f7a"), "assets": "water library (pond/lake/river)"},
	&"snow": {"label": "Snow peaks", "col": Color("e9edf0"), "assets": "forest snow bands + rock kit (cold desert rocks)"},
	&"forest": {"label": "Cold forest", "col": Color("3d5a45"), "assets": "Tarrow Vale conifers + streams"},
	&"cold_desert": {"label": "Cold high desert", "col": Color("9a9484"), "assets": "Halden kit: cold desert set"},
	&"salt_pan": {"label": "Salt pan", "col": Color("d9d3c4"), "assets": "Halden kit: salt pan set"},
	&"canyon": {"label": "Red canyon", "col": Color("a8573b"), "assets": "Halden kit: red canyon set + cliffs"},
	&"desert": {"label": "Desert flats", "col": Color("c9a66b"), "assets": "Halden kit: Halden desert set"},
	&"scrub": {"label": "Dry scrub", "col": Color("a39a58"), "assets": "Halden kit: desert set, denser plants"},
}

const TOWN_NAMES := ["Corrie Ridge", "Ironvein", "Tern Field", "Marrow Port", "Cinder Roost", "Dunmere", "Salt Hollow",
	"Kestrel Rest", "Brannock", "Ashwell", "Low Anvil", "Greymere Landing", "Vesper Cross", "Hollin Wells"]
## The six baked cave seeds from the cave generator.
const CAVE_SEEDS_ALL := ["deep_3", "deep_6", "deep_15", "medium_2", "medium_7", "medium_20", "small_2", "small_8", "small_14"]
const CAVE_SEEDS := ["small_2", "small_8", "medium_7", "medium_2", "deep_3", "deep_6"]

var seed_value := 7
var _cont: FastNoiseLite
var _ridge: FastNoiseLite
var _belt: FastNoiseLite
var _hill: FastNoiseLite
var _detail: FastNoiseLite
var _basin: FastNoiseLite
var _rain: FastNoiseLite
var _tmp: FastNoiseLite
var _salt: FastNoiseLite
var _places: Array = []


func _init(s: int = 7) -> void:
	seed_value = s
	_cont = _mk(s + 1, 320_000.0, 4)
	_ridge = _mk(s + 2, 55_000.0, 5)
	_belt = _mk(s + 3, 240_000.0, 2)
	_hill = _mk(s + 4, 9_000.0, 4)
	_detail = _mk(s + 5, 700.0, 3)
	_basin = _mk(s + 6, 90_000.0, 3)
	_rain = _mk(s + 7, 210_000.0, 3)
	_tmp = _mk(s + 8, 130_000.0, 2)
	_salt = _mk(s + 9, 70_000.0, 2)


static func _mk(sd: int, period: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = sd
	n.frequency = 1.0 / period
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = oct
	return n


func _n01(n: FastNoiseLite, x: float, z: float) -> float:
	return n.get_noise_2d(x, z) * 0.5 + 0.5


## Height above the water line, metres. Negative = lake bed (water surface is 0).
func height(x: float, z: float) -> float:
	var base := 140.0 + _n01(_cont, x, z) * 420.0
	var belt := smoothstep(0.52, 0.72, _n01(_belt, x, z))
	var r := 1.0 - absf(_ridge.get_noise_2d(x, z))
	r = r * r
	var h := base + belt * r * 2600.0
	h += _hill.get_noise_2d(x, z) * 55.0 + _detail.get_noise_2d(x, z) * 6.0
	# basins hold lakes: carve where the basin noise is high, deepest in the middle of a basin
	var b := smoothstep(0.58, 0.76, _n01(_basin, x, z))
	h -= b * (base + 90.0) * (1.0 - belt * 0.8)
	# home: the generated land eases into Halden Flats' own flat desert
	var d := Vector2(x, z).length()
	if d < HOME_BLEND_R:
		var w := smoothstep(HOME_FLAT_R, HOME_BLEND_R, d)
		h = lerpf(160.0, h, w)
	return h


## Air temperature on a mild day, C. North (-z) is colder; 6.5 C per 1,000 m up.
func temp(x: float, z: float, h: float = NAN) -> float:
	if is_nan(h):
		h = height(x, z)
	var north := smoothstep(-150_000.0, 500_000.0, -z)
	var t := lerpf(31.0, 5.0, north) - 15.0 * smoothstep(0.7, 1.0, north) + _tmp.get_noise_2d(x, z) * 3.5   # the far north freezes (Grigor 2026-12-16: show the snow biome)
	return t - 6.5 * maxf(h, 0.0) / 1000.0


## Rain 0..1 (wet strips along the north, dry belts south, drier behind mountain belts, wetter by lakes).
func rain(x: float, z: float, h: float = NAN) -> float:
	if is_nan(h):
		h = height(x, z)
	var north := smoothstep(-100_000.0, 450_000.0, -z)
	var r := _n01(_rain, x, z) * 0.7 + north * 0.35 - 0.12
	var belt := smoothstep(0.52, 0.72, _n01(_belt, x, z))
	r -= belt * 0.12
	return clampf(r, 0.0, 1.0)


func slope(x: float, z: float, step: float = 250.0) -> float:
	var dx := height(x + step, z) - height(x - step, z)
	var dz := height(x, z + step) - height(x, z - step)
	return sqrt(dx * dx + dz * dz) / (2.0 * step)


func biome(x: float, z: float, h: float = NAN) -> StringName:
	if is_nan(h):
		h = height(x, z)
	if h < WATER_LEVEL:
		return &"lake"
	var t := temp(x, z, h)
	var r := rain(x, z, h)
	if t < -1.0 or h > 2700.0:
		return &"snow"
	if t < 17.0:
		return &"forest" if r > 0.42 else &"cold_desert"
	if h < 260.0 and r < 0.3 and _n01(_salt, x, z) > 0.62:
		return &"salt_pan"
	if r < 0.34:
		var belt := smoothstep(0.5, 0.7, _n01(_belt, x, z))
		return &"canyon" if (belt > 0.3 and h > 500.0) else &"desert"
	return &"scrub"


func assets(b: StringName) -> String:
	return String(BIOMES[b]["assets"])


func colour(b: StringName) -> Color:
	return BIOMES[b]["col"]


## Deterministic cell hash, 0..1
static func _hash(ix: int, iz: int, salt: int) -> float:
	var v := (ix * 73856093) ^ (iz * 19349663) ^ (salt * 83492791)
	v = (v ^ (v >> 13)) * 1274126177
	v = v ^ (v >> 16)
	return float(v & 0xFFFFFF) / float(0x1000000)


## Halden Flats, towns and caves. Same list every time for one seed.
func places() -> Array:
	if not _places.is_empty():
		return _places
	_places.append({"kind": "home", "name": "Halden Flats", "pos": Vector2.ZERO})
	# towns: one candidate per 125 km cell, on flat dry-to-mild land near water or a river basin
	var ti := 0
	var cell := 125_000.0
	for cz in range(-4, 4):
		for cx in range(-4, 4):
			var best := Vector2.ZERO
			var best_s := -1.0
			for k in 6:
				var px := (cx + _hash(cx, cz, 10 + k * 2)) * cell
				var pz := (cz + _hash(cx, cz, 11 + k * 2)) * cell
				if absf(px) > HALF - 15_000.0 or absf(pz) > HALF - 15_000.0 or Vector2(px, pz).length() < 40_000.0:
					continue
				var h := height(px, pz)
				if h < 5.0 or h > 1200.0:
					continue
				var s := 1.0 - minf(slope(px, pz, 400.0) * 6.0, 1.0)
				# a little bonus for water within 12 km
				for a in 4:
					var ang := a * PI * 0.5
					if height(px + cos(ang) * 12_000.0, pz + sin(ang) * 12_000.0) < 0.0:
						s += 0.25
				if s > best_s:
					best_s = s
					best = Vector2(px, pz)
			if best_s > 0.95 and _hash(cx, cz, 5) > 0.55:
				_places.append({"kind": "town", "name": TOWN_NAMES[ti % TOWN_NAMES.size()], "pos": best, "n": ti + 1})
				ti += 1
	# caves: one per 50 km cell where the land is steep (canyon walls, mountain sides)
	var ccell := 50_000.0
	for cz in range(-10, 10):
		for cx in range(-10, 10):
			var bp := Vector2.ZERO
			var bs := 0.0
			for k in 8:
				var px := (cx + _hash(cx, cz, 40 + k * 2)) * ccell
				var pz := (cz + _hash(cx, cz, 41 + k * 2)) * ccell
				if absf(px) > HALF - 5000.0 or absf(pz) > HALF - 5000.0:
					continue
				var h := height(px, pz)
				if h < 20.0 or h > 2300.0:
					continue
				var sl := slope(px, pz, 150.0)
				if sl > bs:
					bs = sl
					bp = Vector2(px, pz)
			if bs > 0.2 and _hash(cx, cz, 6) > 0.55:
				var ci := int(_hash(cx, cz, 7) * CAVE_SEEDS.size()) % CAVE_SEEDS.size()
				_places.append({"kind": "cave", "name": "Cave %s" % CAVE_SEEDS[ci], "pos": bp, "cave_seed": CAVE_SEEDS[ci]})
	return _places


func places_of(kind: String) -> Array:
	var out: Array = []
	for p in places():
		if p["kind"] == kind:
			out.append(p)
	for p in minor_places():
		if p["kind"] == kind:
			out.append(p)
	return out


# ------------------------------------------------------------------ small places (round: towns and caves close by)
## Camps and outposts every ~14 km and extra caves every ~9 km in steep land, so a flight of a few minutes always
## passes something. Same numbers every time for one seed; the 18 big towns and 42 famous caves above stay as they are.
const OUT_CELL := 14_000.0
const CAVE_CELL := 9_000.0
const OUT_PRE := ["Dry", "Red", "Salt", "Tin", "Gull", "Lone", "Pike", "Ash", "Cold", "Bell", "Rust", "Wren", "Stone", "Dust", "Hare"]
const OUT_SUF := ["Camp", "Wells", "Stop", "Rest", "Post", "Yard", "Landing", "Spur", "Cut", "Crossing", "Forge", "Hold"]
const CAVE_PRE := ["Hollow", "Crow", "Lamp", "Drip", "Fox", "Bone", "Echo", "Grit", "Mole", "Tallow", "Murk", "Slate"]
const CAVE_SUF := ["Mouth", "Hole", "Deep", "Seam", "Gap", "Throat", "Vault", "Cleft"]
var _minor: Array = []
var _minor_grid: Dictionary = {}     # Vector2i(cell of 14 km) -> Array of places


## every camp, outpost and extra cave of the map (built once, ~1 s)
func minor_places() -> Array:
	if not _minor.is_empty():
		return _minor
	for cz in range(-36, 36):
		for cx in range(-36, 36):
			var op := _outpost_in_cell(cx, cz)
			if not op.is_empty():
				_minor.append(op)
	for cz in range(-56, 56):
		for cx in range(-56, 56):
			var cp := _cave_in_cell(cx, cz)
			if not cp.is_empty():
				_minor.append(cp)
	for p in _minor:
		var k := Vector2i(floori(p["pos"].x / OUT_CELL), floori(p["pos"].y / OUT_CELL))
		if not _minor_grid.has(k):
			_minor_grid[k] = []
		_minor_grid[k].append(p)
	return _minor


## the small places inside `rect` (map metres)
func minor_in(rect: Rect2) -> Array:
	minor_places()
	var out: Array = []
	for cz in range(floori(rect.position.y / OUT_CELL), floori(rect.end.y / OUT_CELL) + 1):
		for cx in range(floori(rect.position.x / OUT_CELL), floori(rect.end.x / OUT_CELL) + 1):
			for p in _minor_grid.get(Vector2i(cx, cz), []):
				if rect.has_point(p["pos"]):
					out.append(p)
	return out


func _outpost_in_cell(cx: int, cz: int) -> Dictionary:
	if _hash(cx, cz, 90) > 0.62:
		return {}
	var best := Vector2.ZERO
	var bs := 1.0e9
	for k in 4:
		var px := (cx + _hash(cx, cz, 91 + k * 2)) * OUT_CELL
		var pz := (cz + _hash(cx, cz, 92 + k * 2)) * OUT_CELL
		if absf(px) > HALF - 8000.0 or absf(pz) > HALF - 8000.0 or Vector2(px, pz).length() < 9000.0:
			continue
		var h := height(px, pz)
		if h < 8.0 or h > 1600.0:
			continue
		var sl := slope(px, pz, 60.0) + slope(px + 90.0, pz, 40.0) * 0.5
		if sl < bs:
			bs = sl
			best = Vector2(px, pz)
	if bs > 0.16:
		return {}
	# town-sized outposts are rarer; camps are one hut and a pad
	var r := _hash(cx, cz, 99)
	var size := "camp" if r < 0.55 else ("outpost" if r < 0.88 else "hamlet")
	var nm := "%s %s" % [OUT_PRE[int(_hash(cx, cz, 97) * OUT_PRE.size())], OUT_SUF[int(_hash(cx, cz, 98) * OUT_SUF.size())]]
	# about a third of the camps are raider camps: they stay off the map until found
	var raiders := size == "camp" and _hash(cx, cz, 95) < 0.36
	if raiders:
		nm = "Raiders at " + nm
	return {"kind": "outpost", "name": nm, "pos": best, "size": size, "n": int(_hash(cx, cz, 96) * 1000.0), "hostile": raiders}


## raider camps he has found out about (by sight, scan or a rumour): key = place_key(place). Survives a travel reload.
static var found_hostile := {}


static func place_key(pl: Dictionary) -> String:
	var q: Vector2 = pl["pos"]
	return "m%d_%d" % [roundi(q.x), roundi(q.y)]


## a place the charts may show: raider camps only once found
static func shown(pl: Dictionary) -> bool:
	return not pl.get("hostile", false) or found_hostile.has(place_key(pl))


func _cave_in_cell(cx: int, cz: int) -> Dictionary:
	if _hash(cx, cz, 80) > 0.5:
		return {}
	var bp := Vector2.ZERO
	var bs := 0.0
	for k in 4:
		var px := (cx + _hash(cx, cz, 81 + k * 2)) * CAVE_CELL
		var pz := (cz + _hash(cx, cz, 82 + k * 2)) * CAVE_CELL
		if absf(px) > HALF - 5000.0 or absf(pz) > HALF - 5000.0 or Vector2(px, pz).length() < 6000.0:
			continue
		var h := height(px, pz)
		if h < 20.0 or h > 2300.0:
			continue
		var sl := slope(px, pz, 150.0)
		if sl > bs:
			bs = sl
			bp = Vector2(px, pz)
	if bs < 0.24:
		return {}
	var seeds: Array = CAVE_SEEDS_ALL
	var ci := int(_hash(cx, cz, 83) * seeds.size()) % seeds.size()
	var nm := "%s %s" % [CAVE_PRE[int(_hash(cx, cz, 84) * CAVE_PRE.size())], CAVE_SUF[int(_hash(cx, cz, 85) * CAVE_SUF.size())]]
	return {"kind": "cave", "name": nm, "pos": bp, "cave_seed": seeds[ci], "minor": true}


## A dry, gentle spot to land near `p` (spiral out in 500 m steps, up to 40 km): no water or steep ground within
## 300 m. The generated ground window is built round it. Falls back to `p` clamped inside the map.
func landing_near(p: Vector2) -> Vector2:
	p = p.clamp(Vector2(-HALF + 2000.0, -HALF + 2000.0), Vector2(HALF - 2000.0, HALF - 2000.0))
	for ring in 81:
		var r := ring * 500.0
		var n := 1 if ring == 0 else mini(8 + ring * 4, 48)
		for k in n:
			var a := TAU * k / float(n)
			var q := p + Vector2(cos(a), sin(a)) * r
			if _landable(q):
				return q
	return p


func _landable(q: Vector2) -> bool:
	if absf(q.x) > HALF - 2000.0 or absf(q.y) > HALF - 2000.0:
		return false
	var h := height(q.x, q.y)
	if h < 8.0 or h > 1500.0:
		return false
	for a in 8:
		var ang := a * PI * 0.25
		var h2 := height(q.x + cos(ang) * 300.0, q.y + sin(ang) * 300.0)
		if h2 < 2.0 or absf(h2 - h) > 60.0:
			return false
	return true
