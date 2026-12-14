class_name SlopeGrip
extends RefCounted
## Steep ground (Grigor 2026-12-14 05:34Z: "when he's going up and he's losing traction, there should be an
## animation for that, and when he slides, falling and sliding down and then getting up"). How well the feet hold
## on a slope, and the slip, fall, slide and get-up a body goes through when they don't. One rule set for the
## captain and every NPC (BodyState.slope); any place plugs in by giving Fx its ground height (fx.ground_fn) and
## ground types (fx.surface_at), nothing else.
##
##   slope.update(delta, fx, feet, facing, move_dir, speed, stance)     (BodyState.update calls it)
##   slope.angle      degrees of ground under the feet         slope.down   downhill direction (x, z)
##   slope.way        &"up" / &"down" / &"" : the steep walk to show (from STEEP degrees, going up or down the fall line)
##   slope.margin     degrees of grip left (hold angle minus how steep it is for this way and pace); < 0 = can't hold
##   slope.event      on the frame it starts: &"slip_up" (catches himself on a knee and hands), &"slip_down"
##                    (feet skid, arms out, catches), &"fall_fwd" (onto his belly), &"fall_back" (onto his seat)
##   slope.sliding    from a fall until he comes to rest; slope.kind &"fwd" (belly, head up the slope) / &"back"
##   slope.velocity() the body's velocity while sliding or being pushed back by a slip (else ZERO)
##   slope.done       true on the frame a slide stops: the body plays getup_fwd / getup_back
##
## Grip angles (dry, walking pace) are what people manage in boots: dry rock and paving hold to ~38 deg, needle
## litter and dust ~32-33, loose gravel and sand ~30, packed snow ~30, mud ~22, ice ~12. Wet rock and litter lose a
## lot, wet sand gains a little. Going down is harder than up (+4 deg), across the slope easier (x0.75), standing
## still easiest (-4), hurrying harder (up to +6 at a run).

const STEEP := 24.0             # from here walking up or down the fall line uses slope_up / slope_down
const HOLD := {&"hard": 38.0, &"paving": 38.0, &"salt": 34.0, &"litter": 33.0, &"dust": 32.0, &"gravel": 30.0,
		&"sand": 30.0, &"snow": 30.0, &"regolith": 30.0, &"mud": 22.0, &"ice": 12.0}
const WET := {&"hard": -10.0, &"paving": -8.0, &"litter": -7.0, &"dust": -9.0, &"salt": -6.0, &"gravel": -3.0,
		&"sand": 2.0, &"snow": -4.0, &"regolith": 0.0, &"mud": -3.0}
## how a body slides on each ground (friction); the heels and hands dig in a moment after the fall (+BRAKE)
const MU := {&"hard": 0.55, &"paving": 0.5, &"salt": 0.5, &"litter": 0.5, &"dust": 0.55, &"gravel": 0.6, &"sand": 0.65,
		&"snow": 0.28, &"regolith": 0.55, &"mud": 0.35, &"ice": 0.08}
const BRAKE := 0.2
const SLIDE_TOP := 7.0          # m/s, the fastest a body slides (dug in, clothes dragging)
const SLIP_PUSH := 0.45         # metres a recovered slip loses down the slope
const SLIP_TIME := 0.75         # seconds that takes

var angle := 0.0
var down := Vector2.ZERO
var way := &""
var hold := 33.0
var margin := 99.0
var event := &""
var sliding := false
var kind := &"back"
var done := false
var slide_speed := 0.0
var slipping := 0.0             # time left of a slip's push back down the slope
var slips := 0                  # counters (tests)
var falls := 0
var _cool := 0.0
var _stand_t := 0.0
var _slide_t := 0.0
var _n := Vector3.UP
var _sense_t := 0.0


## e: how far apart the height samples are (m); bodies on fine ground meshes can pass less
func sense(fx: Fx, p: Vector3, e := 0.6) -> void:
	if fx == null or not fx.ground_fn.is_valid():
		angle = 0.0
		down = Vector2.ZERO
		_n = Vector3.UP
		return
	var hx := fx.ground_y(p + Vector3(-e, 0, 0)) - fx.ground_y(p + Vector3(e, 0, 0))
	var hz := fx.ground_y(p + Vector3(0, 0, -e)) - fx.ground_y(p + Vector3(0, 0, e))
	_n = Vector3(hx, 2.0 * e, hz).normalized()
	angle = rad_to_deg(acos(clampf(_n.y, -1.0, 1.0)))
	var d := Vector2(_n.x, _n.z)
	down = d.normalized() if d.length() > 0.001 else Vector2.ZERO


