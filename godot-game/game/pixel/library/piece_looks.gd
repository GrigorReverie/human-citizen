class_name PieceLooks
extends RefCounted
## One drawn thing, many of it (Grigor 01-01: "building base things and then adding layers (even if multiple) on top to create
## variety"). A piece is laid in up to four layers:
##   base    its picture, plain
##   paint   a colour over its bare metal or wall. Rust, lettering, timber and glass keep their own (piece_body, px_paint)
##   wear    rust [0..1] and dust [0..1]: runs of rust, sun-faded patches, sand blown against its foot. Nothing is drawn
##           for these two, so they cost no memory and every spot wears its own way
##   with    extras: pictures laid over it (blender/pixel_town/extras.py), as many as one likes
## A recipe line may say all of it: ["town_tank", 72, -6, {"paint": "green", "rust": 0.5, "dust": 0.6, "with": ["band", "stairs"]}].
## What it leaves out is picked from KINDS by where the thing stands, so a generated town gets its variety by itself, and
## the same thing looks the same every time. {"plain": true} = the bare picture.

## Rocks have layers of their own:
##   stone   what they are made of (STONES): the drawing's light and dark stay, its stone changes
##   cover   what lies on top of them (COVERS) and how much [0..1]: ["moss", 0.6]
## So one drawn mesa, arch or cliff stands in any land: LandKits "great" says which, in what.

const STONES := {
	"salt": Color(0.66, 0.64, 0.60), "chalk": Color(0.80, 0.74, 0.60), "granite": Color(0.42, 0.43, 0.42), "basalt": Color(0.13, 0.13, 0.15),
	"slate": Color(0.32, 0.35, 0.40), "rust": Color(0.60, 0.34, 0.24), "jade": Color(0.40, 0.50, 0.42),
}
const COVERS := ["moss", "snow", "sand"]

## a little faded, as paint gets in the desert
const PAINTS := {
	"green": Color(0.37, 0.50, 0.33), "yellow": Color(0.74, 0.57, 0.27), "blue": Color(0.27, 0.43, 0.56),
	"red": Color(0.66, 0.30, 0.21), "cream": Color(0.80, 0.73, 0.58), "teal": Color(0.28, 0.50, 0.47), "white": Color(0.82, 0.81, 0.76),
}

## what a thing may wear when nobody says: lists to pick one from ("" = none)
const KINDS := {
	"town_tank": {"paint": ["green", "yellow", "blue", "cream", "red", ""], "rust": [0.3, 0.9], "dust": [0.4, 0.9],
		"with": [["band"], ["num"], ["band", "stairs"], ["num", "pipes"], ["band", "mast"], ["stairs", "num", "mast"], ["pipes"]]},
	"farm_silo": {"paint": ["blue", "green", "yellow", "", "red"], "rust": [0.2, 0.8], "dust": [0.3, 0.8], "with": [["band"], []]},
	"farm_tank": {"paint": ["green", "blue", ""], "rust": [0.2, 0.8], "dust": [0.3, 0.8]},
	"town_shed": {"with": [["strips"], ["ridge"], ["solar"], ["domes"]], "rust": [0.1, 0.7], "dust": [0.2, 0.7]},
	"town_garage": {"with": [["ridge"], ["domes"], ["strips"], ["solar"]], "rust": [0.1, 0.5], "dust": [0.2, 0.7]},
}


## {paint: Color (alpha 0 = none), rust, dust, with: [ids]} for this thing at this spot
static func of(id: String, p: Vector3, said: Dictionary) -> Dictionary:
	if said.get("plain", false):
		return {}
	var k: Dictionary = KINDS.get(id, {})
	if said.has("stone") or said.has("cover"):
		# (the stone rides as a paint below nothing, the cover where rust and dust would: PixelPieces.add, piece_body)
		var st: Color = STONES.get(said.get("stone", ""), Color(0, 0, 0))
		var cv: Array = said.get("cover", ["", 0.0])
		var ci := COVERS.find(cv[0])
		return {"paint": Color(-st.r, -st.g, -st.b), "rust": 0.0 if ci < 0 or cv[1] <= 0.0 else (ci * 5.0 + clampf(ceilf(float(cv[1]) * 5.0), 1.0, 5.0)) / 15.0, "dust": float(said.get("dust", 0.0)), "with": [], "stone": true}
	if k.is_empty() and not (said.has("paint") or said.has("rust") or said.has("dust") or said.has("with")):
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, roundi(p.x * 2.0), roundi(p.z * 2.0)])
	var pick := func(l: Array): return l[rng.randi() % l.size()] if not l.is_empty() else ""
	var name: String = pick.call(k.get("paint", []))
	var exs: Variant = pick.call(k.get("with", []))
	var r: Array = k.get("rust", [0.0, 0.0])
	var d: Array = k.get("dust", [0.0, 0.0])
	var rust: float = rng.randf_range(r[0], r[1])
	var dust: float = rng.randf_range(d[0], d[1])
	name = said.get("paint", name)
	var c: Color = PAINTS.get(name, Color(0, 0, 0, 0))
	if c.a > 0.0:
		c = c.darkened(rng.randf_range(0.0, 0.10)).lerp(Color(0.72, 0.62, 0.48), rng.randf_range(0.0, 0.10))      # (no two tins alike)
		c.a = 1.0
	var out := []
	for e in said.get("with", exs if exs is Array else []):
		out.append(id + "." + str(e))
	return {"paint": c, "rust": float(said.get("rust", rust)), "dust": float(said.get("dust", dust)), "with": out}
