extends Node
class_name Flight
## Flying the Brask from the captain's chair, with Grigor's rules from the landing heading test:
##  - the camera never turns; the ship is shown in 32 heading steps (11.25 degrees), like the pictures
##  - directional stick: push towards a spot on screen, the nose turns that way (35 deg/s); the ship
##    only moves the way its nose points (thrust starts within 12 degrees), a little sideways drift
##  - below 30 m it lines itself up on the one landing heading (10 deg/s), the stick only slides it
##    (hover, 6 m/s), it holds at 2 m until lined up, and over the pad it drifts onto the centre
##  - standing up mid-flight: outside goes dark FIRST, THEN the ship steps round to the interior
##    heading, THEN the cutaway shows; sitting down reverses. The real heading is kept (dial).
##  - on the ground it kneels 2.6 m and lowers the stern ramp; take-off raises both first.

## tests of the bare ship (tests/pip_test.gd) park her standing on her gear with the ramp shut
static var kneel_enabled := true

signal took_off
signal touched_down
signal low_pass          # came down through 30 m

const STEPS := 32
const STEP := TAU / STEPS
const ALIGN_ALT := 30.0
const LAND_H := 0.0             # the interior picture's heading: nose along +X (up-right on screen)
const KNEEL := 2.6
const TOP_SPEED := 40.0
const HOVER_SPEED := 6.0
const TURN := deg_to_rad(35.0)
const ALIGN_TURN := deg_to_rad(10.0)
const NOSE_GATE := deg_to_rad(12.0)
const STEP_TIME := 0.055        # seconds per picture step during the stand-up turn (stepped mode)
const SWING := deg_to_rad(180.0)  # smooth mode: how fast the ship swings round to the interior view and back
## 0 = the ship turns smoothly (live 3D, default since Grigor's 2026-12-12 question); 32 / 64 = picture steps.
## Link option turn=steps (32) or turn=64 to compare.
static var steps := 0
const CLIMB_TO := 12.0

var main: Node3D
var ship: Brask
var interior: Interior

var pos := Vector2.ZERO         # world x, z
var alt := 0.0                  # metres above the ground under the gear
var h := 0.0                    # real heading (radians, 0 = +X, counter-clockwise from above)
var vel := Vector2.ZERO
var phase := "parked"           # parked | prep | air
var kneel := 1.0 if kneel_enabled else 0.0
var ramp := 1.0 if kneel_enabled else 0.0
var auto_land := false
var seated := false             # the captain is in the chair (stick + buttons fly the ship)
var stick := Vector2.ZERO       # screen stick (x right, y down)
var up := false
var down := false
var pad := Vector2.ZERO
var pad_radius := 30.0
var thrust_factor := 1.0

# view sequence
var want_inside := false
var dark := 0.0
var frame := 0
var shown_h := 0.0                 # the heading the ship is drawn at
var inside := 0.0
var _seq_t := 0.0
var _climb := 0.0
var _was_low := true
var _hf_tick := 0


func airborne() -> bool:
	return phase == "air"


func parked_ready() -> bool:
	return phase == "parked" and kneel >= 0.999 and ramp >= 0.999


func on_pad() -> bool:
	return pos.distance_to(pad) < pad_radius


func step_of(a: float) -> int:
	return posmod(roundi(a / STEP), STEPS)


func heading_deg() -> int:
	# compass: -Z is north, +X east
	return posmod(roundi(90.0 - rad_to_deg(h)), 360)


func speed() -> float:
	return vel.length()


## screen direction (x right, y down) -> ground direction (world x, z)
func screen_to_ground(s: Vector2) -> Vector2:
	var v := Vector3(s.x, 0, s.y).rotated(Vector3.UP, main.rig.yaw)
	return Vector2(v.x, v.z)


func nose(a: float) -> Vector2:
	return Vector2(cos(a), -sin(a))


# ------------------------------------------------------------------ orders from the chair
func take_off() -> String:
	if phase != "parked":
		return ""
	var f: Dictionary = ship.model.flight(ship.state(), main.env_key)
	if not f["can_hover"] and f["tw"] >= 0.0:
		return "Engines can't lift her: thrust / weight %.2f, needs 1.05." % f["tw"]
	var why: String = main.people.takeoff_block()
	if why != "":
		return why
	phase = "prep"
	auto_land = false
	ship.set_tilt_goal(1.0)
	main.close_panels()
	return ""


