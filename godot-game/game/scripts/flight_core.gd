extends RefCounted
class_name FlightCore
## The old HTML game's flight model (live v214 to v227), brought into Godot for the Brask and the T-20
## (Grigor 2026-12-13: "that version was getting pretty fun, and it gave me a lot more options").
##
## HOVER (pods down): the sticks ask for an acceleration and the ship gets it by tilting her lift. The tilt follows with
##   a lag (heavy ship: ~0.9 s, rate-limited), air drag grows with speed squared, tilting costs lift (she can sag), and
##   the lift engines spool up and down with a lag (overshoot and settle). Top speed 60 m/s on the Brask.
##   Directional (default): push the move stick towards a spot on screen, she turns to face it and goes; pull straight
##   back from her nose (15 deg cone) and she brakes, then backs up slowly. The height stick: up/down = climb / sink
##   rate, sideways = drift across the screen. Relative: move stick up/down = ahead / back along the nose, sideways
##   turns her; height stick sideways slides her.
##   Coupled (default): let go and she settles: stops, holds the spot and the height, stops turning.
##   Decoupled: she keeps her drift, climb and spin until you push against them; a turn's bank carves her slide.
## FLIGHT (pods aft, the HOVER / FLIGHT button between the sticks): height stick up/down = throttle (it stays where
##   you leave it), sideways = slide; move stick sideways turns (she banks), up/down tips the nose (let go = level).
##   Her path follows the nose, forward thrust is much stronger than the brakes, slowing under 14 m/s hands back
##   to hover. The hand-over takes about 4 s (0.5 s settle, 2.5 s swing, 1.2 s settle) with the sticks locked.
## Ground look-ahead in both: she lifts over rising ground in hover and eases out of a dive in flight.
## Nobody at the stick (the captain stood up): the pilot takes her. Nose level, same heading, speed and climb,
## or a course to a destination when one is set. She levels off at 30 m rather than fly into the ground.
## Units: metres, seconds, radians. Heading h: 0 = +X, counter-clockwise from above; nose = (cos h, -sin h) in (x, z).
## Sticks: x right, y UP (push up = +1). Attitude: pitch + = nose up, roll + = right side down.

const G := 7.4                  # Tessaly gravity (the old game's number)
const VDRAG := 0.3              # 1/s, vertical air drag
const GROUND_EFFECT := 0.10     # extra lift at touchdown height, gone by 8 m
const V_HOVER := 14.0           # m/s: slowing below this in flight, hover takes over again
const CONE := deg_to_rad(15.0)  # brake cone half-angle behind the nose
const PRE := 0.5                # hand-over phases, seconds
const SWING := 2.5
const POST := 1.2
const PILOT_FLOOR := 30.0       # m: the pilot levels off rather than come lower than this

## per-ship numbers (the old Brask v214 heavy feel; the old Mule feel for the light ships)
class Profile:
	var name := "Brask"
	var hover_top := 60.0
	var hover_acc := 5.95       # m/s2 (old freeAccel 7 x HS.acc .85)
	var tilt_lag := 0.9         # s
	var tilt_rate := 0.8        # x hover_acc per second
	var drag_k := 0.35          # drag at 60 m/s = drag_k x hover_acc
	var turn := 0.27            # rad/s, directional hover turn
	var rel_turn := 0.19        # rad/s, relative hover turn
	var yaw_damp := 0.6         # 1/s, how quickly the turn rate follows (heavy = slow)
	var climb_up := 6.0
	var climb_down := 4.0
	var spool := 1.0            # s, lift engines answer
	var min_lift := 0.0         # g; below 0 the lift engines can also push her down (V3 phone: -0.8)
	var v_gain := 1.6           # 1/s, how hard she chases the wanted climb rate (V3 phone: 3.5)
	var max_lift := 1.6         # g
	var lean := 0.27            # rad of nose-down at full hover push
	var min_flight_alt := 30.0
	var flight_top := 140.0
	var reverse := 16.0
	var flight_acc := 7.2
	var turn_lo := 0.56         # rad/s flight turn at low speed
	var turn_hi := 0.44         # at top speed
	var flight_yaw_damp := 4.8
	var pitch_max := 0.785      # rad (45 deg in flight mode, Grigor 2026-12-17; was 20)
	var pitch_rate := 1.1       # rad/s (a little quicker so 45 deg is reached in under a second)
	var brake := 1.3            # x flight_acc
	var invert := true          # push up = nose down (Grigor's v214 pick for the Brask)
	var slide := 12.0           # m/s sideways in flight
	var thr_rate := 0.7         # throttle per second at full push
	var max_ay := 8.4
	var bank := 0.35            # rad, most bank in a flight turn
	var cruise := 0.55          # throttle the pilot flies to a destination at


