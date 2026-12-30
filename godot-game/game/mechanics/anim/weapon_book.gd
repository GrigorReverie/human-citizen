class_name WeaponBook
extends RefCounted
## Every weapon anyone can carry, and the set of body moves it is held with (Grigor 2026-12-23: "one weapon for now but
## eventually there will be a variety"). The captain, the crew and the raiders all read this one table.
## A new pistol: its model in blender/pixel_weapons/gunlib.py, one render run (run_looks.sh) and one line in KINDS.
## A long gun also needs its own two-handed moves: a new entry in SETS (its own prefix) baked by gunmoves.py.
## Pictures: people/captain/guns/<kind>/<look>/ (look = captain, a suit, or crew_<name>): <prefix><move> = the person with
## it in hand; h_<move> = the holster with the weapon in it, a small layer over any of the person's normal moves.
## Taste (Grigor 12-23, on the Kestrel): "modern but not too out there".

const KINDS := {
	"kestrel": {"name": "Kestrel sidearm", "item": "sidearm", "set": "pistol", "flash": 1.35, "tracer": 0.05},
}

## what the body does with it. fall = what to show when a look has no picture of that move
const SETS := {
	"pistol": {
		"draw": "g_draw", "ready": "g_ready", "aim": "g_fire", "reload": "g_reload", "walk_aim": "g_walk", "walk": "g_rwalk",
		"run": "g_run", "crouch": "g_crouch", "lowrun": "g_lowrun", "kneel": "g_kneel", "kneel_reload": "g_kreload",
	},
}
const FALL := {"g_lowrun": "g_crouch", "g_rwalk": "g_walk", "g_kreload": "g_kneel", "g_draw": "g_ready", "g_ready": "g_fire"}
## without any weapon pictures (not fetched yet): the normal move
const PLAIN := {"g_walk": "walk", "g_rwalk": "walk", "g_run": "run", "g_crouch": "crouch", "g_lowrun": "crouch", "g_kneel": "kneel", "g_kreload": "kneel"}
const KICK_S := 0.24             ## the kick: frames 1..3 of the aim and kneel moves


static func has(kind: String) -> bool:
	return KINDS.has(kind)


static func move(kind: String, act: String) -> String:
	return SETS[KINDS[kind]["set"]][act]


## the weapon an item in the pack is ("" = the item is no weapon)
static func of_item(item: String) -> String:
	for k in KINDS:
		if KINDS[k]["item"] == item:
			return k
	return ""


static func dir(kind: String, look: String) -> String:
	return "guns/%s/%s/" % [kind, look]


## the small pack a look's in-hand pictures ride in on the phone (OutfitPack), and a picture that proves it is there
static func pack(kind: String, look: String) -> String:
	return "gun_%s_%s" % [kind, look]
