class_name GroundKind
extends RefCounted
## What the ground is at a spot, for everything that touches it: boots, hooves, tyres, dust, the sound of a step, how hard it
## is to walk in (01-01, Grigor: "I want the footprints, the effect of footprints, the effect of walking and things like that
## to be more distinguishable between biomes and especially between different surfaces"). One reading for all of them, so a
## print, its dust and its sound always agree. It follows what ground.gdshader draws there.
##
##   var g := GroundKind.at(main, x, z)
##   g.kind     the one it mostly is (the list below)          g.dust   the colour of its dust (a shade paler than it lies)
##   g.<share>  hard pad pack salt red ash litter grass mud snow soak, 0..1       g.wet   metres of water
## A new kind of ground: a line in KINDS, its marks in ground.gdshader (step_look), its dust in V3Steps._kick.

const SAND := 0
const PACK := 1          # trodden earth, the town, roads
const SALT := 2
const ASH := 3
const LITTER := 4        # fallen leaves and needles
const GRASS := 5
const MUD := 6
const SNOW := 7
const HARD := 8          # concrete, paving, bare rock: takes no print, only what the boots bring along
const RED := 9           # the canyon lands: a thin skin of red sand on stone
const NAMES := ["sand", "pack", "salt", "ash", "litter", "grass", "mud", "snow", "hard", "red"]
## pace: what a walk keeps of its speed; in: metres a boot sinks; gait: the walk that is drawn for it (MoveBook)
const KINDS := [
	{"pace": 1.0, "in": 0.0, "gait": &"", "coat": &""},            # (Halden's sand is firm enough; the dune sea's is not: V3Steps.going)
	{"pace": 1.0, "in": 0.0, "gait": &"", "coat": &""},
	{"pace": 1.0, "in": 0.0, "gait": &"", "coat": &"salt"},
	{"pace": 0.88, "in": 0.05, "gait": &"sand", "coat": &"ash"},
	{"pace": 0.97, "in": 0.0, "gait": &"", "coat": &""},
	{"pace": 0.98, "in": 0.0, "gait": &"", "coat": &""},
	{"pace": 1.0, "in": 0.0, "gait": &"", "coat": &""},          # (mud and snow have their own rules: V3Surface, V3Snow)
	{"pace": 1.0, "in": 0.0, "gait": &"", "coat": &""},
	{"pace": 1.0, "in": 0.0, "gait": &"", "coat": &""},
	{"pace": 1.0, "in": 0.0, "gait": &"", "coat": &"red"},
]


static func at(main, x: float, z: float) -> Dictionary:
	var gr = main.ground
	var k: Color = gr.kinds_at(x, z)
	var pl = gr.planet
	var far: bool = pl != null and gr.planet_w(x, z) >= 1.0
	var tint: float = gr.tint_at(x, z)
	var pad := 1.0 if maxf(absf(x), absf(z)) < 32.5 else 0.0
	var g := {"kind": SAND, "pad": pad, "hard": maxf(pad, smoothstep(0.45, 0.8, k.b)), "wet": k.g * 2.0, "deep": 0.0,
			"pack": 0.0, "salt": maxf(tint, 0.0), "red": maxf(-tint, 0.0), "ash": 0.0, "litter": 0.0, "grass": 0.0, "mud": 0.0, "snow": 0.0, "soak": 0.0}
	var play = main.get("play")
	if play != null and play.on("surface"):
		g.mud = smoothstep(0.2, 0.5, play.surface.mud_at(x, z))
		g.soak = smoothstep(0.25, 0.7, float(play.surface._soaked))
	var paint := Color.WHITE
	var much := 0.0
	if far:
		var f: Vector4 = pl.feel(x, z)
		var gv: Vector2 = pl.grove(x, z)
		g.snow = pl.snow_at(x, z)
		g.ash = smoothstep(0.3, 0.7, f.z)
		if g.ash > 0.0 and pl.sights.has_method("ash"):
			g.ash = pl.sights.ash(x, z)
		g.litter = f.w * smoothstep(0.10, 0.70, gv.x)
		g.grass = grass_of(f.x, gv) * (1.0 - g.litter * 0.7)
		if f.x + f.w > 0.05:                  # the beach along the sea is sand in every land
			var w: Vector4 = pl.ground(x, z)
			if w.x + w.w < PlanetRecipe.SEA_Y + 0.3:
				var inland := smoothstep(2.0, 3.4, -w.w)
				g.grass *= inland
				g.litter *= inland
		var l: Dictionary = pl.land_at(x, z)
		g.deep = 1.0 if l["id"] == "dunes" else 0.0
		paint = Color(String(l["col"]))
		much = float(l["paint"])
	else:
		var lawn := smoothstep(ValleyMap.CLEARING_R + 6.0, ValleyMap.CLEARING_R - 10.0, Vector2(x, z).distance_to(ValleyMap.CLEARING))
		g.grass = lawn
		g.litter = smoothstep(0.25, 0.75, k.r) * (1.0 - lawn)
		g.pack = maxf(k.a * 0.9, 0.7 if Rect2(ValleyMap.OUTPOST).grow(6.0).has_point(Vector2(x, z)) else 0.0)
	var give: float = (1.0 - g.hard) * (1.0 - g.snow)
	g.mud *= give
	for n in ["pack", "salt", "ash", "litter", "grass"]:
		g[n] *= give * (1.0 - g.mud)
	# the one it mostly is
	if g.hard > 0.5:
		g.kind = HARD
	elif g.snow > 0.4:
		g.kind = SNOW
	elif g.mud > 0.5:
		g.kind = MUD
	elif g.ash > 0.35:
		g.kind = ASH
	elif g.litter > 0.35:
		g.kind = LITTER
	elif g.grass > 0.45:
		g.kind = GRASS
	elif g.salt > 0.4:
		g.kind = SALT
	elif g.red > 0.4:
		g.kind = RED
	elif g.pack > 0.45:
		g.kind = PACK
	g["dust"] = GroundSpray.SAND.lerp(paint * 1.14, much * 0.85).lerp(GroundSpray.EARTH, g.pack).lerp(GroundSpray.RED, g.red) \
			.lerp(GroundSpray.SALT, g.salt).lerp(GroundSpray.ASH[0], g.ash)
	return g


## how much of the ground its grass covers (land_grass in land.gdshaderinc: the same)
static func grass_of(f: float, gv: Vector2) -> float:
	return smoothstep(0.08, 0.50, f * 1.1 + (gv.y - 0.5) * 0.5 - gv.x * 0.10)
