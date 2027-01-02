class_name WaterRide
extends RefCounted
## A vehicle of the game in the game's water: it sinks in as the water deepens, comes off its wheels and floats, drifts with
## the current, and drips when it is out again (01-02, Grigor: "make it more realistic"). The sums are FloatBody's, the
## numbers HullKind's, the water WaterLevel's; here they meet a vehicle that drives. Any vehicle can carry one:
##     ride = WaterRide.new(main, self, "car")
##     every frame, after its own engine, brakes and steering have had their say:
##         ride.step(delta, speed, throttle, helm, wheel_turn)     (helm left + .. -1..1, wheel_turn = rad/s its wheels ask)
##         heading += ride.spin * delta;  position += ride.move * delta;  speed = ride.ahead(heading)
##     while ride.on:  its height and lean are ride.body.y / pitch / roll, the bed under each wheel ride.body.bed[i]
##     ride.grip = what its tyres can still hold on with, 1 on dry land .. 0 afloat
##     ride.stalled() = its engine has had water (HullKind.intake)
## The pictures: paint(sprite) cuts them at the waterline (piece_body.gdshaderinc, rig_water) and darkens what is wet.

const HOLD := 9.0                    # m/s2 tyres can push or hold with at full weight
const DRY_S := 110.0                 # s until she has dripped dry

var main
var car: Node3D
var body: FloatBody
var wake: Wake
var on := false                      # some of it stands in water
var grip := 1.0
var spin := 0.0                      # rad/s
var move := Vector2.ZERO             # m/s over the ground, x z
var side := 0.0                      # m/s to its right: what it slides
var tuck := 0.0                      # 0 on its wheels .. 1 afloat: a body on arms comes down into the water and draws its wheels up
var wet_to := 0.0                    # wet up to this high over its lowest point
var wet_k := 0.0
var splashes := 0                    # how often it went in hard (sound, tests)
var slam := 0.0                      # how hard the last one was, fading
var _dense_t := 0.0
var _look := 0
var _slam_t := 0.0
var _net: WaterLevel.Net


func _init(m, c: Node3D, hull: String) -> void:
	main = m
	car = c
	body = FloatBody.new(HullKind.named(hull))
	_net = WaterLevel.Net.new(m)
	wake = Wake.new()
	c.add_child(wake)
	wake.start(m, body.hull.length, body.hull.beam)


func afloat() -> bool:
	return on and body.afloat()


func stalled() -> bool:
	return body.drowned


## too deep for a low door or a ramp to open
func deep(sill := 0.4) -> bool:
	return on and body.deep > sill


## the water's height at it
func level() -> float:
	return body.level


## its heading has changed: how fast it goes ahead now, and (side) how fast it still slides the way it was going
func ahead(h: float) -> float:
	side = move.dot(Vector2(sin(h), cos(h))) if on else 0.0
	return move.dot(Vector2(cos(h), -sin(h)))


## how far its own power and brakes reach now: call before they are used
func hold(full: float) -> float:
	return minf(full, HOLD * grip) if on else full


func _near(h: float) -> bool:
	var f := Vector3(cos(h), 0.0, -sin(h)) * (body.hull.length * 0.5 + 0.6)
	for k in [0.0, 1.0, -1.0]:
		var p: Vector3 = car.position + f * k
		if main.ground.kinds_at(p.x, p.z).g > 0.012:
			return true
	return false


