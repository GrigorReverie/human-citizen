class_name ValleyMap
extends RefCounted
## Pixel pivot phase 1: "Sennet Wash", a Halden side valley (Wren). The land the valley test stands on, as functions
## (used once by the baker, tools/bake_valley.gd) and as the baked pictures the game reads (height + ground kinds).
## Layout (Sid / Lili): the pad at (0, 0) on the dry valley floor; the creek winds down from the cold forest in the
## east, past the pad to the south, into a seep pool in the west. The south wall steps up in a cliff band with a cave
## mouth at its foot; a mesa stands on the north rim; a crashed hauler lies in the north-east, its debris strewn back
## towards the pad. Up the creek the valley climbs into the forest and opens into a clearing big enough for the Brask.
## Metres: x east, z south, y up. Baked at 2 m per texel.

const X0 := -768.0
const Z0 := -768.0
const W := 3072.0
const D := 1536.0
const TEX := 2.0
const PAD := Vector2(0, 0)
const PAD_R := 46.0
const PAD_Y := 0.0
## every landing pad: centre + half of its concrete square (m). LAND anywhere over the square (or within 10 m of its
## kerb) and she centres herself on it (Grigor 12-25). A new pad only needs a line here.
const PADS := [{"c": Vector2(0, 0), "half": 32.0}]
const PAD_MARGIN := 10.0


## the centre of the pad she is over (or within PAD_MARGIN of), nearest first; null when there is none
static func pad_under(p: Vector2):
	var best = null
	var bd := INF
	for pd in PADS:
		var c: Vector2 = pd["c"]
		var sq := maxf(absf(p.x - c.x), absf(p.y - c.y))
		if sq <= float(pd["half"]) + PAD_MARGIN and p.distance_to(c) < bd:
			bd = p.distance_to(c)
			best = c
	return best
const CLEARING := Vector2(1900, 140)
const CLEARING_R := 42.0          # room for the 58 m Brask to set down, trees close round it
## Lowhollow (12-30, Grigor: "lead into the underground from a small rock ... I don't want to see basically a building
## of the size of the cave"): open desert, with one low ledge (LEDGE) and a cut in the ground running down under it to
## the mouth. CAVE = the cave's layout origin, by the cut's outer end (blender/pixel_town/cave.py). BUTTE = the land the
## cave lies under (named for the rock that stood there): level, walked and driven like the rest, but too thin for a ship.
const CAVE := Vector2(430, -50)
const CAVE_OLD := Vector2(520, 392)      # the south cliff band where the cave used to be (the rope climb is there)
const BUTTE := Rect2(410, -98.5, 47, 49)        # round 8: grown north + east for the deep cave
const LEDGE := Rect2(418, -67, 25, 25)
const MESA := Vector2(760, -430)
## Grigor 12-21 NOTE: "north should be up on the map and how I'm seeing up on the world". The fixed corner camera
## looks along world (+x, -z): that is the game's north (screen up), on the wrist map, the compass and in directions.
const NORTH_DEG := 45.0                       # world bearing (from -z, clockwise towards +x) the game calls north
const NORTH := Vector2(0.70711, -0.70711)     # world xz of north (screen up)
const EAST := Vector2(0.70711, 0.70711)       # world xz of east (screen right)


## compass bearing of a world xz direction: 0 = north (screen up), 90 = east (screen right)
static func bearing(d: Vector2) -> float:
	return fposmod(rad_to_deg(atan2(d.dot(EAST), d.dot(NORTH))), 360.0)


static func dir_word(d: Vector2) -> String:
	return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int(round(bearing(d) / 45.0)) % 8]
const WRECK := Vector2(1080, -260)
const POOL := Vector2(-560, 250)
## Halden's outpost (phase 2): east of the pad along the road, the same plan as version 2 (halden.gd _outpost)
const OUTPOST := Rect2(52, -66, 112, 74)
const OUTPOST_Y := 1.0
const ROAD_Z := -15.5

