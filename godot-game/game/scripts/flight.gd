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
## Round 18 (Grigor 2026-12-13, "bring the old flight controls"): the air is flown by FlightCore, the old HTML game's
## flight model (twin sticks, HOVER / FLIGHT button, coupled / decoupled, tilt-lift hover, throttle + pitch flight,
## ground look-ahead), heavy Brask numbers. She pitches and banks for real (live 3D, no new renders); standing up,
## Ines the pilot takes her (nose level, same heading, speed and climb), and the ship is drawn level inside.

## tests of the bare ship (tests/pip_test.gd) park her standing on her gear with the ramp shut
static var kneel_enabled := true

signal took_off
signal touched_down
signal low_pass          # came down through 30 m
signal warn(text: String)  # a ship-control order that can't be done yet (the HUD shows it)
signal said(who: String, text: String)   # the pilot (or the ship) says something (the HUD shows it as a caption)

const STEPS := 32
const STEP := TAU / STEPS
const ALIGN_ALT := 30.0
const LAND_H := 0.0             # the interior pictures' heading (layout v3 decks re-rendered at heading 0, Grigor 2026-12-14): nose along +X (up-right on screen), stern + hold toward the camera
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

## drawn this many times bigger when the view is so far out she would vanish (set by FlightRing; 1 = her real size)
var fake_scale := 1.0
var main: Node3D
var ship: Brask
var interior: Interior
var core: FlightCore
var stick_r := Vector2.ZERO     # the height stick (screen: x right, y down)
var r_held := false
const PIVOT := Vector3(0.0, 5.0, 0.0)   # she pitches and banks about her middle, not her feet
const MAX_ALT := 400.0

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
var snow_sink := 0.0            # m the landing gear has settled into snow (eases in after touchdown, out when she lifts)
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


func _ready() -> void:
	core = FlightCore.new(FlightCore.brask())
	core.ground = func(x: float, z: float) -> float: return main.ground_height(x, z)
	core.s2g = screen_to_ground


## the air state starts from what the ship is doing now (lift-off, or a test link that starts her flying)
func _core_from_ship() -> void:
	core.pos = pos
	core.y = main.ground_height(pos.x, pos.y) + alt
	core.h = h
	core.vel = vel
	core.vy = vz_v
	core.yaw_rate = 0.0
	core.mode = "hover" if hovering else "flight"
	core.thr = clampf(vel.length() / core.P.flight_top, 0.0, 1.0)
	core.ho = ""
	core.T = Vector2.ZERO
	core.lift = 1.0
	core.hold_pos = null
	core.hold_y = core.y
	core.pitch = 0.0
	core.roll = 0.0
	_core_on = true


var _core_on := false
var _was_seated := true


func _pilot_line() -> String:
	if core.dest != null:
		return "I have her. Taking her where you set."
	var c := "climbing" if core.vy > 0.8 else ("coming down" if core.vy < -0.8 else "level")
	return "I have her. Holding %03d at %d m/s, %s." % [heading_deg(), roundi(speed()), c]


func airborne() -> bool:
	return phase == "air"


func parked_ready() -> bool:
	return phase == "parked" and kneel >= 0.999 and ramp >= 0.999


func on_pad() -> bool:
	return pos.distance_to(pad) < pad_radius


## the picture step the interior (and the parked ship) is drawn at
func land_frame() -> int:
	return step_of(LAND_H)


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
	if not hover:
		auto_land = false
	if core.locked():
		_pods_next = hover            # mid hand-over: the next swing follows once this one ends
		return
	_pods_next = null
	if (core.mode == "hover") == hover:
		return
	if hover:
		core._handover(-1)
	else:
		core._handover(1)


var _pods_next: Variant = null


## the HOVER / FLIGHT button between the sticks (the old game's mode button); AUTO stays as it is
func toggle_mode() -> void:
	if phase != "air":
		warn.emit("Take off first. FLIGHT works once she is in the air.")
		return
	var why := core.toggle_mode(alt)
	if why != "":
		warn.emit(why)
		return
	auto_land = false
	pods_hover = core.ho_dir < 0


func set_coupled(on: bool) -> void:
	core.set_coupled(on)


## where the pilot flies her while the captain is up (null = hold the course); arrive_land: she lands there
var dest_land := false