func land() -> void:
	if phase == "air":
		auto_land = true


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var f: Dictionary = ship.model.flight(ship.state(), main.env_key)
	var th: Dictionary = ship.state()["thrust"]
	var sum := 0.0
	for k in th:
		sum += float(th[k])
	thrust_factor = clampf(sum / 4.0, 0.25, 1.0)
	var power := 0.0
	match phase:
		"parked":
			# settle: kneel first, then the ramp comes down
			kneel = move_toward(kneel, 1.0 if kneel_enabled else 0.0, dt / 3.0)
			if kneel >= 0.999:
				ramp = move_toward(ramp, 1.0, dt / 3.5)
			elif not kneel_enabled:
				ramp = move_toward(ramp, 0.0, dt / 3.0)
		"prep":
			# ramp up first, then rise off the knees while the pods swing down and the burners light
			ramp = move_toward(ramp, 0.0, dt / 3.0)
			if ramp <= 0.001:
				kneel = move_toward(kneel, 0.0, dt / 3.0)
			power = 0.3 * ship.tilt
			if ramp <= 0.001 and kneel <= 0.001 and ship.tilt >= 0.999:
				phase = "air"
				alt = 0.0
				_climb = CLIMB_TO
				_was_low = true
				took_off.emit()
		"air":
			_fly(dt)
			power = 1.0 if alt < ALIGN_ALT else 0.55 + 0.45 * clampf(speed() / TOP_SPEED, 0.0, 1.0)
	_sequence(dt)
	_apply(dt, power, th)


func _fly(dt: float) -> void:
	var low := alt < ALIGN_ALT
	var vz := 0.0
	if _climb > 0.0 and not down and not auto_land:
		vz = 6.0
		if alt >= _climb:
			_climb = 0.0
	if up and seated:
		vz = 8.0
		auto_land = false
		_climb = 0.0
	elif (down and seated) or auto_land:
		vz = -9.0 if alt > ALIGN_ALT else -3.5
		_climb = 0.0
	var mag := minf(1.0, stick.length()) if seated else 0.0
	var dir := Vector2.ZERO
	if mag > 0.08:
		dir = screen_to_ground(stick).normalized()
	var err := angle_difference(h, LAND_H)
	if low:
		# hover: the stick slides the ship, the heading belongs to the line-up
		var k := minf(1.0, dt * 1.2)
		vel += (dir * mag * HOVER_SPEED - vel) * k
		if auto_land:
			vel *= 1.0 - minf(1.0, dt * 2.0)
		h += clampf(err, -ALIGN_TURN * dt, ALIGN_TURN * dt)
		if on_pad():
			pos += (pad - pos) * minf(1.0, dt * 0.8)
	else:
		var shown := _drawn(h)
		var n := nose(shown)
		var side := Vector2(-n.y, n.x)
		var fwd := vel.dot(n)
		var lat := vel.dot(side)
		var target := fwd if not seated else 0.0      # nobody at the stick: the pilot holds course and speed
		if mag > 0.08:
			var want := atan2(-dir.y, dir.x)
			h += clampf(angle_difference(h, want), -TURN * dt, TURN * dt)
			if absf(angle_difference(shown, want)) < NOSE_GATE:
				target = TOP_SPEED * thrust_factor * mag
			else:
				target = fwd * 0.6
		fwd += (target - fwd) * minf(1.0, dt * 0.7)
		lat *= maxf(0.0, 1.0 - 0.7 * dt)
		vel = n * fwd + side * lat
	h = wrapf(h, -PI, PI)
	pos += vel * dt
	var aligned := absf(angle_difference(h, LAND_H)) < deg_to_rad(1.0)
	alt = clampf(alt + vz * dt, 0.0 if aligned else 2.0, 400.0)
	if low != _was_low:
		_was_low = low
		ship.set_tilt_goal(1.0 if low else 0.0)
		if low:
			low_pass.emit()
	if alt <= 0.0 and aligned and vz < 0.0:
		alt = 0.0
		h = LAND_H
		vel = Vector2.ZERO
		auto_land = false
		phase = "parked"
		ship.set_tilt_goal(0.0)
		touched_down.emit()


