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
signal warn(text: String)  # a ship-control order that can't be done yet (the HUD shows it)

const STEPS := 32
const STEP := TAU / STEPS
const ALIGN_ALT := 30.0
const LAND_H := -PI * 0.5       # the interior pictures' heading (layout v3 decks, room camera h12): nose along +Z (down-right on screen)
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
## ship controls (round 16, Grigor: set when the gear goes up and down, swing the engines when I want)
const GEAR_TIME := 7.0          # s, end to end: bay doors open, legs fold in, doors close (and back)
const GEAR_MIN := 4.0           # m, the gear only moves above this; with the gear not down she holds here
const PODS_MIN := 8.0           # m, with the engines swung back (flight) she can't hold a hover lower than this
const HANG := 3.0               # m above the landed height where the legs hang fully stretched
## round 17 (Grigor 2026-12-13): smooth lift-off and climb, pods tilt with speed (hover -> flight -> hover),
## line-up hold at 10 m
const V_FLAT := 26.0            # m/s ahead: the pods have tipped all the way to flight
const V_HOVER := 14.0           # m/s: slowing below this, hover takes over again and the pods swing back down
const HOVER_CAP := 9.0          # m/s, top speed with the pods straight down
const REVERSE_TILT := 0.12      # backing up: the pods tip a little past straight down
const ACC_UP := 2.0             # m/s2, how quickly the climb rate builds
const ACC_DOWN := 2.4
const TURN_ACC := deg_to_rad(45.0)   # rad/s2: turns start and stop softly
const LINE_UP_HOLD := 10.0      # m: coming down not yet lined up, she holds here (or where she is, if lower)

var main: Node3D
var ship: Brask
var interior: Interior

var pos := Vector2.ZERO         # world x, z
var alt := 0.0                  # metres above the ground under the gear
var h := LAND_H                 # real heading (radians, 0 = +X, counter-clockwise from above)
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
var gear_up := false            # the order; ship.gear follows it
var pods_hover := true          # the order for the engine pods: hover (pointing down) or flight (pointing aft)
var auto := true                # AUTO: gear + pods down below 30 m, up and back above it; a manual order switches it off
var engine_power := 0.0         # 0..1, smoothed: what the burners give (glow, plumes, ground blast read it)
var vz_now := 0.0               # m/s, climb rate this frame
var squash_t := 9.0             # s since touchdown (the legs give a little)
var _floor_warned := ""
var vz_v := 0.0                 # m/s, smoothed climb rate
var yaw_rate := 0.0             # rad/s, smoothed turn
var hovering := true            # hover (pods follow speed) or flight (pods flat); AUTO switches by speed
var fwd_speed := 0.0            # m/s along the nose (tests, HUD)

# view sequence
var want_inside := false
var dark := 0.0
var frame := 0
var shown_h := LAND_H              # the heading the ship is drawn at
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


## the landing heading on the compass (the read-out shows it)
func land_deg() -> int:
	return posmod(roundi(90.0 - rad_to_deg(LAND_H)), 360)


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
	gear_up = false
	pods_hover = true
	hovering = true
	vz_v = 0.0
	yaw_rate = 0.0
	ship.set_tilt_goal(1.0)
	main.close_panels()
	return ""


func land() -> void:
	if phase == "air":
		auto_land = true
		gear_up = false
		pods_hover = true
		hovering = true


# ------------------------------------------------------------------ ship controls (the panel in the chair)
func set_gear(up_order: bool) -> void:
	auto = false
	if up_order and (phase != "air" or alt < GEAR_MIN - 0.01):
		warn.emit("Too low to raise the gear: climb above %d m." % int(GEAR_MIN))
		return
	gear_up = up_order
	if up_order:
		auto_land = false


func set_pods(hover: bool) -> void:
	auto = false
	if phase != "air":
		warn.emit("The engines swing once she is off the ground.")
		return
	if not hover and alt < PODS_MIN - 0.01:
		warn.emit("Too low to swing the engines back: climb above %d m." % int(PODS_MIN))
		return
	pods_hover = hover
	hovering = hover
	if not hover:
		auto_land = false


func set_auto(v: bool) -> void:
	auto = v


## 0 down .. 1 up, as shown
func gear_shown() -> float:
	return ship.gear if "gear" in ship else 0.0


func gear_word() -> String:
	var g := gear_shown()
	if g <= 0.001:
		return "DOWN"
	if g >= 0.999:
		return "UP"
	return "RAISING" if gear_up else "LOWERING"


func pods_word() -> String:
	var t: float = ship.tilt
	if t >= 0.999:
		return "HOVER"
	if t <= 0.001:
		return "FLIGHT"
	return "SWINGING"


