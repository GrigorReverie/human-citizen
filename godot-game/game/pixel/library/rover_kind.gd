class_name RoverKind
extends RefCounted
## Which rover it is, as numbers: how she rolls, how big she is, what she carries. BurroRover reads them, so another
## vehicle = one more function here, her pictures, and the parts of pixel/library/abilities/ she has (TurretPart, MastPart,
## SettlePart). In rover space x is forward, y up, z right.

var id := "burro"
var title := "Burro"
var script_path := "res://pixel/burro/burro_rover.gd"     # what draws her and lets people in
var carries: Array = []              # "turret", "mast", "settle"
# --- how she drives
var vmax := 16.7                     # m/s, 60 km/h on the flat
var vrev := 4.0
var town_v := 8.3                    # m/s (30 km/h) in a town's streets
var acc := 3.2                       # m/s2
var brake := 7.0
var steer := 0.55                    # rad at the front wheels
var wade := 1.0                      # m of water she can ford
var hull := ""                       # what she is in water (HullKind.KINDS), "" = deep water is a wall to her
var climb := 0.62                    # tan of the steepest slope she climbs (about 32 degrees)
var low_v := 3.5                     # m/s riding low (SettlePart)
var low_lock := 0.27                 # rad at the front wheels riding low: about 14 m round instead of 6.4
# --- size
var wheelbase := 4.6                 # front axle to the rear pair's middle
var wheel_r := 0.62
var wheels := {"wheel_FL": Vector2(2.30, -1.12), "wheel_FR": Vector2(2.30, 1.12), "wheel_ML": Vector2(-1.45, -1.12),
	"wheel_MR": Vector2(-1.45, 1.12), "wheel_RL": Vector2(-2.87, -1.12), "wheel_RR": Vector2(-2.87, 1.12)}
var track := 1.12                    # half the way between the left and the right tyres
var axles := Vector3(2.30, -1.45, -2.87)     # front, middle, rear, along her
var rut := 1.45                      # the tracks and what they flatten are laid at +- this along her
var front := 4.2                     # how far ahead of her middle she feels for what stops her
var nose_w := 1.45                   # half the width a driver keeps clear
var body_x := Vector2(-3.4, 2.95)    # tail .. nose
var body_hw := 1.25                  # half width
var body_h := 1.9                    # the height her shadow comes from


static func named(n: String) -> RoverKind:
	return burro() if n == "burro" else outrider()


static func burro() -> RoverKind:
	return RoverKind.new()


static func outrider() -> RoverKind:
	var k := RoverKind.new()
	k.id = "outrider"
	k.title = "Outrider"
	k.script_path = "res://pixel/rover/outrider.gd"
	k.carries = ["turret", "mast", "settle"]
	k.hull = "outrider"
	k.wheelbase = 3.9
	k.wheel_r = 0.86
	k.track = 2.1
	k.axles = Vector3(2.28, 0.32, -2.24)
	k.rut = 2.24
	k.front = 5.0
	k.nose_w = 2.6
	k.wheels = {"wheel_FL": Vector2(2.28, -2.1), "wheel_FR": Vector2(2.28, 2.1), "wheel_ML": Vector2(0.32, -2.1),
		"wheel_MR": Vector2(0.32, 2.1), "wheel_RL": Vector2(-2.24, -2.1), "wheel_RR": Vector2(-2.24, 2.1)}
	k.body_x = Vector2(-3.55, 3.75)
	k.body_hw = 2.35
	k.body_h = 3.0
	return k
