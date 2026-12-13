class_name FxMarks
extends MultiMeshInstance3D
## Marks left on the ground (boot prints, crawl drags, knee marks, gear dents, drips), drawn in one
## call. Each mark remembers its ground type, how worn it is and how much water stands in it.
## Wear and water are stepped a few marks per frame from the weather (see Fx.mark_rates).

const SHADER := preload("res://fx/shaders/fx_mark.gdshader")
const BOOT := 0
const TRACE := 1
const DRAG := 2
const KNEE := 3
const GEAR := 4
const BLOT := 5
const DEEP := 6                 # deep boot hole (mud); relief = depth in metres
const TRENCH := 7               # (unused: deep snow is carved into FxDeform now) ploughed trench + boot hole
const SWEEP := 8                # ground swept by an engine blast
const BLOOD := 10               # a drop of blood: splat + satellites, a short tail when he was walking; dries, fades
const SLUMP := 9                # boot in dry sand: the walls run in, a soft dish with a crumbly rim

var count := 1024
var made := 0                               # total made (tests)
var kind := PackedByteArray()
var surf := PackedByteArray()               # index into FxSurfaces.ORDER
var pos := PackedVector3Array()
var wear := PackedFloat32Array()
var water := PackedFloat32Array()
var frozen := PackedByteArray()
var firm := PackedFloat32Array()            # >1 = pressed into damp ground, wears slower
var indoor := PackedByteArray()
var relief := PackedFloat32Array()
var last_t := PackedFloat32Array()
var alive := PackedByteArray()
var sub := PackedFloat32Array()             # extra shape number (trench: hole offset across, m)
var _head := 0
var _cursor := 0
var _mat: ShaderMaterial


func _init(n := 1024) -> void:
	count = n


func _ready() -> void:
	for a in [kind, surf, frozen, indoor, alive]:
		a.resize(count)
	for a in [wear, water, firm, relief, last_t, sub]:
		a.resize(count)
	pos.resize(count)
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = 1
	pm.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = pm
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0, -50, 0)))
		mm.set_instance_color(i, Color(0, 0, 0, 0))
		mm.set_instance_custom_data(i, Color(0, 1, 0, 0))
	multimesh = mm
	custom_aabb = AABB(Vector3(-5000, -200, -5000), Vector3(10000, 600, 10000))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 1


## size = (across, along) in metres. Returns the slot.
func add(t: float, k: int, p: Vector3, yaw: float, size: Vector2, tint: Color, strength: float, rel: float,
		surf_i: int, firm_k := 1.0, is_indoor := false, water0 := 0.0, sub_v := 0.0) -> int:
	var i := _head
	_head = (_head + 1) % count
	made += 1
	kind[i] = k
	surf[i] = surf_i
	pos[i] = p
	wear[i] = 0.0
	water[i] = water0
	frozen[i] = 0
	firm[i] = firm_k
	indoor[i] = 1 if is_indoor else 0
	relief[i] = rel
	last_t[i] = t
	alive[i] = 1
	sub[i] = sub_v
	var b := Basis(Vector3.UP, yaw).scaled_local(Vector3(size.x, 1.0, size.y))
	multimesh.set_instance_transform(i, Transform3D(b, p + Vector3(0, 0.012, 0)))
	multimesh.set_instance_color(i, Color(tint.r, tint.g, tint.b, strength))
	_push(i)
	return i


func _push(i: int) -> void:
	multimesh.set_instance_custom_data(i, Color(float(kind[i]) + (0.25 + sub[i] if kind[i] == TRENCH else 0.0), wear[i], water[i] + (2.0 if frozen[i] else 0.0), relief[i]))


func _kill(i: int) -> void:
	alive[i] = 0
	wear[i] = 1.0
	multimesh.set_instance_color(i, Color(0, 0, 0, 0))
	multimesh.set_instance_custom_data(i, Color(0, 1, 0, 0))


## Steps `n` marks. rates = Callable(mark index, elapsed seconds) that changes wear/water/frozen.
func step(t: float, n: int, rates: Callable) -> void:
	for _j in mini(n, count):
		var i := _cursor
		_cursor = (_cursor + 1) % count
		if alive[i] == 0:
			continue
		var dt := t - last_t[i]
		if dt <= 0.0:
			continue
		last_t[i] = t
		var w0 := wear[i]
		var a0 := water[i]
		var f0 := frozen[i]
		rates.call(i, dt)
		if wear[i] >= 1.0:
			_kill(i)
		elif absf(wear[i] - w0) > 0.004 or absf(water[i] - a0) > 0.004 or frozen[i] != f0:
			_push(i)


## Blast or flood: wears every mark within r of c by amt (gear dents resist).
func wear_radius(c: Vector3, r: float, amt: float) -> void:
	var r2 := r * r
	for i in count:
		if alive[i] == 0:
			continue
		var d := pos[i] - c
		if d.x * d.x + d.z * d.z < r2:
			if kind[i] == SWEEP:
				continue
			wear[i] += amt * (0.15 if kind[i] == GEAR else 1.0)
			if wear[i] >= 1.0:
				_kill(i)
			else:
				_push(i)


func alive_count(k := -1) -> int:
	var n := 0
	for i in count:
		if alive[i] == 1 and (k < 0 or kind[i] == k):
			n += 1
	return n


func clear() -> void:
	for i in count:
		if alive[i] == 1:
			_kill(i)
