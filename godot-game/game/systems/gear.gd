class_name Gear
extends RefCounted
## What the captain wears, and the three gear lockers aboard (ported from the old gear rules): Clothes, Spacesuit
## and Armour lockers. A suit seals only when top, legs and helmet are one set of the same family (ps spacesuit,
## ar armour, em hazmat emergency); gloves and boots do not count. A sealed suit carries air: it lasts while there
## is no air outside, and an O2 canister tops it up. Heavy armour slows him (the kg add to the felt weight).

const SLOTS := ["top", "legs", "helmet", "gloves", "boots", "armour"]
## id -> [name, slot, family, kg]
const PIECES := {
	"cl_top": ["Bomber jacket and shirt", "top", "cl", 1.2], "cl_legs": ["Cargo pants", "legs", "cl", 0.7],
	"cl_boots": ["Boots", "boots", "cl", 1.0],
	"ps_top": ["Suit torso", "top", "ps", 3.5], "ps_legs": ["Suit legs", "legs", "ps", 2.6],
	"ps_helmet": ["Suit helmet", "helmet", "ps", 1.6], "ps_gloves": ["Suit gloves", "gloves", "ps", 0.4],
	"ps_boots": ["Suit boots", "boots", "ps", 1.4],
	"em_top": ["Hazmat torso", "top", "em", 2.8], "em_legs": ["Hazmat legs", "legs", "em", 2.0],
	"em_helmet": ["Hazmat hood", "helmet", "em", 0.9],
	"ar_top": ["Plate chest", "top", "ar", 5.5], "ar_legs": ["Plate greaves", "legs", "ar", 3.8],
	"ar_helmet": ["Plate helm", "helmet", "ar", 1.8], "ar_plate": ["Plate cuirass", "armour", "ar", 4.0],
}
const SEALING := ["ps", "ar", "em"]
const AIR_SECONDS := 540.0          # a full suit tank, nine minutes
const LOCKERS := {"wardrobe": ["Clothes locker", ["cl"]], "helmets": ["Spacesuit locker", ["ps", "em"]], "armoury": ["Armour locker", ["ar"]]}

var worn := {"top": "cl_top", "legs": "cl_legs", "boots": "cl_boots"}
var lockers := {}                   # key -> Array of piece ids
var suit_air := 1.0


func _init() -> void:
	for k in LOCKERS:
		lockers[k] = []
	for id in ["ps_top", "ps_legs", "ps_helmet", "ps_gloves", "ps_boots", "em_top", "em_legs", "em_helmet"]:
		lockers["helmets"].append(id)
	for id in ["ar_top", "ar_legs", "ar_helmet", "ar_plate"]:
		lockers["armoury"].append(id)


static func family(id: String) -> String:
	return String(PIECES[id][2])


func locker_of(id: String) -> String:
	var f := family(id)
	for k in LOCKERS:
		if (LOCKERS[k][1] as Array).has(f):
			return k
	return "wardrobe"


## put a piece on: what was in that slot goes back to its locker
func wear(id: String) -> bool:
	if not PIECES.has(id):
		return false
	var key := locker_of(id)
	if not (lockers[key] as Array).has(id) and worn.get(PIECES[id][1], "") != id:
		return false
	var slot: String = PIECES[id][1]
	if worn.has(slot):
		lockers[locker_of(worn[slot])].append(worn[slot])
	(lockers[key] as Array).erase(id)
	worn[slot] = id
	return true


func strip(slot: String) -> bool:
	if not worn.has(slot):
		return false
	lockers[locker_of(worn[slot])].append(worn[slot])
	worn.erase(slot)
	return true


## wear a whole family set that the lockers hold: "ps", "em", "ar" or "cl"; returns how many pieces went on
func wear_set(fam: String) -> int:
	var n := 0
	for id in PIECES:
		if family(id) != fam:
			continue
		var slot: String = PIECES[id][1]
		if worn.get(slot, "") == id:
			continue
		if (lockers[locker_of(id)] as Array).has(id) and wear(id):
			n += 1
	return n


func set_of() -> String:
	var f := ""
	for slot in ["top", "legs", "helmet"]:
		if not worn.has(slot):
			return ""
		var ff := family(worn[slot])
		if f != "" and ff != f:
			return ""
		f = ff
	return f if SEALING.has(f) else ""


func sealed() -> bool:
	return set_of() != ""


func kg() -> float:
	var k := 0.0
	for slot in worn:
		k += float(PIECES[worn[slot]][3])
	return k


func outfit_line() -> String:
	var bits := []
	for slot in SLOTS:
		if worn.has(slot):
			bits.append(String(PIECES[worn[slot]][0]))
	var s := set_of()
	return ", ".join(bits) + ("  [sealed %s]" % s if s != "" else "")


## no air outside: a sealed suit lives off its tank; returns true while he can breathe
func breathe(dt: float, air_outside: bool) -> bool:
	if air_outside:
		suit_air = minf(1.0, suit_air + dt / 60.0) if sealed() else suit_air
		return true
	if not sealed():
		return false
	suit_air = maxf(0.0, suit_air - dt / AIR_SECONDS)
	return suit_air > 0.0


func refill(amount: float) -> void:
	suit_air = minf(1.0, suit_air + amount)
