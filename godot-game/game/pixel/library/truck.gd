class_name Truck
extends Node3D
## A work truck standing somewhere in the world. Its pictures ride in a small pack of their own (OutfitPack "truck_<id>"),
## fetched when he comes near; until they are here nothing is drawn, but it already stands in the way.
## A new truck: a line in blender/trucks/trucks.js TRUCKS, one here, one run of bake.js and pack.py.

const KINDS := {
	"logger": {"name": "Log hauler", "for": ["timber"]},
	"tanker": {"name": "Water tanker", "for": ["farm", "water"]},
	"crane": {"name": "Crane truck", "for": ["mining", "salvage", "industry"]},
	"trader": {"name": "Covered trader", "for": ["trade", "saltworks", "outpost"]},
}
const SIZE := Vector2(8.6, 3.5)      # along, across
const SHAPE := [[-4.1, 3.7, 1.45, 0.0], [1.3, 3.1, 1.24, 1.0], [-4.1, 0.8, 1.42, 0.85]]
const TOP := 3.4

var main
var id := "logger"
var heading := 0.0
var sprite: TruckSprite
var _shadow: BodyShadow
var _t := 0.0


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


func _process(delta: float) -> void:
	_t -= delta
	if sprite == null:
		if _t > 0.0:
			return
		_t = 0.5
		if ResourceLoader.exists("res://pixel/trucks/%s_col.png" % id) or OutfitPack.fetch("truck_" + id, "res://pixel/trucks/%s_col.png" % id):
			_show()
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
