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
var land: WideLand = null    # dresses the chunks outside the valley (pixel/wide/wide_land.gd)
## walls you cannot walk through (outpost buildings): Rect2 in x, z
var solids: Array[Rect2] = []
var thin := 1.0             # Grigor 12-25 "does it need to be that thick?": groves and glades instead of one wall (link fthin=0 = old)
var trees_n := 0            # forest trees placed (for before/after counts)
var _grove: FastNoiseLite = null
var tree_gap := 4.0          # metres each forest tree keeps clear of the next (12-24 readability; link fspace=0 = old)
var old_market := false      # link ?mkt=0 brings back the Blender market (compare with Grigor's Gemini one)
var arch_domes := false             # link archdome=1: the arch's old hand-placed shadow domes
var doors: Array[Vector3] = []     # Halden: the step in front of each door (townsfolk walk to them)
## walk-in buildings: {id, cut, p (ground point), spec (the piece's "inside"), rect (outer walls, world xz)}
var inside: Array = []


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


const DRY_SMALL := [["dry_grass", 4.0], ["sage_bush", 2.5], ["yucca", 1.2], ["dead_shrub", 1.0], ["barrel_cactus", 0.4], ["prickly_pear", 0.5], ["tumbleweed", 0.3], ["bones", 0.05], ["nat_saltbush", 1.6], ["nat_barrelcacti", 0.5], ["nat_whips", 0.5], ["nat_bones", 0.03], ["dsr_brittle", 0.8], ["dsr_marigold", 0.7], ["dsr_agave", 0.5], ["dsr_cholla", 0.4], ["dsr_ocotillo", 0.3]]
const DRY_ROCK := [["boulder_a", 1.0], ["boulder_cracked", 1.0], ["boulder_banded", 0.8], ["slab_low", 0.8], ["rock_cleft", 0.6], ["rock_cluster", 1.0], ["flat_rock", 0.7], ["split_rock", 0.6], ["rubble_pile", 0.8], ["nat_boulders", 0.9], ["nat_slabs", 0.7]]
const WET_SMALL := [["reeds_a", 2.2], ["reeds_b", 2.2], ["tall_grass_a", 1.6], ["tall_grass_b", 1.4], ["meadow_grass_a", 1.2], ["dry_grass", 1.5], ["pampas", 1.5], ["yucca", 0.5], ["sage_bush", 0.6], ["clover", 0.6]]
const TREES := [["spruce", 4.5], ["pine", 3.5], ["birch", 1.6]]
const UNDER := [["fern", 3.0], ["moss_mound", 1.5], ["berry_bush", 1.2], ["clover", 1.5], ["pine_litter", 1.5], ["shelf_stump", 0.25], ["mossy_log", 0.25]]
const MEADOW := [["meadow_grass_a", 3.0], ["meadow_grass_b", 3.0], ["meadow_grass_c", 3.0], ["tall_grass_a", 1.2], ["tall_grass_b", 1.0], ["meadow_flowers", 1.6], ["clover", 1.5], ["fern", 1.2], ["berry_bush", 0.4], ["moss_mound", 0.4]]
const F_ROCK := [["mossy_boulder", 1.5], ["granite_boulder", 1.0], ["slab_stack", 0.8]]
## round 9 forest kit: a hunters' camp by the creek below the clearing and the footbridge over to it (kept clear of trees)
const HUNT_CAMP := Vector2(1846, 193)
const BRIDGE_X := 1833.0
## round 10 forest landmarks (PC-rendered): [id, x, z, room kept clear of trees, flip]; each a thing to find and
## remember in the trees (the fallen giant, the spring, the nest stump...)
const FOREST_MARKS := [["fn_fallen", 1700.0, 70.0, 7.0, false], ["fn_spring", 1980.0, 95.0, 3.0, false],
	["fn_snag", 1760.0, 165.0, 2.0, false], ["fn_erratic", 1620.0, 30.0, 4.5, false], ["fn_burrow", 1950.0, 190.0, 2.5, true],
	["fn_nest", 2010.0, 160.0, 2.0, false], ["fn_rootarch", 1480.0, 120.0, 4.0, false], ["fn_ferns", 1870.0, 178.0, 2.0, false],
	["fn_ferns", 1992.0, 122.0, 2.0, true],
	# round 13a working woods (woods.py): a logging site, a hunter's blind, a hollow trunk, signs of game
	["wd_logpile", 1420.0, 40.0, 4.0, false], ["wd_sawhorse", 1428.0, 48.0, 2.0, false], ["wd_moss", 1520.0, 20.0, 3.0, false],
	["wd_blind", 1560.0, 60.0, 3.0, false], ["wd_stump", 1660.0, 120.0, 2.0, false], ["wd_antlers", 1730.0, 110.0, 1.5, true],
	["wd_hollow", 1814.0, 52.0, 3.0, false], ["wd_bramble", 2060.0, 130.0, 2.0, false]]
## round 10 first-wave ruins "Old Sennet" (east of the cave butte: its violet glyphs match the cave's)
const MARKET := Rect2(37, -36, 14, 13)   # the traders' square west of the hab (round 11)
const FARM := Rect2(76, 8, 48, 24)     # Halden's dry farm south of the road (round 11)
const RUINS := Vector2(575, -20)
## walkable decks (the footbridge): {c: ground point of its middle, half: half span (m, along z), w: half width, h: arch}
var decks: Array = []


func _ok(x: float, z: float, clear := 0.0) -> bool:
	if ValleyMap.OUTPOST.grow(4.0 + clear).has_point(Vector2(x, z)):
		return false
	if Vector2(x, z).length() < ValleyMap.PAD_R + 14.0 + clear:
		return false
	if clear > 0.0 and Vector2(x, z).distance_to(ValleyMap.CLEARING) < ValleyMap.CLEARING_R + clear:
		return false
	if Vector2(x, z).distance_to(ValleyMap.WRECK) < 34.0 + clear:
		return false
	if clear > 0.0 and Vector2(x, z).distance_to(RUINS) < 30.0 + clear:
		return false
	if clear > 0.0:
		for m in FOREST_MARKS:
			# a small glade, open towards the camera (south-west): tall crowns in front would hide the thing
			var mc := Vector2(m[1], m[2])
			if Vector2(x, z).distance_to(mc) < float(m[3]) + clear or Vector2(x, z).distance_to(mc + Vector2(-7.0, 7.0)) < float(m[3]) + 8.0 + clear:
				return false
	if clear > 0.0 and (Vector2(x, z).distance_to(HUNT_CAMP) < 9.0 + clear or Vector2(x, z).distance_to(Vector2(BRIDGE_X, ValleyMap.creek_z(BRIDGE_X))) < 8.0 + clear):
		return false
	if ValleyMap.BUTTE.grow(1.0).has_point(Vector2(x, z)) or ValleyMap.LEDGE.grow(clear).has_point(Vector2(x, z)):      # (_cover dresses it)
		return false
	# the cairn trail from Halden's road to the slot canyon stays open (the Find Kesh walk stopped on rocks 4 times)
	var ca := Vector2(186.0, -17.0)
	var cb := Vector2(ValleyMap.CAVE.x - 11.0, ValleyMap.CAVE.y + 8.0)
	if Geometry2D.get_closest_point_to_segment(Vector2(x, z), ca, cb).distance_to(Vector2(x, z)) < 3.5 + clear:
		return false
	if FARM.grow(3.0 + clear).has_point(Vector2(x, z)) or MARKET.grow(3.0 + clear).has_point(Vector2(x, z)):
		return false
	return x > ValleyMap.X0 + 4.0 and z > ValleyMap.Z0 + 4.0 and x < ValleyMap.X0 + ValleyMap.W - 4.0 and z < ValleyMap.Z0 + ValleyMap.D - 4.0


## Grigor 12-25: thinner forest. Trees stand in groves with open glades between them (a slow world noise, ~60 m
## across), the deep inside thins more than the edge, and the edge facing the dry valley stays full so the forest
## still reads as a forest from outside. Same seed per place: the same groves every visit.
func _grove_keeps(x: float, z: float, forest: float, rng: RandomNumberGenerator) -> bool:
	var edge := 1.0 - smoothstep(0.55, 0.8, forest)     # 1 at the forest's edge, 0 deep inside
	var keep := grove_at(x, z)                          # glades where the noise is low
	keep = lerpf(keep, 1.0, edge * 0.6)                 # the edge stays mostly full
	keep *= lerpf(0.72, 1.0, edge)                      # inside a grove, a few gaps between crowns
	return rng.randf() < lerpf(1.0, keep, thin)


## 0 in a glade, 1 in a grove (the slow noise only; the far canopy in ground.gdshader reads it from grove_map())
func grove_at(x: float, z: float) -> float:
	if _grove == null:
		_grove = FastNoiseLite.new()
		_grove.seed = 4711
		_grove.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_grove.frequency = 1.0 / 70.0
		_grove.fractal_octaves = 2
	if not WideMap.in_valley(x, z):          # the valley's groves mirrored on, as land_grove_uv draws them
		x = ValleyMap.X0 + absf(fposmod((x - ValleyMap.X0) / ValleyMap.W + 1.0, 2.0) - 1.0) * ValleyMap.W
		z = ValleyMap.Z0 + absf(fposmod((z - ValleyMap.Z0) / ValleyMap.D + 1.0, 2.0) - 1.0) * ValleyMap.D
	return smoothstep(-0.28, -0.02, _grove.get_noise_2d(x, z))


## the groves over the whole valley, 16 m a texel (192 x 96, R8): the far canopy past the height buffer opens the same glades
func grove_map() -> ImageTexture:
	var w := int(ValleyMap.W / 16.0)
	var d := int(ValleyMap.D / 16.0)
	var img := Image.create(w, d, false, Image.FORMAT_R8)
	for j in d:
		for i in w:
			img.set_pixel(i, j, Color(grove_at(ValleyMap.X0 + (i + 0.5) * 16.0, ValleyMap.Z0 + (j + 0.5) * 16.0), 0, 0))
	return ImageTexture.create_from_image(img)


## dresses one chunk; small = also the tiny clutter (only when zoomed in enough to see it)
func dress(key: Vector2i, small: bool) -> void:
	if land != null and land.on and not WideMap.in_valley((key.x + 0.5) * CH, (key.y + 0.5) * CH):
		land.dress(self, key, small)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, 77))
	var x0 := key.x * CH
	var z0 := key.y * CH
	p.begin_chunk(key)
	# big things first (trees, rocks), then the small ones
	var tries := 260
	var trees_here: Array = []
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
			# Grigor 12-24 forest drive ("hard to tell apart ... the pixels just mix up together"): trees dropped at
			# random clumped into crowns over crowns. Each keeps a little room of its own now (link fspace=0 = old)
			var crowd := false
			for q in trees_here:
				if (q as Vector2).distance_squared_to(Vector2(x, z)) < tree_gap * tree_gap:
					crowd = true
					break
			if crowd:
				continue
			if thin > 0.0 and not _grove_keeps(x, z, forest, rng):
				continue
			trees_here.append(Vector2(x, z))
			trees_n += 1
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
			p.add(["saguaro", "saguaro", "dead_tree", "nat_dead", "nat_spike", "dsr_yuccatree", "dsr_yuccatree"][rng.randi() % 7], Vector3(x, y, z), rng.randf_range(0.8, 1.15), rng.randf() < 0.5)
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
	_grass(rng, x0, z0, small)
	p.end_chunk()


