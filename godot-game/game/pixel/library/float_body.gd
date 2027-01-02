class_name FloatBody
extends RefCounted
## How anything behaves in water: the sums, and nothing else. It knows no rover, no boat and no game: give it a hull
## (HullKind), where it is, which way it points, how it moves and what the water is like, and it answers with forces. Two
## ways to use it:
##   a vehicle that adds up its own forces (tyres, engine):
##       f.look(at, heading, water)          every frame, where it stands
##       f.bob(delta)                        how high it rides and leans now: f.y, f.pitch, f.roll
##       f.push(heading, vel, spin, ...)     -> f.force (N, x z), f.torque (Nm), f.lift (N), f.wheels (share of its weight
##                                              still on them, 0..1: what its tyres can hold on with)
##   a boat with no wheels to think of:
##       f.sail(delta, throttle, helm)       does all of that and moves it: f.at, f.heading, f.vel, f.spin
## water = a Callable (x, z) -> Vector4(the surface's height, the bed's height, current x, current z); where it is dry the
## surface is at or under the bed. In the game: WaterLevel.at. x forward, z right; heading as everywhere (0 = +x, left turns +).
##
## The sums: its weight is carried by six places under it (two rows of three). Each lifts by how deep it sits in the water
## (Archimedes, for a hull that widens upwards: HullKind.form) and stands on the bed if it reaches it. So it gets lighter on
## its wheels the deeper it goes, comes off them at its draught, and then bobs, pitches and rolls by itself. The water drags
## on it by the square of how fast it goes THROUGH the water, so a current takes it along, and it goes ahead far more easily
## than sideways.

const G := 9.81
const SLOPE := 0.2                   # how much of the surface's own slope it feels
const MAX_DV := 9.0                  # m/s2: the hardest the water stops it, however fast it goes in

var hull: HullKind
var load := 0.0                      # kg aboard
var dense := 1.0                     # the water: 1 fresh, 1.03 sea, 1.2 brine (it carries more)
# where it is and how it moves (sail() moves it; otherwise whoever owns it does)
var at := Vector2.ZERO
var heading := 0.0
var vel := Vector2.ZERO              # m/s, world x z
var spin := 0.0                      # rad/s
# how it rides: the height of its lowest point, nose up +, right side up +
var y := 0.0
var vy := 0.0
var pitch := 0.0
var v_pitch := 0.0
var roll := 0.0
var v_roll := 0.0
# what the water does to it now
var wet := false                     # any of it in water at all
var level := 0.0                     # the surface's height at its middle
var deep := 0.0                      # how deep the water is there
var sunk := 0.0                      # how deep it sits in it
var flow := Vector2.ZERO             # the current
var wheels := 1.0                    # share of its weight on the ground
var force := Vector2.ZERO
var torque := 0.0
var lift := 0.0                      # N, upwards
var flood := 0.0                     # 0 dry inside .. 1 full: then it lies on the bottom
var drowned := false                 # the engine has had water
var bed := PackedFloat32Array([0, 0, 0, 0, 0, 0])      # under each place: front left, front right, middle ..., rear ...
var top := PackedFloat32Array([0, 0, 0, 0, 0, 0])      # and the water's height there
var _gulp := 0.0
var _level_was := -INF
var _t := 0.0
var _set := false


func _init(h: HullKind) -> void:
	hull = h


## where a place under it is, from its middle
func spot(i: int, h: float) -> Vector2:
	var x := hull.stand.x * (1.0 - float(i / 2))
	var z := hull.stand.y * (-1.0 if i % 2 == 0 else 1.0)
	return Vector2(cos(h) * x + sin(h) * z, -sin(h) * x + cos(h) * z)


func afloat() -> bool:
	return wet and wheels < 0.06


## it is set down here: no swing left over from where it was
func settle(height: float, p := 0.0, r := 0.0, v := 0.0) -> void:
	y = height
	pitch = p
	roll = r
	vy = v
	v_pitch = 0.0
	v_roll = 0.0
	_set = true


