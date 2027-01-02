class_name VehicleKind
extends RefCounted
## What every vehicle is, as plain data: how it drives (DRIVE), what it stands on (FRAMES) and which parts it is put together from (KINDS).
## The sums are DriveBody's, the pictures VehicleSprite's, the parts and paints VehicleKit's. A new vehicle is a line here; a new
## way of driving is a line in DRIVE with only what differs from the four-door's.
##
##   DriveBody.new(VehicleKind.drive("rally"))      how she drives (a kind's name or a DRIVE name)
##   VehicleKind.of("p_wool")                       the whole recipe: name, frame, parts, wheel, paint, rust, seats, door, lock

## size = half length and half width (m); mass kg; axles along her, front first; track = half; wr wheel radius; wide = tyre width;
## turns, drive, brake, hand = each axle's share; force N at a standstill, power W, stop N; top and back m/s; lock = how far the front
## wheels turn, quick = how fast; cg = height of her weight; stiff > 1 = the front carries more of the leaning; tyre = how good her
## tyres are, bite = the front ones above that; calm = how soon she stops swinging by herself; spring, damp, squat, sway = her body;
## diff, centre = how hard wheels and axles hold each other together; turnin, hang = how the thumb drives her (DriveThumb); wi = a wheel's heft
const DRIVE := {
	"saloon": {
		"size": Vector2(2.2, 0.88), "mass": 1380.0, "axles": [1.28, -1.28], "track": 0.75, "wr": 0.33, "wide": 0.22, "turns": [1.0, 0.0], "drive": [0.0, 1.0],
		"brake": [0.64, 0.36], "hand": [0.0, 1.0], "force": 6200.0, "power": 92000.0, "stop": 13000.0, "top": 29.0, "back": 8.0, "lock": 0.62, "quick": 5.0,
		"cg": 0.5, "stiff": 1.02, "tyre": 1.0, "bite": 1.0, "coast": 0.5, "air": 0.55, "spring": 10.0, "damp": 0.32, "squat": -0.0045, "sway": -0.0075,
		"calm": 0.6, "ease": 0.05, "turnin": 0.62, "hang": 0.5, "diff": 8.0, "centre": 2.0, "wi": 1.4,
	},
	"rally": {
		"size": Vector2(2.15, 0.88), "mass": 1240.0, "axles": [1.28, -1.28], "drive": [0.34, 0.66], "force": 9200.0, "power": 165000.0, "stop": 14000.0,
		"top": 26.0, "bite": 1.1, "calm": 0.9,
	},
	"pickup": {
		"size": Vector2(2.5, 1.05), "mass": 1950.0, "axles": [1.5, -1.5], "track": 0.78, "wr": 0.42, "wide": 0.26, "force": 8200.0, "power": 88000.0,
		"stop": 17000.0, "top": 25.0, "lock": 0.58, "quick": 4.0, "cg": 0.72, "sway": -0.011, "wi": 2.4,
	},
	"hauler": {
		"size": Vector2(4.35, 1.7), "mass": 14500.0, "axles": [2.55, -1.2, -3.0], "track": 1.42, "wr": 0.86, "wide": 0.42, "turns": [1.0, 0.0, 0.0],
		"drive": [0.2, 0.4, 0.4], "brake": [0.4, 0.3, 0.3], "hand": [0.0, 1.0, 1.0], "force": 52000.0, "power": 240000.0, "stop": 95000.0, "top": 19.0,
		"back": 4.0, "lock": 0.55, "quick": 2.2, "cg": 1.5, "tyre": 0.9, "air": 3.5, "spring": 7.0, "damp": 0.4, "squat": -0.006, "sway": -0.018,
		"calm": 1.0, "diff": 6.0, "wi": 60.0,
	},
	"outrider": {
		"size": Vector2(3.7, 2.35), "mass": 6200.0, "axles": [2.28, 0.32, -2.24], "track": 2.1, "wr": 0.86, "wide": 0.62, "turns": [1.0, 0.0, 0.0],
		"drive": [0.34, 0.33, 0.33], "brake": [0.4, 0.3, 0.3], "hand": [0.0, 1.0, 1.0], "force": 30000.0, "power": 150000.0, "stop": 48000.0, "top": 16.7,
		"back": 4.0, "lock": 0.55, "quick": 3.0, "cg": 1.1, "air": 3.0, "spring": 8.0, "sway": -0.008, "wi": 30.0,
	},
}

## what a body stands on: axles along her (front first), half the track, wheel radius, nose and half width from her middle; the boxes that
## throw her shadow ([from, to, half width, height as a share of the top]), her height, the soft patch under her; how high a knock lands;
## where somebody stands to get in (along, to her left)
const FRAMES := {
	"car": {"axles": [1.28, -1.28], "track": 0.76, "wr": 0.33, "half": Vector2(2.15, 0.88), "shape": [[-2.05, 2.05, 0.82, 0.0], [-2.05, 2.05, 0.8, 0.6], [-1.1, 0.55, 0.62, 1.0]],
		"top": 1.45, "shade": Vector2(5.4, 2.8), "dent": 0.6, "door": Vector2(0.1, 1.25)},
	"pickup": {"axles": [1.5, -1.5], "track": 0.78, "wr": 0.42, "half": Vector2(2.5, 1.05), "shape": [[-2.3, 2.3, 0.88, 0.3], [-0.55, 1.4, 0.8, 1.0], [-2.3, -0.7, 0.8, 0.55]],
		"top": 1.95, "shade": Vector2(6.0, 3.0), "dent": 0.8, "door": Vector2(0.5, 1.4)},
	"truck": {"axles": [2.55, -1.2, -3.0], "track": 1.42, "wr": 0.86, "half": Vector2(4.35, 1.7), "shape": [[-4.1, 3.7, 1.45, 0.0], [1.3, 3.1, 1.24, 1.0], [-4.1, 0.8, 1.42, 0.85]],
		"top": 3.4, "shade": Vector2(10.0, 4.6), "dent": 1.5, "door": Vector2(2.2, 2.0)},
}

