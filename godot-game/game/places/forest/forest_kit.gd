extends RefCounted
class_name ForestKit
## Greybox stand-ins for the cold mountain forest (forest round 1, 2026-12-14). Built in code at real sizes, with the
## same vertex paint convention as the Blender biome kit (rgb = paint, a = leafiness), and registered into Foliage under
## "fr:..." keys so the scatter, the height buffer, cover and the pixel rule treat them like kit pieces.
## Round 2 (forest kit art on the PC) replaces these keys one by one with painted Blender meshes; the scatter keeps working.
##   ForestKit.register_all(foliage)
## Conifers: young fir (crown to the ground, real cover), grown fir (18 m), old fir (28 m, high open crown), snag,
## fallen log, stump, krummholz (wind-stunted firs at the treeline), alder (broadleaf by the water).
## Low ground plants as light stand-ins (a few blades or fronds each, so thousands stay cheap): fern, berry shrub,
## meadow tuft, alpine tuft, rush. Recoloured kit rocks (palette swap, same meshes): granite boulders, slabs, scree.

## paint as stored (display values; the kit shader turns them linear), like the Blender kit's vertex colours
const NEEDLE := Color(0.31, 0.43, 0.31)
const NEEDLE_LIT := Color(0.41, 0.53, 0.36)
const NEEDLE_OLD := Color(0.27, 0.38, 0.29)
const KRUMM := Color(0.46, 0.52, 0.4)
const KRUMM_LIT := Color(0.62, 0.66, 0.52)
const BARK := Color(0.47, 0.36, 0.27)
const BARK_DEAD := Color(0.7, 0.67, 0.6)
const LEAF := Color(0.5, 0.6, 0.32)
const LEAF_LIT := Color(0.62, 0.7, 0.38)
const FERN := Color(0.52, 0.68, 0.32)
const GRASS := Color(0.6, 0.68, 0.36)
const ALPINE := Color(0.72, 0.66, 0.44)
const RUSH := Color(0.5, 0.6, 0.3)

## mesh names this kit added (the place swaps their material for the forest tree shader)
static var names: Dictionary = {}


static func register_all(f: Foliage) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	for i in 2:
		_add(f, "fr:fir:young", "fir_young_%d" % i, conifer(rng, 4.5, 1.35, 0.03, 3 + i % 2, NEEDLE_LIT))
	for i in 2:
		_add(f, "fr:fir:grown", "fir_grown_%d" % i, conifer(rng, 18.0, 2.9, 0.16, 5 + i % 2, NEEDLE))
	for i in 2:
		_add(f, "fr:fir:old", "fir_old_%d" % i, conifer(rng, 28.0, 3.6, 0.3, 6, NEEDLE_OLD, 0.22))
	for i in 2:
		_add(f, "fr:krumm", "krumm_%d" % i, krummholz(rng))
	for i in 2:
		_add(f, "fr:snag", "snag_%d" % i, snag(rng, 12.0 + 4.0 * i))
	for i in 2:
		_add(f, "fr:log", "log_%d" % i, fallen_log(rng, 9.0 + 3.5 * i))
	for i in 2:
		_add(f, "fr:stump", "stump_%d" % i, stump(rng))
	for i in 3:
		f.register_mesh("fr:drift", "drift_%d" % i, snow_drift(rng, 1.0 + 0.15 * i))      # rock kind: the planet's snow rock tint makes it white-blue
	for i in 2:
		_add(f, "fr:alder", "alder_%d" % i, alder(rng, 9.0 + 2.0 * i))
	# palette swaps of the Halden kit (same meshes): grey granite, green meadow, tawny alpine grass, shrubs
	for k in ["boulderS", "boulderM", "boulderL", "slab", "scree", "outcrop"]:
		_recolour(f, "rock:" + k, "fr:rock:" + k, func(c: Color) -> Color: return _granite(c))
	for i in 2:
		_plant(f, "fr:shrub:fern", "fern_%d" % i, fern(rng))
		_plant(f, "fr:shrub:berry", "berry_%d" % i, berry(rng))
		_plant(f, "fr:grass:meadow", "tuft_%d" % i, tuft(rng, GRASS, 0.7))
		_plant(f, "fr:grass:alpine", "alptuft_%d" % i, tuft(rng, ALPINE, 0.45))
		_plant(f, "fr:rush", "rush_%d" % i, rush(rng))
	_recolour(f, "clutter:branch", "fr:clutter:branch", func(c: Color) -> Color: return _tint(c, Color(0.38, 0.3, 0.24), 0.7))


