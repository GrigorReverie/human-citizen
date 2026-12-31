class_name Truck
extends Node3D
## A work truck, standing somewhere in the world or driven along a road (Traffic). Its pictures ride in a small pack of their own (OutfitPack "truck_<id>"),
## fetched when he comes near; until they are here nothing is drawn, but it already stands in the way.
## A new truck: a line in blender/trucks/trucks.js TRUCKS, one here, one run of bake.js and pack.py.

const KINDS := {
	"logger": {"name": "Log hauler", "for": ["timber"]},
	"tanker": {"name": "Water tanker", "for": ["farm", "water"]},
	"crane": {"name": "Crane truck", "for": ["quarry", "mining", "salvage", "industry"]},
	"trader": {"name": "Covered trader", "for": ["trade", "saltworks", "outpost", "herding"]},
}
const SIZE := Vector2(8.6, 3.5)      # along, across
const SHAPE := [[-4.1, 3.7, 1.45, 0.0], [1.3, 3.1, 1.24, 1.0], [-4.1, 0.8, 1.42, 0.85]]
const TOP := 3.4
const AXLES := [2.55, 2.55, -1.2, -1.2, -3.0, -3.0]

var main
var id := "logger"
var heading := 0.0
var sprite: TruckSprite
var _shadow: BodyShadow
var _t := 0.0
# on the road: what the dust off her tyres asks of whatever rolls (rover_spray.gd), and her own way of moving
const AXLE_F := 2.55
const AXLE_M := -1.2
const AXLE_R := -3.0
const TRACK := 1.42
const WR := 0.55
var driven := false
var speed := 0.0
var _spray: MultiMeshInstance3D
var _roll := [Vector2.INF, Vector2.INF]
var _odo := 0.0
var _y := []                         # eased: height, pitch, roll


## the truck that fits what a place lives from
static func fits(purpose: String) -> String:
	for k in KINDS:
		if purpose in KINDS[k]["for"]:
			return k
	return "trader"


## what stands in the way: small squares along her, since the land only knows upright boxes
static func solids(at: Vector2, h: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var f := Vector2(cos(h), -sin(h))
	var s := Vector2(-f.y, f.x)
	for i in 7:
		for j in 3:
			var q := at + f * (-3.75 + i * 1.22) + s * (j - 1) * 0.95
			out.append(Rect2(q - Vector2.ONE * 0.62, Vector2.ONE * 1.24))
	return out


func setup(m, what: String, at: Vector2, h: float) -> void:
	main = m
	id = what
	heading = h
	name = "Truck_" + what
	position = Vector3(at.x, m.ground.height_at(at.x, at.y), at.y)


## from now on she is driven: drive() every frame instead of standing
func start() -> void:
	driven = true
	_spray = MultiMeshInstance3D.new()
	_spray.set_script(load("res://pixel/burro/rover_spray.gd"))
	add_child(_spray)
	_spray.setup(main, self)


func hard_at(_p: Vector3, k: Color) -> float:
	return smoothstep(0.45, 0.8, k.b)


func blocks(p: Vector3) -> bool:
	var d := Vector2(p.x - position.x, p.z - position.z)
	var f := Vector2(cos(heading), -sin(heading))
	return absf(d.dot(f)) < 4.35 and absf(d.dot(Vector2(-f.y, f.x))) < 1.7


func drive(at: Vector2, h: float, v: float, steer: float, dt: float) -> void:
	speed = v
	heading = h
	position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	if sprite == null:
		return
	var b := Basis(Vector3.UP, h)
	var y := PackedFloat32Array()
	for k in 6:
		var p := position + b * Vector3(AXLES[k], 0, -TRACK if k % 2 == 0 else TRACK)
		y.append(main.ground.height_at(p.x, p.z) - position.y)
	var want := [(y[0] + y[1] + y[4] + y[5]) * 0.25, atan2((y[0] + y[1]) * 0.5 - (y[4] + y[5]) * 0.5, 5.55), atan2((y[0] + y[2] + y[4] - y[1] - y[3] - y[5]) / 3.0, 2.84)]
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
	sprite.spin += v * dt / WR
	_odo += v * dt
	sprite.lamps = main.night
	sprite.pose()
	_t -= dt
	_shadow.step(h, TOP, func(bb, run): return BodyShadow.boxes(position, SHAPE, bb, run))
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


func _process(delta: float) -> void:
	_t -= delta
	if sprite == null:
		if _t > 0.0:
			return
		_t = 0.5
		if ResourceLoader.exists("res://pixel/trucks/%s_col.png" % id) or OutfitPack.fetch("truck_" + id, "res://pixel/trucks/%s_col.png" % id):
			_show()
		return
	if driven:
		return
	if _t > 0.0:                         # she stands: a look now and then is enough for the light and the close-up pictures
		return
	_t = 0.25
	sprite.lamps = 0.0
	sprite.pose()
	_shadow.step(heading, TOP, func(b, run): return BodyShadow.boxes(position, SHAPE, b, run))


func _show() -> void:
	sprite = TruckSprite.new(id)
	sprite.pieces = main.pieces
	add_child(sprite)
	sprite.global_position = position
	sprite.heading = heading
	var b := Basis(Vector3.UP, heading)
	var y := PackedFloat32Array()
	for k in 6:
		var p := position + b * Vector3(TruckSprite.AXLES[k / 2], 0, -TruckSprite.WHEEL_AT if k % 2 == 0 else TruckSprite.WHEEL_AT)
		y.append(main.ground.height_at(p.x, p.z) - position.y)
	sprite.wheel_y = y
	sprite.pitch = atan2((y[0] + y[1]) * 0.5 - (y[4] + y[5]) * 0.5, 5.55)
	sprite.roll = atan2((y[0] + y[2] + y[4] - y[1] - y[3] - y[5]) / 3.0, 2.84)
	sprite.bob = (y[0] + y[1] + y[4] + y[5]) * 0.25
	_shadow = BodyShadow.new(main, self, Vector2(10.0, 4.6))
	_t = 0.0