const GRASS := [["meadow_grass_a", 3.0], ["meadow_grass_b", 3.0], ["meadow_grass_c", 3.0], ["tall_grass_a", 0.5], ["meadow_flowers", 0.7]]
const TO_CAM := Vector2(-0.7071, 0.7071)   # ground direction towards the fixed camera (yaw -45)
const BANK := [["reeds_a", 3.0], ["reeds_b", 3.0], ["tall_grass_a", 1.2], ["tall_grass_b", 1.2], ["meadow_grass_b", 0.8]]


## Blender meadow pieces, thick where the ground is green: a real meadow in the clearing (open round the lamps in the
## middle), grass along the forest floor's edges, and reed beds on the creek banks (gaps where the noise says so).
## Small quads in the same MultiMesh as the chunk's other Blender pieces: one draw.
func _grass(rng: RandomNumberGenerator, x0: float, z0: float, small: bool) -> void:
	var dc0 := Vector2(x0 + CH * 0.5, z0 + CH * 0.5).distance_to(ValleyMap.CLEARING)
	if small and dc0 < ValleyMap.CLEARING_R + CH:
		for i in 1500:
			var x := x0 + rng.randf() * CH
			var z := z0 + rng.randf() * CH
			var dc := Vector2(x, z).distance_to(ValleyMap.CLEARING)
			if dc > ValleyMap.CLEARING_R + 6.0 or g.kinds_at(x, z).g > 0.05:
				continue
			if rng.randf() > 0.25 + 0.75 * smoothstep(9.0, 30.0, dc):
				continue
			var id := _pick(rng, GRASS)
			if dc > ValleyMap.CLEARING_R - 4.0 and rng.randf() < 0.4:
				id = "tall_grass_b"
			p.add(id, Vector3(x, g.height_at(x, z), z), rng.randf_range(0.8, 1.25), rng.randf() < 0.5)
	# creek banks: walk the creek through this chunk, a reed bed each side just past the water
	for i in 640:
		var x := x0 + rng.randf() * CH
		if not ValleyMap.creek_on(x):
			continue
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var z := ValleyMap.creek_z(x) + side * (rng.randf_range(5.2, 8.0) + absf(rng.randfn(0.0, 1.6)))
		if z < z0 or z >= z0 + CH or not _ok(x, z):
			continue
		if g.kinds_at(x, z).g > 0.05:
			continue
		if sin(x * 0.045 + side * 1.7) + 0.6 * sin(x * 0.13) < -0.35:
			continue                 # gaps in the reed bed: a way down to the water
		# on the near bank the ground rises towards the camera and would bury the reeds: stand them on the lip
		var q := Vector2(x, z)
		var qy := g.height_at(x, z)
		for d: float in [1.0, 2.0, 3.0, 4.5]:
			var r: Vector2 = Vector2(x, z) + TO_CAM * d
			var ry: float = g.height_at(r.x, r.y)
			if ry > qy + 0.3:
				q = r
				qy = ry
		p.add(_pick(rng, BANK), Vector3(q.x, qy, q.y), rng.randf_range(0.85, 1.2), rng.randf() < 0.5)


## the clearing's camp fire (by the log at the same bearing)
static func camp_fire() -> Vector2:
	return ValleyMap.CLEARING + Vector2(cos(1.4), sin(1.4)) * 18.0


## hand-placed: landmarks, the cliff band, the ship, lamps, the wreck + debris trail, cairns to the cave.
## Returns the glow lamps they carry: [Vector3 pos, Color, reach, flicker]
func fixed(pieces_parked_ship: bool) -> Array:
	var lamps := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	p.begin_chunk("fixed", 200.0)      # (12-23: grouped by 200 m cell, streamed by distance: video memory)
	var Y := func(x: float, z: float) -> float: return g.height_at(x, z)
	# landmarks on the rims (Wren: the mesa is "the Anvil", the arch "Widow's Gate")
	p.add("mesa_butte", Vector3(ValleyMap.MESA.x, Y.call(ValleyMap.MESA.x, ValleyMap.MESA.y), ValleyMap.MESA.y), 1.0)
	p.add("balanced_rock", Vector3(420, Y.call(420, -330), -330), 1.0)
	p.add("rock_arch", Vector3(-260, Y.call(-260, -380), -380), 1.0)
	# Grigor 12-21 (recording at Widow's Gate): it cast no shadow and he walked through its legs. The picture's
	# feet stand at these ground points (its foot pixels projected through the game camera): solid legs, and
	# shadow shapes for the legs and the span 20 m up (light passes under it)
	var back := Vector2(0.70711, -0.70711) * 6.2     # the shapes stand just behind the picture's plane (away from the
	var lf := Vector2(-268.6, -390.6) + back          # camera), so the rock the picture shows is not inside its own shadow
	var rf := Vector2(-253.4, -372.2) + back
	# 12-23: the arch's own top card now carries its underside (G), so its shadow has the opening under the span; the
	# hand-placed domes stay only for the old picture (link archdome=1)
	if p.piece("rock_arch").get("top", {}).is_empty() or arch_domes:
		p.caster(Vector3(lf.x, Y.call(lf.x, lf.y), lf.y), 4.6, 21.0)
		p.caster(Vector3(rf.x, Y.call(rf.x, rf.y), rf.y), 4.8, 22.0)
		for k in [0.22, 0.4, 0.6, 0.78]:
			var sp: Vector2 = lf.lerp(rf, k)
			p.caster(Vector3(sp.x, Y.call(sp.x, sp.y) + 19.5 + 3.0 * (1.0 - k), sp.y), 4.2, 6.5)
	for ft in [lf - back * 0.8, rf - back * 0.8]:       # the legs' feet, solid
		solids.append(Rect2(ft.x - 3.2, ft.y - 3.2, 6.4, 6.4))
	p.add("hoodoo", Vector3(140, Y.call(140, -300), -300), 1.2)
	p.add("hoodoo", Vector3(980, Y.call(980, -420), -420), 1.0, true)
	# round 9 (rendered on Grigor's PC): "the Chimneys", three hoodoos between Halden and the cave butte; a small arch
	# east along the north floor; a balanced rock and a dead tree out west of the pad; bones on the way to the wreck
	for h in [[300.0, -150.0, 1.0, false], [309.0, -157.0, 0.8, true], [294.0, -161.0, 0.65, false]]:
		p.add("nat_hoodoo", Vector3(h[0], Y.call(h[0], h[1]), h[1]), h[2], h[3])
	p.add("nat_arch", Vector3(640, Y.call(640, -120), -120), 1.0)
	p.add("nat_balanced", Vector3(-150, Y.call(-150, -110), -110), 1.0)
	p.add("nat_dead", Vector3(-118, Y.call(-118, -96), -96), 1.1)
	p.add("nat_bones", Vector3(1010, Y.call(1010, -232), -232), 1.0, true)
	p.add("nat_dead", Vector3(1046, Y.call(1046, -214), -214), 0.95)
	# the cliff band along the south wall: cliff chunks every ~26 m along its foot
	var x := -500.0
	while x < 1300.0:
		var zc := ValleyMap.creek_z(x) * 0.35 + 240.0
		p.add("cliff_chunk" if rng.randf() < 0.7 else "red_stump_rock", Vector3(x, Y.call(x, zc), zc), rng.randf_range(0.8, 1.1), rng.randf() < 0.5)
		x += rng.randf_range(20.0, 30.0)
	# round 7: cairns from the east end of Halden's road out to the butte's slot canyon (a trail you notice and follow)
	for i in 8:
		var t := float(i) / 7.0
		var cx := lerpf(186.0, ValleyMap.CAVE.x - 11.0, t) + rng.randf_range(-3, 3)
		var czz := lerpf(-17.0, ValleyMap.CAVE.y + 8.0, t) + rng.randf_range(-3, 3)
		p.add("cairn", Vector3(cx, Y.call(cx, czz), czz), rng.randf_range(0.85, 1.1))
	# the parked Brask on the pad (a flat picture while nobody flies her)
	if pieces_parked_ship:
		p.add("brask_landed", Vector3(0, Y.call(0, 0), 0), 1.0)
	# pad lights: flush fixtures in the kerb (drawn by the ground), each throwing a low warm pool of light
	for i in 8:
		var side := i / 2
		var t := -16.0 + 32.0 * float(i % 2)
		var e2: Vector2 = [Vector2(t, -32.1), Vector2(32.1, t), Vector2(-t, 32.1), Vector2(-32.1, -t)][side]
		var lp := Vector3(e2.x, Y.call(e2.x, e2.y) + 0.4, e2.y)
		lamps.append([lp, Color(1.0, 0.70, 0.36) * 1.1, 9.0, 0.0])
	# cargo waiting by the pad for the next ship (the only things beside it)
	for e in [[Vector3(-38, 0, 30), "crate"], [Vector3(-36, 0, 31.5), "crate"], [Vector3(-37, 0, 33), "crate"]]:
		var v: Vector3 = e[0]
		v.y = Y.call(v.x, v.z)
		p.add(e[1], v, 1.0, rng.randf() < 0.5)
	# the wreck and its debris trail: scraps thin far out, thicker towards the hull (Grigor's trail idea)
	var w := ValleyMap.WRECK
	p.add("brask_wreck", Vector3(w.x, Y.call(w.x, w.y), w.y), 1.0)
	# round 10 crash-site kit (Grigor's PC): she came in from the west-southwest along the furrow and slid to a stop;
	# a wing and a strut tore off early, the engine pod and a seat were thrown on ahead, the cargo pod split by her
	# south flank, the flight recorder lies near it (Juno's salvage job), its red light still blinking at night.
	# Spots are clear of the hull's top-down outline (brask_wreck_hb: hull spans about x -30..30, z -24..21).
	for e in [["wreck_wing", -42.0, -15.0, false], ["wreck_strut", -36.0, -22.0, true], ["wreck_pod", 38.0, -6.0, false],
			["wreck_seat", 20.0, -32.0, true], ["wreck_cargo", 14.0, 24.0, false], ["wreck_recorder", 4.0, 22.5, false],
			["wreck_plates", 33.0, 12.0, true], ["wreck_plates", -34.0, 4.0, false], ["wreck_scorch", 28.0, 6.0, false],
			# round 13b (wreck2.py): the furrow she ploughed, the drogue chute that tore loose before it, what spilled and
			# what people did after: the survivors' SOS on the open ground south of her, scavengers' cache
			["wreck_furrow", -48.0, 9.0, false], ["wreck_drogue", -62.0, -4.0, false], ["wreck_loom", 34.0, -16.0, true],
			["wreck_rations", 22.0, 30.0, false], ["wreck_canopy", 41.0, 21.0, false], ["wreck_tank", -27.0, 30.0, true],
			["wreck_scavtarp", 46.0, -27.0, false], ["wreck_sos", 2.0, 42.0, false]]:
		var wx: float = w.x + float(e[1])
		var wz: float = w.y + float(e[2])
		p.add(e[0], Vector3(wx, Y.call(wx, wz), wz), 1.0, e[3])
	lamps.append([Vector3(w.x + 4.0, Y.call(w.x + 4.0, w.y + 22.5) + 0.5, w.y + 22.5), Color(1.0, 0.15, 0.10) * 0.5, 3.0, 0.0])
	solids.append(Rect2(w.x + 46.0 - 1.3, w.y - 27.0 - 0.5, 2.6, 1.0))      # the scavengers' cache crates
	lamps.append([Vector3(w.x - 6, Y.call(w.x, w.y) + 2.0, w.y + 4), Color(1.0, 0.45, 0.15) * 2.4, 18.0, 0.45])
	var start := Vector2(260, -60)
	var n := 70
	for i in n:
		var t := pow(float(i) / float(n - 1), 0.7)
		var c := start.lerp(w - Vector2(48, 14), t) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (16.0 * (1.0 - t) + 4.0)
		var id: String = ["scrap_sheet", "rusty_pipe", "scrap_sheet", "crate", "rubble_pile"][rng.randi() % 5] if t > 0.35 else ["scrap_sheet", "rusty_pipe"][rng.randi() % 2]
		if rng.randf() < 0.2 + t * 0.8:
			p.add(id, Vector3(c.x, Y.call(c.x, c.y), c.y), rng.randf_range(1.0, 1.4 + t * 0.6), rng.randf() < 0.5)
	# the clearing up the creek: someone camps here (a fire ring by the log they sit on), no lamps
	var cl := ValleyMap.CLEARING
	var fire := camp_fire()
	p.add("camp_fire", Vector3(fire.x, Y.call(fire.x, fire.y), fire.y), 1.0)
	lamps.append([Vector3(fire.x, Y.call(fire.x, fire.y) + 0.6, fire.y), Color(1.0, 0.55, 0.22) * 1.4, 11.0, 0.35, false, true])     # 12-20: was 2.0 (burnt out white at night)
	# the clearing's own furniture: mossy boulders and a stump at its rim, a log someone sat on by the lamps
	for e in [["mossy_boulder", 0.6, 36.0, 1.3], ["mossy_boulder", 2.2, 38.0, 1.0], ["granite_boulder", 3.9, 35.0, 1.1], ["shelf_stump", 5.0, 30.0, 1.0], ["mossy_log", 1.4, 22.0, 1.0], ["slab_stack", 4.6, 39.0, 0.9]]:
		var ex: float = cl.x + cos(e[1]) * e[2]
		var ez: float = cl.y + sin(e[1]) * e[2]
		p.add(e[0], Vector3(ex, Y.call(ex, ez), ez), e[3], rng.randf() < 0.5)
	_forest_kit(lamps, Y)
	_ruins(lamps, Y)
	_creek_kit(Y)
	_infra(lamps, Y)
	_vehicles(lamps, Y)
	_cave_props(lamps, Y)
	_market(lamps, Y)
	_farm(Y)
	_wild_signs(Y)
	_security(lamps, Y)
	_pad_kit(lamps, Y)
	_street(lamps, Y)
	_ground_dressing(Y)
	_canyon(Y)
	_relics(Y)
	_pens(Y)
	_geology(Y)
	_yards(Y)
	_trail_kit(Y)
	_creek_life(Y)
	_salt_flats(Y)
	# a ruined arch and boulders at the forest edge, a fallen log over the creek
	p.add("ruined_arch", Vector3(1560, Y.call(1560, 40), 40), 1.0)
	p.add("mossy_log", Vector3(1720, Y.call(1720, ValleyMap.creek_z(1720)), ValleyMap.creek_z(1720)), 1.2)
	_halden(lamps, Y)
	p.end_chunk()
	_cave(Y)
	return lamps