static func _add(f: Foliage, key: String, name: String, mesh: ArrayMesh) -> void:
	f.register_mesh(key, name, mesh)
	names[name] = true


## low plants keep the kit plant shader (sway, flutter, the shake when walked through): not in names
static func _plant(f: Foliage, key: String, name: String, mesh: ArrayMesh) -> void:
	f.register_mesh(key, name, mesh)


## palette swap: every vertex colour of every variant of a kit key goes through fn (alpha kept)
static func _recolour(f: Foliage, src: String, key: String, fn: Callable) -> void:
	for nm in f.variants(src):
		var m: Mesh = f.info[nm]["mesh"]
		var out := ArrayMesh.new()
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			for i in cols.size():
				var c: Color = fn.call(cols[i])
				c.a = cols[i].a
				cols[i] = c
			arr[Mesh.ARRAY_COLOR] = cols
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		f.register_mesh(key, "fr_" + nm, out)


static func _lum(c: Color) -> float:
	return c.r * 0.3 + c.g * 0.55 + c.b * 0.15


## desert ochre stone -> cold grey granite with a faint green-grey lichen cast, same light and dark pattern
static func _granite(c: Color) -> Color:
	var l := _lum(c)
	var g := clampf(0.66 + (l - 0.37) * 0.9, 0.3, 0.9)
	return Color(g * 0.98, g, g * 1.03)


static func _tint(c: Color, to: Color, k: float) -> Color:
	var l := _lum(c) / 0.5
	return c.lerp(Color(to.r * l, to.g * l, to.b * l), k)


# ------------------------------------------------------------------ builders
class _B:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()

	func vert(p: Vector3, nn: Vector3, col: Color) -> int:
		v.append(p)
		n.append(nn.normalized())
		c.append(col)
		return v.size() - 1

	func tri(a: int, b: int, d: int) -> void:
		idx.append_array([a, b, d])

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


## a tapered prism (trunk, branch) from a to b
static func _prism(b: _B, a: Vector3, e: Vector3, r0: float, r1: float, sides: int, col: Color) -> void:
	var ax := (e - a).normalized()
	var side := ax.cross(Vector3.FORWARD if absf(ax.y) > 0.9 else Vector3.UP).normalized()
	var up := side.cross(ax).normalized()
	var base := b.v.size()
	for i in sides:
		var t := TAU * i / sides
		var d := side * cos(t) + up * sin(t)
		b.vert(a + d * r0, d, col)
		b.vert(e + d * r1, d, col.lightened(0.06))
	for i in sides:
		var i0 := base + i * 2
		var i1 := base + ((i + 1) % sides) * 2
		b.tri(i0, i1, i0 + 1)
		b.tri(i1, i1 + 1, i0 + 1)


## a cone tier: a ring of radius r at y0 (tips droop a little), apex at y1, segments with a ragged edge
static func _cone(b: _B, rng: RandomNumberGenerator, cx: Vector2, y0: float, y1: float, r: float, seg: int, col: Color, lit: Color) -> void:
	var apex := b.vert(Vector3(cx.x, y1, cx.y), Vector3.UP, col.darkened(0.08))
	var ring := []
	var off := rng.randf() * TAU
	for i in seg:
		var t := off + TAU * i / seg
		var rr := r * rng.randf_range(0.82, 1.08)
		var p := Vector3(cx.x + cos(t) * rr, y0 - rr * 0.12 * rng.randf(), cx.y + sin(t) * rr)
		var nn := Vector3(cos(t) * (y1 - y0), rr, sin(t) * (y1 - y0))
		ring.append(b.vert(p, nn, lit.lerp(col, rng.randf() * 0.5)))
	for i in seg:
		b.tri(apex, ring[(i + 1) % seg], ring[i])
	# a shallow underside so a tier never reads as a hollow shell from a low sun or a steep slope
	var hub := b.vert(Vector3(cx.x, y0 + (y1 - y0) * 0.22, cx.y), Vector3.DOWN, col.darkened(0.35))
	for i in seg:
		b.tri(hub, ring[i], ring[(i + 1) % seg])


