class_name ValleyScatter
extends RefCounted
## Pixel pivot phase 1: what grows and lies where in Sennet Wash (Lili / Sam). Emptiness is the design: the dry floor
## gets a few tufts and shrubs per hectare, the creek a ribbon of green, the cold forest stands thick. Chunks of 128 m
## are dressed when they come into view and dropped when they leave (PixelPieces batches). Same chunk = same plants.
## Hand-placed things (landmarks, the ship, lamps, the wreck and its debris trail, cairns to the cave) are in fixed().

const CH := 128.0

var g: PixelGround
var p: PixelPieces
var map: ValleyMap


func _init(ground: PixelGround, pieces: PixelPieces) -> void:
	g = ground
	p = pieces


func _pick(rng: RandomNumberGenerator, table: Array) -> String:
	var tot := 0.0
	for e in table:
		tot += e[1]
	var r := rng.randf() * tot
	for e in table:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return table[0][0]


const DRY_SMALL := [["dry_grass", 4.0], ["sage_bush", 2.5], ["yucca", 1.2], ["dead_shrub", 1.0], ["barrel_cactus", 0.4], ["prickly_pear", 0.5], ["tumbleweed", 0.3], ["bones", 0.05]]
const DRY_ROCK := [["boulder_a", 1.0], ["boulder_cracked", 1.0], ["boulder_banded", 0.8], ["slab_low", 0.8], ["rock_cleft", 0.6], ["rock_cluster", 1.0], ["flat_rock", 0.7], ["split_rock", 0.6], ["rubble_pile", 0.8]]
const WET_SMALL := [["dry_grass", 3.0], ["pampas", 2.5], ["yucca", 0.8], ["sage_bush", 1.0], ["clover", 0.8]]
const TREES := [["spruce", 4.5], ["pine", 3.5], ["birch", 1.6]]
const UNDER := [["fern", 3.0], ["moss_mound", 1.5], ["berry_bush", 1.2], ["clover", 1.5], ["pine_litter", 1.5], ["shelf_stump", 0.25], ["mossy_log", 0.25]]
const MEADOW := [["clover", 3.0], ["dry_grass", 2.5], ["fern", 1.6], ["berry_bush", 0.5], ["pampas", 0.6], ["moss_mound", 0.5]]
const F_ROCK := [["mossy_boulder", 1.5], ["granite_boulder", 1.0], ["slab_stack", 0.8]]


func _ok(x: float, z: float, clear := 0.0) -> bool:
	if Vector2(x, z).length() < ValleyMap.PAD_R + 14.0 + clear:
		return false
	if clear > 0.0 and Vector2(x, z).distance_to(ValleyMap.CLEARING) < ValleyMap.CLEARING_R + clear:
		return false
	if Vector2(x, z).distance_to(ValleyMap.WRECK) < 34.0 + clear:
		return false
	return x > ValleyMap.X0 + 4.0 and z > ValleyMap.Z0 + 4.0 and x < ValleyMap.X0 + ValleyMap.W - 4.0 and z < ValleyMap.Z0 + ValleyMap.D - 4.0


