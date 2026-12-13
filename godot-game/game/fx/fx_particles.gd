class_name FxParticles
extends MultiMeshInstance3D
## Pool of small flying things, drawn in one call. Nothing runs per frame on the CPU: a particle is
## written once when it is born and fx_particle.gdshader flies it (see that file for the layout).

const SHADER := preload("res://fx/shaders/fx_particle.gdshader")
const PUFF := 0.0
const STEAM := 0.25             # breath, steam: stays the soft glowing puff (Grigor 2026-12-13: light, heat, smoke and steam soft; matter painted)
const GRAIN := 1.0
const DROP := 2.0
const JET := 3.0                # blast dash, stretched along its flight
const CLOD := 4.0               # lump of snow or mud
const BILLOW := 5.0             # blast cloud
const WISP := 6.0               # step puff: a flat painted shape (curl, smear, cluster or swirl), dissolves as it fades

var count := 768
var born := 0                 # total spawned (tests)
var born_by := {}             # spawned per kind (tests)
var _head := 0
var _mat: ShaderMaterial


func _init(n := 768) -> void:
	count = n


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = 2
	q.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = count
	var dead := Transform3D(Basis(Vector3.ZERO, Vector3(-1000.0, 0.001, 0.0), Vector3.ZERO), Vector3.ZERO)
	for i in count:
		mm.set_instance_transform(i, dead)
		mm.set_instance_color(i, Color(0, 0, 0, 0))
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	multimesh = mm
	custom_aabb = AABB(Vector3(-5000, -200, -5000), Vector3(10000, 600, 10000))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 1


func frame(now: float, wind: Vector3, mpp: float) -> void:
	_mat.set_shader_parameter("now", now)
	_mat.set_shader_parameter("wind", wind)
	_mat.set_shader_parameter("mpp", mpp)


## pos, vel in world metres; size0 -> size1 over life; drag 0 = vacuum (clean arc);
## g = downward pull (in air: settle), ground = height it cannot go below, wind_share 0..1
func emit(now: float, pos: Vector3, vel: Vector3, col: Color, life: float, size0: float, size1: float,
		kind: float, drag: float, g: float, ground: float, wind_share := 1.0) -> void:
	var mm := multimesh
	var i := _head
	_head = (_head + 1) % count
	born += 1
	born_by[kind] = born_by.get(kind, 0) + 1
	mm.set_instance_transform(i, Transform3D(Basis(vel, Vector3(now, life, size0), Vector3(size1, drag, kind)), pos))
	mm.set_instance_color(i, col)
	mm.set_instance_custom_data(i, Color(g, ground, wind_share, randf()))


func clear(now: float) -> void:
	var dead := Transform3D(Basis(Vector3.ZERO, Vector3(now - 1000.0, 0.001, 0.0), Vector3.ZERO), Vector3.ZERO)
	for i in count:
		multimesh.set_instance_transform(i, dead)