## mud 0..1 on the low banks (12-29): slow water drops its silt on the inside of the creek's bends and round the seep
## pool, so there it lies 1 to 4.5 m wide, with dry bank between. pixel/ground.gdshader (mud_k) draws the same shape:
## change both. soaked = how wet rain has left the land (0..1): wider and more of it
static func mud(x: float, z: float, soaked := 0.0) -> float:
	var out := 0.0
	var dz := z - creek_z(x)
	if creek_on(x) and absf(dz) < 18.0:
		var sd := signf(dz)
		var bend := -(0.2035 * sin(x / 340.0 + 0.6) + sin(x / 97.0 + 2.0))
		var patch := 0.55 * sd * bend + 0.5 * sin(x * 0.061 + 1.7 + sd * 2.0) + 0.35 * sin(x * 0.143 + sd)
		out = _mud_band(absf(dz) - 7.5 - 2.0 * sin(x * 0.03), patch, soaked)
	var px := x - POOL.x
	var pz := z - POOL.y
	var r := sqrt(px * px + pz * pz)
	if r < 56.0:
		var a := atan2(pz, px)
		out = maxf(out, _mud_band(r - 46.0, 0.3 + 0.6 * sin(a * 3.0 + 1.0) + 0.3 * sin(a * 7.0), soaked))
	return out


static func _mud_band(e: float, patch: float, soaked: float) -> float:
	var k := smoothstep(0.15, 0.55, patch + soaked * 0.5)
	var w := lerpf(1.2, 4.5, k) + soaked
	return k * (1.0 - smoothstep(w - 0.5, w + 1.0, e)) * smoothstep(-3.5, -2.0, e)


var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()


func _init() -> void:
	_n1.seed = 7
	_n1.frequency = 0.004
	_n1.fractal_octaves = 4
	_n2.seed = 11
	_n2.frequency = 0.03
	_n2.fractal_octaves = 2


## the creek's line: z of its centre at this x (it starts in the forest, ends at the pool)
static func creek_z(x: float) -> float:
	return 205.0 + 70.0 * sin(x / 340.0 + 0.6) + 28.0 * sin(x / 97.0 + 2.0)


static func creek_on(x: float) -> bool:
	return x > POOL.x - 30.0 and x < 2900.0


## 0 = dry valley, 1 = forest (by distance up the valley, ragged edge)
func forest_k(x: float, z: float) -> float:
	var edge := 1280.0 + 140.0 * _n1.get_noise_2d(z * 0.6, 40.0)
	var k := smoothstep(edge - 90.0, edge + 160.0, x)
	# a ribbon of green along the creek reaches further down the valley
	var cz := creek_z(x)
	var near := 1.0 - smoothstep(18.0, 70.0, absf(z - cz))
	k = maxf(k, near * smoothstep(700.0, 1250.0, x) * 0.8)
	return clampf(k, 0.0, 1.0)


var _cave_y := INF


## the butte stands on level ground at the cave mouth's height (its own picture is the hill)
func height(x: float, z: float) -> float:
	var y := _land(x, z)
	if _cave_y == INF:
		_cave_y = _land(CAVE.x, CAVE.y)
	var bd := maxf(maxf(BUTTE.position.x - x, x - BUTTE.end.x), maxf(BUTTE.position.y - z, z - BUTTE.end.y))
	return lerpf(_cave_y - 0.15, y, smoothstep(0.0, 16.0, bd))


