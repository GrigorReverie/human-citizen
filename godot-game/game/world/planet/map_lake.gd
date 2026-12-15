class_name MapLake
extends WaterBody
## A lake or sea of the generated planet, one per ground chunk that dips below the map's water line (planet round 3b).
## It is the shared painted water (mechanics/water, PR 30 standard: moving light lines, rings, wading, swimming,
## floating bits): the depth map is baked from the chunk's own heights, so the shore the captain wades along is
## the shore the chart draws. The terrain bed is already the map's height (lake beds clamp at 6 m).

var wet := 0.0                       # fraction of the chunk under water (scales the floating bits)


## hm: n*n heights, step m apart, first vertex at origin (world x, z); level = the water surface y
func build_from(hm: PackedFloat32Array, n: int, step: float, origin: Vector2, lvl: float, side: float, mapcell := 1.25) -> void:
	level = lvl
	cell = mapcell
	rect = Rect2(origin, Vector2(side, side))
	var nm := maxi(2, ceili(side / cell))
	map = Image.create(nm, nm, false, Image.FORMAT_RGH)
	var wetc := 0
	for j in nm:
		var fz := clampf(((j + 0.5) * cell) / step, 0.0, n - 1.001)
		var jj := int(fz)
		var tz := fz - jj
		for i in nm:
			var fx_ := clampf(((i + 0.5) * cell) / step, 0.0, n - 1.001)
			var ii := int(fx_)
			var tx := fx_ - ii
			var a := lerpf(hm[jj * n + ii], hm[jj * n + ii + 1], tx)
			var b := lerpf(hm[(jj + 1) * n + ii], hm[(jj + 1) * n + ii + 1], tx)
			var h := lerpf(a, b, tz)
			var d := lvl - h
			if d > 0.0:
				wetc += 1
			# G = metres out from the shore (negative inside): height over the water line, doubled for a gentle shore
			map.set_pixel(i, j, Color(d, -d * 2.0, 0))
	wet = float(wetc) / float(nm * nm)
	map_tex = ImageTexture.create_from_image(map)


func drift_counts() -> Array:
	var k := clampf(wet * 1.6, 0.0, 1.6)
	return [roundi(40 * k), roundi(22 * k), roundi(16 * k), roundi(10 * k), roundi(14 * k)]


## a flat plane of the map's water over the cells of a COARSE chunk that lie below the line (no depth map, no
## bits: seen from far, one painted sheet). hm: n*n heights, step apart.
static func coarse_mesh(hm: PackedFloat32Array, n: int, step: float, origin: Vector2, lvl: float) -> ArrayMesh:
	var pv := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var lo := minf(minf(hm[j * n + i], hm[j * n + i + 1]), minf(hm[(j + 1) * n + i], hm[(j + 1) * n + i + 1]))
			if lo >= lvl:
				continue
			var x := origin.x + i * step
			var z := origin.y + j * step
			var b := pv.size()
			pv.append(Vector3(x, lvl, z))
			pv.append(Vector3(x + step, lvl, z))
			pv.append(Vector3(x, lvl, z + step))
			pv.append(Vector3(x + step, lvl, z + step))
			idx.append_array(PackedInt32Array([b, b + 1, b + 2, b + 1, b + 3, b + 2]))
	if pv.is_empty():
		return null
	var nv := PackedVector3Array()
	nv.resize(pv.size())
	nv.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = nv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
