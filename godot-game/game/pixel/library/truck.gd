class_name Truck
extends Node3D
## A vehicle in the world: a truck, a pickup or a car, standing somewhere, driven along a road (Traffic: drive()) or by hand
## (DriveVehicle: carry()). It is put together from the kit's parts (VehicleKit), and its pictures ride in small packs, one for each
## sheet of parts ("veh_<sheet>"), fetched when he comes near; until they are here nothing is drawn, but it already stands in the way.
## Out of sight she gives her pictures back (a town's vehicles together are 13 MB on a phone); her dents and dust stay with her.
## A new one: a line in VehicleKind.KINDS. `look` above 0 makes it one of its own (paint, rust, load, wheels); the same number, the same vehicle.

const KINDS := VehicleKind.KINDS
const LEAN := 1.6                    # how much more a hand-driven body leans than the sums say: it has to read from above
const SIZE := Vector2(8.6, 3.5)      # along, across

var main
var id := "logger"
var heading := 0.0
var sprite: VehicleSprite
var recipe: Dictionary               # VehicleKit: what she is put together from
var _shadow: BodyShadow
var _t := 0.0
# on the road: what the dust off her tyres asks of whatever rolls (rover_spray.gd), and her own way of moving
var body: Dictionary = VehicleKind.FRAMES["truck"]
var AXLE_F := 2.55
var AXLE_M := -1.2
var AXLE_R := -3.0
var TRACK := 1.42
var WR := 0.55
var driven := false
var speed := 0.0
var _spray: MultiMeshInstance3D
var _roll := [Vector2.INF, Vector2.INF]
var _odo := 0.0
var _y := []                         # eased: height, pitch, roll
var _pics := []                      # her pictures on their way in, one sheet at a time
var care: VehicleCare                # what is worn and broken on her, once somebody has driven her: cared()


## the truck that fits what a place lives from
static func fits(purpose: String) -> String:
	for k in KINDS:
		if purpose in KINDS[k].get("for", []):
			return k
	return "trader"


static func body_of(kind: String) -> Dictionary:
	return VehicleKind.frame(kind)


## what stands in the way: small squares along her, since the land only knows upright boxes
static func solids(at: Vector2, h: float, kind := "logger") -> Array[Rect2]:
	var out: Array[Rect2] = []
	var f := Vector2(cos(h), -sin(h))
	var s := Vector2(-f.y, f.x)
	var half: Vector2 = body_of(kind)["half"]
	var side := 0.62 if half.y > 1.4 else 0.45                 # half a square
	var n := ceili((half.x - side) * 2.0 / (side * 1.97)) + 1
	var m := ceili((half.y - side) * 2.0 / (side * 1.55)) + 1
	for i in n:
		for j in m:
			var q := at + f * lerpf(side - half.x, half.x - side, float(i) / (n - 1)) + s * lerpf(side - half.y, half.y - side, float(j) / maxi(m - 1, 1))
			out.append(Rect2(q - Vector2.ONE * side, Vector2.ONE * side * 2.0))
	return out


func setup(m, what: String, at: Vector2, h: float, look := 0, place := {}) -> void:
	main = m
	id = what
	recipe = VehicleKit.another(what, look, place)
	heading = h
	body = body_of(what)
	AXLE_F = body["axles"][0]
	AXLE_M = body["axles"][1] if body["axles"].size() > 2 else 0.0
	AXLE_R = body["axles"][-1]
	TRACK = body["track"]
	WR = body["wr"]
	name = "Truck_" + what
	position = Vector3(at.x, m.ground.height_at(at.x, at.y), at.y)


## from now on she is driven: drive() every frame instead of standing
func start() -> void:
	driven = true
	if _spray != null:
		return
	_spray = MultiMeshInstance3D.new()
	_spray.set_script(load("res://pixel/burro/rover_spray.gd"))
	add_child(_spray)
	_spray.setup(main, self)


func hard_at(_p: Vector3, k: Color) -> float:
	return smoothstep(0.45, 0.8, k.b)


func blocks(p: Vector3) -> bool:
	var d := Vector2(p.x - position.x, p.z - position.z)
	var f := Vector2(cos(heading), -sin(heading))
	return absf(d.dot(f)) < (body["half"] as Vector2).x and absf(d.dot(Vector2(-f.y, f.x))) < (body["half"] as Vector2).y