static func brask() -> Profile:
	return Profile.new()


static func light(n: String) -> Profile:
	var p := Profile.new()
	p.name = n
	p.hover_top = 40.0
	p.hover_acc = 9.0
	p.tilt_lag = 0.35
	p.tilt_rate = 2.2
	p.turn = 0.9
	p.rel_turn = 0.8
	p.yaw_damp = 3.0
	p.climb_up = 9.0
	p.climb_down = 6.0
	p.spool = 0.4
	p.max_lift = 2.0
	p.lean = 0.3
	p.min_flight_alt = 15.0
	p.flight_top = 120.0
	p.reverse = 20.0
	p.flight_acc = 10.0
	p.turn_lo = 0.72
	p.turn_hi = 0.6
	p.flight_yaw_damp = 7.0
	p.pitch_rate = 1.4
	p.brake = 1.8
	p.invert = false            # the old Mule: push down = nose down
	p.slide = 16.0
	p.thr_rate = 1.0
	p.max_ay = 12.0
	p.bank = 0.4
	return p


var P: Profile
var ground: Callable            # (x, z) -> ground height
var s2g: Callable               # screen direction (x right, y down) -> ground direction (x, z)

# --- state
var pos := Vector2.ZERO
var y := 0.0                    # height of the ship's base (gear contact) above sea level
var vel := Vector2.ZERO
var vy := 0.0
var speed_k := 1.0              # ground speed factor (altitude: the higher, the faster over the ground; planet_main sets it)
var h := 0.0
var yaw_rate := 0.0
var mode := "hover"             # hover | flight
var ho := ""                    # hand-over phase: "" | pre | swing | post
var ho_t := 0.0
var ho_dir := 0                 # +1 to flight, -1 to hover
var _ho_tilt := 1.0
var T := Vector2.ZERO           # the lift tilt's push, m/s2
var lift := 1.0                 # lift engines, in g
var cv := 1.0
var lc := 1.0
var coupled := true
var directional := true
var _dir_hover := true          # his hover stick pick, back when FLIGHT hands over to HOVER
## hover top speed scale: the game sets it from her legs (Grigor NOTE 12-30 r1798609847216: in hover, gear up she
## can go much faster; gear down she stays careful). 1.0 = the profile's hover_top.
var hover_scale := 1.0


func htop() -> float:
	return P.hover_top * hover_scale
var hold_y := NAN
var v_rate := 0.0
var _r_last := 0.0
var _r_was := false
var hold_pos: Variant = null
var thr := 0.0
var pitch_cmd := 0.0
var pitch_f := 0.0
var pitch := 0.0                # shown attitude
var roll := 0.0
var brake_cone := false
var pilot := false
var pilot_vy := 0.0
var pilot_h := 0.0
var dest: Variant = null        # Vector2: where the pilot takes her
var dest_up := 0.0              # m: how high over it she keeps for now (a long way off the pilot climbs into the thin fast air)
var arrived := false
var dest_hover := 40.0          # m over the ground at dest where she holds (Ines on a trip: 300, Grigor 12-31)
var said := ""                  # the last line the core wants said (ground ahead etc.); the owner reads and clears it

# --- inputs (owner sets every frame)
var L := Vector2.ZERO           # move stick (shaped)
var R := Vector2.ZERO           # height stick (shaped)
var R_held := false
var seated := true
## owner overrides
var vy_goal: Variant = null     # float: a climb rate the owner wants (take-off, landing)
var heading_goal: Variant = null  # float: the owner turns her (line-up)
var heading_rate := 0.17
var no_turn := false            # the stick only slides her (low, coming down)
var stop := false               # brake to a stop (landing)
var auto_down := true           # slowing under V_HOVER in flight hands back to hover (off: the pods stay aft)
var _armed := false             # flight has been faster than V_HOVER + 6 (so a slow start doesn't hand straight back)