## lowest height she can come down to right now (gear not down, or engines swung back)
func floor_alt() -> float:
	var f := 0.0
	if gear_up or gear_shown() > 0.001:
		f = GEAR_MIN
	if not auto and not pods_hover and absf(fwd_speed) < V_HOVER:
		f = maxf(f, PODS_MIN)          # pods swung back by hand and slow: no hover lift
	return f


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
			power = 0.25 + 0.2 * ship.tilt if ramp <= 0.001 else 0.0
			if ramp <= 0.001 and kneel <= 0.001 and ship.tilt >= 0.999:
				phase = "air"
				alt = 0.0
				_climb = CLIMB_TO
				_was_low = true
				took_off.emit()
		"air":
			_fly(dt)
			if phase == "air":
				_controls(dt)
			if ship.tilt > 0.5:
				power = 0.62 + 0.3 * clampf(vz_now / 8.0, -0.6, 1.0) + 0.1 * clampf(speed() / HOVER_SPEED, 0.0, 1.0)
			else:
				power = 0.45 + 0.5 * clampf(speed() / TOP_SPEED, 0.0, 1.0) + 0.1 * clampf(vz_now / 8.0, 0.0, 1.0)
	if phase != "air":
		ship.gear = move_toward(ship.gear, 0.0, dt / GEAR_TIME)
	engine_power = move_toward(engine_power, clampf(power, 0.0, 1.0), dt * (1.6 if power > engine_power else 0.9))
	squash_t += dt
	_sequence(dt)
	_apply(dt, engine_power, th)


## gear and pods follow the orders. AUTO: gear down below 30 m, up above; the pods follow the speed: they tip
## forward as she speeds up out of a hover until they lie flat (flight), and swing back down once she slows below
## V_HOVER. Backing up tips them a little past straight down. A manual ENGINES order fixes them.
func _controls(dt: float) -> void:
	if auto and not auto_land:
		var low := alt < ALIGN_ALT
		gear_up = not low and alt >= GEAR_MIN
	var tilt_goal := 1.0
	if auto or auto_land:
		if hovering:
			if fwd_speed >= 0.0:
				tilt_goal = 1.0 - smoothstep(2.0, V_FLAT, fwd_speed)
			else:
				tilt_goal = 1.0 + REVERSE_TILT * clampf(-fwd_speed / HOVER_SPEED, 0.0, 1.0)
			if fwd_speed >= V_FLAT - 1.0 and ship.tilt <= 0.03 and not auto_land:
				hovering = false
		else:
			tilt_goal = 0.0
			if speed() < V_HOVER or auto_land:
				hovering = true
		pods_hover = hovering
	else:
		tilt_goal = 1.0 if pods_hover else 0.0
	var goal := 1.0 if gear_up else 0.0
	if goal > ship.gear and alt < GEAR_MIN - 0.01:
		goal = ship.gear
	ship.gear = move_toward(ship.gear, goal, dt / GEAR_TIME)
	ship.set_tilt_goal(tilt_goal)


## move a speed toward a target at up to `acc` m/s2, slowing the change in the last couple of m/s (no jolt)
func _ease_to(v: float, target: float, acc: float, dt: float) -> float:
	var d := target - v
	var step := minf(acc * dt, absf(d) * minf(1.0, dt * 1.5) + 0.02 * dt)
	return v + signf(d) * minf(step, absf(d))


## turn toward a heading with a soft start and stop (rate builds at TURN_ACC, eases off near the goal)
func _turn_to(want: float, max_rate: float, dt: float) -> void:
	var err := angle_difference(h, want)
	var goal := clampf(err * 1.6, -max_rate, max_rate)
	yaw_rate = move_toward(yaw_rate, goal, TURN_ACC * dt)
	h += yaw_rate * dt


func _hold_turn(dt: float) -> void:
	yaw_rate = move_toward(yaw_rate, 0.0, TURN_ACC * dt)
	h += yaw_rate * dt