func drive(at: Vector2, h: float, v: float, steer: float, dt: float) -> void:
	speed = v
	heading = h
	position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	if sprite == null:
		return
	var b := Basis(Vector3.UP, h)
	var y := _wheels(h)
	var want := _lean(y)
	if _y.is_empty():
		_y = want
	for i in 3:
		_y[i] = lerpf(_y[i], want[i], 1.0 - exp(-dt * 7.0))
	sprite.global_position = position
	sprite.heading = h
	sprite.wheel_y = y
	sprite.bob = _y[0] + (0.02 * sin(_odo * 2.3) if v > 1.0 else 0.0)
	sprite.pitch = _y[1]
	sprite.roll = _y[2]
	sprite.steer = lerpf(sprite.steer, -steer, 1.0 - exp(-dt * 6.0))
	for i in sprite.rolls.size():
		sprite.rolls[i] += v * dt / WR
	_odo += v * dt
	sprite.lamps = main.night
	sprite.pose()
	_t -= dt
	_shadow.step(h, body["top"], func(bb, run): return BodyShadow.boxes(position, body["shape"], bb, run))
	_spray.step(dt, v * 0.8, false, 0.0, [Vector3.ZERO, Vector3.ZERO], 0.0, 0.0)
	var tm = main.get("trail")
	if tm != null and v > 0.2:
		for i in 2:
			var w := position + b * Vector3(AXLE_R, 0, -TRACK if i == 0 else TRACK)
			var q := Vector2(w.x, w.z)
			if _roll[i] == Vector2.INF or _roll[i].distance_to(q) > 0.16:
				if _roll[i] != Vector2.INF:
					tm.roll(_roll[i], q, _odo, 0.9)
				_roll[i] = q


## a hand-driven one: everything as her DriveBody says, `sunk` and all (abilities/drive_vehicle.gd calls it every frame)
## what she is made of and what has given up. The word when something gives, the steam, the marks and his hands on it are V3Breakdowns'
func cared() -> VehicleCare:
	if care == null:
		care = VehicleCare.new(VehicleCare.kit(body["axles"].size() * 2))
		if main.get("play") != null and main.play != null and main.play.breaks != null:
			var who := "kit_%d" % get_instance_id()
			main.play.breaks.join({"who": who, "care": care, "name": recipe["name"], "paint": VehicleKit.colours(recipe)[0], "at": part_at, "still": func(): return absf(speed) < 0.3})
			tree_exiting.connect(func(): main.play.breaks.leave(who))
	return care


## where one of her parts is in the world
func part_at(p: String) -> Vector3:
	var half: Vector2 = body["half"]
	var i := VehicleCare.wheel_of(p)
	var on := Vector2(half.x * {"radiator": 0.95, "battery": 0.7, "belt": 0.75, "fuel": -0.8, "brakes": 0.55, "spring": -0.55, "body": 0.6}.get(p, 0.6), 0.0)
	if i >= 0:
		on = Vector2(body["axles"][i >> 1], float(body["track"]) * (1.0 if i % 2 == 0 else -1.0))
	var f := Vector2(cos(heading), -sin(heading))
	var q := Vector2(position.x, position.z) + f * on.x + Vector2(f.y, -f.x) * on.y
	return Vector3(q.x, position.y + (0.35 if i >= 0 else 0.85), q.y)


