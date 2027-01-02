class_name TrialYard
extends Node3D
## A yard to try the live body in: steps up to a platform, a ramp down, a narrow gap, a kerb, a low crate, and patches
## of mud, snow, ice and water. Its heights and walls answer like the land's own.

const AT := Vector3(-3.0, 0.0, 53.0)
## [name, kind, centre x, z (from AT), size x, height, size z, tint]
const BOXES := [
	["deck", 0, -0.5, 0.0, 3.0, 0.90, 4.8], ["s4", 0, -2.16, 0.0, 0.32, 0.72, 4.4], ["s3", 0, -2.48, 0.0, 0.32, 0.54, 4.4], ["s2", 0, -2.80, 0.0, 0.32, 0.36, 4.4], ["s1", 0, -3.12, 0.0, 0.32, 0.18, 4.4],
	["boxa", 2, 6.0, 0.0, 1.2, 1.35, 2.4, Color(0.36, 0.47, 0.50)], ["boxb", 2, 7.86, 0.0, 1.2, 1.35, 2.4, Color(0.62, 0.38, 0.22)],
	["kerb", 0, -1.2, 4.2, 3.6, 0.17, 0.34], ["low", 1, 2.6, 3.5, 1.0, 0.36, 0.8], ["tall", 1, 4.1, 3.3, 0.9, 0.95, 0.9], ["tall2", 1, 9.6, 2.6, 0.9, 0.95, 0.9]]
const RAMP := [1.0, 4.0, -2.2, 2.2, 0.90]        # x from, x to, z from, z to, height where it starts
const PATCHES := [["mud", 3, -5.4, 7.6, 3.6, 3.4], ["snow", 4, -1.5, 7.8, 3.8, 3.6], ["ice", 5, 2.5, 7.6, 3.8, 3.4], ["water", 6, 6.5, 7.7, 3.6, 3.4]]
const DEEP := {"mud": 0.13, "snow": 0.34, "ice": 0.0, "water": 0.36}

var main: Node3D
var _sh: Array = []
var _sun := Vector3.ZERO


func setup(m: Node3D) -> void:
	main = m
	position = AT
	position.y = 0.0
	var gy := _land(0.0, 0.0)
	position.y = gy
	var stage := []                          # platform, steps and ramp throw one shadow
	for b in BOXES:
		var s := Vector3(b[4], b[5] + 0.3, b[6])
		_box(s, Vector3(b[2], float(b[5]) * 0.5 - 0.15, b[3]), int(b[1]), b[7] if b.size() > 7 else Color.WHITE)
		if str(b[0]).begins_with("s"):
			continue
		var top4 := [Vector3(b[2] - s.x * 0.5, b[5], b[3] - s.z * 0.5), Vector3(b[2] + s.x * 0.5, b[5], b[3] - s.z * 0.5), Vector3(b[2] + s.x * 0.5, b[5], b[3] + s.z * 0.5), Vector3(b[2] - s.x * 0.5, b[5], b[3] + s.z * 0.5)]
		if b[0] == "deck":
			stage.append(top4)
			stage.append([Vector3(-3.28, 0.18, -2.2), Vector3(-2.0, 0.72, -2.2), Vector3(-2.0, 0.72, 2.2), Vector3(-3.28, 0.18, 2.2)])
		else:
			_sh.append([_cast(), [top4]])
	# the ramp: a wedge
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(RAMP[0], RAMP[4], RAMP[2])
	var b2 := Vector3(RAMP[0], RAMP[4], RAMP[3])
	var c := Vector3(RAMP[1], 0.0, RAMP[3])
	var d := Vector3(RAMP[1], 0.0, RAMP[2])
	var e := Vector3(RAMP[0], 0.0, RAMP[3])
	for t in [[a, b2, c], [a, c, d], [b2, e, c]]:
		var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
		for v in t:
			st.set_normal(n if n.y >= 0.0 else -n)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(1, Vector3(9, 9, 9), Color.WHITE)
	add_child(mi)
	stage.append([a, b2, Vector3(c.x, 0.01, c.z), Vector3(d.x, 0.01, d.z)])
	_sh.append([_cast(), stage])
	for p in PATCHES:
		var pm := PlaneMesh.new()
		pm.size = Vector2(p[4], p[5])
		pm.subdivide_width = 8
		pm.subdivide_depth = 8
		# lies on the land as it rolls
		var arr := pm.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[0]
		for i in vs.size():
			vs[i].y = _land(float(p[2]) + vs[i].x, float(p[3]) + vs[i].z) - gy + 0.02
		arr[0] = vs
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var q := MeshInstance3D.new()
		q.mesh = am
		q.position = Vector3(p[2], 0.0, p[3])
		q.material_override = _mat(int(p[1]), Vector3(p[4], 1, p[5]), Color.WHITE)
		add_child(q)


