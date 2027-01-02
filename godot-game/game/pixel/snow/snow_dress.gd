class_name SnowDress
extends RefCounted
## What stands in the snow land (12-31, Grigor: "Trees covered in snow and things like that"): the snow kit
## (blender/pixel_snow/snow_kit.py, pixel/snow/snow_pieces.json), placed by the lie of the land. Spruces laden with snow
## in loose stands, buried young ones round them, birches and dead trunks at the edges, wide open drifts between; capped
## rocks and tors on steep or high ground, ridges of blue ice and seracs on the frozen sea. Same seed per place.

const TREES := [["sno_spruce_a", 3.0], ["sno_spruce_b", 3.2], ["sno_spruce_c", 2.6], ["sno_ghost_a", 1.3], ["sno_ghost_b", 1.1]]
const EDGE := [["sno_sapling", 3.0], ["sno_birch_a", 1.0], ["sno_birch_b", 1.0], ["sno_snag", 0.7], ["sno_spruce_c", 1.0]]
const LONE := [["sno_ghost_a", 1.0], ["sno_snag", 1.2], ["sno_sapling", 2.0], ["sno_birch_b", 0.8], ["sno_log", 0.8]]
const ROCKS := [["sno_rock_a", 1.6], ["sno_rock_b", 1.6], ["sno_stone", 2.4], ["sno_tor", 0.35]]
const ICE := [["sno_ice_ridge", 3.0], ["sno_serac", 0.35], ["sno_drift_a", 1.5]]
const SMALL := [["sno_shrub_a", 1.6], ["sno_shrub_b", 1.6], ["sno_straw_a", 3.0], ["sno_straw_b", 3.0], ["sno_stone", 0.5]]
const BIG_DRIFT := [["sno_drift_a", 1.0], ["sno_drift_b", 1.0]]

static var waiting: Array = []      # chunks dressed before the pictures were here (the phone fetches them): done again then


## how thick the trees stand, 0 open .. 1 a stand (stands about 90 m across, a third of the land)
static func stand(pl: Planet, x: float, z: float) -> float:
	return smoothstep(0.55, 0.70, pl._tile(x * 0.5 + 170.0, z * 0.5 + 60.0).x * 0.7 + pl._tile(x * 2.0 + 40.0, z * 2.0 + 90.0).x * 0.3)


static func dress(s: ValleyScatter, key: Vector2i, small: bool, clear: Callable) -> void:
	var g: PixelGround = s.g
	var p: PixelPieces = s.p
	var pl: Planet = g.planet
	if not p.has("sno_spruce_a"):
		return
	if not p.art_here("snow"):
		if not waiting.has(key):
			waiting.append(key)
		return
	var ch := ValleyScatter.CH
	var x0 := key.x * ch
	var z0 := key.y * ch
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([posmod(key.x, int(Planet.STEP / ch)), posmod(key.y, int(Planet.STEP / ch)), 1231])        # (the same after a jump of the game's numbers)
	var big: Array = []
	var seen := pl.sights.in_square(x0, z0, ch)
	for i in 230:
		if i & 7 == 0:
			await s.breath()
		var x := x0 + rng.randf() * ch
		var z := z0 + rng.randf() * ch
		var roll := rng.randf()
		var k := rng.randf_range(0.8, 1.15)
		var flip := rng.randf() < 0.5
		var pick := rng.randf()
		if pl.snow_at(x, z) < 0.6:
			continue
		var v := pl.ground(x, z)
		if v.w > 0.0 and v.x > PlanetRecipe.SEA_Y:
			continue                                   # (a frozen river)
		if seen:
			var rm := pl.sights.room_at(x, z)
			if rm.x > 0.5 or rm.z > -2.5:
				continue
		var rise := sqrt(v.y * v.y + v.z * v.z)
		var id := ""
		var gap := 5.0
		if v.x <= PlanetRecipe.SEA_Y:
			if roll < 0.035:
				id = _of(pick, ICE)
				gap = 16.0
		else:
			var st := stand(pl, x, z) * (1.0 - smoothstep(330.0, 420.0, v.x))
			if rise > 0.42:
				if roll < 0.20:
					id = _of(pick, ROCKS)
					gap = 7.0
			elif st > 0.25 and roll < st * 0.60:
				id = _of(pick, TREES if st > 0.7 else EDGE)
				gap = 4.6
			elif roll < 0.012:
				id = _of(pick, LONE)
				gap = 9.0
			elif roll < 0.026:
				id = _of(pick, ROCKS)
				gap = 9.0
			elif roll < 0.040:
				id = _of(pick, BIG_DRIFT)
				gap = 10.0
		if id == "" or not clear.call(x, z, 6.0):
			continue
		var crowd := false
		for q in big:
			if Vector2(q.x - x, q.y - z).length_squared() < pow(minf(gap, q.z), 2.0):
				crowd = true
				break
		if crowd:
			continue
		big.append(Vector3(x, z, gap))
		p.add(id, Vector3(x, v.x, z), k, flip)
	if not small:
		return
	for i in 150:
		if i & 7 == 0:
			await s.breath()
		var x := x0 + rng.randf() * ch
		var z := z0 + rng.randf() * ch
		var pick := rng.randf()
		var k := rng.randf_range(0.75, 1.15)
		var flip := rng.randf() < 0.5
		# they show where the snow is thin: round the wind-swept places, not in the drifts
		if pl.snow_depth(x, z) > 0.34 or pl.snow_at(x, z) < 0.6:
			continue
		var v := pl.ground(x, z)
		if v.x <= PlanetRecipe.SEA_Y or v.w > 0.0 or not clear.call(x, z, -4.0):
			continue
		p.add(_of(pick, SMALL), Vector3(x, v.x, z), k, flip)


static func _of(r: float, table: Array) -> String:
	var tot := 0.0
	for e in table:
		tot += e[1]
	r *= tot
	for e in table:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return table[0][0]
