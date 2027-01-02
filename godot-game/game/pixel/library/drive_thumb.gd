class_name DriveThumb
extends RefCounted
## One thumb drives: push where you want to go, and it works the wheel, the gas and the brake of a DriveBody. The front wheels point there
## as far as they can, so catching a slide is pushing out of it; a turn too hard for her speed slows her first; a push straight
## behind her while she stands backs her up. (The drift test page's DriveThumb, number for number.)

var back := false
var _gas := 0.0
var _far := 0.0


func let_go() -> void:
	back = false
	_gas = 0.0
	_far = 0.0


## stick = the push on the ground (world x z, 0..1 long). Gives [gas, brake, steer] for DriveBody.step
func ask(b: DriveBody, stick: Vector2, dt: float, hand := false) -> Array:
	var long := minf(1.0, stick.length())
	var v := b.fwd()
	var k := b.k
	var lock: float = k["lock"]
	if long < 0.12:
		let_go()
		return [0.0, 0.10 if b.speed() > 1.2 else 0.6, 0.0]
	var e := wrapf(atan2(-stick.y, stick.x) - b.heading, -PI, PI)
	var a := absf(e)
	var push := clampf((long - 0.12) / 0.78, 0.0, 1.0)
	var gas := 0.0
	var brake := 0.0
	var steer := 0.0
	# straight behind her while she is slow: she backs up until the thumb comes round, or for six metres; then she swings round instead
	if not back and a > 2.35 and v < 2.0 and _far < 6.0:
		back = true
	if back:
		_far += maxf(0.0, -v) * dt
	elif a < 1.75:
		_far = 0.0
	if back and (a < 1.75 or _far > 6.0):
		back = false
	if back:
		steer = -clampf(wrapf(e + PI, -PI, PI) * 1.1, -lock, lock)
		gas = -push * clampf((float(k["back"]) * push + 0.5 + v) / 2.0, 0.0, 1.0)
		if v > 1.0:
			gas = 0.0
			brake = 1.0
	else:
		steer = clampf(e, -lock, lock)
		# the wheels are not turned further than they can bite, except into a slide
		var u := maxf(absf(v), 0.1)
		var go := atan2(b.left() + b.spin * float(k["axles"][0]), u)
		var lim := (0.16 + 0.55 / (1.0 + u * u / 40.0)) * (2.0 if hand else 1.0)
		if v > 2.0:
			steer = clampf(steer, go - lim, go + lim)
		steer = clampf(steer - b.spin * float(k["ease"]), -lock, lock)
		# a harder turn than her tyres can give at this speed: off the gas, then on the brake, which also brings her tail round;
		# in a slide, only as much gas as holds it
		var sl := absf(atan2(b.left(), maxf(0.5, v)))
		var over := a * v / (float(k["turnin"]) * DriveBody.G) - 1.0
		var fast := clampf((v - 5.0) / 5.0, 0.0, 1.0)
		var hang: float = k["hang"]
		gas = push * (1.0 - 0.95 * clampf(over * 1.4, 0.0, 1.0) * fast) * (1.0 - 0.75 * smoothstep(hang, hang + 0.45, sl))
		brake = 0.7 * clampf((over - 0.45) * 0.9, 0.0, 1.0) * fast * push * (1.0 - smoothstep(0.3, 0.7, sl))
		if a > 2.3 and v > 4.0:
			gas = 0.0
			brake = 0.8 * push
	if hand and not back:
		brake = 0.0
		gas = maxf(gas, push * 0.6)
	_gas += clampf(gas - _gas, -dt * 6.0, dt * 3.2)
	return [_gas, brake, steer]
