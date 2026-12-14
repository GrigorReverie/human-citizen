extends RefCounted
class_name ForestKit
## Greybox stand-ins for the cold mountain forest (forest round 1, 2026-12-14). Built in code at real sizes, with the
## same vertex paint convention as the Blender biome kit (rgb = paint, a = leafiness), and registered into Foliage under
## "fr:..." keys so the scatter, the height buffer, cover and the pixel rule treat them like kit pieces.
## Round 2 (forest kit art on the PC) replaces these keys one by one with painted Blender meshes; the scatter keeps working.
##   ForestKit.register_all(foliage)
## Conifers: young fir (crown to the ground, real cover), grown fir (18 m), old fir (28 m, high open crown), snag,
## fallen log, stump, krummholz (wind-stunted firs at the treeline), alder (broadleaf by the water).
## Recoloured kit pieces (palette swap, same meshes): granite rocks and scree, meadow grass, alpine grass, berry shrub,
## fern clump.

const NEEDLE := Color(0.17, 0.27, 0.2)
const NEEDLE_LIT := Color(0.24, 0.36, 0.25)
const NEEDLE_OLD := Color(0.15, 0.23, 0.19)
const BARK := Color(0.33, 0.24, 0.18)
const BARK_DEAD := Color(0.55, 0.52, 0.47)
const LEAF := Color(0.36, 0.46, 0.24)
const LEAF_LIT := Color(0.47, 0.56, 0.3)

## mesh names this kit added (the place swaps their material for the forest tree shader)
static var names: Dictionary = {}


static func register_all(f: Foliage) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	for i in 3:
		_add(f, "fr:fir:young", "fir_young_%d" % i, conifer(rng, 4.5, 1.35, 0.03, 3 + i % 2, NEEDLE_LIT))
	for i in 3:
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
	for i in 2:
		_add(f, "fr:alder", "alder_%d" % i, alder(rng, 9.0 + 2.0 * i))
	# palette swaps of the Halden kit (same meshes): grey granite, green meadow, tawny alpine grass, shrubs
	for k in ["boulderS", "boulderM", "boulderL", "slab", "scree", "outcrop"]:
		_recolour(f, "rock:" + k, "fr:rock:" + k, func(c: Color) -> Color: return _granite(c))
	_recolour(f, "plant:grass:live", "fr:grass:meadow", func(c: Color) -> Color: return _tint(c, Color(0.42, 0.52, 0.26), 0.85))
	_recolour(f, "plant:grass:dry", "fr:grass:alpine", func(c: Color) -> Color: return _tint(c, Color(0.6, 0.55, 0.36), 0.8))
	_recolour(f, "plant:sage:live", "fr:shrub:berry", func(c: Color) -> Color: return _tint(c, Color(0.24, 0.36, 0.2), 0.9) if c.a > 0.3 else _tint(c, BARK, 0.7))
	_recolour(f, "plant:brush:live", "fr:shrub:fern", func(c: Color) -> Color: return _tint(c, Color(0.38, 0.55, 0.24), 0.9))
	_recolour(f, "clutter:pebbles", "fr:clutter:pebbles", func(c: Color) -> Color: return _granite(c))
	_recolour(f, "clutter:branch", "fr:clutter:branch", func(c: Color) -> Color: return _tint(c, Color(0.38, 0.3, 0.24), 0.7))


static func _add(f: Foliage, key: String, name: String, mesh: ArrayMesh) -> void:
	f.register_mesh(key, name, mesh)
	names[name] = true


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
	var g := Color(0.52, 0.53, 0.52) * (0.45 + 0.85 * l)
	return Color(g.r * 0.98, g.g, g.b * 1.04)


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
		_cone(b, rng, c, 0.05, hh, rng.randf_range(0.8, 1.3), 7, NEEDLE_OLD, NEEDLE)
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
	_prism(b, Vector3.ZERO, Vector3(0.3, h * 0.8, 0.1), 0.16, 0.07, 6, Color(0.6, 0.58, 0.52))
	for i in 3:
		var c := Vector3(rng.randf_range(-1.0, 1.2), h * rng.randf_range(0.58, 0.82), rng.randf_range(-1.0, 1.0))
		_blob(b, c, Vector3(rng.randf_range(1.6, 2.3), rng.randf_range(1.3, 1.9), rng.randf_range(1.6, 2.3)), LEAF, LEAF_LIT)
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
