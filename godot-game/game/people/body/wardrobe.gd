class_name Wardrobe
extends RefCounted
## What can be worn and how the pieces get along. A piece is made once (blender/live_body/wardrobe.py), hangs on the
## skeleton, and from then on fits every move: a new look is a new list here, never a new set of pictures.

## slot of each piece; one piece per slot
const SLOT := {
	"cargo": "legs", "winter": "legs", "shirt": "shirt", "bomber": "top", "duster": "top", "parka": "top",
	"harness": "gear", "poncho": "over", "scarf": "neck", "goggles": "head", "furhood": "head", "rainhood": "head",
	"helmet": "head", "rucksack": "pack", "lifepack": "pack", "suit": "full"}
## whole looks
const LOOKS := {
	"own": ["cargo", "shirt", "bomber", "harness"],
	"light": ["cargo", "shirt"],
	"sand": ["cargo", "shirt", "duster", "scarf", "goggles"],
	"cold": ["winter", "shirt", "parka", "furhood"],
	"rain": ["cargo", "shirt", "bomber", "poncho", "rainhood"],
	"space": ["suit", "lifepack", "helmet"]}
const ALWAYS := ["skin", "hair", "boots", "gloves"]
## body parts (see blender/live_body/partclass.py): 1 head 2 torso 3 hips 4-5 upper arms 6-7 forearms 8-9 hands 10-11 thighs 12-13 shins 14-15 feet
const TORSO := 1 << 2
const HIPS := 1 << 3
const ARMS := 0xF0
const HANDS := 0x300
const LEGS := 0x3C00
const FEET := 0xC000
## what a piece hides of what lies under it: [piece or "skin" ... , parts, up to which height]
const COVERS := {
	"cargo": {"skin": [HIPS | LEGS, 9.0]}, "winter": {"skin": [HIPS | LEGS, 9.0]},
	"shirt": {"skin": [TORSO | HIPS | ARMS, 1.40]},
	"bomber": {"shirt": [ARMS | HIPS, 9.0]}, "duster": {"shirt": [ARMS | HIPS, 9.0]}, "parka": {"shirt": [TORSO | ARMS | HIPS, 9.0]},
	"suit": {"skin": [TORSO | HIPS | ARMS | LEGS, 1.46]},
	"gloves": {"skin": [HANDS, 9.0]}, "boots": {"skin": [FEET, 9.0]},
	"poncho": {"bomber": [TORSO | 0x32, 9.0], "duster": [0x2, 9.0], "harness": [TORSO, 9.0]}}
## how long putting a slot's piece on takes, and what his hands do meanwhile
const DON := {"top": 1.5, "over": 1.1, "full": 2.2, "legs": 1.5, "head": 0.8, "neck": 0.9, "gear": 1.1, "pack": 1.0, "shirt": 1.2}
## how much wind each piece catches, how warm and how dry it keeps him (0..1)
const FEEL := {
	"bomber": [0.25, 0.45, 0.3], "duster": [0.8, 0.3, 0.3], "parka": [0.45, 1.0, 0.5], "poncho": [1.0, 0.1, 1.0], "scarf": [0.1, 0.1, 0.0],
	"furhood": [0.05, 0.3, 0.3], "rainhood": [0.05, 0.05, 0.5], "suit": [0.2, 0.9, 1.0], "helmet": [0.0, 0.1, 0.5], "goggles": [0.0, 0.0, 0.0]}
## boots and gloves take the colour of what they are worn with
const TINTS := {"suit": {"boots": Color(0.78, 0.78, 0.76, 0.85), "gloves": Color(0.80, 0.80, 0.78, 0.9)}, "parka": {"gloves": Color(0.17, 0.17, 0.2, 0.9)}}


static func feel(worn: Array, k: int) -> float:
	var s := 0.0
	for p in worn:
		if FEEL.has(p):
			s += FEEL[p][k]
	return clampf(s, 0.0, 1.0)


## [parts hidden, up to which height] of a piece, given all that is worn
static func hidden(piece: String, worn: Array) -> Array:
	var m := 0
	var top := 0.0
	for w in worn:
		if COVERS.has(w) and COVERS[w].has(piece):
			m |= int(COVERS[w][piece][0])
			top = maxf(top, float(COVERS[w][piece][1]))
	return [m, top if m != 0 else 9.0]


static func tint(piece: String, worn: Array) -> Color:
	for w in worn:
		if TINTS.has(w) and TINTS[w].has(piece):
			return TINTS[w][piece]
	return Color(0, 0, 0, 0)
