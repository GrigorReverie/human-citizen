extends Node3D
class_name FxLabPlants
## Greybox plants on the landing field so the engine blast has something to blow about: grass tufts in
## patches (blown flat, bits torn off) and bushes (shake hard close to the pods, less farther out).

const SHADER := preload("res://fx/shaders/fx_lab_plant.gdshader")

var centre := Vector2(0.0, -64.0)
var reach := 33.0
var ground_fn := Callable()


## how much small grass grows at p (0..1): patches over the field, none on the pad middle
func grass_at(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	var r := (q - centre).length()
	if r > reach - 1.0 or r < 3.0:
		return 0.0
	var n := 0.5 + 0.3 * sin(q.x * 0.31 + q.y * 0.17) * sin(q.y * 0.27 - q.x * 0.11) + 0.2 * sin(q.x * 0.9 + 1.7) * sin(q.y * 1.1)
	return smoothstep(0.48, 0.7, n) * (1.0 - smoothstep(reach - 4.0, reach - 1.0, r))


func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var tufts: Array[Transform3D] = []
	var tcols: Array[Color] = []
	var tries := 0
	while tufts.size() < 2600 and tries < 60000:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * reach
		var p := Vector3(centre.x + cos(a) * r, 0.0, centre.y + sin(a) * r)
		if rng.randf() > grass_at(p):
			continue
		p.y = ground_fn.call(p) if ground_fn.is_valid() else 0.0
		var s := rng.randf_range(0.8, 1.6)
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), p))
		tcols.append(Color.WHITE.darkened(rng.randf_range(0.0, 0.2)))
	_add(_tuft_mesh(rng), tufts, tcols, 1.0, 0.3)
	var bushes: Array[Transform3D] = []
	var bcols: Array[Color] = []
	while bushes.size() < 34:
		var a := rng.randf() * TAU
		var r := rng.randf_range(9.0, reach - 1.5)
		var p := Vector3(centre.x + cos(a) * r, 0.0, centre.y + sin(a) * r)
		p.y = ground_fn.call(p) if ground_fn.is_valid() else 0.0
		var s := rng.randf_range(0.75, 1.4)
		bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
		bcols.append(Color.WHITE.darkened(rng.randf_range(0.0, 0.15)))
	_add(_bush_mesh(rng), bushes, bcols, 0.32, 1.2)


func _add(mesh: Mesh, xfs: Array[Transform3D], cols: Array[Color], give: float, lift: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("give", give)
	mat.set_shader_parameter("lift", lift)
	mat.render_priority = 104
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## a tuft: seven tapering blades fanning out, dark at the root, straw-pale at the tips
func _tuft_mesh(rng: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var root := Color(0.42, 0.44, 0.26)
	var tip := Color(0.86, 0.8, 0.52)
	for b in 9:
		var a := float(b) / 9.0 * TAU + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var h := rng.randf_range(0.3, 0.62)
		var lean := rng.randf_range(0.1, 0.28)
		var pts: Array[Vector3] = []
		for k in 4:
			var t := float(k) / 3.0
			pts.append(out * (0.02 + lean * t * t) + Vector3(0, h * t, 0))
		for k in 3:
			var w0 := 0.045 * (1.0 - float(k) / 3.0)
			var w1 := 0.045 * (1.0 - float(k + 1) / 3.0)
			var c0 := root.lerp(tip, float(k) / 3.0)
			var c1 := root.lerp(tip, float(k + 1) / 3.0)
			var v := [pts[k] - side * w0, pts[k] + side * w0, pts[k + 1] + side * w1, pts[k + 1] - side * w1]
			var cs := [c0, c0, c1, c1]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(cs[idx])
				st.set_normal((out + Vector3.UP).normalized())
				st.add_vertex(v[idx])
	return st.commit()


## a bush: a few lumpy leaf balls, darker and cooler underneath
func _bush_mesh(rng: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lumps := [[Vector3(0, 0.45, 0), 0.5], [Vector3(0.32, 0.38, 0.1), 0.36], [Vector3(-0.25, 0.36, -0.18), 0.38], [Vector3(0.05, 0.75, 0.05), 0.33]]
	var lo := Color(0.24, 0.3, 0.19)
	var hi := Color(0.5, 0.56, 0.32)
	for l in lumps:
		var c: Vector3 = l[0]
		var r: float = l[1]
		var rings := 5
		var segs := 8
		var pt := func(i: int, j: int) -> Vector3:
			var th := PI * float(i) / float(rings)
			var ph := TAU * float(j) / float(segs)
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var wob := 1.0 + 0.16 * sin(float(j) * 2.7 + float(i) * 1.9 + c.x * 9.0)
			return c + n * r * wob * Vector3(1.0, 0.85, 1.0)
		for i in rings:
			for j in segs:
				var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
				for idx in [0, 1, 2, 0, 2, 3]:
					var v: Vector3 = q[idx]
					var n := (v - c).normalized()
					st.set_color(lo.lerp(hi, clampf(0.5 + 0.6 * n.y, 0.0, 1.0)))
					st.set_normal(n)
					st.add_vertex(Vector3(v.x, maxf(v.y, 0.0), v.z))
	return st.commit()