## round 9 forest kit (rendered on Grigor's PC): an arched footbridge over the creek below the clearing, a hunters'
## camp on the north bank (lean-to, log benches round a cold fire ring, woodpile, a stump with the axe still in it),
## a tree stand watching the clearing from its north edge, a fairy ring of mushrooms that glow faintly at night, and
## trail posts along the worn path up the creek (the path leads here; Grigor's world-trails idea).
func _forest_kit(lamps: Array, Y: Callable) -> void:
	var cz := ValleyMap.creek_z(BRIDGE_X)
	var bk := 1.3                                 # drawn 12 m: x1.3 so both ends land on dry bank (the wet band is ~15 m)
	var by := (float(Y.call(BRIDGE_X, cz - 6.2 * bk)) + float(Y.call(BRIDGE_X, cz + 6.2 * bk))) * 0.5
	p.add("for_bridge_ns", Vector3(BRIDGE_X, by, cz), bk)
	decks.append({"c": Vector3(BRIDGE_X, by, cz), "half": 6.0 * bk, "w": 0.72 * bk, "h": 1.0 * bk, "top": 0.15 * bk})
	var hc := HUNT_CAMP
	for e in [["for_leanto", -2.0, 2.5, false], ["for_logbench", 4.0, -1.0, false], ["for_woodpile", -6.0, -1.5, false],
			["for_stump", 2.0, 5.5, true], ["for_shrooms", -5.5, -7.0, false]]:
		var ex: float = hc.x + float(e[1])
		var ez: float = hc.y + float(e[2])
		p.add(e[0], Vector3(ex, Y.call(ex, ez), ez), 1.0, e[3])
	solids.append(Rect2(hc.x - 3.8, hc.y + 1.3, 3.6, 2.4))     # the lean-to (woodpile, stump, stand: V3Props trunks/rocks)
	# the tree stand on the clearing's north rim, looking south over it
	var st := ValleyMap.CLEARING + Vector2(cos(4.4), sin(4.4)) * 44.0
	p.add("for_stand", Vector3(st.x, Y.call(st.x, st.y), st.y), 1.0)
	for m in FOREST_MARKS:
		p.add(m[0], Vector3(m[1], Y.call(m[1], m[2]), m[2]), 1.0, m[4])
	# a second mushroom ring deeper in, east of the clearing (they glow: someone might follow them at night)
	var sh := ValleyMap.CLEARING + Vector2(58.0, -12.0)
	p.add("for_shrooms", Vector3(sh.x, Y.call(sh.x, sh.y), sh.y), 1.1, true)
	lamps.append([Vector3(sh.x, Y.call(sh.x, sh.y) + 0.3, sh.y), Color(0.45, 0.75, 1.0) * 0.35, 4.0, 0.0])
	lamps.append([Vector3(hc.x - 5.5, Y.call(hc.x - 5.5, hc.y - 7.0) + 0.3, hc.y - 7.0), Color(0.45, 0.75, 1.0) * 0.3, 3.5, 0.0])
	# trail posts every ~70 m along the worn path up the creek, on its south side
	var pts := [Vector2(1300, 60), Vector2(1600, 90), Vector2(1840, 130)]
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b) / 70.0)
		var side := (b - a).normalized().orthogonal() * -2.0
		for k in n:
			var q := a.lerp(b, (k + 1.0) / (n + 1.0)) + side
			p.add("for_marker", Vector3(q.x, Y.call(q.x, q.y), q.y), 1.0)


## round 10 first-wave ruins (PC-rendered): a dome shell broken open towards the camera, wall runs, a lone door with a
## glyph on its lintel, a toppled colonnade, a glyph plate by the dome's mouth, a leaning comm pylon, a buried tank and
## steps going down into the sand. The violet glyphs glow faintly at night (same family as Lowhollow's).
func _ruins(lamps: Array, Y: Callable) -> void:
	var r := RUINS
	for e in [["ruin_dome", 0.0, -5.0, false], ["ruin_wall", -15.0, 8.0, false], ["ruin_wall", 15.0, 12.0, true],
			["ruin_door", -9.0, -14.0, false], ["ruin_columns", 13.0, -10.0, false], ["ruin_plate", -4.0, 6.0, false],
			["ruin_pylon", -27.0, -10.0, false], ["ruin_tank", 23.0, 2.0, true], ["ruin_stairs", 5.0, 14.0, false]]:
		var ex: float = r.x + float(e[1])
		var ez: float = r.y + float(e[2])
		p.add(e[0], Vector3(ex, Y.call(ex, ez), ez), 1.0, e[3])
	for g in [[-4.0, 6.0, 0.9], [-9.0, -14.0, 2.8]]:
		var gx: float = r.x + g[0]
		var gz: float = r.y + g[1]
		lamps.append([Vector3(gx, Y.call(gx, gz) + g[2], gz + 0.4), Color(0.62, 0.42, 0.95) * 0.35, 3.5, 0.0])
	# a survey team's camp by the ruins (the camp kit: same pieces the captain can pitch himself)
	var c := r + Vector2(-20.0, 18.0)
	for e in [["cmp_tent", 0.0, 0.0], ["cmp_tarp", 4.5, 1.0], ["cmp_chair", 4.0, 0.6], ["cmp_stove", 5.2, -0.4],
			["cmp_case", 2.4, 2.2], ["cmp_solar", -3.0, 1.5], ["cmp_lantern", 2.2, -1.6], ["cmp_beacon", -2.5, -2.5]]:
		var ex: float = c.x + float(e[1])
		var ez: float = c.y + float(e[2])
		p.add(e[0], Vector3(ex, Y.call(ex, ez), ez), 1.0)
	lamps.append([Vector3(c.x + 2.6, Y.call(c.x + 2.2, c.y - 1.6) + 1.7, c.y - 1.6), Color(1.0, 0.72, 0.40) * 0.9, 7.0, 0.0])
	lamps.append([Vector3(c.x - 2.5, Y.call(c.x - 2.5, c.y - 2.5) + 3.2, c.y - 2.5), Color(1.0, 0.62, 0.20) * 0.4, 4.0, 0.0])
	solids.append(Rect2(c.x - 1.3, c.y - 1.3, 2.6, 2.6))     # the tent


## round 10 creek kit (PC-rendered): the seep pool is where Halden fishes and draws water: a plank jetty out over the
## pool (walk out on it), an upturned skiff on trestles, a fish trap, a drying rack, a hand pump with its pipe in the
## water; stepping stones over the creek where the worn path meets it; flood depth posts; a driftwood tangle at a bend.
func _creek_kit(Y: Callable) -> void:
	# the pool's north shore is low and flat (the south side climbs the valley wall): jetty and gear go there
	var pl := ValleyMap.POOL
	var at := func(a: float, r: float) -> Vector3:
		var x := pl.x + cos(deg_to_rad(a)) * r
		var z := pl.y + sin(deg_to_rad(a)) * r
		return Vector3(x, Y.call(x, z), z)
	var jc: Vector3 = at.call(270.0, 40.5)
	jc.y = Y.call(jc.x, jc.z - 3.4)                  # the jetty's land end sits on the bank
	p.add("crk_jetty", jc, 1.0)
	decks.append({"c": jc, "half": 3.4, "w": 0.75, "h": 0.0, "top": 0.58})
	for e in [["crk_skiff", 255.0, 49.0, false], ["crk_trap", 282.0, 44.5, true], ["crk_rack", 297.0, 51.0, false],
			["crk_intake", 246.0, 45.0, false]]:
		p.add(e[0], at.call(e[1], e[2]), 1.0, e[3])
	# stepping stones out over the shallows of the pool's flat north-west shore (in the creek channel the banks in
	# front hid the lower half of a long north-south picture)
	var sc: Vector3 = at.call(300.0, 44.0)
	sc.y += 0.3
	p.add("crk_stones", sc, 1.3)
	decks.append({"c": sc, "half": 4.4, "w": 0.6, "h": 0.0, "top": 0.32})
	# desert willows where the creek keeps the ground damp (the one soft tree of the dry valley), dry washes on flats
	for wx in [310.0, 470.0, 830.0, 1120.0]:
		var wz := ValleyMap.creek_z(wx) + (-11.0 if int(wx) % 20 == 10 else 11.0)
		p.add("dsr_willow", Vector3(wx, Y.call(wx, wz), wz), 1.0, int(wx) % 3 == 0)
	for q in [Vector2(-90, 92), Vector2(240, 96), Vector2(640, 64), Vector2(-260, -20)]:
		p.add("dsr_wash", Vector3(q.x, Y.call(q.x, q.y), q.y), 1.0)
	var px := 700.0
	var pz := ValleyMap.creek_z(px) + 2.5
	p.add("crk_posts", Vector3(px, Y.call(px, pz), pz), 1.0)
	var dx := 1000.0
	var dz := ValleyMap.creek_z(dx) - 7.0
	p.add("crk_drift", Vector3(dx, Y.call(dx, dz), dz), 1.0, true)


