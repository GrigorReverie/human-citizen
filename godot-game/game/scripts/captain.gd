extends CharacterBody3D
## The captain (the man): pre-rendered sprites in 8 directions (idle, walk, run) on a quad that faces the
## fixed camera, lit live. 1.80 m, walks 1.6 m/s, jogs 3.6 m/s (the sprite cycles' real stride).
## On the ground he is a physics body. Aboard the Brask he moves in SHIP-LOCAL deck space (mode "ship"),
## and in the command chair he is "seat". He boards and leaves by the stern ramp.
## Where the hull hides him a soft cream ghost shows through (project rule).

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
var _shape: CollisionShape3D
var sprite: CaptainSprite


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
	sprite = CaptainSprite.new()
	add_child(sprite)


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
	if sprite:
		target = minf(target, sprite.top_speed(RUN if running else WALK, stance) * amount)   # deep ground, limp, fainted ...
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
	sprite.facing = facing
	sprite.camera = camera_rig.camera if camera_rig else null
	var hidden_aboard: bool = main != null and main.get("flight") != null and mode != "world" and lp.x > -22.0 and main.flight.inside < 0.999
	sprite.shown = not (hidden_aboard and (main.flight.airborne() or main.flight.phase == "prep" or main.flight.inside > 0.0))
	sprite.indoor = mode != "world" and lp.x > -22.0
	_wear(delta)
	sprite.drive(delta, moving_speed if mode != "seat" else 0.0, stance)


## the ground under him picks his walk (wade, snow, mud, sand), and his clothes take on what he is in
func _wear(delta: float) -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or mode != "world":
		sprite.ground = &""
		sprite.wear(delta, {"indoor": true, "temp": 20.0, "stance": stance, "speed": moving_speed})
		return
	var p := global_position
	var key: StringName = fxn.surface_at(p)
	var depth: float = fxn.depth_at(p)
	var g: StringName = &""
	if depth > 0.3:
		g = &"wade"
	elif key in [&"snow", &"mud", &"sand"]:
		g = key
	sprite.ground = g
	sprite.wear(delta, {"water": depth, "ground": &"paving" if key == &"hard" else key, "speed": moving_speed,
			"stance": stance, "rain": fxn.rain, "snow": fxn.snow, "wind": fxn.wind.length(), "temp": fxn.temp,
			"indoor": fxn.is_indoor(p), "age": fxn.age_speed, "ground_wet": fxn.wet})


func _show_frame() -> void:
	sprite.show_frame()