## what lies under it: call it before the others
func look(where: Vector2, h: float, water: Callable) -> void:
	at = where
	heading = h
	wet = false
	flow = Vector2.ZERO
	deep = 0.0
	level = -INF
	var n := 0
	for i in 6:
		var o := spot(i, h)
		var w: Vector4 = water.call(where.x + o.x, where.y + o.y)
		top[i] = w.x
		bed[i] = w.y
		if w.x - w.y > 0.02:
			wet = true
			deep += (w.x - w.y) / 6.0
			flow += Vector2(w.z, w.w) / 6.0
			n += 1
			level = w.x if n == 1 else lerpf(level, w.x, 1.0 / n)
	if level == -INF:
		level = (bed[2] + bed[3]) * 0.5
	# still water lies level, also where the land that is drawn under it does not quite: most of the slope is taken out
	for i in 6:
		if top[i] - bed[i] > 0.02:
			top[i] = maxf(lerpf(level, top[i], SLOPE), bed[i] + 0.021)
	if not _set:
		var b := 0.0
		for i in 6:
			b += bed[i] / 6.0
		settle(maxf(b, level - hull.draught) if wet else b)


## how high it rides, how it leans, whether it fills. chop = metres the water heaves (wind)
func bob(delta: float, chop := 0.03) -> void:
	if delta <= 0.0:
		return
	_t += delta
	# (the water itself may rise or fall under it, down a river: it swings against the water, not against the land)
	var rise := clampf((level - _level_was) / delta, -4.0, 4.0) if wet and _level_was != -INF else 0.0
	_level_was = level if wet else -INF
	var stands := false
	var n := maxi(1, ceili(delta * 60.0 - 0.01)) * 2
	var dt := delta / n
	var heavy := 1.0 + load / hull.mass + flood * 0.35
	var kx := pow(0.29 * hull.length, 2.0)
	var kz := pow(0.34 * hull.beam, 2.0)
	var swing := 2.0 * 0.30 * sqrt(G * hull.form / hull.draught)          # how fast a bob dies: three or four swings
	var most := maxf(hull.sill, hull.draught * 1.35)                       # no more lift than there is of it
	var up := 0.0
	for s in n:
		var ay := -G
		var ap := 0.0
		var ar := 0.0
		up = 0.0
		for i in 6:
			var x := hull.stand.x * (1.0 - float(i / 2))
			var z := hull.stand.y * (-1.0 if i % 2 == 0 else 1.0)
			var low := y + x * pitch + z * roll
			var v := vy + x * v_pitch + z * v_roll
			var a := 0.0
			var h := top[i] - low
			if top[i] - bed[i] > 0.02:
				var w := at + spot(i, heading)
				h += chop * minf(1.0, (top[i] - bed[i])) * (sin(w.x * 0.9 + w.y * 0.5 + _t * 1.9) + 0.6 * sin(w.y * 1.3 - w.x * 0.4 + _t * 2.7))
				if h > 0.0:
					var f := G / 6.0 * dense * pow(minf(h, most) / hull.draught, hull.form) * (1.0 - 0.85 * flood) / heavy
					up += f
					a += f - (v - rise) * swing / 6.0 * minf(h / hull.draught, 1.0)
			var into := bed[i] - low
			stands = stands or into > -0.04
			if into > 0.0:                                 # its springs and tyres
				var f := maxf(into * 320.0 - v * 22.0, 0.0) / 6.0
				a += f
			ay += a
			ap += a * x / kx
			ar += a * z / kz
		vy += ay * dt
		v_pitch += ap * dt
		v_roll += ar * dt
		y += vy * dt
		pitch = clampf(pitch + v_pitch * dt, -0.7, 0.7)
		roll = clampf(roll + v_roll * dt, -0.7, 0.7)
	lift = up * hull.mass * heavy
	wheels = (clampf(1.0 - up / G, 0.0, 1.0) if stands else 0.0) if wet else 1.0
	sunk = maxf(0.0, level - y) if wet else 0.0
	# water over the sill runs in, and drains again once she is out of it
	if sunk > hull.sill:
		flood = minf(1.0, flood + (sunk - hull.sill + 0.15) * hull.seep * delta)
	elif sunk < hull.sill * 0.6:
		flood = maxf(0.0, flood - delta / 40.0)
	_gulp = _gulp + delta if sunk > hull.intake else 0.0
	if _gulp > 1.2:
		drowned = true