## round 13e the west salt flats (PC-rendered): salt cutters work the white crust west of the pad. A drying wall of
## cut blocks, a loaded hand sled, evaporation pans with pink brine, a raked heap with its tools, the cutters' shade,
## pressure ridges in the crust, a wind-carved salt pillar out on its own and a first-wave survey pole further out.
func _salt_flats(Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, flip := false, sc := 1.0) -> void:
		if _ok(x, z, 1.0):
			p.add(id, Vector3(x, Y.call(x, z), z), sc, flip)
	put.call("sf_shade", -318.0, -92.0)
	put.call("sf_blocks", -312.0, -86.0, true)
	put.call("sf_sled", -306.0, -91.0)
	put.call("sf_rake", -326.0, -84.0)
	put.call("sf_pans", -334.0, -98.0)
	put.call("sf_pans", -327.0, -104.0, true)
	put.call("sf_blocks", -340.0, -88.0)
	for q in [Vector3(-296, -70, 0), Vector3(-350, -120, 1), Vector3(-282, -112, 0), Vector3(-230, -140, 1), Vector3(-372, -76, 0)]:
		put.call("sf_ridges", q.x, q.y, q.z > 0.5, 1.2)
	put.call("sf_pillar", -268.0, -128.0)
	put.call("sf_pillar", -392.0, -136.0, true, 0.8)
	put.call("sf_survey", -420.0, -62.0)


## round 13d creek life (PC-rendered): what people do at the water. Halden's washing stones on the north bank below
## town, a fisher's corner upstream (drying rack, net post, a jar kept cool in damp sand, a reed hide for watching
## the grazers drink), a reed raft pulled up on the bank, a stake weir at the shallows and a stick dam across a side
## channel further east. All on the north bank (the low side, seen across the water from the camera).
func _creek_life(Y: Callable) -> void:
	var put := func(id: String, x: float, dc: float, flip := false) -> void:
		var z := ValleyMap.creek_z(x) + dc
		if _ok(x, z, 1.0):
			p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
	put.call("ck_washing", 112.0, -11.5)
	put.call("ck_jar", 118.0, -13.0)
	put.call("ck_fishrack", 372.0, -13.5)
	put.call("ck_netpost", 379.0, -11.0, true)
	put.call("ck_jar", 366.0, -14.5, true)
	put.call("ck_hide", 395.0, -14.0)
	put.call("ck_raft", 446.0, -11.5, true)
	put.call("ck_weir", 590.0, -10.5)
	put.call("ck_stickdam", 1250.0, -10.5, true)


## round 11 frontier infrastructure (PC-rendered): Halden's works reach out along the valley. A relay mast on the
## west rise (its amber top light is a landmark at night), a weather station and a wind turbine by town, a pipeline
## run east of the yard, a supply cache where the creek path bends, milestones along the worn path, survey stakes
## by the ruins (the survey team's), seismic sensors at the cave butte and the wreck.
func _infra(lamps: Array, Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
	put.call("inf_relay", -150.0, -40.0)
	lamps.append([Vector3(-150.0, Y.call(-150.0, -40.0) + 7.1, -40.0), Color(1.0, 0.62, 0.20) * 0.6, 6.0, 0.0])
	put.call("inf_weather", -64.0, -52.0)
	put.call("inf_turbine", 176.0, 14.0)
	put.call("inf_pipeline", 232.0, -30.0)
	put.call("inf_cache", 903.0, 154.0)
	lamps.append([Vector3(903.0, Y.call(903.0, 154.0) + 0.8, 153.6), Color(1.0, 0.70, 0.36) * 0.4, 3.0, 0.0])
	for q in [Vector2(262, 178), Vector2(522, 163), Vector2(1302, 63)]:
		put.call("inf_milestone", q.x, q.y)
	put.call("inf_stakes", RUINS.x - 31.0, RUINS.y + 4.0)
	put.call("inf_sensor", 470.0, -36.0)
	put.call("inf_sensor", 1002.0, -228.0, true)
	solids.append(Rect2(176.0 - 0.4, 14.0 - 0.4, 0.8, 0.8))       # the turbine pole
	solids.append(Rect2(-150.0 - 0.5, -40.0 - 0.5, 1.0, 1.0))     # the relay mast


## round 11 vehicles (PC-rendered): Halden's working yard east of the garage (flatbed truck, loader, two containers,
## one open with a work lamp), a hover bike by the cantina, a cargo trailer by the store, the survey team's quad, and
## a sand-buried car shell out on the flats. Big ones are solid (cover for the gameplay rules: v3_props CLASS).
func _vehicles(lamps: Array, Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, w: float, d: float, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if w > 0.0:
			solids.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))
	put.call("veh_truck", 168.5, -30.5, 5.4, 2.0)
	put.call("veh_container", 174.5, -37.5, 6.0, 2.4)
	put.call("veh_containeropen", 175.0, -47.0, 6.0, 2.4, true)
	lamps.append([Vector3(172.6, Y.call(172.6, -45.4) + 2.0, -45.4), Color(1.0, 0.78, 0.46) * 0.7, 6.0, 0.0])
	put.call("veh_loader", 169.5, -51.5, 2.8, 1.4, true)
	put.call("veh_bike", 149.5, -27.0, 0.0, 0.0)
	put.call("veh_trailer", 141.0, -57.0, 4.4, 2.0)
	var c := RUINS + Vector2(-20.0, 18.0)
	put.call("veh_quad", c.x + 7.5, c.y + 3.5, 0.0, 0.0, true)
	put.call("veh_carshell", 300.0, 60.0, 3.8, 2.2)


## round 11 cave props (PC-rendered): the south cliff grotto where the old cave was (glowing crystals and fungus,
## stalagmites, a first-wave scaffold up the rock), a first-wave mine cart and dead lantern at the ruins, a rockfall
## at the butte's east foot, a big creature's bones out on the flats.
func _cave_props(lamps: Array, Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, w := 0.0, d := 0.0, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if w > 0.0:
			solids.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))
	# (12-30: the scaffold, crystals, fungus and stalagmites that leaned on the cave butte went with it)
	put.call("cav_cart", RUINS.x + 24.0, RUINS.y - 22.0, 3.8, 1.2)
	put.call("cav_lantern", RUINS.x + 19.0, RUINS.y - 18.0)
	put.call("cav_skeleton", 700.0, 40.0)


## round 11 market: a traders' square north of the road between the pad and town, a lantern string over its mouth,
## laundry behind, a notice board by the office; stalls and clutter from Grigor's Gemini market sheets (12-23)
func _market(lamps: Array, Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, w := 0.0, d := 0.0, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if w > 0.0:
			solids.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))
	# the traders' square by the road where it enters town from the pad (captains walk past it)
	var m := MARKET.get_center()
	put.call("mkt_lanterns", m.x, m.y + 8.5)
	for lx in [m.x - 2.0, m.x + 2.0]:
		lamps.append([Vector3(lx, Y.call(lx, m.y + 8.5) + 2.6, m.y + 8.7), Color(1.0, 0.74, 0.40) * 0.7, 6.0, 0.0, false, true])
	if old_market:
		put.call("mkt_awning", m.x - 3.0, m.y + 4.0)
		solids.append(Rect2(m.x - 3.0 - 1.3, m.y + 4.0 + 0.55 - 0.3, 2.6, 0.6))
		put.call("mkt_foodcart", m.x + 2.5, m.y + 4.5, 1.8, 0.9)
		put.call("mkt_grill", m.x - 1.0, m.y - 1.5, 0.9, 0.7)
		lamps.append([Vector3(m.x - 1.0, Y.call(m.x - 1.0, m.y - 1.5) + 1.1, m.y - 1.2), Color(1.0, 0.50, 0.20) * 0.55, 4.0, 0.0])
		put.call("mkt_barrels", m.x + 5.0, m.y - 1.0, 2.6, 1.0)
		put.call("mkt_tarpstack", m.x - 5.5, m.y - 2.0, 2.4, 1.4)
		put.call("mkt_laundry", m.x + 3.0, m.y - 8.0)
		put.call("mkt_notice", 82.0, -21.5, 1.8, 0.3)
		return
	# Grigor 12-23: the market's stalls and clutter are his Gemini sheets (matched to the game's light). Two rows of
	# stalls face south across a 2.5 m aisle that opens onto the road; clutter sits in front of the stall that sells it
	var row_a := m.y - 3.6
	var row_b := m.y + 3.4
	for st in [["mkt_stall_fruit", -4.9, false], ["mkt_stall_spice", -1.5, false], ["mkt_stall_food", 2.0, false], ["mkt_stall_water", 5.4, true]]:
		put.call(st[0], m.x + st[1], row_a, 3.0, 2.0, st[2])
	lamps.append([Vector3(m.x + 2.0, Y.call(m.x + 2.0, row_a) + 1.1, row_a + 0.6), Color(1.0, 0.50, 0.20) * 0.55, 4.0, 0.0])
	for st in [["mkt_shade_seats", -4.6, false], ["mkt_stall_tools", 1.4, true], ["mkt_stall_repair", 4.9, false]]:
		put.call(st[0], m.x + st[1], row_b, 3.0, 2.0, st[2])
	# clutter at the stall fronts (the aisle side) and along the aisle
	var front := row_a + 1.6
	for c in [["mkt_crate_fruit", -5.8, 0.0], ["mkt_crate_greens", -5.0, 0.15], ["mkt_crate_roots", -4.1, 0.0],
			["mkt_sack_spice", -2.2, 0.1], ["mkt_sack_grain", -1.5, -0.05], ["mkt_spice_tray", -0.7, 0.1],
			["mkt_bread_basket", 1.2, 0.15], ["mkt_pot_burner", 2.9, 0.1], ["mkt_jars", 4.4, 0.1], ["mkt_water_jug", 6.3, 0.2],
			["mkt_water_drum", 6.9, -0.4]]:
		put.call(c[0], m.x + c[1], front + c[2], 0.6, 0.5)
	for c in [["mkt_table_cups", -4.4, -1.6], ["mkt_stool", -5.3, -1.5], ["mkt_stool", -3.6, -1.4], ["mkt_bench", -6.4, -0.2],
			["mkt_toolbox", 0.4, -1.5], ["mkt_parts_tray", 1.3, -1.6], ["mkt_cable_coil", 2.3, -1.5], ["mkt_batteries", 3.9, -1.6],
			["mkt_radio", 4.8, -1.5], ["mkt_generator", 6.0, -1.4], ["mkt_work_lamp", 6.8, -1.2]]:
		put.call(c[0], m.x + c[1], row_b + c[2], 0.5, 0.4)
	put.call("mkt_hand_cart", m.x - 7.6, m.y - 0.3, 1.5, 0.8)
	put.call("mkt_potted_plant", m.x + 7.4, row_b + 1.2)
	put.call("mkt_sacks_stack", m.x - 7.4, row_a + 0.4, 1.0, 0.8)
	put.call("mkt_pallets_tarp", m.x - 5.0, m.y - 7.8, 2.8, 2.4)
	put.call("mkt_laundry", m.x + 3.0, m.y - 8.0)
	put.call("mkt_notice", 82.0, -21.5, 1.8, 0.3)


