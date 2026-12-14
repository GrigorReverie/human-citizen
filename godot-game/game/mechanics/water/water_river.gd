class_name WaterRiver
extends WaterBody
## Running water along a line: a creek, a river, a channel in a cave. The place gives the centre line with, per
## point, the surface height, the half width and the depth in the middle; the river cuts its channel into the
## place's height (carve), answers depth, surface and current anywhere, and paints itself as a ribbon whose
## sheen runs downstream. Flow follows the line from the first point to the last.
##
##   var r := WaterRiver.new()
##   r.setup(points: PackedVector2Array, surface: PackedFloat32Array, half_width: PackedFloat32Array,
##           depth: PackedFloat32Array, discharge_m3s)   # one number, or one per point (a creek grows from its
##                                                         # seep, a stream sinks into a gravel fan)
##   height_at(x, z) = r.carve(x, z, base(x, z))         # in the place
##   add_child(r); r.build_water(); waters.add(r)
##
## Speed comes from the discharge: the same water has to pass every cross-section, so narrow shallow riffles run
## fast and wide deep pools are almost still (speed = discharge / wetted area). The middle runs faster than the
## edges. The bank on the camera side is a gentle bar, the far bank a steeper cut (the profile exponents).
## Greybox: the current's look (foam, eddies, a waterfall) is the forest round 3's art.

const GRID := 16.0                 # m, bucket size for finding the nearest stretch fast
var pts := PackedVector2Array()
var surf := PackedFloat32Array()   # surface height at each point
var hw := PackedFloat32Array()     # half width at each point
var dep := PackedFloat32Array()    # depth in the middle at each point
var spd := PackedFloat32Array()    # mean speed at each point (m/s), from the discharge
var discharge := 1.5               # m3/s (the largest, when given per point)
var q_at := PackedFloat32Array()   # discharge at each point
var bank_w := 3.0                  # m beyond the edge where the bank meets the place's own ground
var lip := 0.15                    # m, bank edge above the water
var near_p := 2.0                  # bed profile exponent on the camera side (gentle gravel bar)
var far_p := 6.0                   # ... on the far side (cut bank)
var cols := 13                     # ribbon vertices across
var length := 0.0
var _cum := PackedFloat32Array()   # distance along the line at each point
var _grid := {}                    # Vector2i -> Array of segment indices


func setup(points: PackedVector2Array, surface_h: PackedFloat32Array, half_width: PackedFloat32Array,
		depth_mid: PackedFloat32Array, q: Variant = 1.5) -> void:
	pts = points
	surf = surface_h
	hw = half_width
	dep = depth_mid
	var n := pts.size()
	q_at.resize(n)
	discharge = 0.0
	for i in n:
		q_at[i] = float(q[i]) if q is PackedFloat32Array or q is Array else float(q)
		discharge = maxf(discharge, q_at[i])
	spd.resize(n)
	_cum.resize(n)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in n:
		# wetted area of the cross-section: about 0.6 of width x middle depth for these bank shapes
		spd[i] = clampf(q_at[i] / maxf(2.0 * hw[i] * dep[i] * 0.6, 0.05), 0.0, 4.0)
		_cum[i] = 0.0 if i == 0 else _cum[i - 1] + pts[i].distance_to(pts[i - 1])
		var r := hw[i] + bank_w + 1.0
		lo = lo.min(pts[i] - Vector2(r, r))
		hi = hi.max(pts[i] + Vector2(r, r))
	length = _cum[n - 1] if n > 0 else 0.0
	rect = Rect2(lo, hi - lo)
	level = surf[0] if n > 0 else 0.0
	_grid.clear()
	for i in n - 1:
		var r := maxf(hw[i], hw[i + 1]) + bank_w + 1.0
		var a := pts[i].min(pts[i + 1]) - Vector2(r, r)
		var b := pts[i].max(pts[i + 1]) + Vector2(r, r)
		for gx in range(floori(a.x / GRID), floori(b.x / GRID) + 1):
			for gz in range(floori(a.y / GRID), floori(b.y / GRID) + 1):
				var k := Vector2i(gx, gz)
				if not _grid.has(k):
					_grid[k] = []
				_grid[k].append(i)