func _fly(dt: float) -> void:
	var low := alt < ALIGN_ALT
	# vertical: a target climb rate, reached smoothly (no jumps off the pad)
	var vz_t := 0.0
	var descending := false
	if _climb > 0.0 and not down and not auto_land:
		vz_t = lerpf(1.2, 5.0, clampf(alt / 6.0, 0.0, 1.0))      # lifts gently, climbs once clear
		if alt >= _climb:
			_climb = 0.0
	if up and seated:
		vz_t = 8.0
		auto_land = false
		_climb = 0.0
	elif (down and seated) or auto_land:
		vz_t = -9.0 if alt > ALIGN_ALT else -3.5
		if alt < 3.0:
			vz_t = maxf(vz_t, -lerpf(0.7, 3.5, alt / 3.0))      # eases onto the pad
		_climb = 0.0
		descending = true
	vz_v = move_toward(vz_v, vz_t, (ACC_UP if vz_t > vz_v else ACC_DOWN) * dt)
	# stick
	var mag := minf(1.0, stick.length()) if seated else 0.0
	var dir := Vector2.ZERO
	if mag > 0.08:
		dir = screen_to_ground(stick).normalized()
	var shown := _drawn(h)
	var n := nose(shown)
	var side := Vector2(-n.y, n.x)
	var fwd := vel.dot(n)
	var lat := vel.dot(side)
	var tl := clampf(ship.tilt, 0.0, 1.0)
	var cap := lerpf(HOVER_CAP, TOP_SPEED * thrust_factor, 1.0 - tl)
	var lining_up := low and descending
	var want := atan2(-dir.y, dir.x)
	if tl >= 0.5:
		# hover: the stick slides her; ahead she speeds up (and the pods tip with the speed), back she backs off
		var ahead := dir.dot(n) * mag
		var fwd_t := cap * ahead if ahead >= 0.0 else HOVER_SPEED * ahead
		var lat_t := HOVER_SPEED * dir.dot(side) * mag
		if auto_land:
			fwd_t = 0.0
			lat_t = 0.0
		# a big ship: speed builds and bleeds at a steady rate, softened near the target
		fwd = _ease_to(fwd, fwd_t, 1.6 if absf(fwd_t) > absf(fwd) else 1.9, dt)
		lat = _ease_to(lat, lat_t, 1.4, dt)
		if lining_up:
			_turn_to(LAND_H, ALIGN_TURN, dt)
		elif mag > 0.08 and dir.dot(n) > 0.3:
			_turn_to(want, TURN * mag, dt)          # pushing ahead-ish: the nose comes round to the stick
		else:
			_hold_turn(dt)
		if on_pad() and low and mag <= 0.08:
			pos += (pad - pos) * minf(1.0, dt * 0.8)
	else:
		# flight: the nose turns to the stick, thrust once it points within NOSE_GATE; the wings carry her
		# round, so her path swings after the nose (speed kept) with a little sideways drift
		var sp := vel.length()
		if sp > 0.5:
			var va := atan2(vel.y, vel.x)
			var na := atan2(n.y, n.x)
			va += clampf(angle_difference(va, na), -TURN * 0.9 * dt, TURN * 0.9 * dt)
			var nv := Vector2(cos(va), sin(va)) * sp
			fwd = nv.dot(n)
			lat = nv.dot(side)
		var target := fwd if not seated else 0.0      # nobody at the stick: the pilot holds course and speed
		if auto_land:
			target = 0.0
		if mag > 0.08:
			_turn_to(want, TURN, dt)
			if absf(angle_difference(shown, want)) < NOSE_GATE:
				target = cap * mag
			else:
				target = fwd * 0.97              # no thrust off the nose: she carries her speed round the turn
		elif lining_up:
			_turn_to(LAND_H, ALIGN_TURN, dt)
		else:
			_hold_turn(dt)
		fwd = _ease_to(fwd, target, 3.0 if target > fwd else 2.2, dt)
		lat = _ease_to(lat, 0.0, 1.5, dt)
	fwd = minf(fwd, cap + 0.5)
	vel = n * fwd + side * lat
	fwd_speed = fwd
	h = wrapf(h, -PI, PI)
	pos += vel * dt
	# floors: lined up to land, gear down, engines able to hold her
	var aligned := absf(angle_difference(h, LAND_H)) < deg_to_rad(1.0)
	var fl := floor_alt()
	var lo := fl
	if not aligned:
		lo = maxf(lo, minf(LINE_UP_HOLD, maxf(alt, 0.0)) if low else 0.0)     # finish the turn before coming lower
	if vz_v < 0.0:
		vz_v = maxf(vz_v, -sqrt(2.0 * ACC_DOWN * maxf(alt - lo, 0.0)))        # brakes softly onto the floor
	var before := alt
	alt = clampf(alt + vz_v * dt, minf(lo, maxf(alt, 0.0)), 400.0)
	vz_now = (alt - before) / maxf(dt, 1e-4)
	if vz_t < 0.0 and fl > 0.0 and alt <= fl + 0.05 and not auto_land:
		var why := "Gear is up: put it DOWN to land." if (gear_up or gear_shown() > 0.001) else "Engines are swung back: set them to HOVER to come lower."
		if why != _floor_warned:
			_floor_warned = why
			warn.emit(why)
	elif alt > fl + 1.0:
		_floor_warned = ""
	if low != _was_low:
		_was_low = low
		if low:
			low_pass.emit()
	if alt <= 0.001 and aligned and vz_t < 0.0:
		alt = 0.0
		h = LAND_H
		vel = Vector2.ZERO
		vz_v = 0.0
		yaw_rate = 0.0
		auto_land = false
		phase = "parked"
		hovering = true
		ship.set_tilt_goal(0.0)
		squash_t = 0.0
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
	# touchdown: the legs give a little and spring back (the kneel bend, 0.07 = 18 cm)
	var sq := 0.07 * sin(PI * clampf(squash_t / 0.55, 0.0, 1.0)) * exp(-squash_t * 2.0) if squash_t < 0.55 else 0.0
	var kk := ke + sq * (1.0 - ke)
	var bob := sin(main._time * 1.3) * 0.05 * clampf(alt / HANG, 0.0, 1.0) if phase == "air" else 0.0
	if "kneel" in ship:
		ship.kneel = kk
		ship.hang = alt + bob
		ship.ramp_shut = 1.0 - ramp
	ship.position = Vector3(pos.x, g + alt - KNEEL * kk + bob, pos.y)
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