func _init(p: Profile = null) -> void:
	P = p if p else Profile.new()


func nose() -> Vector2:
	return Vector2(cos(h), -sin(h))


func side() -> Vector2:
	var n := nose()
	return Vector2(-n.y, n.x)


func fwd() -> float:
	return vel.dot(nose())


func speed() -> float:
	return vel.length()


## what the ground really slides by (speed x the altitude factor): the readouts and the camera use this
func ground_speed() -> float:
	return vel.length() * speed_k


func locked() -> bool:
	return ho != ""


static func damp(x: float, t: float, k: float, dt: float) -> float:
	return x + (t - x) * (1.0 - exp(-k * dt))


## pods: 1 straight down (hover), 0 aft (flight); hover tips them forward with speed
func pods() -> float:
	var f := fwd()
	var hov := 1.0 - smoothstep(2.0, 26.0, maxf(f, 0.0))
	if f < 0.0:
		hov = 1.0 + 0.12 * clampf(-f / 6.0, 0.0, 1.0)
	match ho:
		"pre":
			return hov if ho_dir > 0 else 0.0
		"swing":
			return lerpf(_ho_tilt, 0.0 if ho_dir > 0 else hov, smoothstep(0.0, 1.0, ho_t / SWING))
		"post":
			return 0.0 if ho_dir > 0 else hov
	return hov if mode == "hover" else 0.0


## the HOVER / FLIGHT button
func toggle_mode(alt: float) -> String:
	if locked():
		return ""
	if mode == "hover":
		if alt < P.min_flight_alt - 0.5:
			return "Climb above %d m first, then FLIGHT." % int(P.min_flight_alt)
		_handover(1)
	else:
		_handover(-1)
	return ""


func _handover(d: int) -> void:
	ho = "pre"
	ho_t = 0.0
	ho_dir = d
	_ho_tilt = pods()
	hold_y = y
	pitch_cmd = 0.0


func set_coupled(on: bool) -> void:
	coupled = on
	# Decoupled = velocity height (keeps the climb), Coupled = hold height (old v174)
	if on:
		hold_y = y if absf(vy) < 0.5 else NAN
		v_rate = 0.0
	else:
		v_rate = clampf(vy, -P.climb_down, P.climb_up)
		hold_y = NAN


func take_pilot(on: bool) -> void:
	if on == pilot:
		return
	pilot = on
	if on:
		pilot_vy = vy
		pilot_h = h
		pitch_cmd = 0.0
		if mode == "hover":
			hold_pos = null
	else:
		hold_y = y if absf(vy) < 0.5 else NAN
		v_rate = vy if not coupled else 0.0


## one frame. alt_floor: lowest height above the ground she may come to (the owner's gear / engine rules)
func step(dt: float, alt_floor := 0.0, max_alt := 400.0) -> void:
	var g_here: float = ground.call(pos.x, pos.y)
	var alt := y - g_here
	if ho != "":
		_step_handover(dt)
	var drive := seated and not pilot and not locked()
	var Lm := L if drive else Vector2.ZERO
	var Rm := R if drive else Vector2.ZERO
	if mode == "hover":
		_hover(dt, Lm, Rm, alt, g_here)
	else:
		_flight(dt, Lm, Rm, alt)
	if heading_goal != null:
		var err := angle_difference(h, float(heading_goal))
		var goal := clampf(err * 1.6, -heading_rate, heading_rate)
		yaw_rate = move_toward(yaw_rate, goal, deg_to_rad(45.0) * dt)
	h = wrapf(h + yaw_rate * dt, -PI, PI)
	pos += vel * dt * speed_k
	y += vy * dt
	# floors and ceiling (above the ground under her now)
	var g2: float = ground.call(pos.x, pos.y)
	var lo := g2 + alt_floor
	if y < lo:
		y = lo
		vy = maxf(vy, 0.0)
	if y > g2 + max_alt:
		y = g2 + max_alt
		vy = minf(vy, 0.0)
		v_rate = minf(v_rate, 0.0)
	# flight slowed to a hover speed: hover takes over (round 17 rule)
	if mode == "flight" and speed() >= V_HOVER + 6.0:
		_armed = true
	if mode == "flight" and ho == "" and _armed and speed() < V_HOVER and not pilot and auto_down:
		_armed = false
		_handover(-1)


