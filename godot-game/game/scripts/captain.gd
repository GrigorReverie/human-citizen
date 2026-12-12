extends CharacterBody3D
## The captain (the man): pre-rendered sprites in 8 directions (idle, walk, run) on a quad that faces the
## fixed camera, lit live. 1.80 m, walks 1.6 m/s, jogs 3.6 m/s (the sprite cycles' real stride).
## On the ground he is a physics body. Aboard the Brask he moves in SHIP-LOCAL deck space (mode "ship"),
## and in the command chair he is "seat". He boards and leaves by the stern ramp.
## Where the hull hides him a soft cream ghost shows through (project rule).

const SPRITE := preload("res://shaders/sprite.gdshader")
const GHOST := preload("res://shaders/sprite_ghost.gdshader")
const WALK := 1.6
const RUN := 3.6
const GRAVITY := 9.8
const PXM := 80.0
const STANCE_SPEED := [1.0, 0.45, 0.25]

var main: Node3D
var camera_rig: Node3D
var touch: Node
var mode := "world"             # world | ship | seat
var lp := Vector2.ZERO          # ship-local x, z while aboard
var facing := Vector2(1, 0)     # ground direction he looks (world x, z)
var stance := 0                 # 0 stand, 1 kneel, 2 crawl
# --- stance (Halden thread): sprite + cover logic for kneel and crawl go here
var crumbs := []                # trail for followers: {m: mode, p: Vector2}
var moving_speed := 0.0
var _speed := 0.0
var _anim_t := 0.0
var _move := "idle"
var _sheet := {}
var _tex := {}
var _quads := {}
var _sprite: MeshInstance3D
var _ghost: MeshInstance3D
var _mat: ShaderMaterial
var _gmat: ShaderMaterial
var _shape: CollisionShape3D


func _ready() -> void:
	floor_max_angle = deg_to_rad(42.0)
	floor_snap_length = 0.45
	floor_stop_on_slope = true
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	_sheet = JSON.parse_string(FileAccess.get_file_as_string("res://people/captain/sprites.json"))
	for mv in ["idle", "walk", "run"]:
		_tex[mv] = [load("res://people/captain/%s_8_c.png" % mv), load("res://people/captain/%s_8_n.png" % mv)]
		var q := QuadMesh.new()
		q.size = Vector2(float(_sheet[mv]["cw"]), float(_sheet[mv]["ch"])) / PXM
		_quads[mv] = q
	_mat = ShaderMaterial.new()
	_mat.shader = SPRITE
	_gmat = ShaderMaterial.new()
	_gmat.shader = GHOST
	_gmat.render_priority = 50
	_sprite = MeshInstance3D.new()
	_sprite.material_override = _mat
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.top_level = true
	add_child(_sprite)
	_ghost = MeshInstance3D.new()
	_ghost.material_override = _gmat
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.top_level = true
	add_child(_ghost)
	_show_frame()


func feet() -> Vector3:
	return global_position


func pos2() -> Vector2:
	return lp if mode != "world" else Vector2(global_position.x, global_position.z)


func aboard() -> bool:
	return mode != "world"


## past the ramp sill: the cutaway should be showing
func deep_inside() -> bool:
	return mode == "ship" and lp.x > -22.0


func sit() -> void:
	mode = "seat"
	lp = Interior.spot("chair")
	facing = Vector2(1, 0)
	_speed = 0.0


func stand() -> void:
	mode = "ship"
	lp = Interior.spot("chair_side")
	facing = Vector2(1, 0)


func place_world(p: Vector3) -> void:
	mode = "world"
	global_position = p
	velocity = Vector3.ZERO


func place_ship(p: Vector2) -> void:
	mode = "ship"
	lp = p


func _input_dir() -> Vector2:
	var d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if main and main.blocks_walk():
		d = Vector2.ZERO
	if touch and touch.stick.length() > 0.05:
		d = touch.stick
	return d