func _mat(kind: int, size: Vector3, tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://pixel/play/body_trial/yard.gdshader")
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	return m


func _box(size: Vector3, at: Vector3, kind: int, tint: Color) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = at
	mi.material_override = _mat(kind, size, tint)
	add_child(mi)


func _cast() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://pixel/play/body_trial/cast.gdshader")
	mi.material_override = m
	mi.extra_cull_margin = 20.0
	add_child(mi)
	return mi


## the land itself, without the yard
func _land(x: float, z: float) -> float:
	return main.ground.height_at(AT.x + x, AT.z + z)


## the floor at a world point: the land, or what stands on it
func height(x: float, z: float) -> float:
	var h: float = main.ground.height_at(x, z)
	return maxf(h, position.y + top(x, z)) if absf(x - AT.x) < 14.0 and absf(z - AT.z) < 14.0 else h


func top(x: float, z: float) -> float:
	var q := Vector2(x - AT.x, z - AT.z)
	var h := -9.0
	for b in BOXES:
		if absf(q.x - float(b[2])) <= float(b[4]) * 0.5 and absf(q.y - float(b[3])) <= float(b[6]) * 0.5:
			h = maxf(h, b[5])
	if q.x >= RAMP[0] and q.x <= RAMP[1] and q.y >= RAMP[2] and q.y <= RAMP[3]:
		h = maxf(h, RAMP[4] * (1.0 - (q.x - RAMP[0]) / (RAMP[1] - RAMP[0])))
	return h


## the things round a point within `r` that stand higher than `from`: [[closest point xz, height over `from`], ...]
func near(p: Vector2, r: float, from: float) -> Array:
	var out := []
	var q := p - Vector2(AT.x, AT.z)
	if q.length() > 16.0:
		return out
	for b in BOXES:
		var up: float = position.y + float(b[5]) - from
		if up < 0.42:
			continue
		var c := Vector2(clampf(q.x, float(b[2]) - float(b[4]) * 0.5, float(b[2]) + float(b[4]) * 0.5), clampf(q.y, float(b[3]) - float(b[6]) * 0.5, float(b[3]) + float(b[6]) * 0.5))
		if c.distance_to(q) < r:
			out.append([c + Vector2(AT.x, AT.z), up])
	# the ramp's high sides
	var rx := clampf(q.x, RAMP[0], RAMP[1])
	var up2: float = position.y + RAMP[4] * (1.0 - (rx - RAMP[0]) / (RAMP[1] - RAMP[0])) - from
	var c2 := Vector2(rx, clampf(q.y, RAMP[2], RAMP[3]))
	if up2 > 0.42 and c2.distance_to(q) < r and c2.distance_to(q) > 0.001:
		out.append([c2 + Vector2(AT.x, AT.z), up2])
	return out


## "mud", "snow", "ice", "water" or ""
func patch(x: float, z: float) -> String:
	for p in PATCHES:
		if Vector2((x - AT.x - float(p[2])) / (float(p[4]) * 0.5), (z - AT.z - float(p[3])) / (float(p[5]) * 0.5)).length() < 0.98:
			return p[0]
	return ""


func _process(_dt: float) -> void:
	var L := CaptainSprite.sun
	var k := CaptainSprite.sun_k
	if L.distance_to(_sun) > 0.003:
		_sun = L
		var run := Vector3(-L.x, 0, -L.z) / maxf(L.y, 0.15)
		for s in _sh:
			var all: Array = []
			for g in s[1]:
				var pts := PackedVector2Array()
				for v in g:
					pts.append(Vector2(v.x, v.z))
					pts.append(Vector2(v.x + run.x * v.y, v.z + run.z * v.y))
				var hull := Geometry2D.convex_hull(pts)
				hull.remove_at(hull.size() - 1)
				if all.is_empty():
					all = [hull]
				else:
					all = Geometry2D.merge_polygons(all[0], hull)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in Geometry2D.triangulate_polygon(all[0]):
				var q: Vector2 = all[0][i]
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x, _land(q.x, q.y) - position.y + 0.035, q.y))
			(s[0] as MeshInstance3D).mesh = st.commit()
	for s in _sh:
		((s[0] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("k", k)
