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
## water (pond round 1): he swims where the bed is deeper than his chest, stands again a little shallower
const SWIM_IN := 1.3
const SWIM_OUT := 1.15
const FLOAT := 1.22             # swimming: the sprite's foot origin hangs this far under the surface: water at his shoulders (1.26-1.34), the whole head above (Grigor 2026-12-13: head not under, body a bit low in the water)
const FLOAT_TREAD := 1.36       # treading water: the tops of his shoulders (1.45) and head above the surface
const SWIM_TOP := 0.6
const STROKE := 0.9             # metres per stroke (a ring on the water each stroke)

var main: Node3D
var camera_rig: Node3D
var touch: Node
var mode := "world"             # world | ship | seat | cave (on a generated cave's walk map, places/cave)
var cave: CavePlace            # the cave he is in (mode "cave")
var lp := Vector2.ZERO          # ship-local x, z while aboard
var facing := Vector2(1, 0)     # ground direction he looks (world x, z)
var stance := 0                 # 0 stand, 1 kneel, 2 crawl
# --- stance (Halden thread): sprite + cover logic for kneel and crawl go here
var crumbs := []                # trail for followers: {m: mode, p: Vector2}
var moving_speed := 0.0
var swimming := false
var water_depth := 0.0          # metres of water over the bed where he is (0 = dry)
var water_sink := 0.0           # metres of him under the surface (wading: the depth; swimming: about 1.3)
var _stroke := 0.0
var _tread := 0.0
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


## onto a cave's walk map (CavePlace.check_enter / start_inside put him there first)
func enter_cave(c: CavePlace) -> void:
	cave = c
	mode = "cave"
	velocity = Vector3.ZERO
	global_position = c.world_of_captain()
	stance = 0


## back out onto the open ground at the rock face
func leave_cave() -> void:
	var w: Vector3 = cave.world_of_captain()
	mode = "world"
	cave.inside = false
	cave = null
	place_world(Vector3(w.x, main.ground_height(w.x, w.z) + 0.05, w.z))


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
	_water_state()
	if stance != 0:
		running = false
	var target: float = (RUN if running else WALK) * amount * STANCE_SPEED[stance]
	if sprite:
		target = minf(target, sprite.top_speed(RUN if running else WALK, stance) * amount)   # deep ground, limp, fainted ...
	target = minf(target, _water_top() * amount)
	_speed = move_toward(_speed, target, 12.0 * delta)
	var flat := move.normalized() * _speed if amount > 0.01 else Vector3.ZERO
	var interior: Interior = main.interior
	var flight: Flight = main.flight
	_shape.disabled = mode != "world"
	if mode == "cave":
		_cave_step(delta, dir2, move, amount)
		return
	if mode == "world" and main.get("cave") and main.cave.check_enter(self):
		enter_cave(main.cave)
		return
	if mode == "world":
		velocity.x = flat.x
		velocity.z = flat.z
		if swimming:
			velocity.y = _float_vy(flat)
		elif not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = minf(velocity.y, 0.0)
		move_and_slide()
		moving_speed = Vector2(velocity.x, velocity.z).length()
		if swimming:
			_swim(delta)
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
	_crumb()
	_animate(delta)


## on a cave map: the shared Traverse mechanics move him (posture from the roof and walls, climb, hop, drop, jump,
## ladders, ropes); the sprite plays the matching move
func _cave_step(delta: float, dir2: Vector2, move: Vector3, amount: float) -> void:
	var t: Traverse = cave.trav
	var wish := cave.dir_to_cave(Vector2(move.x, move.z)) * amount if amount > 0.01 else Vector2.ZERO
	t.step(delta, wish, -dir2.y if absf(dir2.y) > 0.2 else 0.0)
	if t.say != "" and main.get("ui") and main.ui.has_method("toast"):
		main.ui.toast(t.say)
	t.say = ""
	global_position = cave.world_of_captain()
	velocity = Vector3.ZERO
	facing = cave.dir_to_world(Vector2(cos(t.face_s), sin(t.face_s)))
	moving_speed = t.v if (t.moved or t.mode != "walk") else 0.0
	if cave.check_leave():
		leave_cave()
		return
	_crumb()
	_animate_cave(delta)


func _animate_cave(delta: float) -> void:
	var t: Traverse = cave.trav
	sprite.facing = facing
	sprite.camera = camera_rig.camera if camera_rig else null
	sprite.shown = true
	sprite.indoor = true
	sprite.torch = true
	sprite.ground = &""
	sprite.sink = 0.0
	sprite.water_sink = 0.0
	sprite.wear(delta, {"indoor": true, "temp": 14.0, "ground": &"dust", "stance": 2 if t.posture == "crawl" else 0, "speed": moving_speed})
	var st := 0
	if t.mode == "walk":
		st = {"stand": 0, "stoop": 1, "crawl": 2, "squeeze": 1}[t.posture]
	sprite.cave_move = t.mode + ":" + (t.act.get("kind", "") if t.mode == "act" else (t.lad["f"]["type"] if t.mode == "ladder" else t.posture))
	if t.mode == "act" and t.act.has("mv"):
		sprite.cave_move += ":" + str(t.act["mv"]) + ("<" if t.act.get("back", false) else "")
	sprite.cave_t = t.act.get("t", 0.0) if t.mode == "act" else (t.lad.get("t", 0.0) if t.mode == "ladder" else 0.0)
	if t.mode == "ladder":
		sprite.cave_h = float(t.lad["f"].get("h", 4.0))
	sprite.drive(delta, moving_speed, st)