## round 11 farm (PC-rendered): shaded bean rows, hydro tubs, a wind pump and trough, a seed silo, drip tank,
## compost bays, a bale stack and bird scarers, just south of town (FARM keeps scatter off it).
func _farm(Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, w := 0.0, d := 0.0, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if w > 0.0:
			solids.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))
	for q in [Vector2(88, 18), Vector2(96, 18), Vector2(104, 18), Vector2(92, 25.5), Vector2(100, 25.5)]:
		put.call("farm_rows", q.x, q.y)
	put.call("farm_hydro", 80.0, 14.0, 2.4, 0.9)
	put.call("farm_hydro", 80.0, 17.5, 2.4, 0.9)
	put.call("farm_windpump", 112.5, 14.0, 1.8, 1.8)
	put.call("farm_silo", 118.5, 12.5, 2.6, 2.6)
	put.call("farm_tank", 111.0, 22.0, 1.8, 1.8)
	put.call("farm_compost", 82.0, 26.0, 3.4, 1.1)
	put.call("farm_bales", 116.0, 27.0, 4.4, 0.6)
	put.call("farm_scare", 108.5, 28.5)
	put.call("farm_scare", 84.0, 11.0)
	# Grigor 12-23 NOTE at the farm's south corner ("I feel like there should be more cover points"): farm things a
	# man can crouch behind, set where a farm would leave them: bales by the rows, a hay trailer and pallets along the
	# south track, crates and barrels by the tank and silo, a log pile at the west end, a rail stack by the pump and a
	# sandbag line on the corner facing the open flats (raiders come from there)
	put.call("farm_bales", 96.0, 30.8, 4.0, 0.8)
	put.call("farm_bales", 86.5, 21.8, 4.0, 0.8)
	put.call("farm_bales", 123.0, 30.0, 4.0, 0.8)
	put.call("veh_trailer", 104.0, 31.6, 3.8, 1.7)
	put.call("pd2_pallets", 113.5, 31.2, 2.8, 2.0)
	put.call("town_crates", 106.5, 21.8, 4.4, 1.0)
	put.call("yd_barrels", 121.8, 19.5, 2.0, 1.3)
	put.call("pen_railstack", 115.6, 17.6, 1.1, 3.4, true)
	put.call("wd_logpile", 78.0, 30.2, 4.0, 1.7)
	put.call("trl_cart", 119.5, 35.6, 2.6, 1.7)
	put.call("sec_sandbags", 127.5, 33.5, 3.8, 1.0)


## round 11 animal signs (PC-rendered): what the valley's animals leave, for trackers and the scanner: a dust wallow
## and a skull by the creek herd, colony mounds out on the flats, a beetle's shed shell, a den under a rock lip by the
## butte, eggs in a scrape, a nest in a cactus fork, burrow patches.
func _wild_signs(Y: Callable) -> void:
	for e in [["sign_wallow", 186.0, 176.0], ["sign_skull", 258.0, 140.0], ["sign_burrows", 120.0, 118.0],
			["sign_burrows", 362.0, 40.0], ["sign_mound", 420.0, 118.0], ["sign_mound", 640.0, 214.0],
			["sign_mound", -180.0, 62.0], ["sign_carapace", 480.0, 60.0], ["sign_den", 462.0, -45.0],
			["sign_eggs", 330.0, 92.0], ["sign_cactusnest", 152.0, 60.0]]:
		var x: float = e[1]
		var z: float = e[2]
		p.add(e[0], Vector3(x, Y.call(x, z), z), 1.0)
		if e[0] == "sign_mound" or e[0] == "sign_den":
			solids.append(Rect2(x - 0.9, z - 0.9, 1.8, 1.8))


## round 11 frontier security (PC-rendered): a watch tower over the traders' square, the yard fenced on its north
## side under a flood mast, barriers where the road leaves town, and the survey team's sandbags, drone dock and a
## warning sign at the ruins.
func _security(lamps: Array, Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, w := 0.0, d := 0.0, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if w > 0.0:
			solids.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))
	put.call("sec_watchtower", 32.0, -46.0, 2.8, 2.8)
	put.call("sec_fence", 174.5, -57.5, 8.2, 0.3)
	put.call("sec_spotmast", 181.5, -43.0, 1.2, 1.2)
	lamps.append([Vector3(181.5, Y.call(181.5, -43.0) + 6.7, -42.6), Color(1.0, 0.92, 0.75) * 1.2, 14.0, 0.0, false, true])
	put.call("sec_barrier", 186.0, -11.5, 4.2, 0.8)
	put.call("sec_barrier", 186.0, -20.5, 4.2, 0.8, true)
	var c := RUINS + Vector2(-20.0, 18.0)
	put.call("sec_sandbags", c.x - 6.0, c.y + 6.0, 4.0, 0.8)
	put.call("sec_dronedock", c.x + 6.5, c.y - 3.5, 1.3, 1.1)
	put.call("sec_warnsign", RUINS.x - 34.0, RUINS.y + 10.0)


## round 11 pad services (PC-rendered) round the Brask's pad, kept off her outline (x -29..29, z -19..19) and on the
## camera side (south, west) where her hull can't hide them: cargo by the ramp, fuel and power by her flank.
func _pad_kit(lamps: Array, Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, w := 0.0, d := 0.0, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if w > 0.0:
			solids.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))
	put.call("pad_jack", -39.0, 9.5, 1.8, 1.1)
	put.call("pad_netting", -37.0, 15.0)
	put.call("pad_crane", -43.0, -6.0, 1.4, 1.4)
	put.call("pad_beacons", -45.0, 1.0)
	for bx in [-45.9, -44.1]:
		lamps.append([Vector3(bx, Y.call(bx, 1.0) + 0.35, 1.2), Color(1.0, 0.68, 0.25) * 0.35, 3.0, 0.0])
	put.call("pad_reel", 2.0, 24.0)
	put.call("pad_gpu", 13.0, 26.0, 2.0, 1.1)
	put.call("pad_stairs", 23.0, 22.0, 3.0, 1.0)
	put.call("pad_toolchest", -6.0, 23.5, 0.9, 0.5)
	# round 13f (PC-rendered): the second set round the pad's edge, kept off the Brask's footprint and her ramp side
	put.call("pd2_windsock", 41.0, -41.0, 0.5, 0.5)
	lamps.append([Vector3(41.0, Y.call(41.0, -41.0) + 6.1, -41.0), Color(1.0, 0.25, 0.15) * 0.5, 4.0, 0.0])
	put.call("pd2_bowser", -29.0, 31.0, 6.6, 1.5)
	put.call("pd2_water", -40.5, 27.0, 3.4, 1.3, true)
	put.call("pd2_firecart", 30.0, 24.0, 0.8, 0.7)
	put.call("pd2_compressor", 32.5, 29.0, 1.6, 0.9)
	put.call("pd2_scaffold", 25.0, -25.0, 2.4, 1.4)
	put.call("pd2_pallets", -45.0, 20.5, 2.4, 1.2)
	put.call("pd2_drums", 41.0, 12.0, 2.2, 1.6)


## round 11 street furniture (PC-rendered) along Halden's road and in front of its buildings, kept off the walkers'
## straight lines from each door to the road.
func _street(lamps: Array, Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, w := 0.0, d := 0.0, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if w > 0.0:
			solids.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))
	put.call("st_bench", 92.0, -19.8, 2.0, 0.5)
	put.call("st_bench", 132.0, -19.8, 2.0, 0.5, true)
	put.call("st_booth", 70.0, -19.8, 0.7, 0.5)
	lamps.append([Vector3(70.0, Y.call(70.0, -19.8) + 1.45, -19.4), Color(0.55, 0.85, 1.0) * 0.35, 2.5, 0.0])
	put.call("st_kiosk", 54.0, -20.0, 1.1, 0.4)
	lamps.append([Vector3(54.0, Y.call(54.0, -20.0) + 1.35, -19.7), Color(1.0, 0.92, 0.72) * 0.4, 3.0, 0.0])
	put.call("st_tap", 111.0, -27.0, 0.8, 0.6)
	put.call("st_bins", 128.0, -28.5, 1.2, 0.6)
	put.call("st_planter", 80.0, -20.0, 1.2, 1.2)
	put.call("st_planter", 118.0, -20.0, 1.2, 1.2)
	# Grigor 12-23 NOTE: the bicycle rack goes ("there are no bicycles in my game, only small ATVs and larger"): a parked quad
	put.call("veh_quad", 89.0, -26.0, 1.2, 0.9)
	put.call("st_tyres", 163.5, -26.0, 1.0, 1.0)


## the walkable deck under (x, z): its top y, or NAN (the footbridge's arch: ends on the banks, 1 m up in the middle)
func deck_y(x: float, z: float) -> float:
	for d in decks:
		var c: Vector3 = d["c"]
		var s := z - c.z
		var hf: float = d["half"]
		if absf(x - c.x) < float(d["w"]) + 0.25 and absf(s) < hf + 0.4:      # (+0.25: the planks drawn are a little wider; Grigor 12-23 was on them at 1 m off centre)
			var u := clampf(s / hf, -1.0, 1.0)
			return c.y + float(d.get("top", 0.15)) + float(d["h"]) * (1.0 - u * u)
	return NAN


