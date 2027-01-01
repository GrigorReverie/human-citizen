class_name LadderRide
extends RefCounted
## Up or down a ladder, and into or out of a seat, for anybody (the captain, the squad, people to come). Grigor 12-31: "I want
## there to be an animation of the character climbing the ladders ... climbing and getting to the top and things like that" and
## "There should be an animation of when I sit on the chair". The pictures were posed on exactly these ways, so hands and feet
## stay on the rungs: here is where the body is, which way it faces and how far through which move it is at any moment.
##
##   var r := LadderRide.new(l, true)      # l = a ladder of <ship>_inside.json, true = up
##   r.at(t) -> {p, face, mv, u}           # t = 0..r.time
##   LadderRide.show_on(cs, r.at(t))       # the picture ("" mv = on their own feet again)
##
## Any ladder works that lists x, z0 (its plane at the foot), z1 (the middle of its opening), y0, y1, and if it isn't climbed
## facing north: face [x, z]. There must be floor SIDE_IN metres to the climber's right at the top. Drawn on rungs 0.3 m apart.

const ON_T := 14.0 / 12.0            # s: ladder_on, from STEP_IN out to the first rungs
const STEP_IN := 0.35
const OFF_T := 20.0 / 12.0           # s: ladder_side, from UNDER below the floor to beside the opening
const UNDER := 0.60
const SIDE_IN := 0.62
const PLANE := 0.30                  # m: the rungs in front of the body
const CYCLE := 0.60                  # m: one hand over hand
const SPEED := 0.85                  # m/s on the rungs

const SIT_T := 16.0 / 11.0           # s: sit_down
const SIT_BACK := 0.41               # m: a seated body's feet are this far before the middle of the seat
const SEAT_PUSH := 1.6               # in front of the chair's own picture (its back stands between them and the camera)
const HIP := 0.50                    # m: the cushion the seated pictures were drawn on

var up := true
var time := 0.0
var foot := Vector3.ZERO             # the body at the foot, and where the rungs end
var top := Vector3.ZERO
var start := Vector3.ZERO            # where they stand before, and after
var end := Vector3.ZERO
var face := Vector2(0, -1)
var right := Vector2(1, 0)
var _n := 1                          # hand over hand, whole ones: both ends meet the other moves' pictures
var _tl := 0.0


func _init(l: Dictionary, upward: bool) -> void:
	up = upward
	var fa: Array = l.get("face", [0, -1])
	face = Vector2(fa[0], fa[1]).normalized()
	right = Vector2(-face.y, face.x)
	foot = Vector3(l["x"], l["y0"], l["z0"]) - _v(face) * PLANE
	top = Vector3(l["x"], l["y1"], l["z1"])
	var h := maxf(top.y - foot.y - UNDER, 0.1)
	_n = maxi(1, roundi(h / CYCLE))
	_tl = h / SPEED
	time = ON_T + _tl + OFF_T
	start = at(0.0)["p"]
	end = at(time)["p"]


static func _v(d: Vector2) -> Vector3:
	return Vector3(d.x, 0, d.y)


func at(t: float) -> Dictionary:
	t = clampf(t, 0.0, time)
	if not up:
		t = time - t
	var back := "" if up else "<"
	if t < ON_T:
		var u := t / ON_T
		return {"p": foot - _v(face) * STEP_IN * (1.0 - CaveMoves.ss(0.0, 0.45, u)), "face": face, "mv": "act:ladder:ladder_on" + back, "u": u if up else 1.0 - u}
	var turn := top - Vector3(0, UNDER, 0)          # (a leaning ladder brings them out under the opening by itself)
	t -= ON_T
	if t < _tl:
		return {"p": foot.lerp(turn, t / _tl), "face": face, "mv": "ladder:steel", "u": t / _tl}
	var v := (t - _tl) / OFF_T
	return {"p": turn + _v(right) * SIDE_IN * CaveMoves.ss(0.26, 0.88, v) + Vector3(0, UNDER * CaveMoves.ss(0.02, 0.56, v), 0),
		"face": face, "mv": "act:ladder:ladder_side" + back, "u": v if up else 1.0 - v}


## which rung they have hold of (a sound each time it changes)
func rung(t: float) -> int:
	return floori((at(t)["p"].y - foot.y) / 0.30)


## in the opening the floor's own picture covers what is under it: hardly any step forward in depth, and no pale outline of
## the legs on their way through
func show_on(cs: CaptainSprite, a: Dictionary) -> void:
	cs.facing = a["face"]
	cs.cave_move = a["mv"]
	cs.cave_t = a["u"]
	cs.cave_h = _n * CYCLE
	cs.push = 0.30
	cs.ghost_on = a["mv"] == "ladder:steel" and a["u"] < 0.7 or String(a["mv"]).contains("ladder_on")


static func done_on(cs: CaptainSprite) -> void:
	cs.cave_move = ""
	cs.push = 0.7
	cs.ghost_on = true


# ------------------------------------------------------------------ seats
## u = 0..1 through sit_down (1 = seated, breathing, a hand on the controls)
static func sit_on(cs: CaptainSprite, u: float, delta: float) -> void:
	cs.cave_move = "act:seat:sit_down" if u < 1.0 else "act:seat:seated"
	cs.cave_t = u if u < 1.0 else fposmod(cs.cave_t + delta / 2.0, 1.0)
	cs.push = SEAT_PUSH
	cs.ghost_on = false


## where the feet of someone seated there are: m = the middle of the seat, on the floor
static func seat_mark(m: Vector3, fwd: Vector2) -> Vector3:
	return m + _v(fwd) * SIT_BACK


## how much of the last small steps to the mark is done, u = 0..1 through sit_down
static func seat_step(u: float) -> float:
	return CaveMoves.ss(0.0, 0.32, u)