func _land(x: float, z: float) -> float:
	var cz := creek_z(x)
	var floor_y := 0.018 * maxf(x, 0.0) + 0.004 * minf(x, 0.0)
	# the valley floor follows the creek's line loosely; the walls rise either side
	var mid := cz * 0.35
	var off := z - mid
	var wall := 0.0
	# north wall: soft slopes up to the rim (mesa side)
	if off < 0.0:
		wall = smoothstep(230.0, 520.0, -off) * 70.0
	else:
		# south wall: a cliff band (steep step) above a talus slope
		var d := off
		wall = smoothstep(150.0, 230.0, d) * 10.0 + smoothstep(228.0, 246.0, d) * 34.0 + smoothstep(260.0, 560.0, d) * 40.0
	var y := floor_y + wall
	y += _n1.get_noise_2d(x, z) * 7.0 * (0.35 + 0.65 * smoothstep(80.0, 400.0, absf(off)))
	y += _n2.get_noise_2d(x, z) * 0.6
	# forest country rolls more
	y += forest_k(x, z) * _n1.get_noise_2d(x * 1.7 + 300.0, z * 1.7) * 9.0
	# creek channel
	if creek_on(x):
		var dc := absf(z - cz)
		y -= (1.0 - smoothstep(3.0, 15.0, dc)) * 2.4
	# seep pool at the west end
	var dp := Vector2(x, z).distance_to(POOL)
	y -= (1.0 - smoothstep(20.0, 60.0, dp)) * 3.0
	# the pad: flat
	# the square pad (72 m) sits flush: flat to 40 m out on both axes, easing into the land over 70 m (no berm)
	var pq := maxf(absf(x - PAD.x), absf(z - PAD.y))
	y = lerpf(PAD_Y, y, smoothstep(40.0, 110.0, pq))
	# Halden's outpost: a levelled yard (rect), easing into the land over 30 m
	var od := maxf(maxf(OUTPOST.position.x - x, x - OUTPOST.end.x), maxf(OUTPOST.position.y - z, z - OUTPOST.end.y))
	y = lerpf(OUTPOST_Y, y, smoothstep(0.0, 30.0, od))
	# the forest clearing: gentle and level enough for the Brask
	var cd := Vector2(x, z).distance_to(CLEARING)
	var cy := 0.018 * CLEARING.x + 1.0
	y = lerpf(cy, y, smoothstep(CLEARING_R * 0.6, CLEARING_R + 40.0, cd))
	# the wreck sits in a scraped furrow
	var wd := Vector2(x, z) - WRECK
	var along := wd.dot(Vector2(0.94, 0.34))
	var across := wd.dot(Vector2(-0.34, 0.94))
	if along > -150.0 and along < 30.0:
		y -= (1.0 - smoothstep(4.0, 12.0, absf(across))) * 1.3 * smoothstep(-150.0, -60.0, along)
	return y


## water depth (m) of the creek / pool at a point (0 = dry)
func water(x: float, z: float) -> float:
	var w := 0.0
	if creek_on(x):
		var dc := absf(z - creek_z(x))
		w = (1.0 - smoothstep(2.0, 7.5 + 2.0 * sin(x * 0.03), dc)) * 0.9
	var dp := Vector2(x, z).distance_to(POOL)
	w = maxf(w, (1.0 - smoothstep(28.0, 46.0, dp)) * 2.0)
	return w


## bare rock (cliff faces, talus) 0..1
func rock(x: float, z: float) -> float:
	var off := z - creek_z(x) * 0.35
	var r := 0.0
	if off > 0.0:
		r = smoothstep(220.0, 232.0, off) * (1.0 - smoothstep(250.0, 262.0, off))
	# bare rock showing through the sand round Lowhollow's ledge, in uneven patches
	var ld := Vector2(x, z).distance_to(CAVE + Vector2(1.0, -7.0)) + _n2.get_noise_2d(x * 2.0, z * 2.0) * 4.0
	r = maxf(r, 0.29 * (1.0 - smoothstep(4.0, 9.0, ld)))
	return r


## the pictures the game reads: height (16 bit in R + G, y = -20 + v * 120 / 65535 ... see H0 / H1) and ground kinds
## (R forest, G water depth / 2, B rock, A path)
const H0 := -20.0
const H1 := 140.0


