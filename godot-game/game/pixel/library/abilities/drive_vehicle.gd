class_name DriveVehicle
extends Node3D
## Driving any vehicle of the kit by hand: one thumb in, and she drives, slides, digs in, leaves her tracks, throws up what she drives
## through, and runs into things. The sums are DriveBody's, the ground GoingKind's, the thumb DriveThumb's, the picture Truck's.
##
##   var d := DriveVehicle.new()
##   d.start(main, truck)                 truck = a Truck standing in the world: it is his now
##   d.step(delta, stick, hand)           every frame: stick = the push on the ground (world x z, 0..1 long), hand = the handbrake is held
##   d.stop()                             she stays where she is and is in the way there
##   d.speed, d.heading, d.position, d.stuck (0..1: how badly she is dug in), d.crashed(how hard m/s, where, on what side)
##
## Whoever lets him in and out, points the camera and shows the buttons is V3Rides.

signal crashed(dv: float, at: Vector3)

const HURT := 2.2                    # m/s into something before it leaves a dent
const CLIMB := 0.9                   # steeper than this is a wall to her

static var now: DriveVehicle         # the one he drives, null = none (V3Sound listens)

var main
var truck: Truck
var body: DriveBody
var thumb := DriveThumb.new()
var kind := ""
var ride: WaterRide                  # she in water: sinks in, floats a little, drowns (HullKind "car", "pickup", "truck")
var care = null                      # VehicleCare: what wears and breaks on her, when the game has it
var heading := 0.0
var speed := 0.0
var stuck := 0.0
var slide := 0.0                     # 0..1: how much of her tyres is sliding
# what V3Sound asks of a vehicle that is driven
var driving := true
var auto_to = null
var lever := 0.0
var seats: Array = []
var _ping_t := -1.0
var _vy := 0.0

var lights_on := false               # lamps lit whatever the hour
var _front: Node3D
var _lamps: Array = []

var _was: Array[Vector2] = []        # where each wheel's track ends
var _odo := 0.0
var _load := [Vector3.ZERO, Vector3.ZERO]      # what each side's tyres carry (x sand, y mud, z water)
var _dirty := 0.3
var _bump := 0.0
var _hit_t := 0.0
var _slow := 0.0
var _bog := 0.0
var _wet := 0.0
var _gs: Array = []                  # each wheel's ground: [where it was asked, what it is]
var _gi := 0
var _asked := 0
var _turn := 0


func start(m, t: Truck) -> void:
	main = m
	truck = t
	kind = t.id
	name = "Driving"
	body = DriveBody.new(VehicleKind.drive(kind))
	body.cargo = float(VehicleKind.of(kind).get("cargo", 0.0))
	body.place(Vector2(t.position.x, t.position.z), t.heading)
	heading = t.heading
	position = t.position
	_was.resize(body.wheels.size())
	_was.fill(Vector2.INF)
	if truck.sprite != null:
		_dirty = truck.sprite.dust
		truck.sprite.show_ghost(true)
	if not truck.driven:
		truck.start()
	care = truck.cared()
	_make_lamps()
	ride = WaterRide.new(main, self, String(VehicleKind.of(kind)["frame"]))
	_solids(false)
	now = self


func stop() -> void:
	if now == self:
		now = null
	driving = false
	if truck != null and is_instance_valid(truck):
		body.vel = Vector2.ZERO
		truck.speed = 0.0
		truck.carry(body, 0.0)
		if truck.sprite != null:
			truck.sprite.brake = 0.0
			truck.sprite.show_ghost(false)
		_solids(true)
	queue_free()


## her headlights: the same as the rover's, as far apart as she is wide
func _make_lamps() -> void:
	_front = Node3D.new()
	add_child(_front)
	var half: Vector2 = truck.body["half"]
	for side in [-1.0, 1.0]:
		var l := Lamp.headlight()
		l.reach = 38.0
		l.name = "Headlight"
		l.on = false
		_front.add_child(l)
		l.transform = Transform3D(Basis.looking_at(Vector3(1.0, -0.13, 0.08 * side).normalized(), Vector3.UP), Vector3(half.x + 0.1, 1.0 if half.x < 3.0 else 1.5, half.y * 0.75 * side))
		_lamps.append(l)


