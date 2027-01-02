class_name RopeLine
extends RefCounted
## A rope, cord or cable along any points in the world, lit by the world's own light (rope.gdshader): cave ropes, ropes
## laid on the ground, anything later. RopeLine.make(points) gives a node to add; nothing to update each frame.
##   kind   a row of KINDS (colour, half its width in metres, metres a turn of its strands takes)
##   flat   lies on the ground (its face up) instead of turning to the camera
const KINDS := {
	"hemp": [Color(0.52, 0.44, 0.33), 0.045, 0.16],
	"climbing": [Color(0.50, 0.45, 0.38), 0.045, 0.12],
	"cable": [Color(0.16, 0.15, 0.15), 0.035, 0.0],
}
const SHADER := preload("res://pixel/fx/rope.gdshader")
const TO_CAM := Vector3(-0.579, 0.5736, 0.579)      # the camera never turns (scripts/camera_rig.gd)
static var _mats := {}


static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("rope_col", KINDS[kind][0])
		m.set_shader_parameter("twist_m", KINDS[kind][2])
		_mats[kind] = m
	return _mats[kind]


static func make(pts: PackedVector3Array, kind := "hemp", flat := false) -> MeshInstance3D:
	var half: float = KINDS[kind][1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var d := (b - a).normalized()
		if d == Vector3.ZERO:
			continue
		var side := d.cross(Vector3.UP if flat else TO_CAM).normalized()
		if side.length() < 0.5:
			side = Vector3(0.7071, 0.0, 0.7071)        # it runs straight at the camera
		var face := side.cross(d).normalized()
		if face.dot(TO_CAM) < 0.0:
			face = -face
		var far := along + a.distance_to(b)
		for v in [[a, -1.0, along], [a, 1.0, along], [b, 1.0, far], [a, -1.0, along], [b, 1.0, far], [b, -1.0, far]]:
			st.set_normal(side)
			st.set_tangent(Plane(face, 1.0))
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0] + side * half * v[1])
		along = far
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material(kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## a loose coil on the ground, to put at a rope's end: `turns` rings, each a little off the last
static func coil(at: Vector3, r := 0.28, turns := 2.5) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := int(turns * 10.0)
	for i in n + 1:
		var a := i / 10.0 * TAU
		var k := r * (0.72 + 0.28 * sin(a * 0.37 + 1.0))
		out.append(at + Vector3(cos(a) * k, 0.015 * i / 10.0, sin(a) * k * 0.8))
	return out
