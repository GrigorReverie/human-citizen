class_name HullKind
extends RefCounted
## What a thing that gets into water is, as numbers (01-02, Grigor: "it doesn't go deeper and doesn't float like a boat when
## what we is above half the wheel depth"; "I also want there to be physics on how it floats, because maybe we can use that
## same physics later for water-based vehicles"). FloatBody does the sums with them, WaterRide puts a vehicle of the game on
## them. Another car, boat or raft = one more line in KINDS. All in metres, seconds, kilograms; heights are over the lowest
## point (the bottom of its wheels, or its keel).
##   mass      empty
##   length, beam      along and across, at the waterline
##   draught   how deep it sits afloat and empty. Water deeper than this lifts it off the ground
##   form      how the lift grows with depth: 1 = a box or a barge, 1.7 = tyres under a hull, 2.2 = a sharp keel
##   sill      where water starts to run in (a door's sill, a gunwale)
##   seep      share of the whole boat that fills in a second with a metre of water over that sill (0 = sealed)
##   intake    where the engine drowns (INF = it doesn't, or there is none)
##   top, back what it does afloat by its own power, forward and back (m/s); pull = m/s2 from rest
##   turn      rad/s with the helm hard over at full speed; still = the share of that it can do standing (paddling wheels,
##             oars, a stern drive: a plain rudder has 0)
##   keel      how many times harder it is to push sideways than ahead
##   wade      how hard the water holds it back while its wheels still push off the bottom
##   windage   how much of the wind it takes (1 = a high-sided boat)
##   stand     where it touches the ground: x along, y across (its wheels; empty = its corners)

const KINDS := {
	"outrider": {"title": "Outrider", "mass": 7200.0, "length": 7.3, "beam": 4.7, "draught": 0.80, "form": 1.7, "sill": 2.0, "top": 3.4, "back": 1.8, "pull": 1.0,
		"turn": 0.42, "still": 0.55, "keel": 5.0, "wade": 0.26, "windage": 0.5, "stand": Vector2(2.26, 2.1)},
	"burro": {"title": "Burro", "mass": 2600.0, "length": 6.3, "beam": 2.5, "draught": 1.30, "form": 1.4, "sill": 0.95, "seep": 0.06, "intake": 1.15, "top": 1.2, "pull": 0.3,
		"turn": 0.2, "wade": 0.30, "stand": Vector2(2.58, 1.12)},
	"truck": {"title": "Truck", "mass": 11000.0, "length": 8.2, "beam": 2.9, "draught": 1.70, "form": 1.3, "sill": 1.20, "seep": 0.05, "intake": 1.35, "top": 0.6, "pull": 0.1,
		"turn": 0.1, "wade": 0.24, "stand": Vector2(2.7, 1.42)},
	"pickup": {"title": "Pickup", "mass": 1900.0, "length": 4.6, "beam": 1.76, "draught": 0.78, "form": 1.3, "sill": 0.55, "seep": 0.07, "intake": 0.85, "top": 0.7, "pull": 0.15,
		"turn": 0.15, "wade": 0.30, "stand": Vector2(1.5, 0.78)},
	"car": {"title": "Car", "mass": 1300.0, "length": 4.2, "beam": 1.75, "draught": 0.58, "form": 1.3, "sill": 0.42, "seep": 0.08, "intake": 0.62, "top": 0.7, "pull": 0.15,
		"turn": 0.2, "wade": 0.34, "stand": Vector2(1.3, 0.75)},
	# water craft: no pictures yet, the numbers are ready for them (tests/v3_float_test.gd sails them)
	"rowboat": {"title": "Rowing boat", "mass": 190.0, "length": 4.0, "beam": 1.4, "draught": 0.20, "form": 1.5, "sill": 0.52, "seep": 0.25, "top": 1.7, "back": 1.0, "pull": 0.5,
		"turn": 0.8, "still": 0.8, "keel": 7.0, "windage": 1.0},
	"skiff": {"title": "Motor skiff", "mass": 650.0, "length": 5.4, "beam": 2.0, "draught": 0.32, "form": 1.8, "sill": 0.80, "seep": 0.2, "intake": 0.9, "top": 9.0, "back": 2.5, "pull": 2.2,
		"turn": 0.9, "still": 0.25, "keel": 8.0, "windage": 1.0},
	"barge": {"title": "River barge", "mass": 42000.0, "length": 18.0, "beam": 5.0, "draught": 0.75, "form": 1.05, "sill": 1.60, "seep": 0.02, "top": 2.6, "back": 1.2, "pull": 0.12,
		"turn": 0.10, "still": 0.1, "keel": 9.0, "windage": 0.5},
}

var id := ""
var title := ""
var mass := 1000.0
var length := 4.0
var beam := 2.0
var draught := 0.5
var form := 1.5
var sill := 1.0
var seep := 0.0
var intake := INF
var top := 2.0
var back := 1.0
var pull := 0.5
var turn := 0.4
var still := 0.0
var keel := 5.0
var wade := 0.25
var windage := 0.6
var stand := Vector2.ZERO


static func named(n: String) -> HullKind:
	var k := HullKind.new()
	var d: Dictionary = KINDS[n]
	k.id = n
	for f in d:
		k.set(f, d[f])
	if k.stand == Vector2.ZERO:
		k.stand = Vector2(k.length * 0.36, k.beam * 0.36)
	return k


## does it stay up by itself for good (and not only until it has filled)?
func floats() -> bool:
	return draught < sill