func _light_up() -> void:
	var live: bool = body.care["runs"] and not (care != null and care.faults.has("battery"))
	for l in _lamps:
		l.on = live and (lights_on or main.night > 0.45)
	var lean := truck.sprite.pitch if truck.sprite != null else 0.0
	_front.transform = Transform3D(Basis(Vector3.UP, heading) * Basis(Vector3(0, 0, 1), lean), Vector3(0, truck.sprite.bob if truck.sprite != null else 0.0, 0))
	if truck.sprite != null:
		truck.sprite.lamps = (1.0 if _lamps[0].on else 0.25 + 0.5 * main.night) if live else 0.0


func _exit_tree() -> void:
	if now == self:
		now = null


## she stands in everybody's way while nobody drives her, and never in her own
func _solids(on: bool) -> void:
	var list: Array = main.scatter.solids
	if on:
		list.append_array(Truck.solids(body.at, body.heading, kind))
		return
	for r in Truck.solids(Vector2(truck.position.x, truck.position.z), truck.heading, kind):
		for i in list.size():
			if list[i] is Rect2 and (list[i] as Rect2).is_equal_approx(r):
				list.remove_at(i)
				break


func step(delta: float, stick: Vector2, hand := false) -> void:
	if delta <= 0.0 or truck == null:
		return
	delta = minf(delta, 0.05)
	if care != null:
		body.care = care.drive()
	if ride.stalled():
		body.care = body.care.duplicate()
		body.care["runs"] = false
	var ask := thumb.ask(body, stick, delta, hand)
	var was := body.at
	body.step(delta, ask[0], ask[1], 1.0 if hand else 0.0, ask[2], _ground, _high)
	_run_into(was)
	_in_water(delta, ask)
	_vy = body._vy
	lever = ask[0]
	speed = body.fwd()
	heading = body.heading
	position = Vector3(body.at.x, main.ground.height_at(body.at.x, body.at.y), body.at.y)
	_state(delta, absf(ask[0]))
	if truck.sprite != null:
		truck.sprite.brake = move_toward(truck.sprite.brake, 1.0 if ask[1] > 0.15 and body.speed() > 0.5 or hand else 0.0, delta * 8.0)
	truck.carry(body, delta, ride)
	_light_up()
	_ground_marks(delta)
	_hit_t -= delta
	if care != null and body.speed() > 0.3:
		care.roll(body.speed() * delta, float(body.wheels[0].g.get("rough", 0.0)), clampf(absf(ask[0]) * 0.5 + body.speed() / float(body.k["top"]) * 0.5, 0.0, 1.0), delta)


## the water takes its share of her weight, holds her back and carries her along
func _in_water(delta: float, ask: Array) -> void:
	position = Vector3(body.at.x, main.ground.height_at(body.at.x, body.at.y), body.at.y)
	heading = body.heading
	ride.step(delta, body.fwd(), ask[0], clampf(ask[2] / float(body.k["lock"]), -1.0, 1.0), body.spin, [position.y, 0.0, 0.0, 0.0])
	if ride.on:
		body.vel = ride.move
		body.spin = ride.spin
		body.y = NAN
	body.on_ground = maxf(ride.grip, 0.02)


## what each wheel stands on. Asked again when the wheel has moved on, two wheels a frame at most (asking costs a fifth of a millisecond)
func _ground(x: float, z: float) -> Dictionary:
	var i := _gi
	_gi = (_gi + 1) % body.wheels.size()
	if i == 0:
		_asked = 0
		_turn = (_turn + 1) % body.wheels.size()
	var p := Vector2(x, z)
	if _gs.size() <= i:
		_gs.append([p, GoingKind.at(main, x, z)])
	elif (_asked < 2 and (i - _turn + body.wheels.size()) % body.wheels.size() < 2 and p.distance_squared_to(_gs[i][0]) > 0.06):
		_asked += 1
		_gs[i] = [p, GoingKind.at(main, x, z)]
	return _gs[i][1]


func _high(x: float, z: float) -> float:
	return main.ground.height_at(x, z)