## what the water does to it along the ground. throttle -1..1, helm -1..1 (left +), wind m/s: fills force, torque
func push(h: float, v: Vector2, w: float, throttle := 0.0, helm := 0.0, wind := Vector2.ZERO) -> void:
	force = Vector2.ZERO
	torque = 0.0
	if not wet:
		return
	var m := hull.mass + load
	var f := Vector2(cos(h), -sin(h))
	var s := Vector2(-f.y, f.x)
	var rel := v - flow                                   # how it goes through the water
	var l := rel.dot(f)
	var a := rel.dot(s)
	var under := clampf(sunk / hull.draught, 0.0, 1.4)
	var loose := 1.0 - wheels
	var k := hull.pull / (hull.top * hull.top)            # (so that it does its own top speed, no more)
	# its own power: paddling tyres, a screw, oars. Only what is off the ground and under water pushes
	var go := 0.0 if drowned or flood > 0.7 else clampf(throttle, -1.0, 1.0)
	var t := go * hull.pull * (1.0 if go > 0.0 else pow(hull.back / hull.top, 2.0)) * loose * minf(under, 1.0)
	var hold := under * lerpf(k, hull.wade, wheels)
	var al := t - clampf(l * absf(l) * hold + l * k * hull.top * 0.07 * under, -MAX_DV, MAX_DV)
	var aa := -clampf(a * absf(a) * under * k * hull.keel * 2.0 + a * 0.06 * hull.keel * under, -MAX_DV, MAX_DV)
	var air := (wind - v) * 0.0035 * hull.windage * loose
	force = (f * (al + air.dot(f)) + s * (aa + air.dot(s))) * m
	# turning: the helm bites by how fast the water runs past it; the water damps the turn; a hull wants to point where it goes
	var bite := clampf(l / hull.top, -1.0, 1.0)
	var by := lerpf(absf(bite), 1.0, hull.still * absf(go)) * (-1.0 if bite < -0.12 or absf(bite) <= 0.12 and go < 0.0 else 1.0)
	var ease := 1.7                                        # a second and a half into a turn and out of it
	var want := clampf(helm, -1.0, 1.0) * hull.turn * by * loose
	var aw := (want - w) * ease * minf(under, 1.0) * loose
	torque = aw * m * pow(0.29 * hull.length, 2.0)


## what push() found, as what it does to its speed: m/s2, and rad/s2
func pushed() -> Vector3:
	var m := hull.mass + load
	return Vector3(force.x / m, force.y / m, torque / (m * pow(0.29 * hull.length, 2.0)))


## a whole boat's frame: look, ride, push, move
func sail(delta: float, throttle: float, helm: float, water: Callable, wind := Vector2.ZERO) -> void:
	look(at, heading, water)
	bob(delta, 0.03 + wind.length() * 0.006)
	push(heading, vel, spin, throttle, helm, wind)
	var a := pushed()
	vel += Vector2(a.x, a.y) * delta
	if wheels > 0.05:                                       # aground: it drags along the bottom
		vel = vel.move_toward(Vector2.ZERO, wheels * 4.0 * delta)
		spin = move_toward(spin, 0.0, wheels * 2.0 * delta)
	spin += a.z * delta
	heading = wrapf(heading + spin * delta, -PI, PI)
	at += vel * delta
