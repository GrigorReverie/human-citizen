class_name WorldRules
extends RefCounted
## The rules of one world (or a region of it): gravity, air, temperature, the liquids that can lie there.
## The mechanics read these numbers instead of keeping their own, so one swim rule, one wade rule and one fall
## rule work on every world and the engine combines them (Grigor 2026-12-13: "the game engine should be able to
## figure out how to combine different mechanics for different worlds").
##
##   var r := WorldRules.make(&"tessaly")                      # a world from the table
##   var r := WorldRules.make(&"tessaly", {"temp": -4.0})      # a region of it (cold mountain belt)
##   fx.set_rules(r)                                           # effects, water, bodies all read it from Fx
##   r.float_depth(1.22, &"brine")  r.swim_top(0.6, &"water")  r.knock_down(depth, speed)  r.safe_fall()
##
## Real numbers on purpose (Sam): g from size and density, water 1000 kg/m3, brine (a salt seep, like the
## Dead Sea) 1240 kg/m3, a person 985 kg/m3 with full lungs, depth x speed > 0.8 m2/s knocks an adult off
## their feet in Earth gravity (flood safety tables), 7.7 m/s is the landing speed legs take (a 3 m drop on Earth).

const EARTH_G := 9.81
const BODY_DENSITY := 985.0          # kg/m3, a person with full lungs
const KNOCK_DV := 0.8                # m2/s: depth x speed that sweeps an adult off their feet at 1 g (flood research: 0.6-1.2)
const SAFE_LAND := 7.7               # m/s: the hardest landing the legs take without harm

## Liquids a water body can hold. density kg/m3, visc = how thick it is next to water (swimming and wading
## slow down with it), freeze / boil C at about one atmosphere, col = greybox tint.
const LIQUIDS := {
	&"water": {"label": "Water", "density": 1000.0, "visc": 1.0, "freeze": 0.0, "boil": 100.0, "col": Color("5d7f73")},
	&"brine": {"label": "Brine", "density": 1240.0, "visc": 1.6, "freeze": -21.0, "boil": 108.0, "col": Color("7f8f86")},
	&"methane": {"label": "Liquid methane", "density": 450.0, "visc": 0.12, "freeze": -182.0, "boil": -161.0, "col": Color("8b7a52")},
}

## The worlds. g from size and density (project rule): Tessaly 7.4, Pell 1.6. air = surface pressure next to
## sea level on Earth (0 = vacuum). temp = a mild day at the landing pads. ground = the plain's ground type.
const PROFILES := {
	&"tessaly": {"label": "Tessaly", "g": 7.4, "air": 1.0, "breathable": true, "temp": 23.0, "liquid": &"water", "ground": &"dust"},
	&"pell": {"label": "Pell", "g": 1.6, "air": 0.0, "breathable": false, "temp": -40.0, "liquid": &"", "ground": &"regolith"},
}

var key := &"tessaly"
var label := "Tessaly"
var g := 7.4
var air := 1.0
var breathable := true
var temp := 23.0
var liquid := &"water"               # the liquid lakes and rivers hold unless a body says otherwise
var ground := &"dust"


static func make(k: StringName, over := {}) -> WorldRules:
	var r := WorldRules.new()
	var d: Dictionary = PROFILES.get(k, PROFILES[&"tessaly"]).duplicate()
	d.merge(over, true)
	r.key = k
	r.label = d.get("label", String(k))
	r.g = d["g"]
	r.air = d["air"]
	r.breathable = d.get("breathable", r.air > 0.6)
	r.temp = d.get("temp", 15.0)
	r.liquid = d.get("liquid", &"water")
	r.ground = d.get("ground", &"dust")
	return r


static func liquid_of(l: StringName) -> Dictionary:
	return LIQUIDS.get(l, LIQUIDS[&"water"])


## Can this liquid lie open here? Not in a vacuum (it boils off), not frozen, not boiling.
func liquid_ok(l: StringName, at_temp := INF) -> bool:
	if air <= 0.0 or l == &"":
		return false
	var t := temp if at_temp == INF else at_temp
	var q := liquid_of(l)
	return t > q["freeze"] and t < q["boil"]


## Does a person float in it? Lighter liquids (methane) let you sink to the bed and walk there.
func floats_in(l: StringName) -> bool:
	return float(liquid_of(l)["density"]) > BODY_DENSITY


## How far under the surface a swimmer's feet hang. base is the depth in fresh water (the captain: 1.22 m,
## water at the shoulders). Denser liquid holds you higher (brine: chest out), the same fraction of the body
## stays under as the density ratio says.
func float_depth(base: float, l: StringName) -> float:
	var ratio := BODY_DENSITY / float(liquid_of(l)["density"])
	return base * clampf(ratio / (BODY_DENSITY / 1000.0), 0.55, 1.0)


## Swimming top speed in this liquid (thicker = slower).
func swim_top(base: float, l: StringName) -> float:
	return base / sqrt(maxf(float(liquid_of(l)["visc"]), 0.1))


## Wading speed kept in this liquid (water = 1).
func wade_k(l: StringName) -> float:
	return clampf(pow(float(liquid_of(l)["visc"]), -0.3), 0.4, 1.4)


## Will a current this fast at this depth sweep a person off their feet? Drag does not care about gravity but
## the grip of the boots does: in lighter gravity it takes less. size = body height / 1.8 m.
func knock_down(depth: float, speed: float, size := 1.0) -> bool:
	return depth * speed > KNOCK_DV * (g / EARTH_G) * size


## The highest drop the legs take without harm (m). Tessaly 4.0 m, Pell 18.5 m.
func safe_fall() -> float:
	return SAFE_LAND * SAFE_LAND / (2.0 * maxf(g, 0.1))


## How long a step takes to come down: low gravity lopes. 0 = normal walk, 1 = full lope (Pell).
func lope() -> float:
	return clampf((5.0 - g) / 3.4, 0.0, 1.0)


## Breath shows as fog in cold air.
func breath_fog(at_temp: float) -> bool:
	return air > 0.3 and at_temp < 5.0


## How hard wind pushes for the same speed (thin air pushes less).
func wind_k() -> float:
	return clampf(air, 0.0, 2.0)


func describe() -> String:
	return "%s  g %.1f  air %.2f  %d C  liquid %s  safe fall %.1f m" % [label, g, air, roundi(temp), liquid if liquid != &"" else "none", safe_fall()]