## dug in, sliding: for whoever wants to say so, and for the noise
func _state(delta: float, asks: float) -> void:
	var deep := 0.0
	var sl := 0.0
	for w in body.wheels:
		deep = maxf(deep, w.dig)
		sl += clampf((w.skid - 1.5) / 5.0, 0.0, 1.0) if w.load > 0.0 else 0.0
	slide = move_toward(slide, sl / body.wheels.size(), delta * 5.0)
	var held := asks > 0.3 and body.speed() < 1.2 and deep > 0.45
	_slow = _slow + delta if held else maxf(0.0, _slow - delta * 2.0)
	stuck = clampf((_slow - 1.0) / 2.0, 0.0, 1.0)


# ------------------------------------------------------------------ what stands in her way
## can she not be here? (soft = a bank too steep: it stops her without hurting)
func _shut(p: Vector2, soft := false) -> bool:
	var h: float = main.ground.height_at(p.x, p.y)
	if soft:
		return (h - position.y) / maxf(0.8, p.distance_to(Vector2(position.x, position.z))) > CLIMB
	var q := Vector3(p.x, h + 0.5, p.y)
	if main.get("rover") != null and main.rover != null:
		main.rover._checking = true             # (as the rover sees it: brush gives way, trunks and rocks do not)
	var out: bool = main._solid_still(q) or main.land.traffic != null and main.land.traffic.blocks(q)
	if main.get("rover") != null and main.rover != null:
		main.rover._checking = false
		out = out or main.rover.blocks(q)
		if not out and main._parked and main._wheel_zone(q) != "":
			out = true                           # (the ramp is the rover's)
	return out


func _run_into(was: Vector2) -> void:
	if body.speed() < 0.05 and absf(body.spin) < 0.05:
		return
	var half: Vector2 = truck.body["half"]
	half -= Vector2(0.05, 0.1)
	var worst := 0.0
	var spot := Vector2.ZERO
	var soft := false
	for c: Vector2 in [Vector2(1, 0), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 0), Vector2(-1, 1), Vector2(-1, -1), Vector2(0.4, 1), Vector2(0.4, -1), Vector2(-0.4, 1), Vector2(-0.4, -1)]:
		var p := body.spot(c.x * half.x, c.y * half.y)
		var r := p - body.at
		var v := Vector2(body.vel.x + body.spin * r.y, body.vel.y - body.spin * r.x)
		if v.dot(r) <= 0.0:
			continue
		var hard := _shut(p)
		if not hard and not (c.y == 0.0 and _shut(p, true)):
			continue
		var n := _away(p, not hard, v)
		for i in 10:                             # out of it again
			if not _shut(p, not hard):
				break
			body.at += n * 0.06
			p += n * 0.06
		var dv := body.knock(p, n, 0.22 if hard else 0.0, 0.35 if hard else 0.1)
		if dv > worst:
			worst = dv
			spot = p
			soft = not hard
	if worst > 0.0 and body.at.distance_to(was) > 1.5:
		body.at = was
	if worst > HURT and not soft and _hit_t <= 0.0:
		_crash(worst, spot)


## which way is out of what stands at p: the open side of a small ring round it
func _away(p: Vector2, soft: bool, v: Vector2) -> Vector2:
	var n := Vector2.ZERO
	for i in 12:
		var d := Vector2.RIGHT.rotated(i * TAU / 12.0)
		if not _shut(p + d * 0.5, soft):
			n += d
	if n.length() < 0.5 or n.dot(v) >= 0.0:
		n = -v
	return n.normalized()


func _crash(dv: float, p: Vector2) -> void:
	_hit_t = 0.35
	var d := p - body.at
	var f := Vector2(cos(body.heading), -sin(body.heading))
	var on := Vector3(d.dot(f), float(truck.body["dent"]), d.dot(Vector2(-f.y, f.x)))      # on her: along, up, to her right
	var hard := clampf((dv - HURT) / 9.0, 0.12, 1.0)
	if truck.sprite != null:
		truck.sprite.dent(on, hard)
	if care != null:
		care.knock(dv, Vector2(on.x, on.z))
	var at := Vector3(p.x, position.y + 0.6, p.y)
	if main.play != null and main.play.sound != null and main.play.sound.life != null:
		main.play.sound.life.one("rover_bump", at, clampf(0.4 + dv / 10.0, 0.4, 1.4))
	crashed.emit(dv, at)