func carry(b: DriveBody, dt: float, ride: WaterRide = null) -> void:
	speed = b.fwd()
	heading = b.heading
	position = Vector3(b.at.x, main.ground.height_at(b.at.x, b.at.y), b.at.y)
	_odo += absf(speed) * dt
	if sprite == null:
		return
	var y := _wheels(heading)
	var hop := clampf(b.y - position.y, 0.0, 3.0) if not is_nan(b.y) else 0.0
	hop = maxf(0.0, hop - 0.04)
	var deep := 0.8 if WR < 0.5 else 0.55
	for i in y.size():
		var w := b.wheels[i]
		sprite.sinks[i] = minf(0.34, w.dig * 0.42) * WR / 0.33 * deep if hop <= 0.0 else 0.0
		y[i] += hop * 0.75 - sprite.sinks[i]         # the wheels stand in what they have sunk into, the body rides on them
		sprite.rolls[i] = w.rolled / WR
	var want := _lean(y)
	if ride != null and ride.on:          # the water carries her, as far as it does
		for i in y.size():
			y[i] = maxf(y[i], ride.body.y - position.y - 0.12)
		want = [ride.body.y - position.y, ride.body.pitch, ride.body.roll]
	if _y.is_empty():
		_y = want
	for i in 3:
		_y[i] = lerpf(_y[i], want[i], 1.0 - exp(-dt * 14.0))
	# rough ground shakes her
	var shake: float = float(b.wheels[0].g.get("rough", 0.0)) * smoothstep(1.0, 12.0, absf(speed)) * 0.02
	sprite.global_position = position
	sprite.heading = heading
	sprite.wheel_y = y
	sprite.bob = _y[0] + hop * 0.25 + shake * sin(_odo * 5.1)
	sprite.pitch = _y[1] + b.pitch * LEAN + shake * 0.4 * sin(_odo * 3.3)
	sprite.roll = _y[2] + b.roll * LEAN + shake * 0.5 * sin(_odo * 4.1 + 1.0)
	sprite.steer = b.steer
	sprite.lamps = maxf(main.night, 0.0)
	if ride != null:
		ride.paint(sprite)
		_shadow.faint = 0.45 if ride.on and ride.body.sunk > 0.4 else 1.0
	sprite.pose()
	_shadow.step(heading, body["top"], func(bb, run): return BodyShadow.boxes(position, body["shape"], bb, run))


func _process(delta: float) -> void:
	_t -= delta
	if sprite == null:
		if _t > 0.0:
			return
		_t = 0.5
		if _away() > 0.0 or not VehicleSprite.here(recipe):
			return
		var want := VehicleKit.sheets(recipe)
		if _pics.size() < want.size():               # a sheet at a time, so nothing stutters as she comes into view
			_t = 0.05
			var b: String = VehicleKit.DIR + want[_pics.size()]
			_pics.append([load(b + "_col.png"), load(b + "_nh.png")])
			return
		_show()
		_pics = []
		return
	if (_t <= 0.0 or driven) and _away() > 25.0 and not sprite.ghost:
		_hide()
		return
	if driven:
		return
	if _t > 0.0:                         # she stands: a look now and then is enough for the light and the close-up pictures
		return
	_t = 0.25
	sprite.lamps = 0.0
	sprite.pose()
	_shadow.step(heading, body["top"], func(b, run): return BodyShadow.boxes(position, body["shape"], b, run))


## m she is beyond where anybody could see her
func _away() -> float:
	return Vector2(position.x, position.z).distance_to(BraskSprite.focus) - BraskSprite.view_m * 1.5 - 18.0


func _hide() -> void:
	recipe["dust"] = sprite.dust
	recipe["dirt"] = sprite.dirt
	recipe["dents"] = sprite.dents.duplicate()
	sprite.queue_free()
	sprite = null
	_shadow.blob.queue_free()
	_shadow._sh.queue_free()
	_shadow = null
	_t = 0.5


func _show() -> void:
	sprite = VehicleSprite.new(recipe)
	sprite.pieces = main.pieces
	add_child(sprite)
	sprite.global_position = position
	sprite.heading = heading
	sprite.wheel_y = _wheels(heading)
	var l := _lean(sprite.wheel_y)
	sprite.bob = l[0]
	sprite.pitch = l[1]
	sprite.roll = l[2]
	_shadow = BodyShadow.new(main, self, body["shade"])
	_t = 0.0


## how far the ground under each wheel is off the ground under her middle: front left, front right, and so on back
func _wheels(h: float) -> PackedFloat32Array:
	var b := Basis(Vector3.UP, h)
	var y := PackedFloat32Array()
	for x in body["axles"]:
		for s in [-1.0, 1.0]:
			var p := position + b * Vector3(x, 0, s * TRACK)
			y.append(main.ground.height_at(p.x, p.z) - position.y)
	return y


## [how high her middle rides, nose up +, right side up +]
func _lean(y: PackedFloat32Array) -> Array:
	var n := y.size()
	var left := 0.0
	var right := 0.0
	for i in n:
		if i % 2 == 0:
			left += y[i]
		else:
			right += y[i]
	return [(y[0] + y[1] + y[n - 2] + y[n - 1]) * 0.25, atan2((y[0] + y[1]) * 0.5 - (y[n - 2] + y[n - 1]) * 0.5, AXLE_F - AXLE_R), atan2((right - left) / (n * 0.5), TRACK * 2.0)]