func bake(path_h: String, path_k: String) -> void:
	var nx := int(W / TEX)
	var nz := int(D / TEX)
	var ih := Image.create(nx, nz, false, Image.FORMAT_RGBA8)
	var ik := Image.create(nx, nz, false, Image.FORMAT_RGBA8)
	for j in nz:
		var z := Z0 + (j + 0.5) * TEX
		for i in nx:
			var x := X0 + (i + 0.5) * TEX
			var y := height(x, z)
			var v := int(clampf((y - H0) / (H1 - H0), 0.0, 1.0) * 65535.0)
			ih.set_pixel(i, j, Color8(v >> 8, v & 255, 0, 255))
			ik.set_pixel(i, j, Color(forest_k(x, z), clampf(water(x, z) / 2.0, 0.0, 1.0), rock(x, z), path_k(x, z)))
	ih.save_png(path_h)
	ik.save_png(path_k)


## The heights as they travel in the game's download (valley_h.bin): each texel holds only how far it is off the plane
## through its three neighbours, which packs far smaller than the heights' own two bytes. Nothing is lost: unpack() gives
## back every bit of valley_h.png (tools/pack_valley.gd writes it and checks that).
static func pack(img: Image, path: String) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.duplicate() as Image
	src.convert(Image.FORMAT_RG8)
	var b := src.get_data()
	var o := PackedByteArray()
	o.resize(w * h * 3)
	for j in h:
		for i in w:
			var at := func(a: int, c: int) -> int: return 0 if a < 0 or c < 0 else b[(c * w + a) * 2] * 256 + b[(c * w + a) * 2 + 1]
			var r: int = (at.call(i, j) - at.call(i - 1, j) - at.call(i, j - 1) + at.call(i - 1, j - 1)) & 65535
			if r > 32767:
				r -= 65536
			var z := r * 2 if r >= 0 else -r * 2 - 1
			var k := (j * w + i) * 3
			o[k] = z >> 8
			o[k + 1] = z & 255
	Image.create_from_data(w, h, false, Image.FORMAT_RGB8, o).save_webp(path + ".webp")
	DirAccess.rename_absolute(path + ".webp", path)


static func unpack(path: String) -> Image:
	var d := Image.new()
	d.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
	d.convert(Image.FORMAT_RG8)
	var w := d.get_width()
	var h := d.get_height()
	var b := d.get_data()
	var row := PackedInt32Array()
	row.resize(w)
	var k := 0
	for j in h:
		var left := 0
		var upleft := 0
		for i in w:
			var z := b[k] * 256 + b[k + 1]
			var up := row[i]
			left = ((z >> 1 if z & 1 == 0 else -((z + 1) >> 1)) + up + left - upleft) & 65535
			upleft = up
			row[i] = left
			b[k] = left >> 8
			b[k + 1] = left & 255
			k += 2
	return Image.create_from_data(w, h, false, Image.FORMAT_RG8, b)


## worn path: pad to creek, along the creek to the forest (people walk it)
func path_k(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1.0e9
	var pts := [Vector2(30, 40), Vector2(90, 150), Vector2(260, 175), Vector2(520, 160), Vector2(900, 150), Vector2(1300, 60), Vector2(1600, 90), Vector2(1840, 130)]
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a.lerp(b, t)))
	var trail := 1.0 - smoothstep(0.8, 2.2, best + _n2.get_noise_2d(x * 3.0, z * 3.0) * 0.8)
	# the outpost road: from the pad's east kerb along the street, a graded track 6 m wide
	var road := 0.0
	if x > 30.0 and x < OUTPOST.end.x + 20.0:
		road = 1.0 - smoothstep(2.6, 3.6, absf(z - ROAD_Z) + _n2.get_noise_2d(x * 2.0, z * 2.0) * 0.5)
		road *= smoothstep(30.0, 38.0, x) * (1.0 - smoothstep(OUTPOST.end.x + 5.0, OUTPOST.end.x + 20.0, x))
	return maxf(trail, road)