## nearest stretch: [segment, t along it 0..1, signed offset (+ = camera side), distance]
func _near(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var segs: Array = _grid.get(Vector2i(floori(x / GRID), floori(z / GRID)), [])
	var best := [-1, 0.0, 0.0, INF]
	for i in segs:
		var a := pts[i]
		var b := pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var q := a + ab * t
		var dd := p.distance_to(q)
		if dd < best[3]:
			var nrm := Vector2(-ab.y, ab.x).normalized()
			if nrm.dot(Vector2(-0.7071, 0.7071)) < 0.0:
				nrm = -nrm
			# true distance, signed by side: past either end this is the distance to the end point, so the
			# river's ends (bed, water, current) come out round instead of cut square
			best = [i, t, dd if (p - q).dot(nrm) >= 0.0 else -dd, dd]
	return best


func _lerp_at(arr: PackedFloat32Array, i: int, t: float) -> float:
	return lerpf(arr[i], arr[i + 1], t)


func contains(x: float, z: float) -> bool:
	return rect.has_point(Vector2(x, z)) and _grid.has(Vector2i(floori(x / GRID), floori(z / GRID)))


## 0 in the middle, 1 at the water's edge (signed side picks the bank profile)
func _bed_k(off: float, w: float) -> float:
	var lat := clampf(absf(off) / maxf(w, 0.1), 0.0, 1.0)
	return 1.0 - pow(lat, near_p if off > 0.0 else far_p)


func depth_at(x: float, z: float) -> float:
	if not contains(x, z):
		return 0.0
	var n := _near(x, z)
	if n[0] < 0:
		return 0.0
	var w := _lerp_at(hw, n[0], n[1])
	if absf(n[2]) >= w:
		return 0.0
	return _lerp_at(dep, n[0], n[1]) * _bed_k(n[2], w)


func surface_y(x: float, z: float) -> float:
	var n := _near(x, z)
	if n[0] < 0:
		return level
	return _lerp_at(surf, n[0], n[1])


func flow_at(x: float, z: float) -> Vector2:
	if not contains(x, z):
		return Vector2.ZERO
	var n := _near(x, z)
	if n[0] < 0:
		return Vector2.ZERO
	var w := _lerp_at(hw, n[0], n[1])
	var lat := absf(n[2]) / maxf(w, 0.1)
	if lat >= 1.0:
		return Vector2.ZERO
	var dir := (pts[n[0] + 1] - pts[n[0]]).normalized()
	# the middle runs about 1.3 x the mean, the edges slow to a third of it
	return dir * _lerp_at(spd, n[0], n[1]) * lerpf(1.3, 0.35, lat * lat)


func carve(x: float, z: float, h: float) -> float:
	if not contains(x, z):
		return h
	var n := _near(x, z)
	if n[0] < 0:
		return h
	var w := _lerp_at(hw, n[0], n[1])
	var s := _lerp_at(surf, n[0], n[1])
	var off: float = n[2]
	if absf(off) < w:
		return s - _lerp_at(dep, n[0], n[1]) * _bed_k(off, w)
	var o := absf(off) - w
	if o > bank_w:
		return h
	# the bank: up from the water's edge to a low lip, then into the place's own ground
	return lerpf(s + lip * smoothstep(0.0, 0.8, o), h, smoothstep(0.6, bank_w, o))


func inward(x: float, z: float) -> float:
	var n := _near(x, z)
	if n[0] < 0:
		return -99.0
	return _lerp_at(hw, n[0], n[1]) - absf(n[2])


func keep_out(x: float, z: float, margin := 1.0) -> bool:
	return contains(x, z) and inward(x, z) > -margin


func surface(x: float, z: float, _ground_h: float) -> StringName:
	if not contains(x, z):
		return &""
	var s := inward(x, z)
	if s > 0.0:
		return &"gravel"                     # the bed
	if s > -1.2:
		return &"gravel" if _near(x, z)[2] > 0.0 else &"mud"   # gravel bar on the camera side, a muddy cut bank
	return &""


func drift_spot(rng: RandomNumberGenerator, _kind: int) -> Vector2:
	var n := pts.size()
	if n < 2:
		return Vector2.ZERO
	for t in 60:
		var i := rng.randi_range(0, n - 2)
		var f := rng.randf()
		var q := pts[i].lerp(pts[i + 1], f)
		var ab := (pts[i + 1] - pts[i]).normalized()
		q += Vector2(-ab.y, ab.x) * rng.randf_range(-0.8, 0.8) * lerpf(hw[i], hw[i + 1], f)
		if depth_at(q.x, q.y) > 0.06:
			return q
	return pts[0]


func drift_counts() -> Array:
	var area := 0.0
	for i in pts.size() - 1:
		area += pts[i].distance_to(pts[i + 1]) * (hw[i] + hw[i + 1])
	var k := clampf(area / 600.0, 0.0, 1.5)
	return [roundi(60 * k), roundi(36 * k), 0, roundi(20 * k), roundi(24 * k)]


# ------------------------------------------------------------------ the painted ribbon
func _water_mesh() -> Mesh:
	# rows across the channel at every point, plus two rows beyond each end so the ends come out round (the depth
	# at each vertex is the river's own depth there, which rounds off past the end points like the carved bed)
	var n := pts.size()
	var rows: Array = []                 # [centre, normal, half width to cover, surface y]
	for e in [1.04, 0.9, 0.7, 0.4]:
		var d0 := (pts[1] - pts[0]).normalized()
		rows.append([pts[0] - d0 * hw[0] * e, d0, hw[0], surf[0]])
	for i in n:
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, n - 1)]
		rows.append([pts[i], (b - a).normalized(), hw[i], surf[i]])
	for e in [0.4, 0.7, 0.9, 1.04]:
		var d1 := (pts[n - 1] - pts[n - 2]).normalized()
		rows.append([pts[n - 1] + d1 * hw[n - 1] * e, d1, hw[n - 1], surf[n - 1]])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0                     # UV.x = metres along the channel (row centres), UV.y = metres across
	var last: Vector2 = rows[0][0]
	for r in rows:
		along += (r[0] as Vector2).distance_to(last)
		last = r[0]
		var dir: Vector2 = r[1]
		var nrm := Vector2(-dir.y, dir.x)
		if nrm.dot(Vector2(-0.7071, 0.7071)) < 0.0:
			nrm = -nrm
		for k in cols:
			var off := lerpf(-1.06, 1.06, float(k) / float(cols - 1)) * float(r[2])
			var q: Vector2 = r[0] + nrm * off
			var d := depth_at(q.x, q.y)
			var fl := flow_at(q.x, q.y)
			var fd := fl.normalized() if fl.length() > 1e-4 else dir
			st.set_color(Color(clampf(d / 8.0, 0.0, 1.0), fd.x * 0.5 + 0.5, fd.y * 0.5 + 0.5, clampf(fl.length() / 4.0, 0.0, 1.0)))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(along, off))
			st.add_vertex(Vector3(q.x, float(r[3]), q.y))
	for i in rows.size() - 1:
		for k in cols - 1:
			var a := i * cols + k
			var b := a + 1
			var c2 := a + cols
			var d2 := c2 + 1
			st.add_index(a)
			st.add_index(c2)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c2)
			st.add_index(d2)
	return st.commit()


func _water_params(m: ShaderMaterial) -> void:
	m.set_shader_parameter("vertex_depth", true)
	m.set_shader_parameter("map_rect", Vector4(rect.position.x, rect.position.y, maxf(rect.size.x, rect.size.y), level))
	m.set_shader_parameter("pond_c", rect.get_center())
	m.set_shader_parameter("palette", palette)