## dresses one chunk; small = also the tiny clutter (only when zoomed in enough to see it)
func dress(key: Vector2i, small: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, 77))
	var x0 := key.x * CH
	var z0 := key.y * CH
	p.begin_chunk(key)
	# big things first (trees, rocks), then the small ones
	var tries := 260
	for i in tries:
		var x := x0 + rng.randf() * CH
		var z := z0 + rng.randf() * CH
		var k := g.kinds_at(x, z)
		var forest := k.r
		if k.g > 0.03 or not _ok(x, z, 6.0):
			continue
		var y := g.height_at(x, z)
		var n := g.normal_at(x, z)
		var slope := 1.0 - n.y
		if forest > 0.45 and rng.randf() < forest * 0.95:
			var id := _pick(rng, TREES)
			if k.g > 0.0 or (g.kinds_at(x, z + 8.0).g > 0.02):
				id = "birch"
			p.add(id, Vector3(x, y, z), rng.randf_range(0.8, 1.2), rng.randf() < 0.5)
		elif slope > 0.18 or k.b > 0.3:
			if rng.randf() < 0.12:
				p.add(_pick(rng, DRY_ROCK if forest < 0.4 else F_ROCK), Vector3(x, y, z), rng.randf_range(0.7, 1.3), rng.randf() < 0.5)
		elif rng.randf() < 0.02:
			p.add(_pick(rng, DRY_ROCK if forest < 0.4 else F_ROCK), Vector3(x, y, z), rng.randf_range(0.6, 1.2), rng.randf() < 0.5)
		elif forest < 0.3 and rng.randf() < 0.008:
			# the odd tall one on the dry floor: a saguaro or a dead tree, landmarks of the emptiness
			p.add("saguaro" if rng.randf() < 0.6 else "dead_tree", Vector3(x, y, z), rng.randf_range(0.8, 1.15), rng.randf() < 0.5)
		elif forest < 0.5 and rng.randf() < 0.05 and g.kinds_at(x, z + 14.0).g > 0.02:
			p.add("acacia", Vector3(x, y, z), rng.randf_range(0.8, 1.1), rng.randf() < 0.5)
	if small:
		var smalls := 900
		for i in smalls:
			var x := x0 + rng.randf() * CH
			var z := z0 + rng.randf() * CH
			var k := g.kinds_at(x, z)
			if k.g > 0.05 or not _ok(x, z) or k.a > 0.5:
				continue
			var wet := 0.0
			for o in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
				wet = maxf(wet, g.kinds_at(x + o.x, z + o.y).g)
			var forest := k.r
			var y := g.height_at(x, z)
			var dc := Vector2(x, z).distance_to(ValleyMap.CLEARING)
			if dc < ValleyMap.CLEARING_R + 4.0:
				# the clearing: a soft meadow, thicker towards its edge, open in the middle round the lamps
				if rng.randf() < 0.35 + 0.45 * smoothstep(20.0, ValleyMap.CLEARING_R, dc):
					p.add(_pick(rng, MEADOW), Vector3(x, y, z), rng.randf_range(0.75, 1.2), rng.randf() < 0.5)
			elif forest > 0.4:
				if rng.randf() < 0.55 * forest:
					p.add(_pick(rng, UNDER), Vector3(x, y, z), rng.randf_range(0.75, 1.25), rng.randf() < 0.5)
			elif wet > 0.02:
				if rng.randf() < 0.75:
					p.add(_pick(rng, WET_SMALL), Vector3(x, y, z), rng.randf_range(0.7, 1.2), rng.randf() < 0.5)
			elif k.b < 0.3:
				# the dry floor: sparse on purpose
				if rng.randf() < 0.09:
					p.add(_pick(rng, DRY_SMALL), Vector3(x, y, z), rng.randf_range(0.7, 1.2), rng.randf() < 0.5)
	p.end_chunk()


