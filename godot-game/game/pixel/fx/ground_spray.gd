class_name GroundSpray
extends MultiMeshInstance3D
## What gets thrown up off the ground, by rover tyres (pixel/burro/rover_spray.gd) and by boots (pixel/play/v3_steps.gd):
## the pool of grains, their colours and their flight. One MultiMesh, one draw, hidden when nothing flies. A grain is written
## once and flown by rover_spray.gdshader. Whoever uses it calls start(how many), tick(delta) every frame and _throw(...).

const GRAIN := 0
const CLOD := 1
const BLADE := 2
const DROP := 3
const SMOKE := 4
# (dust in the air is a shade paler than the ground it left, or it reads as grit lying there)
const SAND := Color(1.0, 0.76, 0.50)
const EARTH := Color(0.96, 0.78, 0.58)
const SALT := Color(1.06, 1.12, 1.22)       # over 1: the warm sun takes the blue back out, and it reads white
const RED := Color(0.98, 0.58, 0.40)
const ASH := [Color(0.66, 0.64, 0.66), Color(0.80, 0.78, 0.80), Color(0.48, 0.46, 0.49)]
const CINDER := Color(0.25, 0.22, 0.24)
const SNOW := Color(1.02, 1.12, 1.26)
const SOIL := Color(0.30, 0.24, 0.17)
const MUD := Color(0.45, 0.315, 0.215)
const STONE := Color(0.52, 0.47, 0.42)
const GRASS := [Color(0.52, 0.70, 0.26), Color(0.70, 0.82, 0.36), Color(0.27, 0.42, 0.16), Color(0.86, 0.84, 0.48)]
const LITTER := [Color(0.50, 0.33, 0.17), Color(0.74, 0.50, 0.24), Color(0.26, 0.19, 0.13), Color(0.84, 0.64, 0.34)]
const WATER := [Color(0.82, 1.00, 1.16), Color(0.62, 0.84, 1.02), Color(0.98, 1.10, 1.22)]

var flying := 0                 # grains in the air or lying where they fell (tests)
var thrown := {}                # how many of each kind since the start (tests)
var _cap := 0
var _t := 0.0
var _until := 0.0               # when the last of them is gone
var _head := 0
var _mat := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()


## the light round them (lamps, clouds, wind) comes with everybody else's, from the first grain on
func _lit(on: bool) -> void:
	var m = get("main")
	if m == null or not is_instance_valid(m):
		return
	if on and not _mat in m._pieces_mats:
		m._pieces_mats.append(_mat)
	elif not on:
		m._pieces_mats.erase(_mat)


func _exit_tree() -> void:
	_lit(false)


func start(cap: int) -> void:
	_cap = cap
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.seed = 1230
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = cap
	multimesh.visible_instance_count = 0
	_mat.shader = load("res://pixel/burro/rover_spray.gdshader")
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 3e3, 2e5))      # the grains are where the shader puts them
	visible = false


func tick(delta: float) -> void:
	if flying <= 0:
		return
	_t += delta
	_mat.set_shader_parameter("now", _t)
	if _t > _until:
		_lit(false)
		flying = 0
		_t = 0.0
		_until = 0.0
		_head = 0
		multimesh.visible_instance_count = 0
		visible = false


## n this frame for a rate a second (the fraction by chance, so slow rates still come)
func _count(rate: float, d: float) -> int:
	return int(rate * minf(d, 0.1) + _rng.randf()) if rate > 0.01 else 0


func _of(a: Array) -> Color:
	return a[_rng.randi() % a.size()]


func _throw(kind: int, p: Vector3, v: Vector3, life: float, pull: float, drag: float, px: float, c: Color, floor_y: float) -> void:
	if flying <= 0:
		_lit(true)
	# seconds until it lands (Newton, from the arc without air)
	var h := maxf(p.y - floor_y, 0.0)
	var land := life
	if pull > 0.0:
		var t := (v.y + sqrt(v.y * v.y + 2.0 * pull * h)) / pull
		for i in 4:
			var e := exp(-drag * t)
			var y := h + (v.y + pull / drag) * (1.0 - e) / drag - pull * t / drag
			var vy := (v.y + pull / drag) * e - pull / drag
			if vy > -0.05:
				break
			t = maxf(t - y / vy, 0.0)
		land = minf(t, life)
	if kind == DROP or kind == GRAIN:
		life = land                      # water is gone when it lands, and dust is ground again
	multimesh.set_instance_transform(_head, Transform3D(Basis(v, Vector3(_t, life, land), Vector3(pull, drag, px)), p))
	multimesh.set_instance_color(_head, c)
	multimesh.set_instance_custom_data(_head, Color(kind, _rng.randf(), 0, 0))
	_head = (_head + 1) % _cap
	flying = mini(flying + 1, _cap)
	multimesh.visible_instance_count = flying
	_until = maxf(_until, _t + life)
	thrown[kind] = int(thrown.get(kind, 0)) + 1
	visible = true
