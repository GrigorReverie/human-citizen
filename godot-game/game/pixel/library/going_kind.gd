class_name GoingKind
extends RefCounted
## What the ground does to whatever drives on it: how hard it holds a tyre, how soft it is, what it costs to plough through.
## One row for each kind of ground (GroundKind says which is where); a spot is a mix of them, so nothing changes at a line.
##
##   var g := GoingKind.at(main, x, z)          one row, for DriveBody.step
##   GoingKind.pace(g)                          what someone who drives with care keeps of their speed there
##
## grip: how hard it holds (1 = its own weight); give: how much slip before it lets go; slide: what is left of the grip then;
## roll: what rolling costs; soft: how far wheels sink; cling: what ploughing costs; thick: what speed costs; rough: how it shakes her.
## A new world sets its own: GoingKind.own({"sand": {"soft": 0.7}, "salt": {"grip": 0.4}}) changes only what it names, own({}) goes back.

const ROWS := {
	"hard": {"grip": 1.2, "give": 1.0, "slide": 0.78, "roll": 0.012, "soft": 0.0, "cling": 0.0, "thick": 0.0, "rough": 0.0},            # concrete, paving, bare rock
	"pack": {"grip": 1.04, "give": 1.5, "slide": 0.82, "roll": 0.018, "soft": 0.0, "cling": 0.0, "thick": 0.0, "rough": 0.3},            # roads and trodden earth
	"sand": {"grip": 0.82, "give": 2.0, "slide": 0.88, "roll": 0.04, "soft": 0.3, "cling": 0.34, "thick": 0.0, "rough": 0.25},
	"dune": {"grip": 0.58, "give": 2.4, "slide": 0.9, "roll": 0.06, "soft": 0.6, "cling": 0.42, "thick": 0.05, "rough": 0.15},            # the deep sand of a dune sea: soft, and worst where the wind has just laid it
	"salt": {"grip": 0.86, "give": 1.4, "slide": 0.8, "roll": 0.016, "soft": 0.04, "cling": 0.2, "thick": 0.0, "rough": 0.12},
	"ash": {"grip": 0.58, "give": 2.2, "slide": 0.88, "roll": 0.05, "soft": 0.5, "cling": 0.36, "thick": 0.0, "rough": 0.15},
	"litter": {"grip": 0.6, "give": 1.9, "slide": 0.84, "roll": 0.035, "soft": 0.15, "cling": 0.3, "thick": 0.0, "rough": 0.4},            # leaves and needles
	"grass": {"grip": 0.74, "give": 1.8, "slide": 0.82, "roll": 0.035, "soft": 0.14, "cling": 0.3, "thick": 0.0, "rough": 0.4},
	"mud": {"grip": 0.5, "give": 2.4, "slide": 0.62, "roll": 0.06, "soft": 1.0, "cling": 0.52, "thick": 0.28, "rough": 0.2},
	"snow": {"grip": 0.36, "give": 2.2, "slide": 0.8, "roll": 0.05, "soft": 0.4, "cling": 0.4, "thick": 0.08, "rough": 0.1},
	"red": {"grip": 0.84, "give": 1.7, "slide": 0.84, "roll": 0.025, "soft": 0.1, "cling": 0.3, "thick": 0.0, "rough": 0.45},
}
const PARTS := ["grip", "give", "slide", "roll", "soft", "cling", "thick", "rough"]
## GroundKind's shares in the order they lie over each other, and the row each one is
const OVER := [["pack", "pack"], ["salt", "salt"], ["red", "red"], ["ash", "ash"], ["litter", "litter"], ["grass", "grass"], ["mud", "mud"], ["snow", "snow"], ["hard", "hard"]]

static var _rows := {}                # this world's own, worked out from ROWS
static var _noise: FastNoiseLite


## this world's own ground: {row: {part: value}}
static func own(changes: Dictionary) -> void:
	_rows = {}
	for r in ROWS:
		_rows[r] = ROWS[r].duplicate()
		for p in changes.get(r, {}):
			_rows[r][p] = float(changes[r][p])


static func row(name: String) -> Dictionary:
	return _rows[name] if _rows.has(name) else ROWS[name]


static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	if k <= 0.0:
		return a
	if k >= 1.0:
		return b
	var o := {}
	for p in PARTS:
		o[p] = lerpf(a[p], b[p], k)
	return o


## the ground at a spot. g = GroundKind.at() there, when the caller has it already
static func at(main, x: float, z: float, g: Dictionary = {}) -> Dictionary:
	if g.is_empty():
		g = GroundKind.at(main, x, z)
	var o := mix(row("sand"), row("dune"), float(g["deep"]))
	for e in OVER:
		o = mix(o, row(e[1]), float(g[e[0]]))
	var soak: float = g["soak"]
	if float(o["soft"]) < 0.03 and soak < 0.05:
		return o
	o = o.duplicate()
	# no soft ground is the same all over: firm ridges, and here and there a hole that takes her
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		_noise.frequency = 0.075
		_noise.fractal_octaves = 2
	o["soft"] = clampf(float(o["soft"]) * (0.95 + 0.75 * _noise.get_noise_2d(x, z)), 0.0, 1.0)
	# rain: bare earth goes greasy and soft, sand only packs tighter
	if soak > 0.0:
		var earth: float = maxf(float(g["pack"]) * 0.5, maxf(float(g["grass"]), float(g["litter"]))) * soak
		o["grip"] = lerpf(o["grip"], float(o["grip"]) * 0.72, earth)
		o["soft"] = lerpf(o["soft"], maxf(o["soft"], 0.4), earth)
		if float(g["hard"]) < 0.5 and g["kind"] == GroundKind.SAND:
			o["soft"] *= 1.0 - 0.6 * soak
	return o


## how fast someone who knows the road takes it, against a good one (0.3 .. 1): the trucks on their rounds
static func pace(g: Dictionary) -> float:
	return clampf(1.06 - float(g["soft"]) * 0.55 - float(g["thick"]) * 0.8 - maxf(0.0, 0.75 - float(g["grip"])) * 0.5, 0.3, 1.0)
