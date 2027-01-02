class_name Items
extends RefCounted
## The item table and the stores that hold items (ported from the old game's kit table, items only).
## One table, many stores: the captain's pack, the ship's lockers, boxes in the hold, the galley supplies.
## A Store holds counts per item id and has a size limit. Nothing here draws anything.

## id -> [name, size units each, kind]   kinds: food, water, tool, air, part, cargo, gear
const TABLE := {
	"meal": ["Ration pack", 1, "food"],
	"water": ["Water bottle", 1, "water"],
	"medkit": ["Med kit", 2, "tool"],
	"o2can": ["O2 canister", 2, "air"],
	"rope": ["Climbing rope", 2, "tool"],
	"lamp": ["Hand lamp", 1, "tool"],
	"cutter": ["Cutter", 1, "tool"],
	"scanner": ["Hand scanner", 1, "tool"],
	"patch": ["Hull patch", 1, "part"],
	"coil": ["Power coil", 2, "part"],
	"seal": ["Door seal", 1, "part"],
	"filter": ["Air filter", 1, "part"],
	"battery": ["Ship battery", 2, "part"],
	"coolant": ["Coolant can", 1, "part"],
	"clamp": ["Pipe clamp", 1, "part"],
	"fuse": ["Fuse set", 1, "part"],
	"tyre": ["Spare wheel", 3, "part"],
	"belt": ["Drive belt", 1, "part"],
	"crate": ["Cargo crate", 6, "cargo"],
	"sample": ["Sample case", 2, "cargo"],
	"ammo": ["Magazine", 1, "tool"],
	"sidearm": ["Kestrel sidearm", 1, "tool"],
	"chalk": ["Chalk", 1, "tool"],
	"beacon": ["Small beacon", 1, "tool"],
	"wrench": ["Bolt wrench", 1, "tool"],
	"driver": ["Fuse driver", 1, "tool"],
	"sealant": ["Sealant gun", 1, "tool"],
	"pry": ["Pry bar", 1, "tool"],
	"multitool": ["Tessel multitool", 1, "tool"],
	"scrap": ["Scrap metal", 2, "cargo"],
	"forage": ["Wild roots", 1, "food"],
	"cell": ["Lamp cell", 1, "tool"],
	"cell_flat": ["Spent cell", 1, "tool"],
	"stew": ["Camp meal", 1, "food"],
	"survey": ["Survey case", 2, "cargo"],
	"tablet": ["First-wave plate", 1, "cargo"],
	"hazpack": ["Packed hazmat suit", 1, "gear"],
	"flask": ["Water flask", 1, "water"],
}

## kg each (default: 0.4 per size unit)
const KG := {"meal": 0.4, "water": 1.0, "medkit": 0.6, "o2can": 2.2, "rope": 2.5, "lamp": 0.5, "cutter": 0.8, "scanner": 0.7,
	"patch": 0.5, "coil": 3.0, "seal": 0.4, "filter": 1.0, "battery": 6.0, "coolant": 1.5, "clamp": 0.3, "fuse": 0.1, "tyre": 22.0, "belt": 0.6, "crate": 14.0, "sample": 2.0, "ammo": 0.3, "sidearm": 0.9,
	"chalk": 0.1, "beacon": 0.3, "wrench": 0.9, "driver": 0.3, "sealant": 0.7, "pry": 1.1, "multitool": 0.5, "scrap": 3.0, "forage": 0.3, "cell": 0.2, "cell_flat": 0.2, "stew": 0.5, "survey": 3.0, "tablet": 1.4, "hazpack": 1.6, "flask": 0.3}


## small things share a space (Grigor NOTE 12-24 04:22Z: "chalk and other small items should be stackable"):
## id -> how many fit in one stack
const STACK := {"chalk": 10, "cell": 6, "cell_flat": 6, "stew": 2, "ammo": 3, "forage": 5, "seal": 3, "patch": 2, "clamp": 3, "fuse": 4, "beacon": 2}


static func stack_of(id: String) -> int:
	return int(STACK.get(id, 1))


## spaces n of this item take (stacks round up)
static func spaces_for(id: String, n: int) -> int:
	return int(ceil(float(n) / float(stack_of(id)))) * size_of(id)


static func kg_of(id: String) -> float:
	return float(KG.get(id, 0.4 * size_of(id)))


static func name_of(id: String) -> String:
	return TABLE[id][0] if TABLE.has(id) else id


static func size_of(id: String) -> int:
	return int(TABLE[id][1]) if TABLE.has(id) else 1


static func kind_of(id: String) -> String:
	return String(TABLE[id][2]) if TABLE.has(id) else "cargo"


class Store extends RefCounted:
	var title := ""
	var cap := 20                       # size units it can hold
	var kinds: Array = []               # [] = anything; else only these kinds
	var strapped := false               # cargo straps on: nothing slides, nothing can be taken until released
	var items := {}                     # id -> count

	func _init(t := "", c := 20, k: Array = []) -> void:
		title = t
		cap = c
		kinds = k

	func used() -> int:
		var n := 0
		for id in items:
			n += Items.spaces_for(id, int(items[id]))
		return n

	func count(id: String) -> int:
		return int(items.get(id, 0))

	func accepts(id: String) -> bool:
		return kinds.is_empty() or kinds.has(Items.kind_of(id))

	func room_for(id: String) -> int:
		if not accepts(id):
			return 0
		var st := Items.stack_of(id)
		var top_up := (st - count(id) % st) % st      # the stack already started still has room
		return maxi(0, (cap - used()) / Items.size_of(id) * st + top_up)

	func add(id: String, n := 1) -> int:
		var k := mini(n, room_for(id))
		if k > 0:
			items[id] = count(id) + k
		return k

	func take(id: String, n := 1) -> int:
		var k := mini(n, count(id))
		if k > 0:
			items[id] = count(id) - k
			if items[id] <= 0:
				items.erase(id)
		return k

	func kg() -> float:
		var k := 0.0
		for id in items:
			k += Items.kg_of(id) * int(items[id])
		return k

	func list() -> Array:
		var out := []
		for id in items:
			out.append([id, int(items[id])])
		return out

	func line() -> String:
		if items.is_empty():
			return "%s: empty" % title
		var bits := []
		for e in list():
			bits.append("%d %s" % [e[1], Items.name_of(e[0])])
		return "%s: %s (%d/%d)" % [title, ", ".join(bits), used(), cap]


## move up to n of id from one store to another; returns how many moved. Strapped stores give nothing.
static func move(from: Store, to: Store, id: String, n := 1) -> int:
	if from.strapped or to.strapped:
		return 0
	var k := mini(n, mini(from.count(id), to.room_for(id)))
	if k <= 0:
		return 0
	from.take(id, k)
	to.add(id, k)
	return k