func set_destination(d: Variant, arrive_land := false) -> void:
	core.dest = d
	core.arrived = false
	dest_land = arrive_land
	if d != null and not seated:
		said.emit("Ines", "Course set. Taking her there.")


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
			if seated != _was_seated:
				_was_seated = seated
				if seated:
					said.emit("Ines", "She's yours, captain.")
				else:
					said.emit("Ines", _pilot_line())
			_fly(dt)
			if phase == "air":
				_controls(dt)
			if ship.tilt > 0.5:
				power = 0.62 + 0.3 * clampf(vz_now / 8.0, -0.6, 1.0) + 0.1 * clampf(speed() / HOVER_SPEED, 0.0, 1.0)
			else:
				power = 0.45 + 0.5 * clampf(speed() / core.P.flight_top, 0.0, 1.0) + 0.1 * clampf(vz_now / 8.0, 0.0, 1.0)
	if phase != "air":
		ship.gear = move_toward(ship.gear, 0.0, dt / GEAR_TIME)
	engine_power = move_toward(engine_power, clampf(power, 0.0, 1.0), dt * (1.6 if power > engine_power else 0.9))
	squash_t += dt
	_sequence(dt)
	_apply(dt, engine_power, th)


## gear and pods follow the orders. AUTO: gear down below 30 m, up above. The pods follow the flight model: in hover
## they tip forward as she speeds up (flat by 26 m/s), the HOVER / FLIGHT hand-over swings them, and backing up
## tips them a little past straight down. A manual ENGINES order fixes them.
func _controls(dt: float) -> void:
	if auto and not auto_land:
		var low := alt < ALIGN_ALT
		gear_up = not low and alt >= GEAR_MIN
	var tilt_goal := core.pods()
	if not auto and not auto_land:
		tilt_goal = minf(tilt_goal, 1.0) if pods_hover else 0.0
	var goal := 1.0 if gear_up else 0.0
	if goal > ship.gear and alt < GEAR_MIN - 0.01:
		goal = ship.gear
	ship.gear = move_toward(ship.gear, goal, dt / GEAR_TIME)
	ship.set_tilt_goal(tilt_goal)


## the sticks for the flight model: move stick (left) and height stick (right), y up; keys and the rocker add in
func _sticks() -> Array:
	var l := Vector2(stick.x, -stick.y)
	var r := Vector2(stick_r.x, -stick_r.y)
	if up:
		r.y = 1.0
	elif down:
		r.y = -1.0
	return [l, r]


