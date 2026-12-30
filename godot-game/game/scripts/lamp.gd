extends Node3D
class_name Lamp
## A light that moves with something (flashlight, landing light, headlight). It shines along its -Z.
## Up to MovingLights.MAX of the nearest lamps light the world and cast height-buffer shadows inside their beam.
## Defaults are the hand flashlight, matched to the cave lamp (cone edge cos 0.70 -> full at cos 0.92, ~17 m,
## falloff 1 / (1 + d^2 / 30)).

@export var on := true
@export var reach := 17.0               # m, the beam fades to nothing here
@export_range(1.0, 180.0) var cone_deg := 45.6     # outer edge of the beam (180 = all round)
@export_range(0.1, 1.0) var core := 0.51           # inner, full-light part of the cone as a share of the edge angle
@export var color := Color(1.0, 0.92, 0.78)        # warm white
@export var power := 0.9
@export var shadows := true                       # false = a soft fill that throws no shadows (cheap)


func _ready() -> void:
	add_to_group("moving_lamp")


## the presets the game uses
static func flashlight() -> Lamp:
	return Lamp.new()

static func landing_light() -> Lamp:
	var l := Lamp.new()
	l.reach = 40.0
	l.cone_deg = 32.0
	l.core = 0.55
	l.color = Color(0.92, 0.95, 1.0)
	l.power = 1.6
	return l

static func headlight() -> Lamp:
	var l := Lamp.new()
	l.reach = 30.0
	l.cone_deg = 28.0
	l.core = 0.5
	l.power = 1.2
	return l