## a walk-in building: its walls (a doorway gap on the south wall for each door) and its furniture stop the captain;
## the cutaway picture takes over when he steps inside (pixel/walk_in.gd). Local x east, local y north (= world -z).
func _walk_in(id: String, at: Vector3, ins: Dictionary) -> void:
	var L := func(a: float, b: float, c: float, e: float, pad: float) -> Rect2:
		return Rect2(at.x + a - pad, at.z - e - pad, c - a + pad * 2.0, e - b + pad * 2.0)
	var w: Array = ins["walls"]
	var t := 0.25
	var pad := 0.22                   # the captain's half width
	for r in ins.get("solid", []):    # extra walls (the dome's porch sides)
		solids.append(L.call(r[0], r[1], r[2], r[3], pad))
	if ins.has("round"):
		_round_walls(at, float(ins["round"]) + 0.2, ins["doors"], pad)
		for b in ins.get("blocks", []):
			solids.append(L.call(b[0], b[1], b[2], b[3], 0.15))
		inside.append({"id": id, "cut": str(ins["cut"]), "p": at, "spec": ins, "round": float(ins["round"]),
			"rect": Rect2(at.x + w[0], at.z - w[3], w[2] - w[0], w[3] - w[1])})
		return
	solids.append(L.call(w[0], w[3] - t, w[2], w[3], pad))      # north
	solids.append(L.call(w[2] - t, w[1], w[2], w[3], pad))      # east
	solids.append(L.call(w[0], w[1], w[0] + t, w[3], pad))      # west
	var xs: Array = ins["doors"].duplicate()
	xs.sort_custom(func(a, b): return a[0] < b[0])
	var cur: float = w[0]
	for dr in xs:
		solids.append(L.call(cur, w[1], float(dr[0]) - float(dr[1]) * 0.5, w[1] + t, pad))
		cur = float(dr[0]) + float(dr[1]) * 0.5
	solids.append(L.call(cur, w[1], w[2], w[1] + t, pad))
	for b in ins.get("blocks", []):
		solids.append(L.call(b[0], b[1], b[2], b[3], 0.15))
	inside.append({"id": id, "cut": str(ins["cut"]), "p": at, "spec": ins,
		"rect": Rect2(at.x + w[0], at.z - w[3], w[2] - w[0], w[3] - w[1])})


## a round wall (the dome) as a ring of small squares around (at, r), open where a south door is
func _round_walls(at: Vector3, r: float, doors: Array, pad: float) -> void:
	var n := 40
	var hs := PI * r / n + 0.05
	for i in n:
		var a := TAU * (float(i) + 0.5) / n
		var lx := cos(a) * r
		var ly := sin(a) * r
		var open := false
		for dr in doors:
			if ly < 0.0 and absf(lx - float(dr[0])) < float(dr[1]) * 0.5 + hs:
				open = true
		if open:
			continue
		solids.append(Rect2(at.x + lx - hs - pad, at.z - ly - hs - pad, (hs + pad) * 2.0, (hs + pad) * 2.0))


## The ledge over the walk-in cave and what grows on the land round it, in their own chunk ("cave_out") so the walk-in
## can hide them, and the ledge's height card, while he is under them (his torch must not be shadowed by them).
var cave := {}


func _cave(Y: Callable) -> void:
	if not p.has("town_cave"):
		return
	var d: Dictionary = p.piece("town_cave")
	var ins: Dictionary = d.get("inside", {})
	var cb := ValleyMap.BUTTE
	var at := Vector3(cb.get_center().x, Y.call(ValleyMap.CAVE.x, ValleyMap.CAVE.y), cb.get_center().y)
	# (12-24: split by 200 m cell like the fixed pieces, so its picture is only held near the butte; it has its own
	# small atlas, "cave", out of the town one: tools/split_atlas.py)
	p.begin_chunk("cave_out", 200.0)
	var oc: Array = ins["out_c"]
	p.add("town_cave", Vector3(ValleyMap.CAVE.x + float(oc[0]), at.y + float(ins["out_dy"]), ValleyMap.CAVE.y - float(oc[1])), 1.0)
	_cover(Y)
	p.end_chunk()
	at.y -= float(ins["sink"])          # the cave itself lies under the land
	if ins.is_empty() or not p.has(str(ins["cut"])):
		solids.append(cb.grow(-1.0))
		return
	# the layout's origin (the slot mouth) in the world; local y runs north (world -z)
	var o := Vector3(ValleyMap.CAVE.x, at.y, ValleyMap.CAVE.y)
	cave = {"id": "town_cave", "cut": str(ins["cut"]), "p": at, "o": o, "spec": ins, "cave": true,
		"rect": Rect2(cb.position.x, cb.position.y, cb.size.x, cb.size.y)}
	inside.append(cave)
	# Grigor 12-24 NOTE at the end of the side passage off the first hall ("It looks like I should be able to keep
	# going but I don't think there is a path there"): the drawing's passage just stops in the dark. A rockfall now
	# fills its end (seen only from inside the cave) and he stops in front of it.
	var fall := [[9.9, 8.6, 0.72]]
	cave["blocks_x"] = [[9.6, 8.9, 0.75]]
	p.begin_chunk("cave_in")
	for f in fall:
		if f[2] > 0.0:
			var wx: float = o.x + f[0]
			var wz: float = o.z - f[1]
			below = true
			p.add("cav_rockfall", Vector3(wx, o.y + cave_floor_dy(wx, wz), wz), f[2], true)
			below = false
	var n: Node3D = p.end_chunk()
	# its own copy of the atlas material (an instance uniform per piece batch ran the renderer out of slots)
	p._need(str(p.piece("cav_rockfall")["atlas"]))
	for c in n.get_children():
		if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).material_override is ShaderMaterial:
			var mm := ((c as MultiMeshInstance3D).material_override as ShaderMaterial).duplicate() as ShaderMaterial
			mm.set_shader_parameter("inside", 1.0)
			(c as MultiMeshInstance3D).material_override = mm