## lean = [height, pitch, roll, upward speed]: how it stood on its wheels, for the moment it goes in
func step(delta: float, speed: float, throttle: float, helm: float, wheel_turn: float, lean: Array) -> void:
	var h: float = car.heading
	var f := Vector2(cos(h), -sin(h))
	var s := Vector2(-f.y, f.x)
	slam = maxf(0.0, slam - delta * 1.4)
	_slam_t -= delta
	_look = (_look + 1) % 3                                     # (dry, she looks ahead every third picture: it costs)
	if not on and (_look != 0 or not _near(h)):
		_dry(delta, h, f, speed, wheel_turn)
		return
	var at := Vector2(car.position.x, car.position.z)
	if not on:
		body.settle(lean[0], lean[1], lean[2], lean[3])
	_dense_t -= delta
	if _dense_t <= 0.0:
		_dense_t = 0.7
		body.dense = WaterLevel.dense(main, at.x, at.y)
	_net.fresh()
	body.look(at, h, _net.at)
	if not body.wet:
		on = false
		_dry(delta, h, f, speed, wheel_turn)
		return
	var first := not on
	on = true
	var vel := f * speed + s * side
	# --- the water's push, then what its tyres still hold of it
	var w := _wind()
	body.push(h, vel, spin, throttle, helm, Vector2(w.x, w.y) * w.z)
	var a := body.pushed()
	vel += Vector2(a.x, a.y) * delta
	grip = body.wheels
	side = vel.dot(s) * exp(-12.0 * grip * delta)
	var run := vel.dot(f)
	if grip > 0.12 and absf(throttle) < 0.02 and Vector2(run, side).length() < 0.25:          # standing on the bottom, it stands
		run = 0.0
		side = 0.0
	move = f * run + s * side
	spin += a.z * delta
	spin = lerpf(spin, wheel_turn, 1.0 - exp(-16.0 * smoothstep(0.0, 0.5, grip) * delta))
	var vy0 := body.vy
	body.bob(delta, 0.02 + 0.03 * w.z)
	if absf(run) > 0.5 and grip < 0.5:                          # under way her nose comes up, and she leans out of a turn
		body.v_pitch += 0.10 * (run / body.hull.top) * delta * (1.0 - grip)
		body.v_roll += 0.25 * spin * run / body.hull.top * delta
	tuck = move_toward(tuck, 1.0 if grip < (0.30 if tuck > 0.5 else 0.10) else 0.0, delta / 1.8)
	# --- in with a splash: as she meets the water fast, or drops into it
	if _slam_t <= 0.0 and (first and absf(speed) > 3.0 or body.vy < -0.55 and vy0 >= -0.55 and body.sunk > 0.2):
		_slam_t = 1.0
		splashes += 1
		slam = clampf(maxf(absf(speed) / 11.0, -body.vy * 0.8), 0.25, 1.0)
	# --- wet up to the line, and a hand above it where it laps
	wet_to = move_toward(wet_to, maxf(wet_to, body.sunk + 0.10 + 0.5 * slam), delta * 1.5)
	wet_k = minf(1.0, wet_k + delta / 1.5)
	var thru := (move - body.flow).dot(f)
	var go := absf(thru)
	wake.step(delta, Vector3(at.x, body.level, at.y), h, thru, smoothstep(0.5, 4.0, go) * clampf(body.sunk / 0.6, 0.25, 1.0),
			clampf(absf(body.vy) * 1.6 + absf(body.v_roll) * 1.5 + 0.16 * tuck + 0.5 * smoothstep(0.1, 0.8, go) * (1.0 - smoothstep(1.2, 2.6, go)), 0.0, 1.0) if body.sunk > 0.25 else 0.0, body.flow, true)
	if Vector3(at.x, 0, at.y).distance_to(Vector3(main.captain.global_position.x, 0, main.captain.global_position.z)) > 220.0:
		wake.visible = false
	else:
		wake.visible = true


func _wind() -> Vector4:
	var st = main.get("storm")
	var k := clampf(float(st.call("wind_here")), 0.0, 2.0) if st != null and st.has_method("wind_here") else 0.0
	return Vector4(3.0, 1.5, k, 0.0)


func _dry(delta: float, h: float, f: Vector2, speed: float, wheel_turn: float) -> void:
	on = false
	grip = 1.0
	side = 0.0
	spin = wheel_turn
	move = f * speed
	body.wet = false
	body.wheels = 1.0
	body.sunk = 0.0
	body.deep = 0.0
	tuck = move_toward(tuck, 0.0, delta / 1.8)
	wet_k = maxf(0.0, wet_k - delta / DRY_S)
	if wet_k <= 0.0:
		wet_to = 0.0
	wake.step(delta, car.position, h, 0.0, 0.0, 0.0, Vector2.ZERO, false)


## her pictures at the waterline
func paint(sprite) -> void:
	sprite.water = Vector4(body.level, 1.0, clampf(smoothstep(0.6, 4.0, move.length()) * 0.8 + slam * 0.6, 0.0, 1.0), 0.14) if on else Vector4.ZERO
	sprite.wet = Vector2(car.position.y + wet_to, wet_k)