## hand-placed: landmarks, the cliff band, the ship, lamps, the wreck + debris trail, cairns to the cave.
## Returns the glow lamps they carry: [Vector3 pos, Color, reach, flicker]
func fixed(pieces_parked_ship: bool) -> Array:
	var lamps := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	p.begin_chunk("fixed")
	var Y := func(x: float, z: float) -> float: return g.height_at(x, z)
	# landmarks on the rims (Wren: the mesa is "the Anvil", the arch "Widow's Gate")
	p.add("mesa_butte", Vector3(ValleyMap.MESA.x, Y.call(ValleyMap.MESA.x, ValleyMap.MESA.y), ValleyMap.MESA.y), 1.0)
	p.add("balanced_rock", Vector3(420, Y.call(420, -330), -330), 1.0)
	p.add("rock_arch", Vector3(-260, Y.call(-260, -380), -380), 1.0)
	p.add("hoodoo", Vector3(140, Y.call(140, -300), -300), 1.2)
	p.add("hoodoo", Vector3(980, Y.call(980, -420), -420), 1.0, true)
	# the cliff band along the south wall: cliff chunks every ~26 m along its foot, the cave under an overhang
	var cave_x: float = ValleyMap.CAVE.x
	var x := -500.0
	while x < 1300.0:
		var zc := ValleyMap.creek_z(x) * 0.35 + 240.0
		if absf(x - cave_x) > 30.0:
			p.add("cliff_chunk" if rng.randf() < 0.7 else "red_stump_rock", Vector3(x, Y.call(x, zc), zc), rng.randf_range(0.8, 1.1), rng.randf() < 0.5)
		x += rng.randf_range(20.0, 30.0)
	var cz := ValleyMap.creek_z(cave_x) * 0.35 + 236.0
	p.add("overhang_cave", Vector3(cave_x, Y.call(cave_x, cz), cz), 0.8)
	# cairns from the creek up to the cave (a trail you notice and follow)
	for i in 7:
		var t := float(i) / 6.0
		var cx := lerpf(360.0, cave_x - 14.0, t) + rng.randf_range(-4, 4)
		var czz := lerpf(ValleyMap.creek_z(360.0) - 12.0, cz - 16.0, t) + rng.randf_range(-4, 4)
		p.add("cairn", Vector3(cx, Y.call(cx, czz), czz), rng.randf_range(0.85, 1.1))
	# the parked Brask on the pad (a flat picture while nobody flies her)
	if pieces_parked_ship:
		p.add("brask_landed", Vector3(0, Y.call(0, 0), 0), 1.0)
	# pad lamps: posts round the square pad's edge (corners + mid sides), warm glow
	var posts := [Vector2(-34, -34), Vector2(0, -34), Vector2(34, -34), Vector2(34, 0), Vector2(34, 34), Vector2(0, 34), Vector2(-34, 34), Vector2(-34, 0)]
	for i in 8:
		var lp := Vector3(posts[i].x, 0, posts[i].y)
		lp.y = Y.call(lp.x, lp.z)
		p.add("lamp_post", lp, 1.0, i % 2 == 0)
		lamps.append([lp + Vector3(0, 3.7, 0), Color(1.0, 0.72, 0.42) * 1.3, 10.0, 0.03])
	# a few crates and a fence by the pad
	for e in [[Vector3(-38, 0, 30), "crate"], [Vector3(-36, 0, 31.5), "crate"], [Vector3(-37, 0, 33), "crate"], [Vector3(36, 0, -34), "fence"], [Vector3(39, 0, -31), "fence"]]:
		var v: Vector3 = e[0]
		v.y = Y.call(v.x, v.z)
		p.add(e[1], v, 1.0, rng.randf() < 0.5)
	# the wreck and its debris trail: scraps thin far out, thicker towards the hull (Grigor's trail idea)
	var w := ValleyMap.WRECK
	p.add("brask_wreck", Vector3(w.x, Y.call(w.x, w.y), w.y), 1.0)
	lamps.append([Vector3(w.x - 6, Y.call(w.x, w.y) + 2.0, w.y + 4), Color(1.0, 0.45, 0.15) * 2.4, 18.0, 0.45])
	var start := Vector2(260, -60)
	var n := 70
	for i in n:
		var t := pow(float(i) / float(n - 1), 0.7)
		var c := start.lerp(w - Vector2(48, 14), t) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (16.0 * (1.0 - t) + 4.0)
		var id: String = ["scrap_sheet", "rusty_pipe", "scrap_sheet", "crate", "rubble_pile"][rng.randi() % 5] if t > 0.35 else ["scrap_sheet", "rusty_pipe"][rng.randi() % 2]
		if rng.randf() < 0.2 + t * 0.8:
			p.add(id, Vector3(c.x, Y.call(c.x, c.y), c.y), rng.randf_range(1.0, 1.4 + t * 0.6), rng.randf() < 0.5)
	# the clearing up the creek: ground lanterns round it
	var cl := ValleyMap.CLEARING
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var lp := Vector3(cl.x + cos(a) * 34.0, 0, cl.y + sin(a) * 34.0)
		lp.y = Y.call(lp.x, lp.z)
		p.add("lamp_post", lp, 0.6, i % 2 == 1)
		lamps.append([lp + Vector3(0, 2.2, 0), Color(1.0, 0.7, 0.32) * 1.3, 11.0, 0.05])
	# the clearing's own furniture: mossy boulders and a stump at its rim, a log someone sat on by the lamps
	for e in [["mossy_boulder", 0.6, 36.0, 1.3], ["mossy_boulder", 2.2, 38.0, 1.0], ["granite_boulder", 3.9, 35.0, 1.1], ["shelf_stump", 5.0, 30.0, 1.0], ["mossy_log", 1.4, 22.0, 1.0], ["slab_stack", 4.6, 39.0, 0.9]]:
		var ex: float = cl.x + cos(e[1]) * e[2]
		var ez: float = cl.y + sin(e[1]) * e[2]
		p.add(e[0], Vector3(ex, Y.call(ex, ez), ez), e[3], rng.randf() < 0.5)
	# a ruined arch and boulders at the forest edge, a fallen log over the creek
	p.add("ruined_arch", Vector3(1560, Y.call(1560, 40), 40), 1.0)
	p.add("mossy_log", Vector3(1720, Y.call(1720, ValleyMap.creek_z(1720)), ValleyMap.creek_z(1720)), 1.2)
	p.end_chunk()
	return lamps