## The desert over the cave: the same dry growth as round it, in the ledge's own chunk so it goes when he is under it.
## Nothing here that stops a body: the cave has the same x and z, and he would walk into it down there.
func _cover(Y: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1230
	var b := ValleyMap.BUTTE.grow(1.0)
	for i in int(b.get_area() * 0.0062):
		var x := rng.randf_range(b.position.x, b.end.x)
		var z := rng.randf_range(b.position.y, b.end.y)
		var l := Vector2(x - ValleyMap.CAVE.x, ValleyMap.CAVE.y - z)
		if l.distance_to(Vector2(0.0, 5.0)) < 10.0:
			continue
		p.add(_pick(rng, [["dry_grass", 4.0], ["sage_bush", 2.5], ["dead_shrub", 1.0], ["nat_saltbush", 1.6], ["nat_whips", 0.5], ["dsr_brittle", 0.8], ["dsr_marigold", 0.7]]),
			Vector3(x, Y.call(x, z), z), rng.randf_range(0.7, 1.2), rng.randf() < 0.5)


# ------------------------------------------------------------------ over the cave or in it (12-30)
## The cave lies under open desert, so one x, z is two places. below = the body being asked about is under the rock: his
## own as a rule; whoever moves another body (the squad, the way-finder) sets it for them and puts his back. A body
## changes over half way down the cut, where both have the same floor.
var below := false
var _him := Vector2.INF
var resume_below := -1               # a loaded game says which (0 / 1)


## metres along the cut from its outer end, and how far outside its floor
func _cut(lx: float, ly: float) -> Vector2:
	var s: Array = cave["spec"]["slot"]
	var t := (lx - float(s[1])) * 0.70711 + (ly - float(s[2])) * 0.70711
	return Vector2(t, minf(_shape_d(s, lx, ly), _shape_d(cave["spec"]["flare"], lx, ly)))


## in the cut a body stands below the land, and the ledge's picture hangs in front of it: drawn this much nearer (m)
const CUT_PUSH := 2.6
func in_cut(at: Vector3) -> bool:
	if cave.is_empty() or not ValleyMap.LEDGE.has_point(Vector2(at.x, at.z)):
		return false
	var c := _cut(at.x - ValleyMap.CAVE.x, ValleyMap.CAVE.y - at.z)
	return c.y < 0.3 and c.x < 10.0


## how far the floor lies under the land here (cave.py's sunk())
func cave_sunk(wx: float, wz: float) -> float:
	if cave.is_empty():
		return 0.0
	var o: Vector3 = cave["o"]
	var c := _cut(wx - o.x, o.z - wz)
	var k: float = cave["spec"]["sink"]
	if c.y < 0.35 and c.x < 9.0:
		return k * clampf((c.x + 2.0) / 10.5, 0.0, 1.0)
	return k if below and (cave["rect"] as Rect2).has_point(Vector2(wx, wz)) else 0.0


## is a body here under the rock, given that it was (or wasn't) a moment ago?
func level_at(wx: float, wz: float, was: bool) -> bool:
	if cave.is_empty():
		return false
	if not ValleyMap.BUTTE.grow(4.0).has_point(Vector2(wx, wz)):
		return false
	var o: Vector3 = cave["o"]
	var c := _cut(wx - o.x, o.z - wz)
	return c.x > 5.0 if c.y < 0.1 and c.x < 9.5 else was


## where the plan alone puts it: on one of the cave's floors
func over_cave(wx: float, wz: float) -> bool:
	var was := below
	below = true
	var k := in_cave(wx, wz)
	below = was
	return k


## once a frame, for him. The first look, and a jump (a wake-up, a test) onto one of the cave's floors, is into the cave,
## unless his saved game says he was on top
func watch(at: Vector3, on_foot: bool) -> void:
	var q := Vector2(at.x, at.z)
	if not on_foot:
		below = false
	elif resume_below >= 0 or _him == Vector2.INF or q.distance_to(_him) > 8.0:
		below = resume_below != 0 and over_cave(q.x, q.y)
		resume_below = -1
	below = on_foot and level_at(q.x, q.y, below)
	_him = q


## the ledge and the cut's edges, for a body on top (grow: how much wider than a man it is)
func _ledge_open(lx: float, ly: float, grow := 0.0) -> bool:
	var c := _cut(lx, ly)
	var deep: float = float(cave["spec"]["sink"]) * clampf((c.x + 2.0) / 10.5, 0.0, 1.0)
	if deep > 0.35 and c.x < 10.0 and (c.y < 0.40 + grow if grow > 0.0 else absf(c.y) < 0.38):
		return false                  # its edge: a drop (a rover does not go down it at all)
	if c.y < 0.0:
		return true
	for r in cave["spec"]["rocks"]:
		if Vector2(lx - float(r[0]), ly - float(r[1])).length_squared() < (float(r[2]) + 0.2 + grow) * (float(r[2]) + 0.2 + grow):
			return false
	return true


## a wide body (the rover) on the land here
func ledge_blocks(wx: float, wz: float, grow: float) -> bool:
	return not cave.is_empty() and ValleyMap.LEDGE.grow(3.0).has_point(Vector2(wx, wz)) and not _ledge_open(wx - ValleyMap.CAVE.x, ValleyMap.CAVE.y - wz, grow)


## may a body stand here? Under the rock: on the cave's floors and in the cut. On top: anywhere but the ledge
func cave_walkable(wx: float, wz: float) -> bool:
	if cave.is_empty():
		return true
	if not below:
		return not ValleyMap.LEDGE.has_point(Vector2(wx, wz)) or _ledge_open(wx - ValleyMap.CAVE.x, ValleyMap.CAVE.y - wz)
	var o: Vector3 = cave["o"]
	var lx := wx - o.x
	var ly := o.z - wz
	var sp: Dictionary = cave["spec"]
	var body: Array = sp["body"]
	if _body_d(lx, ly, body, float(sp["body_r"])) > 0.8:
		return not ValleyMap.LEDGE.has_point(Vector2(wx, wz)) or _ledge_open(lx, ly)      # past the cave: the valley floor
	for b in sp["blocks_c"]:
		if Vector2(lx, ly).distance_to(Vector2(b[1], b[2])) < float(b[3]) + 0.2:
			return false
	for b in cave.get("blocks_x", []):
		if Vector2(lx, ly).distance_to(Vector2(b[0], b[1])) < float(b[2]) + 0.2:
			return false
	# the pit is no block since round 8 (the gameplay lets him fall in); until it says so (cave["falls"]) keep him out
	if sp.has("pit") and not cave.get("falls", false):
		var pt: Array = sp["pit"]
		if Vector2(lx, ly).distance_to(Vector2(pt[0], pt[1])) < float(pt[2]) + 0.15:
			return false
	if _shape_d(sp["slot"], lx, ly) < -0.25 or (sp.has("flare") and _shape_d(sp["flare"], lx, ly) < -0.25):
		return _cut(lx, ly).x > 5.0 or _ledge_open(lx, ly)      # (its outer half has the rules of the land above)
	var dmin := 1e9
	for sh in sp["shapes"]:
		var d := _shape_d(sh, lx, ly)
		if d < -0.25:
			return true
		dmin = minf(dmin, d)
	# where a passage's end runs into a room the drawn join can be a narrow waist that the 0.25 m rule sealed off
	# (the rope's foot was walled off from the sunken hall: gameplay 12-21 cave play-through): near a passage's end
	# 0.12 m of clearance is enough
	if dmin < -0.12:
		for sh in sp["shapes"]:
			if str(sh[0]) == "s" and (Vector2(lx - sh[1], ly - sh[2]).length() < float(sh[5]) + 1.0
					or Vector2(lx - sh[3], ly - sh[4]).length() < float(sh[5]) + 1.0):
				return true
	# the squeeze is 1 m wide in the drawing, so the 0.25 m inner rule sealed both of its ends off from the chambers
	# (gameplay 12-21 cave play-through): crawlable 0.4 m out from its line, ran on 0.8 m into the rooms at each end
	for sq in sp.get("squeeze", []):
		var a := Vector2(sq[1], sq[2])
		var b := Vector2(sq[3], sq[4])
		var ax := (b - a).normalized() * 0.8
		if _shape_d(["s", a.x - ax.x, a.y - ax.y, b.x + ax.x, b.y + ax.y, sq[5]], lx, ly) < -0.1:
			return true
	return false


## the cave floor's height above the butte's base floor here (raised back chamber up a sloping passage, a rock shelf,
## a wet hollow; same rule as cave.py floor_dy): the captain stands on it
func cave_floor_dy(wx: float, wz: float) -> float:
	if not below or cave.is_empty() or not cave["spec"].has("levels"):
		return 0.0
	var o: Vector3 = cave["o"]
	var lx := wx - o.x
	var ly := o.z - wz
	if not (cave["rect"] as Rect2).has_point(Vector2(wx, wz)):
		return 0.0
	var up := 0.0
	var down := 0.0
	for lv in cave["spec"]["levels"]:
		var v := 0.0
		if lv[0] == "c":
			var d := Vector2(lx - float(lv[1]), ly - float(lv[2])).length()
			v = float(lv[4]) * clampf((float(lv[3]) - d) / 0.5, 0.0, 1.0)
		elif lv[0] == "e":
			var de := _shape_d(["e", lv[1], lv[2], lv[3], lv[4]], lx, ly)
			v = float(lv[5]) * clampf(-de / 0.5, 0.0, 1.0)
		else:
			var a := Vector2(float(lv[1]), float(lv[2]))
			var b := Vector2(float(lv[3]), float(lv[4]))
			var ab := b - a
			var t := clampf((Vector2(lx, ly) - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var d2 := Vector2(lx, ly).distance_to(a + ab * t)
			v = lerpf(float(lv[6]), float(lv[7]), t) * clampf((float(lv[5]) - d2) / 0.5, 0.0, 1.0)
		up = maxf(up, v)
		down = minf(down, v)
	return up + down


## a step inside the cave: no walking up a rise steeper than ~50 deg (a drop's face, the ledge), and no walking off a
## drop unless the gameplay handles falls (cave["falls"] = true; then it hurts him)
func cave_step_ok(a: Vector3, b: Vector3) -> bool:
	if not below or cave.is_empty():
		return true
	var run := Vector2(b.x - a.x, b.z - a.z).length()
	if run < 0.0001:
		return true
	var rise := cave_floor_dy(b.x, b.z) - cave_floor_dy(a.x, a.z)
	if rise > maxf(0.12, run * 1.2):
		return false
	if rise < -maxf(0.25, run * 1.6) and not cave.get("falls", false):
		return false
	return true


## inside one of the cave spec's shape lists ("water", "scree", "squeeze", "deep"); grow widens the shapes
func cave_in(key: String, wx: float, wz: float, grow := 0.0) -> bool:
	if not below or cave.is_empty() or not cave["spec"].has(key):
		return false
	var o: Vector3 = cave["o"]
	for sh in cave["spec"][key]:
		if _shape_d(sh, wx - o.x, o.z - wz) < grow:
			return true
	return false


## standing water in the cave here: its surface (metres above the cave's base floor), or NAN
func cave_water(wx: float, wz: float) -> float:
	if not below or cave.is_empty() or not cave["spec"].has("water"):
		return NAN
	var o: Vector3 = cave["o"]
	for sh in cave["spec"]["water"]:
		if _shape_d(sh, wx - o.x, o.z - wz) < 0.0:
			var surf := float(sh[sh.size() - 1])
			return surf if cave_floor_dy(wx, wz) < surf else NAN
	return NAN


## inside the cave proper (past the dark mouth at the end of the slot)
func in_cave(wx: float, wz: float, grow := 0.0) -> bool:
	if not below or cave.is_empty():
		return false
	var o: Vector3 = cave["o"]
	var lx := wx - o.x
	var ly := o.z - wz
	if ly < float(cave["spec"]["mouth_y"]) + 0.3 - grow:
		return false
	for sh in cave["spec"]["shapes"]:
		if _shape_d(sh, lx, ly) < grow:
			return true
	# the squeeze's walkable run-on into the rooms at its ends (cave_walkable) is inside too
	for sq in cave["spec"].get("squeeze", []):
		var a := Vector2(sq[1], sq[2])
		var b := Vector2(sq[3], sq[4])
		var ax := (b - a).normalized() * 0.8
		if _shape_d(["s", a.x - ax.x, a.y - ax.y, b.x + ax.x, b.y + ax.y, sq[5]], lx, ly) < grow:
			return true
	return false


static func _shape_d(sh: Array, x: float, y: float) -> float:
	match str(sh[0]):
		"c":
			return Vector2(x - sh[1], y - sh[2]).length() - float(sh[3])
		"e":
			var rx: float = sh[3]
			var ry: float = sh[4]
			return (Vector2((x - sh[1]) / rx, (y - sh[2]) / ry).length() - 1.0) * minf(rx, ry)
	var a := Vector2(sh[1], sh[2])
	var b := Vector2(sh[3], sh[4])
	var ab := b - a
	var t := clampf((Vector2(x, y) - a).dot(ab) / ab.dot(ab), 0.0, 1.0)
	return Vector2(x, y).distance_to(a + ab * t) - float(sh[5])


static func _body_d(x: float, y: float, body: Array, r: float) -> float:
	var cx: float = (body[0] + body[2]) * 0.5
	var cy: float = (body[1] + body[3]) * 0.5
	var hx: float = (body[2] - body[0]) * 0.5 - r
	var hy: float = (body[3] - body[1]) * 0.5 - r
	var qx := absf(x - cx) - hx
	var qy := absf(y - cy) - hy
	return Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - r


## Halden's outpost (phase 2 round 1): version 2's plan (halden.gd _outpost) at the same places, drawn with the
## Blender town kit. North of the road: the cargo office, the habitat dome, the vehicle shed and the cantina; south:
## the tanks, the solar field, a container home and a cabin. Road lamps along the north kerb light the street.
## Building pieces are placed at their footprint centre; doors face south (the camera), as in the town planner.
func _halden(lamps: Array, Y: Callable) -> void:
	solids.clear()
	doors.clear()
	inside.clear()
	var B := [
		["town_office", 78.0, -33.0, [[-3.5, -3.0, 1.6]]],
		["town_dome", 97.0, -40.0, [[0.0, -6.3, 1.4]]],
		["town_shed", 114.0, -37.0, [[0.0, 2.2, 1.6]]],
		["town_cantina", 140.0, -38.0, [[-2.0, -6.0, 2.2], [3.9, -6.0, 1.2]]],
		["town_tank", 72.0, -6.0, []],
		["town_tank", 78.5, -6.0, []],
		["town_mast", 90.0, -54.0, []],
		["town_crates", 109.0, -31.0, []],
		["town_conthome", 136.0, -2.0, [[1.5, -1.55, 1.2]]],
		["town_cabin", 153.0, -3.0, [[-1.0, -4.2, 1.4]]],
		["town_power", 124.0, -3.0, []],
		["town_cond", 128.0, -24.5, []],
		["town_tower", 58.0, -56.0, []],
		["town_hab", 60.0, -33.0, [[-2.5, -4.5, 1.4]]],                        # round 4: the crew habitat west of the office
		["town_store", 126.0, -54.0, [[-2.5, -4.5, 1.3], [3.5, -4.5, 1.2]]],    # round 4: the store behind the shed
		# round 5 (rendered on Grigor's PC): a repair garage at the east end, two market stalls by the dome,
		# the water tower behind the office, a rover fuel island on the road in from the pad
		["town_garage", 157.0, -38.0, [[-1.5, -5.0, 1.4], [4.0, -5.0, 1.2]]],
		["town_stall", 100.0, -22.5, [[0.0, -0.6, 0.9]]],
		["town_stall", 106.0, -22.5, [[0.0, -0.6, 0.9]]],
		["town_watertower", 70.0, -50.0, []],
		["town_pump", 60.0, -9.0, [[0.0, 0.1, 1.0]]],
		["town_greenhouse", 82.0, -52.0, [[-3.0, -3.0, 1.2]]],                 # round 6: food grown behind the office
		["town_dish", 106.0, -54.0, []],                                       # round 6: the comms dish
		# round 9 (rendered on Grigor's PC): the settlement life kit, each where people would use it
		["town_bowser", 53.5, -6.0, []],                                       # fuel bowser parked by the pump
		["town_barrels", 166.0, -36.0, []],                                    # fuel drums by the garage
		["town_junk", 166.5, -44.0, []],                                       # scrap behind the garage
		["town_gascyl", 157.0, -45.0, []],                                     # welding bottles behind the garage
		["town_drums", 137.0, -47.5, []],                                      # cable drums by the store
		["town_genset", 124.0, 3.8, []],                                       # the back-up generator by the power hut
		["town_pallet", 111.5, -22.0, []],                                     # goods waiting by the stalls
		["town_shade", 121.5, -27.0, []],                                      # a card table in the shade near the cantina
		["town_trough", 146.0, -10.0, []],                                     # water for people and pack beasts
		["town_sign", 39.0, -11.5, []],                         # the way to the pad, the cave, the creek
		["town_whip", 113.5, -58.5, []],                                       # a field comms whip by the dish
		["town_lockers", 64.0, -26.0, []],                                     # crew lockers outside the hab
		["town_cart", 90.0, -49.0, []],                                        # a hand cart by the greenhouse
		["town_washline", 146.5, 6.5, []],                                     # washing drying in the cabin yard
	]
	for b in B:
		var id: String = b[0]
		var x: float = b[1]
		var z: float = b[2]
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0)
		var d: Dictionary = p.piece(id)
		var fm: Array = d.get("footprint_m", [0, 0])
		var ins: Dictionary = d.get("inside", {})
		if not ins.is_empty() and p.has(str(ins["cut"])):
			_walk_in(id, Vector3(x, Y.call(x, z), z), ins)
		elif not id in ["town_shed", "town_mast", "town_tower", "town_shade", "town_washline", "town_sign", "town_whip"]:
			solids.append(Rect2(x - fm[0] * 0.5, z - fm[1] * 0.5, fm[0], fm[1]))
		elif id == "town_shed":
			# open to the south: back wall and the two side walls only
			solids.append(Rect2(x - 5.0, z - 3.5, 10.0, 0.5))
			solids.append(Rect2(x - 5.0, z - 3.5, 0.5, 7.0))
			solids.append(Rect2(x + 4.5, z - 3.5, 0.5, 7.0))
		# door lamps: a warm pool on the step (local x east, local y north = game -z)
		for dl in b[3]:
			var lp := Vector3(x + dl[0], Y.call(x, z) + 2.4, z - dl[1] + 0.6)
			lamps.append([lp, Color(1.0, 0.72, 0.40) * dl[2], 7.0, 0.0, false, true])
			doors.append(Vector3(x + dl[0], Y.call(x, z), z - dl[1] + 1.4))
	# round 9: the signpost's little lamp
	lamps.append([Vector3(39.0, Y.call(39.0, -11.5) + 3.1, -11.3), Color(1.0, 0.74, 0.42) * 0.8, 5.0, 0.0])
	# round 6: the greenhouse glows through its glass at night (a soft warm pool all round it)
	lamps.append([Vector3(82.0, Y.call(82.0, -52.0) + 2.2, -52.0), Color(1.0, 0.80, 0.52) * 1.3, 10.0, 0.0])
	# solar field: 4 tables of 3 panels
	for row in 4:
		var sz := -9.0 + row * 4.2
		p.add("town_solar", Vector3(103.0, Y.call(103.0, sz), sz), 1.0)
		solids.append(Rect2(92.5, sz - 1.2, 21.0, 2.4))
	# road lamps on the north kerb, their heads over the street
	for lx in [44.0, 62.0, 86.0, 106.0, 126.0, 148.0]:
		var lz := ValleyMap.ROAD_Z - 3.6
		p.add("town_lamp", Vector3(lx, Y.call(lx, lz), lz), 1.0)
		lamps.append([Vector3(lx, Y.call(lx, lz) + 5.8, lz + 1.0), Color(1.0, 0.78, 0.48) * 1.8, 13.0, 0.0, false, true])


## round 11 ground dressing (PC-rendered flat pieces): cracked mud pans where the creek floods in spring, white salt
## crust on the dry west flats, driftwood left on the banks, old fire rings where travellers camped, broken paving
## round the ruins, seed pods under the willows and cactus, pebble spreads and a little rubbish by the town's edge.
## Flat pieces: no solids, walk over them.
func _ground_dressing(Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, flip := false, sc := 1.0) -> void:
		if _ok(x, z, 1.0):
			p.add(id, Vector3(x, Y.call(x, z), z), sc, flip)
	var i := 0
	for cx in [-420.0, -250.0, 120.0, 260.0, 520.0, 760.0, 980.0]:
		var side := 1.0 if i % 2 == 0 else -1.0
		put.call("gnd_mud", cx, ValleyMap.creek_z(cx) + side * 15.0, i % 3 == 0)
		put.call("gnd_driftwood", cx + 38.0, ValleyMap.creek_z(cx + 38.0) - side * 11.5, i % 2 == 1)
		put.call("gnd_pebbles", cx + 70.0, ValleyMap.creek_z(cx + 70.0) + side * 10.0)
		i += 1
	for q in [Vector2(-330, -60), Vector2(-300, -90), Vector2(-360, -110), Vector2(-210, -150)]:
		put.call("gnd_salt", q.x, q.y, int(q.x) % 3 == 0, 1.7)
	for q in [Vector2(296, 64), Vector2(1080, -220), Vector2(-120, 140), Vector2(640, 40)]:
		put.call("gnd_firering", q.x, q.y)
	for o in [Vector2(-14, 26), Vector2(22, 24), Vector2(-31, -6)]:
		put.call("gnd_paving", RUINS.x + o.x, RUINS.y + o.y, o.x > 0.0)
	for q in [Vector2(158, 60), Vector2(314, 236), Vector2(474, 270), Vector2(834, 173)]:
		put.call("gnd_pods", q.x, q.y, int(q.x) % 2 == 0)
	for q in [Vector2(192, -64), Vector2(44, -78), Vector2(1110, -280)]:
		put.call("gnd_rubbish", q.x, q.y)
	for q in [Vector2(-60, 120), Vector2(380, -10), Vector2(200, 300), Vector2(-160, -200)]:
		put.call("gnd_pebbles", q.x, q.y, true)


## round 12 canyon details (PC-rendered) along the foot of the north wall, which faces the camera (the south wall's
## cliff faces away: its foot is hidden). West to east: a seep pool, a rock shelter travellers used, a glyph panel,
## a slab fallen off the wall, a talus fan, a rock window, an old pole ladder up a step, a raptor's nest pillar.
func _canyon(Y: Callable) -> void:
	var wall_z := func(x: float) -> float:
		return ValleyMap.creek_z(x) * 0.35 - 232.0
	for e in [["cny_seep", -200.0, 0.0], ["cny_shelter", -60.0, 0.0], ["cny_panel", 160.0, 0.0],
			["cny_fallslab", 520.0, 3.0], ["cny_talusfan", 640.0, -1.0], ["cny_window", 760.0, 1.0],
			["cny_ladder", 900.0, -1.0], ["cny_nestpillar", 1000.0, 2.0]]:
		var x: float = e[1]
		var z: float = wall_z.call(x) + float(e[2])
		if _ok(x, z, 2.0):
			p.add(e[0], Vector3(x, Y.call(x, z), z), 1.0)


## round 12b relics of the lost first wave (PC-rendered), for the captain to find on the flats: a colony pod's
## hatch, a toppled solar mast, a dew condenser, an old grave row and a marker pillar near the ruins, a broken rover
## axle, a dead beacon pylon on the west rise, the arc of a buried habitat ring out east.
func _relics(Y: Callable) -> void:
	for e in [["rel_hatch", 222.0, 34.0, false], ["rel_mast", 352.0, -64.0, false], ["rel_condenser", 606.0, 92.0, false],
			["rel_graves", 615.0, -52.0, false], ["rel_marker", 560.0, 22.0, false], ["rel_axle", 252.0, 122.0, true],
			["rel_pylon", -252.0, 58.0, false], ["rel_ring", 884.0, 42.0, false]]:
		var x: float = e[1]
		var z: float = e[2]
		if _ok(x, z, 1.5):
			p.add(e[0], Vector3(x, Y.call(x, z), z), 1.0, e[3])


## round 12c a herder's corner east of the farm (PC-rendered): a corral side and gate on its north edge, a trough
## fed by a pipe, a salt lick, a hay rack, a shade tarp, a hide frame and a stack of spare rails.
func _pens(Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, w := 0.0, d := 0.0, flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if w > 0.0:
			solids.append(Rect2(x - w * 0.5, z - d * 0.5, w, d))
	put.call("pen_rails", 134.0, 14.0, 8.2, 0.3)
	put.call("pen_gate", 140.0, 14.0)
	put.call("pen_trough", 134.0, 19.0)
	put.call("pen_lick", 138.5, 21.0)
	put.call("pen_feedrack", 130.0, 20.5)
	put.call("pen_shade", 136.5, 25.5)
	put.call("pen_hiderack", 129.5, 27.5)
	put.call("pen_railstack", 142.5, 26.0, 0.0, 0.0, true)


## round 12d more geology for the open flats (PC-rendered): mushroom rocks, a frost-split boulder, wind-cut stone
## fields, honeycombed boulders, a petrified log, a geode broken open, dark desert pavement patches.
func _geology(Y: Callable) -> void:
	for e in [["geo_mushroom", 204.0, -92.0], ["geo_mushroom", -122.0, -58.0], ["geo_split", 62.0, 150.0],
			["geo_split", 418.0, 24.0], ["geo_ventifacts", -42.0, -118.0], ["geo_ventifacts", 262.0, -36.0],
			["geo_tafoni", 152.0, 98.0], ["geo_tafoni", 702.0, -62.0], ["geo_petrlog", 482.0, 150.0],
			["geo_geode", 332.0, -98.0], ["geo_pavement", -198.0, 22.0], ["geo_pavement", 102.0, -118.0],
			["geo_pavement", 562.0, 104.0]]:
		var x: float = e[1]
		var z: float = e[2]
		if _ok(x, z, 2.0):
			p.add(e[0], Vector3(x, Y.call(x, z), z), 1.0, int(x) % 3 == 0)


## round 12e Halden backyards (PC-rendered): the homes south of the road (container home, cabin) keep their yards on
## the camera side: wash tub, rain barrels, a fowl coop, firewood, a roof dish, a tyre swing, spools as a table;
## a solar cooker by the crew hab.
func _yards(Y: Callable) -> void:
	var put := func(id: String, x: float, z: float, sol := Rect2(), flip := false) -> void:
		p.add(id, Vector3(x, Y.call(x, z), z), 1.0, flip)
		if sol.size.x > 0.0:
			solids.append(Rect2(x + sol.position.x, z + sol.position.y, sol.size.x, sol.size.y))
	put.call("yd_tub", 131.5, 5.0, Rect2(-0.5, -0.45, 1.0, 0.9))
	put.call("yd_barrels", 139.5, 4.6, Rect2(-1.0, -0.35, 2.0, 0.7))
	put.call("yd_coop", 146.0, 5.5, Rect2(-0.8, -1.1, 1.6, 1.0))
	put.call("yd_dish", 155.5, 3.6)
	put.call("yd_woodpile", 158.5, 4.0, Rect2(-1.0, -0.2, 2.0, 0.7))
	put.call("yd_swing", 150.0, 10.0)
	put.call("yd_spools", 164.0, -8.0, Rect2(-1.2, -0.6, 2.4, 1.2))
	put.call("yd_cooker", 66.0, -27.0)


## round 13c what travellers leave along the worn path from the pad to the forest (trailkit.py, PC-rendered): carved
## distance posts at its bends, waymark cairns, a wayside shrine, a handcart that broke down, a water cache, a stone
## seat with a shade cloth, a signal mirror, an old tent ring off the path. All on its south (camera) side.
func _trail_kit(Y: Callable) -> void:
	for e in [["trl_distpost", 260.0, 178.0], ["trl_distpost", 520.0, 163.0], ["trl_distpost", 900.0, 153.0],
			["trl_cairn", 400.0, 171.0], ["trl_cairn", 1100.0, 109.0], ["trl_shrine", 700.0, 163.0],
			["trl_cart", 620.0, 168.0], ["trl_cache", 1000.0, 131.0], ["trl_seat", 1200.0, 87.0],
			["trl_mirror", 1450.0, 80.0], ["trl_tentring", 800.0, 140.0]]:
		var x: float = e[1]
		var z: float = e[2]
		if _ok(x, z, 1.0):
			p.add(e[0], Vector3(x, Y.call(x, z), z), 1.0)
