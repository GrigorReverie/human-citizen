class_name GroundKits
extends RefCounted
## What lies on the ground, as layers a world picks from (01-01, Grigor: "always consider modularity, layering and other
## aspects so we can add it all to the library"). A sheet is a picture of one kind of ground without a land's colour in it
## (blender/pixel_ground/sheets.py draws them); a land lays sheets over each other and tints them with its own paint.
##
## A new world: give its lands a line in COVER. A new kind of ground: a function in sheets.py, and its name here.

## in the order they lie in the picture (pixel/ground/sheets.bin, GS_ in ground_detail.gdshaderinc): the colour it has of its
## own, and how much of that stays when a land tints it
const SHEETS := [
	["turf", Color(0.40, 0.50, 0.22), 0.10],       # short green grass, clover, a straw here and there
	["litter", Color(0.45, 0.33, 0.20), 0.62],     # fallen leaves of several autumns, twigs
	["pine", Color(0.40, 0.37, 0.22), 0.34],       # needles, moss, cones, twigs
	["soil", Color(0.47, 0.36, 0.25), 0.55],       # bare earth, crumbs, root threads
	["stones", Color(0.56, 0.53, 0.49), 0.35],     # loose stones on each other
	["rock", Color(0.56, 0.53, 0.49), 0.25],       # bedrock in worn slabs, lichen
	["thatch", Color(0.64, 0.55, 0.33), 0.30],     # tall dry grass in clumps
	["crust", Color(0.82, 0.81, 0.79), 0.15],      # salt, ice, dried lime
]

## what a land lays down, 0..1 each: [how much of its grass is tall and dry (not short and green), how much of what has
## fallen under its trees is needles and moss (not leaves), how stony its bare spots are (not earth), crust]
const COVER := {
	"desert": [1.0, 0.0, 0.6, 0.0],
	"dunes": [1.0, 0.0, 0.0, 0.0],
	"salt": [1.0, 0.0, 0.2, 1.0],
	"canyon": [1.0, 0.0, 0.8, 0.0],
	"high": [0.62, 0.0, 1.0, 0.0],
	"forest": [0.10, 0.55, 0.15, 0.0],
	"grass": [0.78, 0.0, 0.10, 0.0],
	"snow": [0.5, 0.0, 0.5, 0.0],
	"wetland": [0.30, 0.1, 0.0, 0.0],
	"coast": [0.95, 0.0, 0.2, 0.0],
	"jungle": [0.0, 0.12, 0.05, 0.0],
	"lava": [0.8, 0.0, 1.0, 0.0],
}


static func cover(land: String) -> Array:
	return (COVER.get(land, [0.5, 0.0, 0.3, 0.0]) as Array).map(func(v): return int(v * 255.0))


## for the ground shader: every sheet's own colour and how much of it stays
static func own() -> PackedVector4Array:
	var o := PackedVector4Array()
	for s in SHEETS:
		o.append(Vector4(s[1].r, s[1].g, s[1].b, s[2]))
	return o
