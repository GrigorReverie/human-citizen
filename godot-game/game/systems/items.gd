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
	"crate": ["Cargo crate", 6, "cargo"],
	"sample": ["Sample case", 2, "cargo"],
}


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
			n += Items.size_of(id) * int(items[id])
		return n

	func count(id: String) -> int:
		return int(items.get(id, 0))

	func accepts(id: String) -> bool:
		return kinds.is_empty() or kinds.has(Items.kind_of(id))

	func room_for(id: String) -> int:
		if not accepts(id):
			return 0
		return maxi(0, (cap - used()) / Items.size_of(id))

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