func _step_handover(dt: float) -> void:
	ho_t += dt
	if ho == "pre" and ho_t >= PRE:
		ho = "swing"
		ho_t = 0.0
		_ho_tilt = pods()
	elif ho == "swing" and ho_t >= SWING:
		ho = "post"
		ho_t = 0.0
		if ho_dir > 0:
			mode = "flight"
			_dir_hover = directional
			directional = false                  # FLIGHT flies on her own sticks (left turns and pitches, right = throttle)
			thr = clampf(speed() / P.flight_top, 0.25, 1.0)     # slow: a quarter throttle, so she gets going
			_armed = speed() >= V_HOVER + 6.0
			pitch_cmd = 0.0
			pitch_f = 0.0
			said = "Flight. The height stick is the throttle now."
		else:
			mode = "hover"
			coupled = true
			directional = _dir_hover
			hold_pos = null
			hold_y = y
			T = Vector2.ZERO
			said = "Hover. She brakes and holds this spot."
	elif ho == "post" and ho_t >= POST:
		ho = ""
		ho_dir = 0


# ------------------------------------------------------------------ hover
func _dec_acc(target: Vector2) -> Vector2:
	if coupled:
		return (target - vel) * 0.65
	var k := P.hover_acc / htop()
	var a := target * k
	var v := vel.length()
	if v > htop():
		var u := a.dot(vel) / (v * v)
		if u > 0.0:
			a -= vel * u
	return a


