class_name BodyShadow
extends RefCounted
## The shadow of anything big that moves or is set down (a rover, a truck, a cart): a soft dark patch right under it, and the
## body's box swept along the sun as one hull on the land. Cheap: moving casters would redraw the whole height buffer.

var main
var car: Node3D
var blob: MeshInstance3D             # the soft patch under it
var faint := 1.0                     # on water a shadow is paler, and its edge swims
var blob_only := false                # the sun's is drawn by the body itself (pixel/rover/outrider_solid.gd)
var _sh: MeshInstance3D              # the sun's
var _im := ImmediateMesh.new()
var _mat := ShaderMaterial.new()


## size = the soft patch, along and across
func _init(m, c: Node3D, size: Vector2) -> void:
	main = m
	car = c
	blob = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	q.orientation = PlaneMesh.FACE_Y
	blob.mesh = q
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_texture = _soft()
	bm.albedo_color = Color(0.05, 0.04, 0.06, 0.55)
	blob.material_override = bm
	c.add_child(blob)
	_mat.shader = preload("res://pixel/burro/rover_shadow.gdshader")
	_sh = MeshInstance3D.new()
	_sh.mesh = _im
	_sh.material_override = _mat
	_sh.top_level = true
	_sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sh.extra_cull_margin = 16.0
	c.add_child(_sh)


static func _soft() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	return gt


## pts = the outline's points on the land for a shadow running `run` metres from the top (a Callable: basis, run -> points)
func step(heading: float, top: float, pts: Callable) -> void:
	var at := car.position
	blob.global_position = Vector3(at.x, main.ground.height_at(at.x, at.z) + 0.05, at.z)
	blob.global_basis = Basis(Vector3.UP, heading)
	var L: Vector3 = CaptainSprite.sun
	var k: float = CaptainSprite.sun_k
	_sh.visible = false
	if L.y < 0.06 or k < 0.03 or blob_only:
		return
	var run := Vector2(-L.x, -L.z) / maxf(L.y, 0.12) * top
	if run.length() > 14.0:
		run = run.normalized() * 14.0
	var hull := Geometry2D.convex_hull(pts.call(Basis(Vector3.UP, heading), run))
	if hull.size() < 4:
		return
	var c := Vector2.ZERO
	for i in hull.size() - 1:
		c += hull[i]
	c /= float(hull.size() - 1)
	var cy: float = main.ground.height_at(c.x, c.y) + 0.06
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in hull.size() - 1:
		var a := hull[i]
		var e := hull[i + 1]
		_im.surface_add_vertex(Vector3(c.x, cy, c.y))
		_im.surface_add_vertex(Vector3(a.x, main.ground.height_at(a.x, a.y) + 0.06, a.y))
		_im.surface_add_vertex(Vector3(e.x, main.ground.height_at(e.x, e.y) + 0.06, e.y))
	_im.surface_end()
	_sh.global_transform = Transform3D.IDENTITY
	_sh.visible = true
	_mat.set_shader_parameter("k", k * faint)
	_mat.set_shader_parameter("swim", 1.0 - faint)


## the outline of plain boxes at `at`: each [from x, to x, half width, height as a share of the top]
static func boxes(at: Vector3, list: Array, b: Basis, run: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for e in list:
		for cx in [e[0], e[1]]:
			for cz in [-float(e[2]), float(e[2])]:
				var w := b * Vector3(cx, 0.0, cz)
				pts.append(Vector2(at.x + w.x, at.z + w.z) + run * float(e[3]))
	return pts
