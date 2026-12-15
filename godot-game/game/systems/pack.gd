class_name Pack
extends RefCounted
## The captain's carried kit: a pack of a kind (size and weight) plus the items in it (ported from the old kit lab:
## no pack = pockets only; bigger packs carry more and slow him more; an overload slows him further, then he
## cannot run). Contents add to the felt weight. Items only; weapons are one item (the sidearm).

## id -> [name, capacity units, kg of the pack, speed lost]
const PACKS := {
	"none": ["Pockets", 3, 0.0, 0.0],
	"sling": ["Hip sling", 4, 0.4, 0.0],
	"day": ["Day pack", 9, 1.2, 0.03],
	"field": ["Field pack", 16, 2.4, 0.08],
	"suit": ["Suit pack", 9, 1.8, 0.0],
	"frame": ["Expedition frame", 30, 4.0, 0.15],
}
const EASY_KG := 8.0                # load he carries without noticing
const HEAVY_KG := 24.0              # past this he cannot run

var kind := "day"
var store: Items.Store


func _init(k := "day") -> void:
	set_kind(k)


func set_kind(k: String) -> bool:
	if not PACKS.has(k):
		return false
	var old: Items.Store = store
	if old and old.used() > int(PACKS[k][1]):
		return false                       # it would not all fit: swap packs only when the load fits the new one
	kind = k
	var ns := Items.Store.new(PACKS[k][0], int(PACKS[k][1]))
	if old:
		for e in old.list():                # everything fits (checked above)
			ns.add(e[0], e[1])
	store = ns
	return true


func add(id: String, n := 1) -> int:
	return store.add(id, n)


func take(id: String, n := 1) -> int:
	return store.take(id, n)


func count(id: String) -> int:
	return store.count(id)


func kg() -> float:
	return float(PACKS[kind][2]) + store.kg()


func speed_factor() -> float:
	var slow := float(PACKS[kind][3])
	slow += clampf((kg() - EASY_KG) * 0.01, 0.0, 0.3)
	return 1.0 - slow


func can_run() -> bool:
	return kg() <= HEAVY_KG


func line() -> String:
	return "%s %.1f kg  %s" % [PACKS[kind][0], kg(), store.line()]