func _hover(dt: float, Lm: Vector2, Rm: Vector2, alt: float, g_here: float) -> void:
	var A := P.hover_acc
	var n := nose()
	var sd := side()
	var want_yaw := 0.0
	var a := Vector2.ZERO
	var driving := Lm.length() > 0.04 or absf(Rm.x) > 0.04
	brake_cone = false
	var coast := locked()
	if stop or coast:
		driving = false
	if coast:
		a = Vector2.ZERO                                  # the hand-over: she coasts, sticks locked
	elif pilot and not stop:
		if dest != null:
			a = _pilot_hover_to(dest, alt)
			var d: Vector2 = dest - pos
			if d.length() > 30.0:
				want_yaw = clampf(angle_difference(h, atan2(-d.y, d.x)) * 0.75, -P.turn, P.turn)
		else:
			want_yaw = clampf(angle_difference(h, pilot_h) * 1.2, -P.turn, P.turn)   # holds the heading she had
	elif driving:
		hold_pos = null
		var drift := Vector2.ZERO
		if directional:
			if absf(Rm.x) > 0.01:
				var gd: Vector2 = s2g.call(Vector2(signf(Rm.x), 0.0))
				drift = gd.normalized() * htop() * absf(Rm.x)
			var mg := minf(1.0, Lm.length())
			if mg > 0.001:
				var w: Vector2 = (s2g.call(Vector2(Lm.x, -Lm.y)) as Vector2).normalized()
				var yt := atan2(-w.y, w.x)
				var da := angle_difference(h, yt)
				brake_cone = mg > 0.2 and absf(da) > PI - CONE
				if mg > 0.2 and not brake_cone and not no_turn:
					want_yaw = clampf(da * 0.75, -P.turn, P.turn)
				if no_turn:
					a = _dec_acc(w * mg * 6.0 + drift)       # low, lining up: small slides only
				elif brake_cone:
					var vf := vel.dot(n)
					if vf > 0.6 and vel.length() > 0.01:
						a = -vel.normalized() * A * mg
						if drift != Vector2.ZERO:
							a += _dec_acc(drift)
					else:
						a = _dec_acc(n * -mg * minf(htop() * 0.33, 8.5) + drift)
				else:
					var spd := mg * htop() * (0.3 + 0.7 * maxf(0.0, cos(da)))
					a = _dec_acc(w * spd + drift)
			else:
				a = _dec_acc(drift)
		else:
			var ahead := Lm.y * (htop() if Lm.y > 0.0 else minf(htop() * 0.33, 8.5))
			a = _dec_acc(n * ahead + sd * Rm.x * htop() * 0.5)
			if not no_turn:
				want_yaw = -Lm.x * P.rel_turn
		if a.length() > A:
			a = a.normalized() * A
	elif not coupled and not stop:
		a = Vector2.ZERO                                  # decoupled: she keeps drifting
	else:
		if hold_pos == null and vel.length() > 0.6:
			a = -vel * 0.65
			if a.length() > A * 0.85:
				a = a.normalized() * A * 0.85
		else:
			if hold_pos == null:
				hold_pos = pos
			var d: Vector2 = hold_pos - pos
			var tv := d * 0.55
			if tv.length() > 11.0:
				tv = tv.normalized() * 11.0
			a = (tv - vel) * 1.6
			if a.length() > 3.6:
				a = a.normalized() * 3.6
	# the lift tilts to push her: lag, rate limit, drag, lift budget (HOVERFM)
	var v := vel.length()
	var kd := P.drag_k * A / 3600.0
	var drag := -vel * v * kd
	var c := a
	if driving or coupled or pilot or coast:
		c -= drag
	if c.length() > A:
		c = c.normalized() * A
	var k := 1.0 - exp(-dt / P.tilt_lag)
	var e := (c - T) * k
	var mx := A * P.tilt_rate * dt
	if e.length() > mx:
		e = e.normalized() * mx
	T += e
	cv = cos(minf(0.6, T.length() / A * 0.5))
	lc = 1.0 / cos(minf(0.6, c.length() / A * 0.5))
	vel += (T + drag) * dt
	if not coupled and not pilot and not driving and not coast:
		_carve(dt)
	_guard(dt, A)
	# turning
	if heading_goal == null:
		yaw_rate = damp(yaw_rate, want_yaw, P.yaw_damp if not pilot else 2.5, dt)
	# vertical: a climb rate wanted, the lift engines spool towards it
	var vy_w := _hover_vy(Rm, alt)
	var need := _need()
	if not is_nan(need) and y < need:
		vy_w = maxf(vy_w, minf(8.0, (need - y) * 0.9))
	if vy_goal != null:
		vy_w = float(vy_goal)
	var ay_w := (vy_w - vy) * P.v_gain
	var lever := clampf((G + ay_w + VDRAG * vy) / G, P.min_lift, P.max_lift)
	lift += (minf(P.max_lift, lever * lc) - lift) * (1.0 - exp(-dt / P.spool))
	var ge := 1.0 + GROUND_EFFECT * (1.0 - smoothstep(0.0, 8.0, maxf(alt, 0.0)))
	vy += (lift * G * cv * ge - G - VDRAG * vy) * dt
	# what you see is what pushes her
	var tf := T.dot(n) / A
	var tr := T.dot(sd) / A
	pitch = damp(pitch, clampf(-tf * P.lean, -0.28, 0.28), 1.1, dt)
	var r_goal := clampf(tr * 0.14 - yaw_rate * 1.8, -0.52, 0.52) if not coupled else clampf(tr * 0.27 - yaw_rate * 0.6, -0.3, 0.3)
	roll = damp(roll, r_goal, 0.55, dt)


func _hover_vy(Rm: Vector2, alt: float) -> float:
	if locked():
		if is_nan(hold_y):
			hold_y = y
		return clampf((hold_y - y) * 0.6, -6.0, 6.0)
	if pilot:
		return _pilot_vy(alt)
	var ry := Rm.y
	# a sideways push on the height stick leaves the height alone
	if absf(Rm.x) > 0.3 and absf(Rm.x) > absf(ry) * 1.5:
		ry = 0.0
	var rate := ry * P.climb_up if ry > 0.0 else ry * P.climb_down
	if not coupled:
		# Velocity: push sets the rate, let go keeps it, a tap (let go near the centre) stops it
		if R_held:
			_r_was = true
			_r_last = Rm.length()
			if ry != 0.0:
				v_rate = rate
		elif _r_was:
			_r_was = false
			if _r_last < 0.2:
				v_rate = 0.0
		return v_rate
	# Hold: push = rate, let go = she holds the height where she stops
	if ry != 0.0:
		hold_y = NAN
		return rate
	if is_nan(hold_y):
		hold_y = y + vy * absf(vy) / 4.0
	return clampf((hold_y - y) * 0.6, -4.0, 6.0)


