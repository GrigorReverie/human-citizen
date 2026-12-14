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
## water, deep ground, weather, engine blast and clothes: the shared mechanics library (mechanics/README.md), the
## same rules as the effects walker and the NPCs. The water numbers (swim from 1.3 m, float 1.22 m under, 0.6 m/s
## ...) live in mechanics/water/water_mover.gd.
const SWIM_IN := WaterMover.SWIM_IN
const SWIM_OUT := WaterMover.SWIM_OUT
const FLOAT := WaterMover.FLOAT
const FLOAT_TREAD := WaterMover.FLOAT_TREAD
const SWIM_TOP := WaterMover.SWIM_TOP
const STROKE := WaterMover.STROKE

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
var state := BodyState.new()    # what the world is doing to him (mechanics library)
var sky := {}                   # the place's sky events for the weather moves: {"dust": 0..1, "hail": bool}
var swimming := false
var water_depth := 0.0          # metres of water over the bed where he is (0 = dry)
var water_sink := 0.0           # metres of him under the surface (wading: the depth; swimming: about 1.3)
var _speed := 0.0
var _shape: CollisionShape3D
var sprite: CaptainSprite
var auto_path := PackedVector2Array()   # TO CHAIR / LEAVE: deck points he walks by himself (any stick cancels)
var _auto_leave := false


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


## walk by himself along the deck to a spot (aboard only); leave = step off the ramp foot at the end
func walk_to(p: Vector2, leave := false) -> void:
	if mode != "ship":
		return
	auto_path = main.interior.path(lp, p)
	_auto_leave = leave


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
	_water_state(delta)
	var sg := state.slope
	if mode == "world" and sprite:
		# steep ground (mechanics/slope_grip.gd): slips he catches, falls into a slide, getting up when it stops
		if sg.event != &"":
			sprite.slope_event(sg.event)
		if sg.done:
			sprite.slope_get_up(sg.kind)
		sprite.slope = sg.way
	if stance != 0:
		running = false
	var target: float = (RUN if running else WALK) * amount * STANCE_SPEED[stance]
	if sprite:
		target = minf(target, sprite.top_speed(RUN if running else WALK, stance) * amount)   # deep ground, limp, fainted ...
	if mode == "world":
		target = minf(target, state.top_speed(RUN if running else WALK) * amount)            # water, snow, mud
	_speed = move_toward(_speed, target, 12.0 * delta)
	var flat := move.normalized() * _speed if amount > 0.01 else Vector3.ZERO
	var interior: Interior = main.interior
	var flight: Flight = main.flight
	_shape.disabled = mode != "world"
	if mode == "world":
		var drift := state.water.drift()        # a current carries him swimming, pushes him wading
		velocity.x = flat.x + drift.x
		velocity.z = flat.z + drift.z
		if sg.holding():
			var sv := sg.velocity()               # sliding down the fall line, or the step lost in a slip
			velocity.x = sv.x + flat.x
			velocity.z = sv.z + flat.z
			velocity.y = sv.y if is_on_floor() else velocity.y - GRAVITY * delta
		elif swimming:
			velocity.y = state.water.float_vy(main.fx, global_position, flat, moving_speed > 0.15)
		elif not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = minf(velocity.y, 0.0)
		move_and_slide()
		moving_speed = Vector2(velocity.x, velocity.z).length()
		if swimming:
			state.water.strokes(main.fx, global_position, facing, _speed, delta)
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
			auto_path = PackedVector2Array()
			var lv := interior.ship.global_transform.basis.inverse() * flat
			lp = interior.slide(lp, Vector2(lv.x, lv.z) * delta)
		elif not auto_path.is_empty():
			var to := auto_path[0] - lp
			if to.length() < 0.12:
				auto_path.remove_at(0)
				if auto_path.is_empty() and _auto_leave and flight.parked_ready():
					var w0 := interior.to_world(lp)
					place_world(Vector3(w0.x, main.ground_height(w0.x, w0.z) + 0.05, w0.z) + interior.ship.global_transform.basis * Vector3(-1.2, 0, 0))
					return
			else:
				var stepv := to.normalized() * minf(WALK * delta, to.length())
				lp = interior.slide(lp, stepv)
				var wd := interior.ship.global_transform.basis * Vector3(stepv.x, 0, stepv.y)
				facing = Vector2(wd.x, wd.z).normalized()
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
	if mode == "world" and sg.sliding and sg.down != Vector2.ZERO:
		facing = sg.slide_facing()               # the belly slide looks up the slope, the back slide down it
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


## the world on him (shared BodyState): water depth, swimming, current, deep ground, weather, blast; no kneeling or
## crawling in more than shin-deep water
func _water_state(delta: float) -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or mode != "world":
		state.water.depth = 0.0
		state.water.swimming = false
		water_depth = 0.0
		water_sink = 0.0
		swimming = false
		return
	state.update(delta, fxn, global_position, facing, _speed, stance, sky)
	water_depth = state.water.depth
	swimming = state.water.swimming
	water_sink = state.water.update_sink(fxn, global_position)
	stance = state.stance_ok(stance)


## the ground under him picks his walk (wade, swim, snow, mud, ice, sand), the weather and the engine blast his
## stance, and his clothes take on what he is in: all from the shared BodyState
func _wear(delta: float) -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or mode != "world":
		sprite.ground = &""
		sprite.sink = 0.0
		sprite.position.y = 0.0
		sprite.wear(delta, {"indoor": true, "temp": 20.0, "stance": stance, "speed": moving_speed})
		return
	sprite.ground = state.ground
	sprite.weather = state.weather
	if state.flinched:
		sprite.flinch()                          # the engine blast arrives: a duck, then he braces into it
	# deep snow and mud: he stands down in it (the body keeps to the ground mesh, the picture goes down), and only
	# what lies between him and the camera hides him; water hides what is under its surface
	var down := state.sink if water_depth <= 0.0 else state.water.look_drop
	sprite.position.y = -down
	sprite.sink = water_sink if water_depth > 0.0 else down
	sprite.push = 0.7
	if down > 0.0 and fxn.snow_depth(global_position) > 0.02:
		var cam_back: Vector3 = camera_rig.camera.global_basis.z if camera_rig and camera_rig.camera else Vector3(0, 0.57, 0.82)
		sprite.sink = BodyState.snow_hide(fxn, global_position - Vector3(0, down, 0), cam_back)
		sprite.push = 0.7 + down * 1.8
	sprite.water_sink = water_sink           # ... the water shows it faintly through
	sprite.wear(delta, state.wear_ctx(fxn, moving_speed, stance))


func _show_frame() -> void:
	sprite.show_frame()


