class_name BodyDriver
extends RefCounted
## Drives an NPC's body from the shared rules: the same BodyState the captain uses (water, deep ground, weather,
## engine blast), the same move catalogue (MoveBook), drawn by whatever rig the NPC has (today the greybox Body;
## its 8-direction sprites later, with no change here). The NPC keeps its own brain (beats, routines, talk) and
## asks this each frame:
##
##   var drv := BodyDriver.new(); drv.body = Body.make(...)
##   drv.sense(delta, fx, global_position, facing, speed, sky)   # what the world does to them now
##   speed_top = drv.cap(speed_top)                               # wading, swimming, snow, mud, a duck
##   position += (wish_dir * speed + drv.drift()) * delta         # currents carry them
##   position.y = drv.feet_y(fx, position, wish_dir, moving)      # floating while swimming, down in snow / mud
##   yaw = drv.brace_yaw(yaw, delta)                              # standing in the blast: back to it, braced
##   drv.animate(delta, speed)                                    # the move from the book, posed on the rig
##
## Grigor RULE 2026-12-13 06:47Z: one shared animation library for captain + NPCs, both ways, and people react to
## the engine blast with their body (a duck as it arrives, then braced, back to it, a forearm up).

const FLINCH_T := 0.6

var state := BodyState.new()
var body: Node3D                 # Body.make() root (greybox) or any rig with pose(move, phase, speed)
var health := &""
var move := "idle"
var wave := 0.0                  # 0..1, the right arm up in a wave (talk, greetings)
var flinches := 0                # (tests)
var _phase := 0.0
var _once := ""
var _once_t := 0.0
var _facing := Vector2(0, -1)


func sense(delta: float, fx: Fx, p: Vector3, facing: Vector2, speed: float, sky := {}) -> void:
	_facing = facing
	state.update(delta, fx, p, facing, speed, 0, sky)
	if state.flinched and _once == "":
		_once = "flinch"
		_once_t = 0.0
		flinches += 1
	if _once != "":
		_once_t += delta / FLINCH_T
		if _once_t >= 1.0:
			_once = ""


## the top speed left of a normal one: water, snow, mud, the move's own pace, and nearly still while ducking
func cap(top: float) -> float:
	var t := state.top_speed(top)
	t = MoveBook.top_speed(MoveBook.walk_move(state.move_state(t, 0, health)), t)
	return t * 0.25 if _once == "flinch" else t


func drift() -> Vector3:
	return state.water.drift()


## where the feet go: floating in deep water, down in snow and mud (the ground hides the greybox legs), else the ground
func feet_y(fx: Fx, p: Vector3, dir: Vector3, moving: bool) -> float:
	if fx == null:
		return p.y
	if state.water.swimming:
		return state.water.float_y(fx, p, dir, moving)
	return fx.ground_y(p) - (state.sink if state.water.depth <= 0.0 else 0.0)


## standing in the engine blast: turn the back to it (people shield themselves; the walk turns them anyway)
func brace_yaw(yaw: float, delta: float, moving := false) -> float:
	if moving or state.blast < BodyState.BLAST_BRACE:
		return yaw
	var w := state.wind.normalized()
	var want := atan2(-w.x, -w.y)          # facing downwind = back to the blast
	return lerp_angle(yaw, want, minf(1.0, delta * 2.5))


func animate(delta: float, speed: float) -> void:
	var st := state.move_state(speed, 0, health)
	if speed > 0.05:
		move = MoveBook.walk_move(st, Body.has_pose)
		var stride: float = MoveBook.STRIDE.get(move, 1.5)
		_phase += delta * TAU * speed / maxf(stride, 0.3)
	else:
		move = MoveBook.idle_move(st, Body.has_pose)
		if move == "tread" or move == "swim":
			_phase += delta * 2.2
		else:
			_phase = lerpf(_phase, roundf(_phase / PI) * PI, minf(1.0, delta * 8.0))
	var mv := move
	if _once != "":
		mv = _once
	elif wave > 0.01 and not state.water.swimming:
		mv = "wave"
	if body:
		Body.pose(body, mv, _phase, speed, delta, _once_t)
		body.position.y = -state.water.look_drop


## the water a body is in, for the see-through water look and the clothes
func water_sink(fx: Fx, p: Vector3) -> float:
	return state.water.update_sink(fx, p)