func _drawn(a: float) -> float:
	if steps <= 0:
		return a
	var st := TAU / steps
	return roundf(a / st) * st


## turn the drawn heading toward a goal: smooth swing, or one picture step every STEP_TIME
func _swing_to(goal: float, dt: float) -> bool:
	if steps <= 0:
		var d := angle_difference(shown_h, goal)
		if absf(d) < 0.002:
			shown_h = goal
			return true
		shown_h += clampf(d, -SWING * dt, SWING * dt) * clampf(absf(d) / 0.35 + 0.25, 0.25, 1.0)
		return false
	var st := TAU / steps
	var cur := roundi(shown_h / st)
	var want := roundi(goal / st)
	if posmod(cur - want, steps) == 0:
		shown_h = want * st
		return true
	if _seq_t > STEP_TIME * 32.0 / steps:
		_seq_t = 0.0
		cur += 1 if posmod(want - cur, steps) <= steps / 2 else -1
		shown_h = cur * st
	return false


## stand-up sequence, strictly in order: 1 outside goes dark, 2 the ship swings round, 3 the interior shows
func _sequence(dt: float) -> void:
	var need := 1.0 if phase == "air" else 0.0
	_seq_t += dt
	if want_inside:
		if dark < need - 0.001:
			dark = minf(need, dark + dt / 0.6)
			_sync_frame()
			return
		if dark > need:
			dark = maxf(need, dark - dt / 0.6)
		if not _swing_to(0.0, dt):
			_sync_frame()
			return
		_sync_frame()
		inside = minf(1.0, inside + dt / 0.5)
	else:
		if inside > 0.0:
			inside = maxf(0.0, inside - dt / 0.4)
			_sync_frame()
			return
		if dark <= 0.0:
			shown_h = _drawn(h)
			_sync_frame()
			return
		if not _swing_to(_drawn(h), dt):
			_sync_frame()
			return
		dark = maxf(0.0, dark - dt / 0.6)
		_sync_frame()


## frame = the nearest of 32 headings to what is drawn (the HUD and tests read it)
func _sync_frame() -> void:
	frame = step_of(shown_h)
	if steps <= 0 and absf(angle_difference(shown_h, 0.0)) > 0.002 and frame == 0:
		frame = 1 if angle_difference(0.0, shown_h) > 0.0 else STEPS - 1


func _apply(dt: float, power: float, thrust: Dictionary) -> void:
	var g: float = main.ground_height(pos.x, pos.y)
	var ke := kneel * kneel * (3.0 - 2.0 * kneel)
	var bob := sin(main._time * 1.3) * 0.05 if phase == "air" else 0.0
	ship.position = Vector3(pos.x, g + alt - KNEEL * ke + bob, pos.y)
	ship.rotation = Vector3(0.0, shown_h, 0.0)
	var glow := {}
	for k in thrust:
		glow[k] = 7.0 * power * float(thrust[k]) * (1.0 if ship.tilt > 0.5 else 0.45)
	ship.set_glow(glow, 0.0)
	if "settled" in ship:
		ship.set("settled", phase == "parked" and (kneel >= 0.999 or (not kneel_enabled and kneel <= 0.001)) and ship.tilt <= 0.001)
	interior.update(ramp, kneel, inside, dark, g)
	# the height buffer follows the ship; in the air it grows to hold the ship and its shadow
	var hf: HeightField = main.hf
	if phase == "air" and alt > 1.0:
		var sun: Vector3 = main.sun_vector()
		var reach := (alt + 8.0) / maxf(sun.y, 0.26)
		var off := Vector2(sun.x, sun.z).normalized() * reach * sqrt(maxf(0.0, 1.0 - sun.y * sun.y))
		var ext := maxf(112.0, ceilf((off.length() + 96.0) / 16.0) * 16.0)
		hf.frame(pos - off * 0.5, minf(ext, 720.0), alt + 22.0, maxf(80.0, reach + 30.0))
	else:
		hf.frame(pos, 112.0, 39.0, 80.0)
	_hf_tick += 1
	if phase != "parked" or kneel < 0.999 or ramp < 0.999 or ship.moving:
		if not main.phone or _hf_tick % 2 == 0:
			hf.mark_dirty()