## the grip angle of this ground in this weather
static func hold_of(key: StringName, wet: float, icy: bool) -> float:
	if icy or key == &"ice":
		return HOLD[&"ice"]
	return float(HOLD.get(key, 33.0)) + float(WET.get(key, -5.0)) * clampf(wet, 0.0, 1.0)


## how steep the slope is for this body: going down is harder, across easier, standing still easiest, hurrying harder
static func felt(angle_: float, along: float, speed: float) -> float:
	var a := angle_
	if speed < 0.15:
		return a - 4.0
	if absf(along) < 0.5:
		a *= 0.75
	elif along < 0.0:
		a += 4.0
	return a + 6.0 * clampf((speed - 1.2) / 2.4, 0.0, 1.0)


func update(delta: float, fx: Fx, p: Vector3, facing: Vector2, move_dir: Vector2, speed: float, stance: int,
		key := &"", wet := 0.0, icy := false, in_water := false) -> void:
	event = &""
	done = false
	_cool = maxf(0.0, _cool - delta)
	slipping = maxf(0.0, slipping - delta)
	_sense_t -= delta
	if sliding or speed > 0.05 or _sense_t <= 0.0:      # a body standing still looks again 4 times a second
		sense(fx, p)
		_sense_t = 0.25
	hold = hold_of(key, wet, icy)
	var dir := move_dir if move_dir.length() > 0.01 else facing
	var along := -dir.normalized().dot(down) if down != Vector2.ZERO and dir.length() > 0.01 else 0.0   # +1 straight up
	margin = hold - felt(angle, along, speed)
	way = &""
	if angle >= STEEP and stance == 0 and absf(along) >= 0.5 and not sliding:
		way = &"up" if along > 0.0 else &"down"
	if sliding:
		_slide(delta, fx, key, wet, icy, in_water)
		return
	if in_water or stance == 2 or angle < 14.0:
		_stand_t = 0.0
		return
	var face_up := facing.dot(-down) > 0.0 if down != Vector2.ZERO else true
	# standing (or creeping) on ground too steep for it: the feet go after a moment
	if speed < 0.3:
		_stand_t = _stand_t + delta if margin < -2.0 else 0.0
		if _stand_t > 0.5:
			_fall(face_up)
		return
	_stand_t = 0.0
	if stance != 0 or _cool > 0.0 or slipping > 0.0:
		return
	if margin < -6.0:
		_fall(along > 0.0)
	elif margin < 4.0:
		var rate := 0.15 * (4.0 - margin) / 4.0 + (0.25 if margin < 0.0 else 0.0)    # slips per second
		if randf() < rate * delta:
			if margin < -3.0:
				_fall(along > 0.0)
			else:
				event = &"slip_up" if along > 0.0 else &"slip_down"
				slipping = SLIP_TIME
				slips += 1
				_cool = 2.5


func _fall(face_up: bool) -> void:
	sliding = true
	kind = &"fwd" if face_up else &"back"
	event = &"fall_fwd" if face_up else &"fall_back"
	slide_speed = 0.6
	_slide_t = 0.0
	falls += 1


func _slide(delta: float, fx: Fx, key: StringName, wet: float, icy: bool, in_water: bool) -> void:
	_slide_t += delta
	var g: float = fx.rules.g if fx and fx.rules else WorldRules.EARTH_G
	var mu: float = MU[&"ice"] if icy or key == &"ice" else float(MU.get(key, 0.5))
	if key != &"ice" and not icy:
		mu += BRAKE * clampf((_slide_t - 0.3) / 0.5, 0.0, 1.0) - 0.08 * clampf(wet, 0.0, 1.0)
	var th := deg_to_rad(angle)
	var acc := g * (sin(th) - mu * cos(th))
	if angle < 10.0:
		acc -= 2.5                   # flat ground: he stops quickly
	slide_speed = clampf(slide_speed + acc * delta, 0.0, SLIDE_TOP)
	if in_water or _slide_t > 14.0 or (slide_speed < 0.12 and acc <= 0.15 and _slide_t > 0.9):
		sliding = false
		slide_speed = 0.0
		done = true
		_cool = 2.0


## velocity for the body: sliding down the fall line, or the short push back of a recovered slip
func velocity() -> Vector3:
	if down == Vector2.ZERO:
		return Vector3.ZERO
	var th := deg_to_rad(angle)
	var s := slide_speed if sliding else (SLIP_PUSH / SLIP_TIME * 1.6 * (slipping / SLIP_TIME) if slipping > 0.0 else 0.0)
	return Vector3(down.x * cos(th), -sin(th), down.y * cos(th)) * s


## facing a sliding body keeps: the belly slide looks up the slope, the back slide down it
func slide_facing() -> Vector2:
	return -down if kind == &"fwd" else down


## true while a slip or slide holds the body (no walking)
func holding() -> bool:
	return sliding or slipping > 0.0