func _pilot_vy(alt: float) -> float:
	var w := pilot_vy
	if w < 0.0 and alt < PILOT_FLOOR + 2.0:
		w = clampf((PILOT_FLOOR - alt) * 0.4, w, 2.0)
		if pilot_vy < 0.0 and alt <= PILOT_FLOOR + 0.5:
			pilot_vy = 0.0
			hold_y = y
			said = "Ines: Levelling off at %d metres." % int(PILOT_FLOOR)
	if dest != null:
		var q := 1.0 if mode != "flight" else clampf(speed() / 14.0, 1.0, 10.0)      # with wings she climbs far quicker
		if dest_up <= 0.0 and alt < 400.0:
			q = 1.0
		w = clampf((float(_dest_alt()) - y) * 0.3, -P.climb_down * q, P.climb_up * q)
	return w


func _dest_alt() -> float:
	var d: Vector2 = dest
	return float(ground.call(d.x, d.y)) + dest_hover + dest_up


func _pilot_hover_to(d: Vector2, alt: float) -> Vector2:
	var to := d - pos
	var dist := to.length()
	var sp := minf(htop() * 0.7, sqrt(2.0 * P.hover_acc * 0.45 * maxf(0.0, dist - 2.0)))
	var tv := to.normalized() * sp if dist > 0.5 else Vector2.ZERO
	var a := (tv - vel) * 1.2
	if a.length() > P.hover_acc:
		a = a.normalized() * P.hover_acc
	if dist < 4.0 and vel.length() < 1.2 and absf(y - _dest_alt()) < 4.0:
		if not arrived:
			arrived = true
			said = "Ines: We're here, holding over it." if dest_hover < 100.0 else "Ines: We're here. Holding at %d metres. Say when and I'll set her down." % int(round(dest_hover / 10.0) * 10.0)
	return a


## decoupled: the turn's bank swings her slide towards the nose (or the tail when clearly backing), speed kept
func _carve(dt: float) -> void:
	var sp := vel.length()
	if sp < 0.5:
		return
	var b := minf(0.52, absf(yaw_rate) * 1.8)
	if b < 0.02:
		return
	var n := nose()
	if n.dot(vel) < -0.17 * sp:
		n = -n
	var a := atan2(vel.y, vel.x)
	var d := angle_difference(a, atan2(n.y, n.x))
	var w := minf(1.2, 2.0 * G * tan(b) / maxf(sp, 3.0))
	var na := a + clampf(d, -w * dt, w * dt)
	vel = Vector2(cos(na), sin(na)) * sp


## the ground ahead (0.5 to 4 s) sets how high she must be at hover speeds
func _need() -> float:
	var sp := vel.length()
	if sp < 8.0:
		return NAN
	var gm := -INF
	for t in [0.5, 1.0, 1.6, 2.3, 3.0, 4.0]:
		gm = maxf(gm, float(ground.call(pos.x + vel.x * t * speed_k, pos.y + vel.y * t * speed_k)))
	return gm + 4.0 + sp * 0.12


## ground ahead rising faster than she can climb: she eases off (no flying into hillsides at 60)
func _guard(dt: float, A: float) -> void:
	var nd := _need()
	if is_nan(nd):
		return
	var gap := nd - y
	if gap < 8.0:
		return
	var sp := vel.length()
	var lo := maxf(10.0, 60.0 - gap * 1.5)
	if sp <= lo:
		return
	var d := minf(sp - lo, A * 1.4 * dt) / sp
	vel *= 1.0 - d