## fir / spruce: straight trunk, tiers of cones getting smaller to a spire; crown base as a share of height
static func conifer(rng: RandomNumberGenerator, h: float, r: float, base_k: float, tiers: int, col: Color, gap := 0.0) -> ArrayMesh:
	var b := _B.new()
	_prism(b, Vector3.ZERO, Vector3(0, h * 0.96, 0), h * 0.017 + 0.06, 0.04, 6, BARK)
	var y_lo := h * base_k
	var span := h - y_lo
	for i in tiers:
		var k := float(i) / tiers
		var y0 := y_lo + span * k * 0.92
		var y1 := minf(y0 + span * (0.42 - 0.18 * k), h)
		if i == tiers - 1:
			y1 = h
		var rr := r * (1.0 - k * 0.82) * rng.randf_range(0.9, 1.05)
		if gap > 0.0 and i > 0 and rng.randf() < 0.5:
			rr *= 1.0 - gap
		var wob := Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12)) * r
		var shade := col.lerp(NEEDLE_LIT, k * 0.35)
		_cone(b, rng, wob * (0.3 + k), y0, y1, rr, 9 if r > 2.0 else 7, shade, shade.lightened(0.12))
	return b.mesh()


## wind-stunted firs at the treeline: a low mat of three squat cones, flagged away from the wind
static func krummholz(rng: RandomNumberGenerator) -> ArrayMesh:
	var b := _B.new()
	for i in 3:
		var c := Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.9, 0.9))
		var hh := rng.randf_range(0.8, 1.6)
		_prism(b, Vector3(c.x, 0, c.y), Vector3(c.x, hh * 0.8, c.y), 0.07, 0.03, 5, BARK)
		# weathered olive needles with pale wind-burnt and frosted tips (was the dark forest fir paint: from above, a low
		# mat of it read as a black patch on open ground, Grigor 2026-12-18)
		_cone(b, rng, c, 0.05, hh, rng.randf_range(0.8, 1.3), 7, KRUMM, KRUMM_LIT)
	return b.mesh()


## a standing dead tree: bleached trunk, broken top, a few stubs
static func snag(rng: RandomNumberGenerator, h: float) -> ArrayMesh:
	var b := _B.new()
	_prism(b, Vector3.ZERO, Vector3(0.2, h, -0.1), 0.32, 0.1, 6, BARK_DEAD)
	for i in 7:
		var y := rng.randf_range(h * 0.3, h * 0.92)
		var t := rng.randf() * TAU
		var l := rng.randf_range(0.6, 1.8) * (1.0 - y / h * 0.5)
		var a := Vector3(0.2 * y / h, y, -0.1 * y / h)
		_prism(b, a, a + Vector3(cos(t) * l, -l * 0.25, sin(t) * l), 0.07, 0.02, 4, BARK_DEAD.darkened(0.1))
	return b.mesh()


## a fallen trunk along +x lying on the ground, with its root plate standing up at the base end
static func fallen_log(rng: RandomNumberGenerator, l: float) -> ArrayMesh:
	var b := _B.new()
	var r := 0.34 + l * 0.012
	_prism(b, Vector3(-l * 0.5, r * 0.85, 0), Vector3(l * 0.5, r * 0.6, 0), r, r * 0.55, 7, BARK.lerp(BARK_DEAD, 0.35))
	# root plate: a ragged disc of earth and roots on edge
	var cx := Vector3(-l * 0.5 - 0.1, 1.1, 0)
	var hub := b.vert(cx + Vector3(-0.15, 0, 0), Vector3.LEFT, Color(0.3, 0.24, 0.18))
	var ring := []
	for i in 10:
		var t := TAU * i / 10.0
		var rr := rng.randf_range(0.9, 1.35)
		ring.append(b.vert(cx + Vector3(0, sin(t) * rr * 0.9, cos(t) * rr), Vector3(-1, sin(t) * 0.3, cos(t) * 0.3), Color(0.36, 0.28, 0.2)))
	for i in 10:
		b.tri(hub, ring[i], ring[(i + 1) % 10])
	for i in 4:
		var s := Vector3(l * 0.5 * rng.randf_range(-0.6, 0.8), r * 0.8, 0)
		var t := rng.randf_range(-0.8, 0.8) + (PI if i % 2 else 0.0)
		_prism(b, s, s + Vector3(0.3, rng.randf_range(0.2, 0.7), sin(t) * 0.9), 0.06, 0.02, 4, BARK_DEAD)
	return b.mesh()