func _fly(dt: float) -> void:
	if not _core_on:
		_core_from_ship()
	var low := alt < ALIGN_ALT
	var st := _sticks()
	var l: Vector2 = st[0] if seated else Vector2.ZERO
	var r: Vector2 = st[1] if seated else Vector2.ZERO
	core.seated = seated
	core.take_pilot(not seated)
	core.L = l
	core.R = r
	core.R_held = (r_held or up or down) and seated
	core.auto_down = auto or auto_land
	# vertical orders: the first climb off the pad, LAND
	core.vy_goal = null
	var descending := false
	if _climb > 0.0 and not auto_land and r.y >= -0.05:
		if r.y > 0.05 or alt >= _climb:
			_climb = 0.0
		else:
			core.vy_goal = lerpf(1.2, 5.0, clampf(alt / 6.0, 0.0, 1.0))      # lifts gently, climbs once clear
	if auto_land:
		var w := -9.0 if alt > ALIGN_ALT else -3.5
		if alt < 3.0:
			w = maxf(w, -lerpf(0.7, 3.5, alt / 3.0))      # eases onto the pad
		core.vy_goal = w
		_climb = 0.0
		descending = true
	if seated and r.y < -0.1:
		descending = true
		_climb = 0.0
	# coming down low: she lines up on the landing heading; the stick only slides her
	var lining_up := low and descending and core.mode == "hover"
	core.heading_goal = LAND_H if lining_up else null
	core.heading_rate = ALIGN_TURN
	core.no_turn = lining_up
	core.stop = auto_land
	if auto_land and core.mode == "flight" and not core.locked():
		core._handover(-1)
	# floors: lined up to land, gear down, engines able to hold her
	var aligned := absf(angle_difference(h, LAND_H)) < deg_to_rad(1.0)
	var fl := floor_alt()
	var lo := fl
	if not aligned and low and core.mode == "hover":
		lo = maxf(lo, minf(LINE_UP_HOLD, maxf(alt, 0.0)))     # finish the turn before coming lower
	if core.vy < 0.0:
		core.vy = maxf(core.vy, -sqrt(2.0 * ACC_DOWN * maxf(alt - lo, 0.0)) - 0.3)   # brakes softly onto the floor
	var before := alt
	core.step(dt, minf(lo, maxf(alt, 0.0)), main.alt_ceiling())
	# over the pad, hands off, low: she drifts onto the centre
	if on_pad() and low and l.length() <= 0.08 and r.length() <= 0.08 and core.mode == "hover" and (descending or auto_land):
		core.pos += (pad - core.pos) * minf(1.0, dt * 0.8)
		core.hold_pos = null
	pos = core.pos
	h = core.h
	vel = core.vel
	var g: float = main.ground_height(pos.x, pos.y)
	alt = maxf(core.y - g, 0.0)
	vz_v = core.vy
	vz_now = (alt - before) / maxf(dt, 1e-4)
	yaw_rate = core.yaw_rate
	fwd_speed = core.fwd()
	hovering = core.mode == "hover" and core.ho_dir <= 0
	if _pods_next != null and not core.locked():
		var want: bool = _pods_next
		_pods_next = null
		if (core.mode == "hover") != want:
			core._handover(-1 if want else 1)
	pods_hover = core.ho_dir < 0 if core.locked() else core.mode == "hover"     # the ENGINES pill shows the flight model's mode
	if _pods_next != null:
		pods_hover = _pods_next
	if core.said != "":
		var t := core.said
		core.said = ""
		var who := "Ines" if t.begins_with("Ines: ") else "Ship"
		said.emit(who, t.trim_prefix("Ines: "))
	if core.arrived and dest_land and not auto_land:
		dest_land = false
		core.dest = null
		land()
	if r.y < 0.0 and fl > 0.0 and alt <= fl + 0.05 and not auto_land:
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
	if alt <= 0.02 and aligned and descending and core.mode == "hover":
		alt = 0.0
		core.y = g
		h = LAND_H
		core.h = h
		vel = Vector2.ZERO
		vz_v = 0.0
		yaw_rate = 0.0
		auto_land = false
		phase = "parked"
		hovering = true
		_core_on = false
		core.dest = null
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
		if not _swing_to(LAND_H, dt):      # the deck pictures are drawn at the landing heading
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
	var lf := land_frame()
	if steps <= 0 and absf(angle_difference(shown_h, LAND_H)) > 0.002 and frame == lf:
		frame = posmod(lf + (1 if angle_difference(LAND_H, shown_h) > 0.0 else -1), STEPS)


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
	# she pitches and banks for real while she flies; drawn level once the outside goes dark (the decks are flat pictures)
	var att := 0.0
	if phase == "air" and _core_on:
		att = 1.0 - maxf(dark, inside)
	var b := Basis(Vector3.UP, shown_h) * Basis(Vector3.BACK, core.pitch * att) * Basis(Vector3.RIGHT, core.roll * att)
	b = b.scaled(Vector3.ONE * fake_scale)        # the high-up stand-in size (FlightRing), 1 = real size
	# parked on snow she settles a little (feet pads into the snow, about a third of its depth), and climbs back out
	var sink_goal := 0.0
	if phase == "parked" and main.fx != null:
		sink_goal = 0.3 * main.fx.snow_depth(Vector3(pos.x, g, pos.y))
	snow_sink = move_toward(snow_sink, sink_goal, dt * (0.12 if sink_goal > snow_sink else 0.5))
	var base := Vector3(pos.x, g + alt - KNEEL * kk + bob - snow_sink, pos.y)
	ship.transform = Transform3D(b, base + Basis(Vector3.UP, shown_h) * PIVOT - b * PIVOT)
	var glow := {}
	for k in thrust:
		glow[k] = 7.0 * power * float(thrust[k]) * (1.0 if ship.tilt > 0.5 else 0.45)
	ship.set_glow(glow, 0.0)
	if "settled" in ship:
		ship.set("settled", phase == "parked" and (kneel >= 0.999 or (not kneel_enabled and kneel <= 0.001)) and ship.tilt <= 0.001)
	interior.update(ramp, kneel, inside, dark, g)
	# the height buffer stays a fixed square round the ship (the place widens it to the view). Round 17: it no
	# longer grows with altitude (small shadows slipped between its stretched steps and popped back on landing);
	# once the ship is 3 m up it leaves the buffer and casts from its own map (ship_shadow.gd)
	var hf: HeightField = main.hf
	hf.frame(pos, 112.0, 39.0, 80.0)
	_hf_tick += 1
	var in_buf: bool = main.ship_shadow == null or main.ship_shadow.in_buffer(ship)
	if in_buf and (phase != "parked" or kneel < 0.999 or ramp < 0.999 or ship.moving):
		if not main.phone or _hf_tick % 2 == 0:
			hf.mark_dirty()