func _crumb() -> void:
	var m := "world" if mode in ["world", "cave"] else "ship"
	var p := pos2()
	if crumbs.is_empty() or crumbs[-1]["m"] != m or crumbs[-1]["p"].distance_to(p) > 0.5:
		crumbs.append({"m": m, "p": p})


func _animate(delta: float) -> void:
	sprite.facing = facing
	sprite.camera = camera_rig.camera if camera_rig else null
	var hidden_aboard: bool = main != null and main.get("flight") != null and mode != "world" and lp.x > -22.0 and main.flight.inside < 0.999
	sprite.shown = not (hidden_aboard and (main.flight.airborne() or main.flight.phase == "prep" or main.flight.inside > 0.0))
	sprite.indoor = mode != "world" and lp.x > -22.0
	sprite.torch = false
	sprite.cave_move = ""
	_wear(delta)
	sprite.drive(delta, moving_speed if mode != "seat" else 0.0, stance)


## the water where he is: how deep, whether he swims; no kneeling or crawling in more than shin-deep water
func _water_state() -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or mode != "world":
		water_depth = 0.0
		water_sink = 0.0
		swimming = false
		return
	var p := global_position
	water_depth = fxn.depth_at(p)
	if swimming and water_depth < SWIM_OUT:
		swimming = false
	elif not swimming and water_depth > SWIM_IN:
		swimming = true
	var wy: float = fxn.ground_y(p) + water_depth
	water_sink = maxf(wy - p.y, 0.0) if water_depth > 0.0 else 0.0
	if water_depth > 0.35 and stance != 0:
		stance = 0


## top speed the water allows: a splashing run in the shallows, slower and slower wading to the waist, a slow swim
func _water_top() -> float:
	if swimming:
		return SWIM_TOP
	var d := water_depth
	if d < 0.08:
		return 99.0
	if d < 0.3:
		return lerpf(3.0, 1.6, d / 0.3)
	return lerpf(0.85, 0.4, smoothstep(0.3, 1.05, d))


## swimming: he floats with his feet FLOAT under the surface; where the bed comes up (here or just ahead) his
## feet ride up over it, so he swims into the shallows and stands up there instead of sticking on the slope
func _float_vy(flat: Vector3) -> float:
	var fxn: Fx = main.get("fx")
	var p := global_position
	var wy: float = fxn.ground_y(p) + fxn.depth_at(p)
	var ahead := p + (flat.normalized() * 0.45 if flat.length() > 0.01 else Vector3.ZERO)
	var fl := FLOAT if moving_speed > 0.15 else FLOAT_TREAD
	var fy := maxf(maxf(fxn.ground_y(p), fxn.ground_y(ahead) + 0.03), wy - fl)
	return clampf((fy - p.y) * 5.0, -1.2, 1.5)


## a ring off each stroke, a small ring now and then while he treads water
func _swim(delta: float) -> void:
	var fxn: Fx = main.get("fx")
	var p := global_position
	var wy: float = fxn.ground_y(p) + fxn.depth_at(p)
	var fwd := Vector3(facing.x, 0, facing.y)
	if moving_speed > 0.1:
		_stroke += moving_speed * delta
		if _stroke >= STROKE:
			_stroke = 0.0
			fxn.ripple(Vector3(p.x, wy, p.z) + fwd * 0.55, 0.9)
			fxn.splash(Vector3(p.x, wy, p.z) + fwd * 0.45, 0.18)
	else:
		_tread -= delta
		if _tread <= 0.0:
			_tread = randf_range(1.3, 2.2)
			fxn.ripple(Vector3(p.x, wy, p.z) + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), 0.35)


## the ground under him picks his walk (wade, snow, mud, sand), and his clothes take on what he is in
func _wear(delta: float) -> void:
	var fxn: Fx = main.get("fx") if main else null
	if fxn == null or mode != "world":
		sprite.ground = &""
		sprite.sink = 0.0
		sprite.wear(delta, {"indoor": true, "temp": 20.0, "stance": stance, "speed": moving_speed})
		return
	var p := global_position
	var key: StringName = fxn.surface_at(p)
	var depth: float = fxn.depth_at(p)
	var g: StringName = &""
	if swimming:
		g = &"swim"
	elif depth > 0.3:
		g = &"wade"
	elif key in [&"snow", &"mud", &"sand"]:
		g = key
	sprite.ground = g
	sprite.sink = water_sink                 # the water hides what is under the surface (sprite + ghost)
	sprite.water_sink = water_sink           # ... and shows it faintly through the water
	sprite.wear(delta, {"water": water_sink + (0.35 if swimming else 0.0), "ground": &"paving" if key == &"hard" else key, "speed": moving_speed,
			"stance": stance, "rain": fxn.rain, "snow": fxn.snow, "wind": fxn.wind.length(), "temp": fxn.temp,
			"indoor": fxn.is_indoor(p), "age": fxn.age_speed, "ground_wet": fxn.wet})


func _show_frame() -> void:
	sprite.show_frame()