# ------------------------------------------------------------------ flight
func _flight(dt: float, Lm: Vector2, Rm: Vector2, alt: float) -> void:
	var n := nose()
	var sd := side()
	if not locked():
		if pilot:
			pitch_cmd = 0.0
			if dest != null:
				var d: Vector2 = dest - pos
				var dist := d.length()
				# brake into a hover once inside the stopping distance
				var stop_d := speed() * speed() / (2.0 * P.flight_acc * P.brake) + 120.0
				thr = move_toward(thr, (0.95 if dest_up > 200.0 else P.cruise) if dist > stop_d else 0.0, dt * 0.5)
		else:
			thr = clampf(thr + Rm.y * P.thr_rate * dt, -0.3, 1.0)
			var l := 0.0 if absf(Lm.y) < 0.15 else Lm.y
			var pm := P.pitch_max
			pitch_cmd = clampf((-l if StickFeel.invert_for(P.name, P.invert) else l) * pm, -pm, pm)
	pitch_f += clampf(pitch_cmd - pitch_f, -P.pitch_rate * dt, P.pitch_rate * dt)
	var hs := vel.length()
	var f := vel.dot(n)
	# FLIGHTRESP: she goes where the nose points
	if hs > 4.0 and f > 2.0:
		var d := angle_difference(atan2(vel.y, vel.x), atan2(n.y, n.x))
		var mr := absf(yaw_rate) * 0.85 + 0.3
		var r := clampf(d, -mr * dt, mr * dt)
		vel = vel.rotated(r)
		f = vel.dot(n)
	var vt := thr * P.flight_top if thr >= 0.0 else thr / 0.3 * P.reverse
	var lat := vel.dot(sd)
	var AC := P.flight_acc * maxf(1.0, maxf(P.flight_top / 250.0, hs / 90.0))
	var aF := (vt * cos(pitch_f) - f) * 1.3
	aF = minf(aF, AC * 1.5) if aF > 0.0 else maxf(aF, -AC * (P.brake + 0.3))
	var aL := clampf((Rm.x * P.slide - lat) * 1.3, -AC * 0.8, AC * 0.8)
	vel += (n * aF + sd * aL) * dt
	# vertical: the nose sets the climb; the ground ahead lifts her out of a dive
	var a_s := sqrt(hs * hs + vy * vy)
	var vy_w := minf(vt, 900.0) * sin(pitch_f) * smoothstep(2.0, 14.0, a_s)
	if pilot:
		vy_w = _pilot_vy(alt)
	var fl := -INF
	for t in [1.5, 3.0, 4.5, 6.0]:
		fl = maxf(fl, float(ground.call(pos.x + vel.x * t, pos.y + vel.y * t)))
	var need := (fl + 28.0 - y) / 2.5
	if need > vy_w:
		vy_w = minf(need, P.max_ay * 3.0)
		if need > 4.0 and said == "":
			said = "Ground ahead. She eases out of the dive."
	if vy_goal != null:
		vy_w = float(vy_goal)
	vy += clampf((vy_w - vy) * 1.6, -P.max_ay, P.max_ay) * dt
	lift = 1.0
	T = Vector2.ZERO
	# turning: she banks into it
	var want := 0.0
	if not locked() and not pilot:
		var tr := lerpf(P.turn_lo, P.turn_hi, smoothstep(60.0, P.flight_top, absf(f)))
		want = -Lm.x * tr * (0.35 + 0.65 * smoothstep(0.0, 25.0, absf(f)))
	elif pilot and dest != null:
		var d: Vector2 = dest - pos
		want = clampf(angle_difference(h, atan2(-d.y, d.x)) * 0.8, -P.turn_hi, P.turn_hi)
	elif pilot:
		want = clampf(angle_difference(h, pilot_h) * 1.2, -P.turn_hi, P.turn_hi)
	if heading_goal == null:
		yaw_rate = damp(yaw_rate, want, P.flight_yaw_damp, dt)
	# shown attitude: the nose along her real path (level when the pilot flies: the pods carry the climb)
	var path := atan2(vy, maxf(absf(f), 10.0))
	var p_goal := 0.0 if pilot else clampf(path, -P.pitch_max, P.pitch_max) - aF * 0.006
	pitch = damp(pitch, p_goal, 2.2, dt)
	roll = damp(roll, clampf(aL * 0.02 - yaw_rate * 0.6, -P.bank, P.bank), 1.4, dt)
	cv = 1.0
	lc = 1.0