func _physics_process(delta: float) -> void:
	var dir2 := _input_dir() if mode != "seat" else Vector2.ZERO
	var running := Input.is_action_pressed("run") or dir2.length() > 0.85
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
	var interior: Interior = main.interior
	var flight: Flight = main.flight
	_shape.disabled = mode != "world"
	if mode == "world":
		velocity.x = flat.x
		velocity.z = flat.z
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = minf(velocity.y, 0.0)
		move_and_slide()
		moving_speed = Vector2(velocity.x, velocity.z).length()
		# step onto the ramp foot
		if flight.parked_ready() and amount > 0.01:
			var l := interior.ship_local(global_position)
			var lv := interior.ship.global_transform.basis.inverse() * flat
			if l.x > Interior.FOOT_X - 1.0 and l.x < Interior.FOOT_X + 0.4 and absf(l.y) < 3.85 and lv.x > 0.05:
				mode = "ship"
				lp = Vector2(Interior.FOOT_X + 0.08, l.y)
	elif mode == "ship":
		var before := lp
		if amount > 0.01:
			var lv := interior.ship.global_transform.basis.inverse() * flat
			lp = interior.slide(lp, Vector2(lv.x, lv.z) * delta)
		moving_speed = lp.distance_to(before) / maxf(delta, 0.001)
		global_position = interior.to_world(lp)
		velocity = Vector3.ZERO
		# walk off the ramp foot
		if lp.x < Interior.FOOT_X - 0.02 and flat.length() > 0.0:
			var w := interior.to_world(lp)
			place_world(Vector3(w.x, main.ground_height(w.x, w.z) + 0.05, w.z) + interior.ship.global_transform.basis * Vector3(-0.35, 0, 0))
	else:
		moving_speed = 0.0
		global_position = interior.to_world(lp) if interior.walkable(lp) else interior.ship.global_transform * Vector3(lp.x, Interior.F2, lp.y)
	if amount > 0.01 and mode != "seat":
		facing = Vector2(move.x, move.z).normalized()
	_crumb()
	_animate(delta)


func _crumb() -> void:
	var m := "world" if mode == "world" else "ship"
	var p := pos2()
	if crumbs.is_empty() or crumbs[-1]["m"] != m or crumbs[-1]["p"].distance_to(p) > 0.5:
		crumbs.append({"m": m, "p": p})


func _animate(delta: float) -> void:
	var mv := "idle"
	if moving_speed > 2.4:
		mv = "run"
	elif moving_speed > 0.15:
		mv = "walk"
	if mv != _move:
		_move = mv
		_anim_t = 0.0
	var fps := float(_sheet[mv]["fps"])
	if mv == "walk":
		fps *= clampf(moving_speed / 1.57, 0.5, 1.5)
	elif mv == "run":
		fps *= clampf(moving_speed / 3.58, 0.7, 1.3)
	_anim_t += delta * fps
	_show_frame()


func _show_frame() -> void:
	var sh: Dictionary = _sheet[_move]
	var n := int(sh["n"])
	var f := int(_anim_t)
	if _move == "idle":
		var k := f % (2 * n - 2)             # ping-pong 0..6..1
		f = k if k < n else 2 * n - 2 - k
	else:
		f = f % n
	var yaw: float = camera_rig.yaw if camera_rig else deg_to_rad(-45.0)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, yaw)
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	var d3 := Vector3(facing.x, 0, facing.y)
	var row := posmod(roundi(atan2(-d3.dot(right), -d3.dot(fwd)) / (PI / 4.0)), 8)
	var tex: Array = _tex[_move]
	var tw := float(tex[0].get_width())
	var thh := float(tex[0].get_height())
	var cw := float(sh["cw"])
	var ch := float(sh["ch"])
	var fr := Vector4(f * cw / tw, row * ch / thh, cw / tw, ch / thh)
	var cam_basis := Basis.IDENTITY
	if camera_rig and camera_rig.camera:
		cam_basis = camera_rig.camera.global_basis
	var off := cam_basis.x * ((cw * 0.5 - float(sh["ax"])) / PXM) + cam_basis.y * ((float(sh["ay"]) - ch * 0.5) / PXM)
	var aboard_hidden: bool = main != null and main.flight != null and mode != "world" and lp.x > -22.0 and main.flight.inside < 0.999
	var show: bool = not (aboard_hidden and (main.flight.airborne() or main.flight.phase == "prep" or main.flight.inside > 0.0))
	for mi in [_sprite, _ghost]:
		mi.mesh = _quads[_move]
		mi.global_transform = Transform3D(cam_basis, global_position + off)
		mi.visible = show
	_mat.set_shader_parameter("col", tex[0])
	_mat.set_shader_parameter("nrm", tex[1])
	_mat.set_shader_parameter("frame", fr)
	_mat.set_shader_parameter("foot", global_position)
	_mat.set_shader_parameter("indoor", 1.0 if (mode != "world" and lp.x > -22.0) else 0.0)
	_gmat.set_shader_parameter("col", tex[0])
	_gmat.set_shader_parameter("frame", fr)