## "for" = what a place lives from that has one; lock = how its door and its start are kept (the break-in games): 1 worn and simple .. 3 good
const KINDS := {
	"rally": {"name": "Rally car", "frame": "car", "drive": "rally", "wheel": "wheel_rally", "paint": 0, "rust": 0.12, "seats": 4, "lock": 2,
		"parts": ["car_sedan", "car_bull", "car_lamps", "car_wing", "car_scoop", "car_flaps", "car_number", "car_cage"]},
	"saloon": {"name": "Four-door", "frame": "car", "drive": "saloon", "wheel": "wheel_steel", "paint": 2, "rust": 0.3, "seats": 4, "lock": 1,
		"parts": ["car_sedan", "car_bumper", "car_rack"]},
	"estate": {"name": "Estate", "frame": "car", "drive": "saloon", "wheel": "wheel_steel", "paint": 6, "rust": 0.35, "seats": 5, "lock": 1,
		"parts": ["car_estate", "car_bumper", "car_load"]},
	"p_crates": {"name": "Pickup with crates", "frame": "pickup", "drive": "pickup", "wheel": "wheel_p_steel", "paint": 7, "rust": 0.45, "seats": 2, "lock": 1,
		"parts": ["pick_nose", "bed_crates", "pick_bumper", "pick_nose_top"]},
	"p_drums": {"name": "Water pickup", "frame": "pickup", "drive": "pickup", "wheel": "wheel_p_steel", "paint": 6, "rust": 0.3, "seats": 2, "lock": 1,
		"parts": ["pick_flat", "bed_drums", "pick_bumper", "pick_flat_top"]},
	"p_wool": {"name": "Herder's pickup", "frame": "pickup", "drive": "pickup", "wheel": "wheel_p_spoke", "paint": 10, "rust": 0.5, "seats": 2, "lock": 1,
		"parts": ["pick_nose", "bed_wool", "pick_nose_load"]},
	"p_tools": {"name": "Mender's pickup", "frame": "pickup", "drive": "pickup", "wheel": "wheel_p_spoke", "paint": 4, "rust": 0.25, "seats": 2, "lock": 2,
		"parts": ["pick_flat", "bed_tools", "pick_bumper", "pick_spare"]},
	"logger": {"name": "Log hauler", "for": ["timber"], "frame": "truck", "drive": "hauler", "wheel": "wheel_t_plate", "paint": 8, "rust": 0.5, "seats": 2, "lock": 2, "cargo": 6000.0,
		"parts": ["truck_cab", "truck_logs", "truck_rack", "truck_lamps", "truck_visor", "truck_stack", "truck_spare"]},
	"tanker": {"name": "Water tanker", "for": ["farm", "water"], "frame": "truck", "drive": "hauler", "wheel": "wheel_t_steel", "paint": 1, "rust": 0.3, "seats": 2, "lock": 2, "cargo": 7000.0,
		"parts": ["truck_cab", "truck_tank", "truck_visor", "truck_stack"]},
	"crane": {"name": "Crane truck", "for": ["quarry", "mining", "salvage", "industry"], "frame": "truck", "drive": "hauler", "wheel": "wheel_t_plate", "paint": 4, "rust": 0.4, "seats": 2, "lock": 2, "cargo": 3000.0,
		"parts": ["truck_cab", "truck_crane", "truck_lamps", "truck_bull", "truck_stack"]},
	"trader": {"name": "Covered trader", "for": ["trade", "saltworks", "outpost", "herding"], "frame": "truck", "drive": "hauler", "wheel": "wheel_t_plate", "paint": 9, "rust": 0.35, "seats": 2, "lock": 2, "cargo": 3500.0,
		"parts": ["truck_cab", "truck_cover", "truck_load", "truck_visor", "truck_stack"]},
}

static var _drive := {}


## the recipe of a kind by name
static func of(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS["rally"])


## how a kind drives: every number, its own over the four-door's. Takes a kind ("p_wool") or a way of driving ("pickup")
static func drive(name: String) -> Dictionary:
	if KINDS.has(name):
		name = KINDS[name]["drive"]
	if not _drive.has(name):
		var d: Dictionary = DRIVE["saloon"].duplicate()
		d.merge(DRIVE[name], true)
		_drive[name] = d
	return _drive[name]


static func frame(kind: String) -> Dictionary:
	return FRAMES[of(kind)["frame"]]


## where somebody stands to get in: beside the driver's door (+ side = her left)
static func door(kind: String, at: Vector2, h: float) -> Vector2:
	var d: Vector2 = frame(kind)["door"]
	return at + Vector2(cos(h), -sin(h)) * d.x + Vector2(-sin(h), -cos(h)) * d.y
