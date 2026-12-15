class_name DockingCollar
extends RefCounted
## The docking collar (old game pDC_collar): a ring that unfolds from the hull and latches onto a station port.
## States: stowed, extending, latched, retracting. It only latches when the ship is lined up and slow enough,
## and the hatch opens only after the pressure has been equalised. Pure state: the ship and station read it.

const MAX_OFFSET := 0.8           # m sideways
const MAX_SPEED := 0.6            # m/s closing speed
const MAX_ANGLE := 8.0            # degrees off square
const EXTEND_T := 3.0
const EQUALISE_T := 4.0

var state := "stowed"
var t := 0.0
var pressure := 0.0               # 0 = no air, 1 = matched with the station
var why := ""


func try_dock(offset: float, speed: float, angle_deg: float) -> bool:
	if state != "stowed":
		why = "The collar is already out."
		return false
	if offset > MAX_OFFSET:
		why = "Not lined up: %.1f m off the port." % offset
		return false
	if speed > MAX_SPEED:
		why = "Too fast: %.1f m/s, slow below %.1f." % [speed, MAX_SPEED]
		return false
	if angle_deg > MAX_ANGLE:
		why = "Not square: %d degrees off." % int(angle_deg)
		return false
	state = "extending"
	t = 0.0
	why = "Collar out."
	return true


func release() -> bool:
	if state != "latched":
		return false
	state = "retracting"
	t = 0.0
	pressure = 0.0
	return true


func tick(dt: float) -> void:
	t += dt
	match state:
		"extending":
			if t >= EXTEND_T:
				state = "latched"
				t = 0.0
				why = "Collar latched. Equalising pressure."
		"latched":
			pressure = minf(1.0, pressure + dt / EQUALISE_T)
		"retracting":
			if t >= EXTEND_T:
				state = "stowed"
				t = 0.0


func hatch_open() -> bool:
	return state == "latched" and pressure >= 1.0


func reach() -> float:
	match state:
		"extending":
			return clampf(t / EXTEND_T, 0.0, 1.0)
		"latched":
			return 1.0
		"retracting":
			return clampf(1.0 - t / EXTEND_T, 0.0, 1.0)
	return 0.0
