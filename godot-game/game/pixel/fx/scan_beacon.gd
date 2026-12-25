extends Node3D
## Kaia's scan beacon (Grigor 12-25 15:53Z NOTE: "I want her to put a beacon, then the beacon has the scan ping and
## then Kaia reports back"). A small tripod with a blinking lamp that unfolds where it is planted, pings once (a ring
## sweeping out over the land) and folds away again when she lifts it: nothing is left in the world (12-24 rule:
## no lasting crew marks). Called from valley_main: scan_beacon(pos) / scan_ping(pos, r) / scan_beacon_lift(node).
signal ping_done
signal gone

var _quad: MeshInstance3D
var _mat: ShaderMaterial
var _ring: MeshInstance3D
var _foot_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _up := 0.0
var _goal := 1.0
var _t := 0.0
var _ping_t := -1.0
var _ping_r := 120.0
var _ping_s := 4.0
var _ground: Callable


func setup(ground_at: Callable) -> void:
	_ground = ground_at


func _ready() -> void:
	_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 1.0)
	q.center_offset = Vector3(0, 0.5, 0)      # the foot at the node
	_quad.mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://pixel/fx/scan_beacon.gdshader")
	_quad.material_override = _mat
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.extra_cull_margin = 2.0
	add_child(_quad)
	# contact shadow under the tripod + the lamp's teal pool at night
	var foot := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(3, 3)
	fq.orientation = PlaneMesh.FACE_Y
	foot.mesh = fq
	_foot_mat = ShaderMaterial.new()
	_foot_mat.shader = load("res://pixel/fx/beacon_ground.gdshader")
	foot.material_override = _foot_mat
	foot.position = Vector3(0, 0.04, 0)
	foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foot)
	_ring = MeshInstance3D.new()
	var rq := QuadMesh.new()
	rq.size = Vector2(2, 2)
	rq.orientation = PlaneMesh.FACE_Y
	_ring.mesh = rq
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = load("res://pixel/fx/ring_ping.gdshader")
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	_ring.extra_cull_margin = 400.0
	add_child(_ring)


## the ring sweeps out to r metres over secs seconds, then ping_done
func ping(r := 120.0, secs := 4.0) -> void:
	_ping_r = r
	_ping_s = maxf(secs, 0.5)
	_ping_t = 0.0
	_ring.visible = true


## fold up and go (gone is emitted, then the node frees itself)
func lift() -> void:
	_goal = 0.0


func _process(delta: float) -> void:
	_t += delta
	_up = move_toward(_up, _goal, delta / 0.6)
	_mat.set_shader_parameter("up", smoothstep(0.0, 1.0, _up))
	# the lamp: a short blink every second, fast while the ping runs
	var b := 0.0
	if _up > 0.95:
		var per := 0.25 if _ping_t >= 0.0 else 1.0
		b = 1.0 if fmod(_t, per) < per * 0.35 else 0.15
	_mat.set_shader_parameter("blink", b)
	_foot_mat.set_shader_parameter("up", _up)
	_foot_mat.set_shader_parameter("blink", b)
	if _ping_t >= 0.0:
		_ping_t += delta
		var k := clampf(_ping_t / _ping_s, 0.0, 1.0)
		var r := lerpf(1.5, _ping_r, ease(k, 0.6))
		var p := global_position
		_ring.global_position = Vector3(p.x, p.y + 0.25, p.z)
		_ring.scale = Vector3(r, 1.0, r)
		_ring_mat.set_shader_parameter("radius", r)
		_ring_mat.set_shader_parameter("fade", 1.0 - k * k)
		if k >= 1.0:
			_ping_t = -1.0
			_ring.visible = false
			ping_done.emit()
	if _goal == 0.0 and _up <= 0.0:
		gone.emit()
		queue_free()
