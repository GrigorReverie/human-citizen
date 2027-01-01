class_name LandMoods
extends RefCounted
## What the air of each land feels like (12-31, Grigor picked "C: Temperature" of the three mood pictures). Data only:
## pixel/play/v3_mood.gd blends it as he crosses from one land into the next. A new land = one more entry; a land that has
## none gets PLAIN. Frost and heat shimmer come from the real air temperature on top of this, so a cold night frosts the
## picture anywhere and a hot noon makes any dry ground swim.
## sun, sky: what the two lights are multiplied by (keep near 1: it is the land's own colours that should show)
## haze: colour of the air, veil: how much of it lies over the far (upper) part of the picture, mist: how much lies on its low and
## wet ground, blown: how much loose snow or sand the wind drives along its ground
## dry: how much the heat shows over its ground (the lava has none: its heat comes from the lava itself, SightsAir)

const PLAIN := {"sun": Vector3(1, 1, 1), "sky": Vector3(1, 1, 1), "haze": Vector3(1, 0.95, 0.85), "veil": 0.0, "mist": 0.0, "blown": 0.0, "dry": 0.0}

const OF := {
	# home keeps the light it has: only a little of the desert's heat
	"home": {"haze": Vector3(1.0, 0.94, 0.80), "veil": 0.08, "dry": 0.6},
	"desert": {"sun": Vector3(1.02, 1.0, 0.95), "sky": Vector3(1.02, 1.0, 0.96), "haze": Vector3(1.0, 0.94, 0.78), "veil": 0.24, "blown": 0.16, "dry": 1.0},
	"dunes": {"sun": Vector3(1.04, 1.0, 0.93), "sky": Vector3(1.03, 1.0, 0.94), "haze": Vector3(1.0, 0.91, 0.72), "veil": 0.24, "blown": 0.30, "dry": 1.0},
	"salt": {"sun": Vector3(1.02, 1.01, 1.0), "sky": Vector3(0.98, 1.0, 1.03), "haze": Vector3(1.0, 0.99, 0.95), "veil": 0.24, "blown": 0.16, "dry": 1.0},
	"canyon": {"sun": Vector3(1.03, 0.98, 0.92), "sky": Vector3(1.02, 0.97, 0.96), "haze": Vector3(1.0, 0.72, 0.50), "veil": 0.18, "dry": 0.8},
	"high": {"sun": Vector3(0.98, 1.0, 1.03), "sky": Vector3(0.94, 0.99, 1.06), "haze": Vector3(0.80, 0.88, 0.96), "veil": 0.14, "mist": 0.28},
	"forest": {"sun": Vector3(0.97, 1.0, 0.98), "sky": Vector3(0.91, 1.0, 1.05), "haze": Vector3(0.70, 0.82, 0.84), "veil": 0.07, "mist": 0.46},
	"grass": {"sun": Vector3(1.02, 1.01, 0.95), "sky": Vector3(0.98, 1.0, 1.02), "haze": Vector3(0.98, 0.96, 0.80), "veil": 0.08, "dry": 0.3},
	"snow": {"sun": Vector3(0.95, 0.99, 1.04), "sky": Vector3(0.91, 0.98, 1.06), "haze": Vector3(0.84, 0.91, 0.99), "veil": 0.15, "blown": 0.34},
	"wetland": {"sun": Vector3(0.96, 1.01, 0.95), "sky": Vector3(0.94, 1.03, 1.0), "haze": Vector3(0.66, 0.76, 0.68), "veil": 0.07, "mist": 0.42},
	"coast": {"sun": Vector3(0.99, 1.01, 1.02), "sky": Vector3(0.95, 1.01, 1.05), "haze": Vector3(0.82, 0.92, 0.97), "veil": 0.14, "mist": 0.20},
	"jungle": {"sun": Vector3(0.99, 1.01, 0.97), "sky": Vector3(0.96, 1.03, 0.96), "haze": Vector3(0.86, 0.94, 0.72), "veil": 0.10, "mist": 0.40},
	"lava": {"sun": Vector3(1.03, 0.97, 0.93), "sky": Vector3(1.08, 0.95, 0.91), "haze": Vector3(0.66, 0.40, 0.30), "veil": 0.15},
}


## several lands at once, each with its share
static func mix(shares: Dictionary) -> Dictionary:
	var out := {}
	var all := 0.0
	for id in shares:
		all += float(shares[id])
	for k in PLAIN:
		var v: Variant = PLAIN[k] * 0.0
		if all <= 0.0:
			v = PLAIN[k]
		for id in shares:
			v += OF.get(id, {}).get(k, PLAIN[k]) * (float(shares[id]) / all)
		out[k] = v
	return out