# ------------------------------------------------------------------ what she leaves on the ground
func _ground_marks(delta: float) -> void:
	var v := body.speed()
	var k: Color = main.ground.kinds_at(position.x, position.z)
	_bog = move_toward(_bog, float(body.wheels[-1].g.get("soft", 0.0)) if float(body.wheels[-1].g.get("thick", 0.0)) > 0.12 else 0.0, delta * 3.0)
	var wet: bool = k.g * 2.0 > 0.08
	_wet = 1.0 if wet else maxf(0.0, _wet - delta / 30.0)
	# dust settles on her, mud sticks, water washes
	if truck.sprite != null and v > 0.5:
		var g: Dictionary = (truck._spray.last[0] as Dictionary) if truck._spray != null else {}
		var to := 0.15
		if wet:
			to = 0.1
		elif _bog > 0.3:
			to = 0.95
			truck.sprite.dirt = truck.sprite.dirt.lerp(Color(0.34, 0.25, 0.18), minf(1.0, delta * 0.5))
		elif float(g.get("hard", 0.0)) < 0.5:
			to = 0.6
			if g.has("dust"):
				truck.sprite.dirt = truck.sprite.dirt.lerp(g["dust"], minf(1.0, delta * 0.06))
		if to > _dirty or wet:
			_dirty = move_toward(_dirty, to, delta * (0.25 if wet or _bog > 0.3 else 0.012))
		truck.sprite.dust = _dirty
	# what flies off the tyres: as much as they turn, also when she goes nowhere
	var turn := 0.0
	for w in body.wheels:
		if absf(w.om) * float(body.k["wr"]) > absf(turn):
			turn = w.om * float(body.k["wr"])
	var show := speed if absf(speed) > absf(turn) * 0.6 else turn * 0.6
	truck._spray.step(delta, show * 0.8, wet, _bog, _load, slide * 0.7, _wet if _wet > 0.6 and not wet else 0.0)
	var tm = main.get("trail")
	if tm == null:
		return
	if v > 0.4:
		tm.trample(body.at, float(body.k["track"]) + 0.5, 1.0)
		if tm.plants != null:
			for a in [-0.5, 0.5]:
				tm.plants.touch(body.spot(a * float(truck.body["half"].x), 0.0), body.vel, float(body.k["track"]) + 0.5, 1.1)
	# a track for every wheel: the front ones only where they do not run in the back ones' (turning, sliding)
	var apart := absf(body.steer) > 0.1 or slide > 0.15 or v < 0.5
	for i in body.wheels.size():
		var w := body.wheels[i]
		if w.load <= 0.0 or w.steers > 0.0 and not apart:
			_was[i] = Vector2.INF
			continue
		var q := body.spot(w.ax, w.ly)
		if _was[i] == Vector2.INF:
			_was[i] = q
			continue
		var gone := _was[i].distance_to(q)
		if gone < 0.16:
			continue
		if gone < 3.0:
			var s := i % 2
			if w.steers <= 0.0:
				_load[s] = _pick_up(_load[s], gone, float(w.g.get("soft", 0.0)), k, wet)
			var l: Vector3 = _load[s]
			tm.roll(_was[i], q, _odo, clampf(0.75 + w.dig * 0.4 + clampf(w.slide - 1.0, 0.0, 1.0) * 0.25, 0.0, 1.0) if not wet else 0.5, l.x, l.y, l.z)
		_was[i] = q
	_odo = fmod(_odo + v * delta, 1000.0)


## what one side's tyres carry after d metres on this ground
func _pick_up(l: Vector3, d: float, soft: float, k: Color, wet: bool) -> Vector3:
	if wet:
		return Vector3(0.0, move_toward(l.y, 0.0, d / 5.0), 1.0)
	if _bog > 0.35:
		return Vector3(0.0, move_toward(l.y, 1.0, d / 4.0), l.z * exp(-d / 6.0))
	var loose := clampf(soft * 4.0, 0.0, 1.0) * (1.0 - smoothstep(0.45, 0.8, k.b))
	return Vector3(lerpf(l.x * exp(-d * (1.0 - loose) / 13.0), 1.0, loose * (1.0 - exp(-d / 5.0))), l.y * exp(-d / 16.0), l.z * exp(-d / 12.0))