## a snow drift banked behind a rock: a low wedge along +x (the way the wind blows), steep and short upwind, a long tail downwind.
## Unit rock size; the planet scales it with the rock. Pale vertex colours, bluer low down.
static func snow_drift(rng: RandomNumberGenerator, k: float) -> ArrayMesh:
	var b := _B.new()
	var rows := 7
	var cols := 9
	var idx := []
	for j in rows:
		var row := []
		var vz := (float(j) / (rows - 1)) * 2.0 - 1.0
		for i in cols:
			var u := float(i) / (cols - 1)                     # 0 upwind .. 1 tail
			var x := lerpf(-0.9, 3.6, u) * k
			var half := (1.0 - u * 0.85) * 1.1 * k
			var z := vz * half
			var env := (1.0 - vz * vz) * (smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.35, 1.0, u)) * 0.85 + 0.15 * (1.0 - u))
			var y := 0.62 * k * env * (0.9 + 0.2 * rng.randf())
			var low := clampf(y / (0.62 * k), 0.0, 1.0)
			row.append(b.vert(Vector3(x, y - 0.05, z), Vector3(0.0, 1.0, 0.0), Color(0.78, 0.83, 0.92).lerp(Color(0.97, 0.98, 1.0), low)))
		idx.append(row)
	for j in rows - 1:
		for i in cols - 1:
			b.tri(idx[j][i], idx[j][i + 1], idx[j + 1][i])
			b.tri(idx[j][i + 1], idx[j + 1][i + 1], idx[j + 1][i])
	return b.mesh()


static func stump(rng: RandomNumberGenerator) -> ArrayMesh:
	var b := _B.new()
	var h := rng.randf_range(0.45, 0.9)
	_prism(b, Vector3.ZERO, Vector3(0, h, 0), 0.42, 0.36, 7, BARK)
	var hub := b.vert(Vector3(0, h + 0.05, 0), Vector3.UP, Color(0.62, 0.5, 0.36))
	var ring := []
	for i in 7:
		var t := TAU * i / 7.0
		ring.append(b.vert(Vector3(cos(t) * 0.36, h - rng.randf() * 0.12, sin(t) * 0.36), Vector3.UP, Color(0.55, 0.44, 0.32)))
	for i in 7:
		b.tri(hub, ring[(i + 1) % 7], ring[i])
	return b.mesh()


## broadleaf by the water (alder / birch stand-in): pale trunk, two or three rounded leaf masses
static func alder(rng: RandomNumberGenerator, h: float) -> ArrayMesh:
	var b := _B.new()
	_prism(b, Vector3.ZERO, Vector3(0.3, h * 0.75, 0.1), 0.2, 0.08, 6, Color(0.72, 0.7, 0.64))
	_prism(b, Vector3(0.1, h * 0.35, 0), Vector3(1.4, h * 0.6, 0.6), 0.09, 0.04, 5, Color(0.72, 0.7, 0.64))
	_blob(b, Vector3(0.2, h * 0.68, 0.0), Vector3(2.6, 2.4, 2.6), LEAF, LEAF_LIT)
	for i in 3:
		var c := Vector3(rng.randf_range(-1.6, 1.8), h * rng.randf_range(0.42, 0.62), rng.randf_range(-1.6, 1.6))
		_blob(b, c, Vector3(rng.randf_range(1.7, 2.3), rng.randf_range(1.4, 1.9), rng.randf_range(1.7, 2.3)), LEAF, LEAF_LIT)
	return b.mesh()


