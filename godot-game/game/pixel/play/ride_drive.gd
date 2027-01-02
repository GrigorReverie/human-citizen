class_name RideDrive
extends RefCounted
## How a truck or pickup he has taken rolls: V3Rides calls place() and step(), then reads at, heading, speed and steer back.
## Made to be replaced: the shared driving part (DriveBody, drift and grip by ground, all vehicles) has the same few names.
## Push the stick the way she should go on the screen and she turns toward it; push behind her and she backs round until her
## nose can come about, as anybody turns a truck in a street.

const KINDS := {
	"pickup": {"acc": 3.2, "brake": 8.5, "top": 19.0, "back": 5.0, "lock": 0.58, "turn": 1.9, "wade": 0.7},
	"truck": {"acc": 1.7, "brake": 6.0, "top": 14.5, "back": 3.5, "lock": 0.52, "turn": 1.2, "wade": 1.0},
}
const TOWN_V := 8.4
const CLIMB := 0.45

var main
var k: Dictionary
var half: Vector2
var base := 3.0                        # m between her axles
var at := Vector2.ZERO
var heading := 0.0
var speed := 0.0
var steer := 0.0
var push := 0.0                        # how hard she is working, 0..1 (the sound)
var hit := 0.0                         # how hard she just ran into something (m/s), for one frame
var _back := false
var _stuck := 0.0
var _off := 0.0                        # s left of rolling away from what she ran into
var _way := -1.0                       # ... and which way: -1 back, 1 forward
var _side := 1.0                       # the way her nose comes round while she backs


func _init(m, kind: String) -> void:
	main = m
	var b := Truck.body_of(kind)
	k = KINDS[Truck.KINDS[kind].get("body", "truck")]
	half = b["half"]
	base = float(b["axles"][0]) - float(b["axles"][-1])


func place(p: Vector2, h: float) -> void:
	at = p
	heading = h
	speed = 0.0
	steer = 0.0
	_back = false
	_off = 0.0


## want: the way he asks for on the ground (length 0..1 = how fast); solid(p: Vector3) -> bool
func step(dt: float, want: Vector2, solid: Callable) -> void:
	hit = 0.0
	var mg := minf(want.length(), 1.0)
	var go := 0.0                      # the speed he asks for
	var turn := 0.0
	if mg > 0.08:
		var wh := atan2(-want.y, want.x)
		var da := angle_difference(heading, wh)
		if _off > 0.0:
			_off -= dt
			go = k["back"] * 0.6 * _way
			turn = signf(da) * k["lock"] * _way
		else:
			if _back:
				_back = absf(da) > 1.75
			elif absf(da) > 2.1 and speed < 2.0:
				_back = true
				_side = signf(da) if da != 0.0 else 1.0
			if _back:
				go = -k["back"] * clampf(mg * 1.3, 0.3, 0.8)
				turn = -_side * k["lock"]
			else:
				go = k["top"] * pow(mg, 1.7) * (0.35 + 0.65 * maxf(0.0, cos(da)))
				turn = clampf(da * 1.6, -k["lock"], k["lock"])
	else:
		_back = false
		_off = 0.0
	# the faster she goes the less her wheels may turn: she would roll over
	var lock: float = minf(k["lock"], atan(base * 4.2 / maxf(speed * speed, 1.0)))
	steer = move_toward(steer, clampf(turn, -lock, lock), k["turn"] * dt)
	# what is under her
	var gk: Color = main.ground.kinds_at(at.x, at.y)
	var deep := gk.g * 2.0
	var most: float = k["top"] * (1.0 - 0.45 * gk.r)
	if deep > 0.15:
		most = minf(most, 3.5)
	if main.play != null and main.play.on("surface"):
		most *= clampf(main.play.surface.pace(Vector3(at.x, 0, at.y)), 0.25, 1.0)
	if ValleyMap.OUTPOST.grow(12.0).has_point(at):
		most = minf(most, TOWN_V)
	go = clampf(go, -k["back"], most)
	push = 0.0
	if absf(go) < 0.05:
		speed = move_toward(speed, 0.0, k["brake"] * (0.55 if mg < 0.08 else 1.0) * dt)
	elif speed * go < 0.0:
		speed = move_toward(speed, 0.0, k["brake"] * dt)
	elif absf(speed) < absf(go):
		speed = move_toward(speed, go, k["acc"] * (1.25 - 0.8 * absf(speed) / k["top"]) * dt)
		push = clampf(0.45 + (absf(go) - absf(speed)) / 6.0, 0.0, 1.0)
	else:
		speed = move_toward(speed, go, k["brake"] * 0.45 * dt)
	var f := Vector2(cos(heading), -sin(heading))
	var gh := func(q: Vector2) -> float: return main.ground.height_at(q.x, q.y)
	if absf(speed) > 0.1:
		var grade: float = (gh.call(at + f * 2.5) - gh.call(at - f * 2.5)) / 5.0
		speed -= 9.8 * clampf(grade, -0.5, 0.7) * 0.3 * dt
	# may she?
	var nh := heading + speed * tan(steer) / base * dt
	var nf := Vector2(cos(nh), -sin(nh))
	var to := at + f * speed * dt
	if absf(speed) > 0.01 and _shut(to, nf, signf(speed), solid):
		hit = absf(speed)
		speed = 0.0
		_stuck += dt
		if _off > 0.0:
			_off = 0.0
		elif _stuck > 0.25 and mg > 0.3:
			_off = 1.3
			_way = -1.0 if go > 0.0 else 1.0
			_stuck = 0.0
		return
	if absf(speed) > 0.5:
		_stuck = 0.0
	at = to
	heading = nh


func _shut(p: Vector2, f: Vector2, dir: float, solid: Callable) -> bool:
	var s := Vector2(-f.y, f.x)
	var y0: float = main.ground.height_at(p.x, p.y)
	var x := half.x * dir
	for e in [[x, 0.0], [x, half.y * 0.9], [x, -half.y * 0.9], [x * 0.35, half.y], [x * 0.35, -half.y], [-x, half.y * 0.9], [-x, -half.y * 0.9]]:
		var q: Vector2 = p + f * e[0] + s * e[1]
		var h: float = main.ground.height_at(q.x, q.y)
		if solid.call(Vector3(q.x, h + 0.5, q.y)):
			return true
		if signf(e[0]) == dir and (main.ground.kinds_at(q.x, q.y).g * 2.0 > k["wade"] or (h - y0) / half.x > CLIMB):
			return true
	return false
