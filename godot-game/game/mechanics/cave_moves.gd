class_name CaveMoves
extends RefCounted
## Ways down edges and on/off ladders for any body (captain now, NPCs later via MoveBook).
## Each move is a one-shot sprite plus a BODY CURVE: while the move plays (u = 0..1 over T seconds) the body's anchor
## travels f metres along the facing it had at the start and r metres down (negative r = up). The sprites were posed
## against the rock / ladder on exactly these curves, so his hands and feet stay put on the edge while the anchor moves.
##   hop_down    drop 0.45-1.30 m: look down, crouch, step off one foot first, land soft, rise
##   ledge_down  drop 1.30-2.25 m: crouch, turn round, hands on the lip, lower on the arms (toes on the wall), let go,
##               land bent, stand, turn back to face the way he was going
##   ladder_on   starts 0.35 m out from the climb spot (feet), steps in, hands to the rungs, first foot up; ends in the
##               "ladder" loop's first pose. Played BACKWARDS = stepping off at the bottom.
##   ladder_top  starts on the ladder with the feet 1.25 m under the lip, hands over onto the floor, knee on the lip,
##               stands 0.78 m in from the climb line. Played BACKWARDS = getting onto the ladder from the top.

const HOP_MIN := 0.45
const HOP_MAX := 1.30          ## drops above this use ledge_down
const LEDGE_MAX := 2.25        ## above this: no way down without a rope / ladder
const LD_FIX := 1.30           ## lowered on the arms until the feet are this far under the lip, the rest is a drop
const LON_IN := 0.35           ## ladder_on: metres out from the climb spot where it starts
const LT_UP := 1.25            ## ladder_top: feet this far under the lip at the start
const LT_IN := 0.78            ## ladder_top: ends this far in from the climb line

## seconds each move takes at its sprite rate (frames / fps from sprites.json)
const T := {"hop_down": 16.0 / 14.0, "ledge_down": 30.0 / 12.0, "ladder_on": 14.0 / 12.0, "ladder_top": 22.0 / 12.0}


static func ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## the move for a drop of d metres ("" = too high for a way down without gear, or too low to need one)
static func drop_move(d: float) -> String:
	if d < HOP_MIN or d > LEDGE_MAX:
		return ""
	return "hop_down" if d <= HOP_MAX else "ledge_down"


## Vector2(f forward, r down) at act time u for move mv; d = the real drop (hop / ledge), ignored for ladders
static func curve(mv: String, u: float, d := 0.0) -> Vector2:
	u = clampf(u, 0.0, 1.0)
	match mv:
		"hop_down":
			return Vector2(0.62 * ss(0.22, 0.70, u), d * ss(0.36, 0.72, u))
		"ledge_down":
			var f := 0.28 * ss(0.04, 0.12, u) + 0.42 * ss(0.36, 0.60, u)
			var fix := minf(d, LD_FIX)
			return Vector2(f, fix * ss(0.38, 0.64, u) + maxf(d - LD_FIX, 0.0) * ss(0.70, 0.80, u))
		"ladder_on":
			return Vector2(LON_IN * ss(0.0, 0.45, u), 0.0)
		"ladder_top":
			return Vector2(LT_IN * ss(0.45, 0.95, u), -LT_UP * ss(0.05, 0.80, u))
	return Vector2.ZERO


## world offset from the start point: forward = the facing at the start (xz, unit)
static func offset(mv: String, u: float, forward: Vector3, d := 0.0) -> Vector3:
	var c := curve(mv, u, d)
	var fw := Vector3(forward.x, 0.0, forward.z).normalized()
	return fw * c.x + Vector3.DOWN * c.y


## sprite frame time for a move played backwards (ladder off at the bottom / onto the ladder from the top)
static func back_u(u: float) -> float:
	return 1.0 - clampf(u, 0.0, 1.0)