## a low-poly rounded mass (octahedron split once), leafy
static func _blob(b: _B, c: Vector3, s: Vector3, col: Color, lit: Color) -> void:
	var dirs := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	var faces := [[0, 2, 4], [0, 4, 3], [0, 3, 5], [0, 5, 2], [1, 4, 2], [1, 3, 4], [1, 5, 3], [1, 2, 5]]
	for f in faces:
		var a: Vector3 = dirs[f[0]]
		var bb: Vector3 = dirs[f[1]]
		var d: Vector3 = dirs[f[2]]
		var ab := (a + bb).normalized()
		var bd := (bb + d).normalized()
		var da := (d + a).normalized()
		for t in [[a, ab, da], [ab, bb, bd], [da, bd, d], [ab, bd, da]]:
			var ids := []
			for q: Vector3 in t:
				var colv := lit if q.y > 0.3 else (col if q.y > -0.3 else col.darkened(0.25))
				var cc := colv
				cc.a = 1.0
				ids.append(b.vert(c + q * s, q, cc))
			b.tri(ids[0], ids[1], ids[2])


# ------------------------------------------------------------------ low plants (cheap stand-ins)
## a thin tapered blade from p leaning along d, 2 triangles, leafy
static func _blade(b: _B, p: Vector3, d: Vector3, w: float, col: Color) -> void:
	var side := d.cross(Vector3.UP).normalized() * w
	if side.length() < 0.001:
		side = Vector3(w, 0, 0)
	var nn := side.cross(d).normalized()
	if nn.y < 0.0:
		nn = -nn
	var c0 := col.darkened(0.25)
	c0.a = 1.0
	var c1 := col.lightened(0.1)
	c1.a = 1.0
	var a := b.vert(p - side, nn, c0)
	var e := b.vert(p + side, nn, c0)
	var mid := b.vert(p + d * 0.55 + Vector3(0, 0.02, 0), nn, col)
	var tip := b.vert(p + d, nn, c1)
	b.tri(a, e, mid)
	b.tri(a, mid, tip)


## fern: 7 fronds arching out from the middle, about 0.8 m high and 1.4 m across
static func fern(rng: RandomNumberGenerator) -> ArrayMesh:
	var b := _B.new()
	for i in 7:
		var t := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
		var out := rng.randf_range(0.55, 0.8)
		var up := rng.randf_range(0.55, 0.85)
		var d := Vector3(cos(t) * out, up, sin(t) * out)
		_blade(b, Vector3(0, 0.02, 0), d, 0.16, FERN.lerp(FERN.darkened(0.2), rng.randf()))
	return b.mesh()


## berry shrub (bilberry / huckleberry stand-in): two low rounded masses, dark leaves, about 0.9 m
static func berry(rng: RandomNumberGenerator) -> ArrayMesh:
	var b := _B.new()
	_blob(b, Vector3(0, 0.42, 0), Vector3(0.75, 0.42, 0.7), Color(0.33, 0.45, 0.28), Color(0.42, 0.54, 0.32))
	_blob(b, Vector3(rng.randf_range(0.3, 0.6), 0.32, rng.randf_range(-0.4, 0.4)), Vector3(0.55, 0.32, 0.5), Color(0.36, 0.44, 0.27), Color(0.46, 0.55, 0.33))
	return b.mesh()


## a grass tuft: 6 blades fanning out, h metres high
static func tuft(rng: RandomNumberGenerator, col: Color, h: float) -> ArrayMesh:
	var b := _B.new()
	for i in 6:
		var t := TAU * i / 6.0 + rng.randf_range(-0.4, 0.4)
		var o := rng.randf_range(0.15, 0.35) * h
		_blade(b, Vector3(cos(t) * 0.05, 0.0, sin(t) * 0.05), Vector3(cos(t) * o, h * rng.randf_range(0.75, 1.1), sin(t) * o), 0.035, col.lerp(col.darkened(0.25), rng.randf()))
	return b.mesh()


## rushes: tall straight stems, about 1 m
static func rush(rng: RandomNumberGenerator) -> ArrayMesh:
	var b := _B.new()
	for i in 8:
		var t := rng.randf() * TAU
		var o := rng.randf_range(0.0, 0.12)
		_blade(b, Vector3(cos(t) * o, 0.0, sin(t) * o), Vector3(cos(t) * 0.12, rng.randf_range(0.75, 1.15), sin(t) * 0.12), 0.018, RUSH.lerp(RUSH.darkened(0.3), rng.randf()))
	return b.mesh()
