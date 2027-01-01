extends MeshInstance3D
## One scan ring over the land: the same pixel ring the beacon sends (ring_ping.gdshader), swept from the captain or
## the ship out to how far that scan reaches, then gone. valley_main.scan_ring(pos, r, secs) makes it.
var reach := 20.0
var secs := 1.6
var tint := Color(0.45, 0.95, 1.0)
var _t := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.orientation = PlaneMesh.FACE_Y
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://pixel/fx/ring_ping.gdshader")
	_mat.set_shader_parameter("tint", tint)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_process(0.0)


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / secs, 0.0, 1.0)
	var r := lerpf(1.0, reach, ease(k, 0.6))
	scale = Vector3(r, 1.0, r)
	_mat.set_shader_parameter("radius", r)
	_mat.set_shader_parameter("fade", 1.0 - k * k)
	if k >= 1.0:
		queue_free()
