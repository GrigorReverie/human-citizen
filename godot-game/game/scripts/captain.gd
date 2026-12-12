extends CharacterBody3D
## The captain: 1.8 m tall, white suit (placeholder until the Blender man is exported), walks and runs on the pad.
## Shadow: an analytic capsule (cap0) in the height-buffer light, not part of the buffer (project rule).
## Ghost: where the ship hides the captain, a soft cream silhouette shows through.
## Moves relative to the fixed 3/4 camera (stick up = away from you, up-screen).

const WALK := 1.6       # m/s, real walking pace
const RUN := 4.2        # m/s, jog
const TURN := 10.0
const GRAVITY := 9.8

var main: Node3D
var camera_rig: Node3D
var touch: Node
var body: Node3D
var _phase := 0.0
var _speed := 0.0
# --- stance (Halden thread): 0 stand, 1 kneel, 2 crawl. Cover, bush rustle and noise read it (world/cover.gd).
var stance := 0
const STANCE_SPEED := [1.0, 0.45, 0.25]
var _stance_k := 0.0            # eased pose blend, 0 stand .. 1 kneel .. 2 crawl


func _ready() -> void:
	floor_max_angle = deg_to_rad(42.0)
	floor_snap_length = 0.45
	floor_stop_on_slope = true
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	body = make_body(main, Color("e8e4dc"), true)
	add_child(body)


func _physics_process(delta: float) -> void:
	var dir2 := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var running := Input.is_action_pressed("run")
	if main and main.ui and main.ui.blocks_walk():
		dir2 = Vector2.ZERO
	if touch and touch.stick.length() > 0.05:
		dir2 = touch.stick
		running = touch.stick.length() > 0.85
	var amount := minf(dir2.length(), 1.0)
	var yaw: float = camera_rig.yaw if camera_rig else 0.0
	var move := Vector3(dir2.x, 0, dir2.y).rotated(Vector3.UP, yaw)
	if move.length() > 1.0:
		move = move.normalized()
	if stance != 0:
		running = false
	var target: float = (RUN if running else WALK) * amount * STANCE_SPEED[stance]
	_speed = move_toward(_speed, target, 12.0 * delta)
	var flat := move.normalized() * _speed if amount > 0.01 else Vector3.ZERO
	velocity.x = flat.x
	velocity.z = flat.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
	move_and_slide()
	if amount > 0.01:
		var want := atan2(-move.x, -move.z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, TURN * delta))
	_animate(delta, Vector2(velocity.x, velocity.z).length())


func _animate(delta: float, spd: float) -> void:
	var legs: Array = body.get_meta("legs")
	var arms: Array = body.get_meta("arms")
	var torso: Node3D = body.get_meta("torso")
	if spd > 0.05:
		_phase += delta * (2.0 + spd * 1.9)
	else:
		_phase = lerpf(_phase, roundf(_phase / PI) * PI, minf(1.0, delta * 8.0))
	var swing := clampf(spd / RUN, 0.0, 1.0) * 0.75 + (0.25 if spd > 0.05 else 0.0)
	var s := sin(_phase)
	legs[0].rotation.x = s * swing
	legs[1].rotation.x = -s * swing
	arms[0].rotation.x = -s * swing * 0.8
	arms[1].rotation.x = s * swing * 0.8
	# slight forward lean when running; feet stay planted on the ground
	torso.rotation.x = -0.12 * clampf(spd / RUN, 0.0, 1.0)
	# --- stance (Halden thread): placeholder poses until the sprite captain has kneel and crawl frames
	_stance_k = move_toward(_stance_k, float(stance), delta * 5.0)
	var kn := clampf(_stance_k, 0.0, 1.0)
	var cr := clampf(_stance_k - 1.0, 0.0, 1.0)
	torso.position.y = lerpf(lerpf(0.92, 0.56, kn), 0.24, cr)
	torso.rotation.x += lerpf(lerpf(0.0, -0.3, kn), -1.42, cr)
	var sw := s * swing * lerpf(1.0, 0.45, kn)
	legs[0].rotation.x = lerpf(lerpf(sw, 1.35 + sw * 0.3, kn), 1.3 + sw * 0.5, cr)
	legs[1].rotation.x = lerpf(lerpf(-sw, -0.25 - sw * 0.3, kn), 1.5 - sw * 0.5, cr)
	arms[0].rotation.x = lerpf(-sw * 0.8, -1.5 - sw, cr)
	arms[1].rotation.x = lerpf(sw * 0.8, -1.5 + sw, cr)


## Builds a simple 1.8 m person from primitives. Used for the captain and the dock hands.
static func make_body(owner_main: Node, suit: Color, ghost := false) -> Node3D:
	var root := Node3D.new()
	var dark := Color("2b2d31")
	var m_suit: Material = owner_main.toon(suit, 0.0, 0.0)
	var m_dark: Material = owner_main.toon(dark, 0.0, 0.0)
	var m_visor: Material = owner_main.toon(Color("3c4a55"), 0.0, 0.0)
	var m_or: Material = owner_main.toon(Color("d9642c"), 0.0, 0.0)
	var torso := Node3D.new()
	torso.position.y = 0.92
	root.add_child(torso)
	# torso 0.92 -> 1.52, head to 1.80
	_part(torso, _capsule(0.2, 0.62), m_suit, Vector3(0, 0.3, 0), Vector3(1.0, 1.0, 0.72))
	_part(torso, _box(Vector3(0.36, 0.38, 0.2)), m_dark, Vector3(0, 0.36, 0.17))          # backpack
	_part(torso, _box(Vector3(0.3, 0.05, 0.02)), m_or, Vector3(0, 0.46, -0.15))           # chest stripe
	_part(torso, _sphere(0.13), m_suit, Vector3(0, 0.74, 0))                               # helmet
	_part(torso, _box(Vector3(0.2, 0.09, 0.04)), m_visor, Vector3(0, 0.75, -0.115))       # visor
	var legs := []
	for sd in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0.1 * sd, 0.0, 0)
		torso.add_child(hip)
		_part(hip, _capsule(0.085, 0.56), m_suit, Vector3(0, -0.3, 0))
		_part(hip, _capsule(0.075, 0.44), m_suit, Vector3(0, -0.62, 0))
		_part(hip, _box(Vector3(0.13, 0.1, 0.27)), m_dark, Vector3(0, -0.87, -0.04))      # boot, sole at 0
		legs.append(hip)
	var arms := []
	for sd in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(0.25 * sd, 0.52, 0)
		torso.add_child(sh)
		_part(sh, _capsule(0.065, 0.62), m_suit, Vector3(0.02 * sd, -0.28, 0), Vector3.ONE, Vector3(0, 0, 0.12 * sd))
		_part(sh, _sphere(0.055), m_dark, Vector3(0.06 * sd, -0.6, 0))                     # glove
		arms.append(sh)
	if ghost:
		var g := ShaderMaterial.new()
		g.shader = preload("res://shaders/ghost.gdshader")
		g.render_priority = 50
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m: Material = mi.material_override.duplicate()
			m.next_pass = g
			mi.material_override = m
	root.set_meta("legs", legs)
	root.set_meta("arms", arms)
	root.set_meta("torso", torso)
	return root


static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)


static func _capsule(r: float, h: float) -> Mesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 3
	return c


static func _box(s: Vector3) -> Mesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func _sphere(r: float) -> Mesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	return s
