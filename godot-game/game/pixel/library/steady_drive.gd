class_name SteadyDrive
extends RefCounted
## How the rover drives, as a part of its own: a heavy, sure-footed vehicle that goes where its wheels point and never slides (for one that
## does, take DriveBody). Speed and steering are followed along her own length, the body lags on its springs, and soft ground takes its
## share: she is slower in mud, and when she stops or creeps in it she digs in, and it takes a while to work her loose.
##
##   var steady := SteadyDrive.new()
##   steady.acc = .. ; steady.brake = ..                 what she has on good ground, set every frame (RoverKind)
##   steady.ground(delta, GoingKind.at(main, x, z), speed, throttle)
##   speed = steady.pull(speed, throttle, cruise, lift, delta)
##   speed = steady.hold(speed, delta)                   no faster than the ground lets her
##   heading += steady.turn(speed, steer, wheelbase) * delta
##   steady.ride(delta, height, pitch, roll, speed, yaw)   then steady.y, steady.pitch, steady.roll
##   steady.dig (m her wheels have sunk in), steady.stuck (0 free .. 1 fast)

const G := 9.81
const MUD_V := 6.0                   # m/s she keeps up in mud as soft as it gets
const SLOW := 2.0                    # m/s: slower than this she digs in
const WORK := 10.0                   # s of steady gas until she is loose again; rocking to and fro is quicker
const ROCK := 0.22                   # what one change of direction does for it
const CREEP := 0.3                   # m/s she makes meanwhile

var acc := 3.2
var brake := 7.0
var heavy := 1.0                     # how hard she presses on the ground for her tyres: 1 the Outrider, more sinks more
var careful := false                 # a driver who knows the ground does not stop in it

var y := 0.0                         # her body on its springs
var vy := 0.0
var pitch := 0.0
var roll := 0.0

var dig := 0.0
var stuck := 0.0
var cap := INF
var _bog := 0.0                      # 0 .. 1: how fast she sits
var _out := 0.0                      # 0 .. 1: how far she has worked herself loose
var _firm := 0.0                     # s the ground she packed still holds her
var _way := 0.0
var _mire := 0.0


## what she stands on: g = a GoingKind row
func ground(delta: float, g: Dictionary, speed: float, throttle: float) -> void:
	var v := absf(speed)
	var mud := smoothstep(0.08, 0.26, float(g["thick"])) * float(g["soft"])
	_mire = mud
	_firm = maxf(0.0, _firm - delta * (1.0 if mud > 0.2 else 4.0))
	# tyres can't pull or brake harder than the ground holds
	var hold := float(g["grip"]) * G
	acc = minf(acc, hold * 0.62)
	brake = minf(brake, hold * 0.92)
	cap = lerpf(40.0, MUD_V, smoothstep(0.0, 0.7, mud)) if mud > 0.0 else INF
	# dug in
	var asks := absf(throttle) > 0.05
	if mud > 0.45 and v < SLOW and asks and _firm <= 0.0 and not careful:
		_bog = minf(1.0, _bog + delta * 1.6 * (mud - 0.45) * heavy)          # (only where it is really soft: firmer spots let her pull away)
	elif v > 3.0 or mud < 0.2:
		_bog = maxf(0.0, _bog - delta * 1.5)
	if _bog > 0.5:
		if asks:
			_out += delta / (WORK * heavy)
			if _way != 0.0 and signf(throttle) != _way:
				_out += ROCK
			_way = signf(throttle)
		if _out >= 1.0:
			_bog = 0.0
			_out = 0.0
			_firm = 7.0
	else:
		_way = 0.0
		_out = maxf(0.0, _out - delta * 0.2)
	if v < SLOW + 0.5 and mud > 0.3 and _firm <= 0.0:
		acc = minf(acc, 1.3)                 # her wheels spin before they take hold
	stuck = (1.0 - _out) if _bog > 0.5 else 0.0
	if stuck > 0.0:
		cap = CREEP
		acc = minf(acc, 0.8)
	var deep := 0.30 * float(g["soft"]) * heavy * (0.35 + 0.65 / (1.0 + v * v * 0.1)) * (0.4 + 0.6 * smoothstep(0.1, 0.5, mud)) + 0.22 * _bog * (1.0 - 0.5 * _out)
	dig += (deep - dig) * (1.0 - exp(-delta * 2.2))


## gas and brakes. cruise >= 0 = the speed he wants ahead; lift = how hard she pulls up with the thumb off, as a share of the brakes (below 0 she coasts)
func pull(speed: float, throttle: float, cruise: float, lift: float, delta: float) -> float:
	if cruise >= 0.0 and throttle > 0.05 and speed > -0.3:
		return minf(speed + throttle * acc * delta, cruise) if speed < cruise else move_toward(speed, cruise, brake * 0.45 * delta)
	if absf(throttle) > 0.05:
		return move_toward(speed, 0.0, brake * delta) if signf(throttle) != signf(speed) and absf(speed) > 0.3 else speed + throttle * acc * delta
	return move_toward(speed, 0.0, (brake * lift if lift >= 0.0 else 1.2 + absf(speed) * 0.12) * delta)


## the land's slope along her nose takes or gives a little
func slope(speed: float, grade: float, grip: float, delta: float) -> float:
	return speed - 9.8 * clampf(grade, -0.6, 0.9) * 0.35 * delta * signf(speed) * grip


## soft ground takes the speed off her, it doesn't stop her dead
func hold(speed: float, delta: float) -> float:
	return move_toward(speed, signf(speed) * cap, (3.0 + absf(speed) * 0.5) * delta) if absf(speed) > cap else speed


## how fast her heading changes (rad/s, + left)
func turn(speed: float, steer: float, wheelbase: float) -> float:
	return speed * tan(steer) / wheelbase


## the body on its springs: it lags the land a little and leans out in turns. delta 0 = set down
func ride(delta: float, height: float, to_pitch: float, to_roll: float, speed: float, yaw: float) -> void:
	var k := 1.0 - exp(-delta * 9.0) if delta > 0.0 else 1.0
	pitch = lerpf(pitch, to_pitch, k)
	roll = lerpf(roll, to_roll + clampf(-speed * yaw * 0.012, -0.08, 0.08), k)
	vy += ((height - y) * 120.0 - vy * 16.0) * delta
	y = height if delta == 0.0 else y + vy * delta
	if absf(y - height) > 0.4:
		y = height + signf(y - height) * 0.4
