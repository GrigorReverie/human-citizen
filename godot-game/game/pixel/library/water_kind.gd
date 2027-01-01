class_name WaterKind
extends RefCounted
## Which water can be drunk (01-01, Grigor: "when it's a creek, clear water, yes, but if it is dirty water or things like that,
## I shouldn't be able to drink it. And if I do, maybe I poison myself, so I should be careful about what I do"). One rule a
## player can learn by looking: running water is clear and safe, standing water is brown and not. ground.gdshader (murk)
## draws the same: change both.
##   clean   creeks and rivers, falls, melting ice, Halden's well
##   dirty   standing pools, the waters of the swamp, and the home creek while heavy rain washes the banks into it
##   none    the sea and salt pools, hot springs, mud, lava: nothing to drink there at all
const CLEAN := "clean"
const DIRTY := "dirty"
const NONE := "none"
const EDGE := 0.06               # metres of water from which it counts
const SWAMP := 0.7               # PlanetRecipe.LANDS "feel" mud: from here even its rivers are brown
const RAIN := 0.5                # how soaked the land is when the creek turns brown (V3Surface._soaked)
const POOL_R := 50.0             # the seep pool: round its middle the water stands


## the water right at a spot: clean, dirty, none (undrinkable) or "" where it is dry
static func at(main, x: float, z: float) -> String:
	var pl = main.ground.planet
	if pl != null and main.ground.planet_w(x, z) >= 1.0:
		var si: PlanetSights = pl.sights
		var l: String = si.liquid_at(x, z)
		if l == "" or l == "dry":
			return ""
		if l == "ice":
			return CLEAN
		if l != "water":
			return NONE
		var g: Vector4 = pl.ground(x, z)
		if g.w < EDGE:
			return ""
		if g.x <= PlanetRecipe.SEA_Y + 0.05:
			return NONE
		if pl.feel(x, z).y > SWAMP:
			return DIRTY
		if si.liquid(x, z)[1] > 0.0:
			return CLEAN                  # (a sight's water: falls, a mountain lake fed by them)
		return CLEAN if runs(si, x, z) else DIRTY
	if main.ground.kinds_at(x, z).g <= EDGE:
		return ""
	if Vector2(x, z).distance_to(ValleyMap.POOL) < POOL_R:
		return DIRTY
	var play = main.get("play")
	return DIRTY if play != null and play.on("surface") and float(play.surface._soaked) > RAIN else CLEAN


## is this a river's or a creek's own water (and not a pool beside it)?
static func runs(si: PlanetSights, x: float, z: float) -> bool:
	var r := si.line(x, z, false)
	if r.y > 0.05 and absf(r.x) < r.y * PlanetSights.RV_W * 1.2 + 2.5:
		return true
	r = si.line(x, z, true)
	return r.y > 0.05 and absf(r.x) < r.y * PlanetSights.CK_W * 1.2 + 2.5


## what he could drink where he stands: the water he is in, else the nearest within arm's reach of the bank (r metres).
## Nothing beside lava. {"what": clean / dirty / none / "", "at": where}
static func reach(main, p: Vector2, r := 3.0) -> Dictionary:
	var best := {"what": "", "at": p}
	var hot: bool = main.ground.planet != null and main.ground.planet_w(p.x, p.y) >= 1.0
	for ring in [0.0, r * 0.5, r]:
		for i in (1 if ring == 0.0 else 8):
			var q: Vector2 = p + Vector2.from_angle(TAU * i / 8.0) * ring
			if hot and main.ground.planet.sights.liquid_at(q.x, q.y) == "lava":
				return {"what": "", "at": p}
			if best["what"] in ["", NONE] or best["what"] == DIRTY and best.get("ring", 0.0) == ring and ring > 0.0:
				var w := at(main, q.x, q.y)
				if w != "" and (best["what"] == "" or w != NONE):
					best = {"what": w, "at": q, "ring": ring}
	return best
