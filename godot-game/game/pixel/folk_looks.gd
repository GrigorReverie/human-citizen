class_name FolkLooks
extends RefCounted
## What the people of each world wear (Grigor 12-21 23:20Z: a planet's clothing belongs to that planet, and is never
## made up for another one, unless they are travellers from there). A person has a HOME; their clothes always come from
## their home's wardrobe, wherever they are standing. A home without a wardrobe yet gives "" (the older recoloured body).
## Pictures: people/captain/<look>/ (idle, walk; the mechanic also kneels), one download pack per wardrobe.
## Made by blender/pixel_folk (pieces.py = the mix-and-match clothes, people.py = who wears which).

## home -> its wardrobe. "region" is for later towns: the desert's clothes are light and wrapped against sand and sun
const WARDROBE := {
	"tessaly": {
		"pack": "folk_tessaly_desert", "region": "desert",
		"looks": {
			"a1": ["m", "wind"], "a2": ["w", "wind"], "a3": ["m", "wind"], "a4": ["w", "wind"],
			"b1": ["m", "vest"], "b4": ["w", "vest"],
			"c1": ["m", "sail"], "c2": ["w", "sail"], "c3": ["w", "sail"], "c4": ["w", "sail"],
			"d1": ["m", "wind"], "d2": ["w", "wind"],
		},
	},
}
const ROOT := "folk_"
## the moves in the first pack; everything else each look does is in its own moves_pack
const BASE := ["idle", "walk", "kneel"]


## the look's folder under people/captain/
static func id(home: String, k: String) -> String:
	return ROOT + home + "/" + k


static func is_look(o: String) -> bool:
	return pack_of(o) != ""


static func pack_of(o: String) -> String:
	if not o.begins_with(ROOT) or not o.contains("/"):
		return ""
	var w: Dictionary = WARDROBE.get(o.get_slice("/", 0).trim_prefix(ROOT), {})
	return String(w["pack"]) if not w.is_empty() and w["looks"].has(o.get_slice("/", 1)) else ""


static func moves_pack(o: String) -> String:
	return o.replace("/", "_") + "_moves"


## everything the people of this home wear ([] = no wardrobe drawn yet)
static func of_home(home: String) -> Array:
	var out := []
	if WARDROBE.has(home):
		for k in WARDROBE[home]["looks"]:
			out.append(id(home, k))
	return out


## someone new from this home. used = looks already out there: the least worn one is picked, so neighbours differ
static func pick(home: String, rng: RandomNumberGenerator, used := {}) -> String:
	var all := of_home(home)
	if all.is_empty():
		return ""
	var least := 1 << 30
	for o in all:
		least = mini(least, int(used.get(o, 0)))
	var free := all.filter(func(o: String) -> bool: return int(used.get(o, 0)) == least)
	return free[rng.randi() % free.size()]


## a crowd for a place: mostly people from here, now and then a traveller in their own world's clothes
static func home_for(place: String, travellers: Array, rng: RandomNumberGenerator, odds := 0.08) -> String:
	var from := travellers.filter(func(h: String) -> bool: return h != place and WARDROBE.has(h))
	return from[rng.randi() % from.size()] if not from.is_empty() and rng.randf() < odds else place
