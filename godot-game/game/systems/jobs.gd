class_name Jobs
extends Node
## The job board, jobs and missions, and people pitching work (ported from the old game's missions: offers made fresh
## each few hours from a seed, kinds std / rush / frag, pay on delivery, late rush pays half, one job at a time).
## At Halden the board hangs outside the pad office. Haul jobs load crates into the T-20's hold at the pickup and
## unload them at the drop; fetch jobs bring an item to a person; scan jobs scan a spot with the scanner job.
## Delivery to places beyond the pad (batch 8) uses complete_remote(). Pay goes to the ship's credits, and the
## person who gave the job remembers it (ties grow). He can only carry one job.

const BOARD := Vector2(40.6, -35.0)
const REACH := 4.0
const REFRESH_HOURS := 8.0
const KINDS := {
	"std": ["Standard haul", 1.0, 0.0],
	"rush": ["Rush haul", 1.4, 3.0],       # pays 1.4x, 3 game hours to do it, late pays half
	"frag": ["Fragile haul", 1.6, 0.0],    # pays more; hard landings break pay (hits)
}
## pickup and drop spots on the pad: [name, x, z]
const SPOTS := [["the crate stack", -39.5, -11.5], ["the pad office", 36.5, -31.0], ["the south edge", 3.0, 44.5], ["the fuel lines", -27.9, 27.4]]
## pitch lines by role: who gives work and what they say
const PITCH := {
	"Cargo hand": "Short a pair of hands on a haul. Crates from here to somewhere. Pays fair.",
	"Clerk": "The board has one that suits a ship your size. Take it before the Drifters do.",
	"Trader": "I have goods that need moving and nobody I trust. You will do.",
	"Drifter": "I heard of a job. I have no ship. You have one. Half and half?",
}

var main: Node3D
var offers: Array = []              # {id, kind, title, from: spot idx, to: spot idx, crates, pay, limit, giver}
var sel := 0
var active := {}                    # the job he holds (an offer copy plus stage, loaded, accepted_at)
var done_count := 0
var last_said := ""
var _slot := -1
var _rng := RandomNumberGenerator.new()


func setup(m: Node3D) -> void:
	main = m
	_refresh(true)


func _now() -> float:
	return main.systems.now_hours()


func _refresh(force := false) -> void:
	var slot := int(floor(_now() / REFRESH_HOURS))
	if not force and slot == _slot:
		return
	_slot = slot
	_rng.seed = slot * 7919 + 13
	var keep := offers.filter(func(o): return o.get("giver", "") != "")      # pitched offers stay until taken
	offers = keep
	for i in 3:
		var kinds := KINDS.keys()
		var k: String = kinds[_rng.randi() % kinds.size()]
		var a := _rng.randi() % SPOTS.size()
		var b := (a + 1 + _rng.randi() % (SPOTS.size() - 1)) % SPOTS.size()
		var n := 1 + _rng.randi() % 3
		var base := 30 + int(Vector2(SPOTS[a][1], SPOTS[a][2]).distance_to(Vector2(SPOTS[b][1], SPOTS[b][2])) * 0.9) + n * 12
		var o := {"id": "j%d_%d" % [slot, i], "kind": k, "from": a, "to": b, "crates": n, "pay": int(base * float(KINDS[k][1])), "limit": float(KINDS[k][2]), "giver": ""}
		o["title"] = "%s: %d crate%s from %s to %s" % [KINDS[k][0], n, "" if n == 1 else "s", SPOTS[a][0], SPOTS[b][0]]
		offers.append(o)
	sel = clampi(sel, 0, maxi(0, offers.size() - 1))


func near_board() -> bool:
	var c: Vector3 = main.captain.global_position
	return Vector2(c.x, c.z).distance_to(BOARD) < REACH


func _cap2() -> Vector2:
	var c: Vector3 = main.captain.global_position
	return Vector2(c.x, c.z)


func spot_vec(i: int) -> Vector2:
	return Vector2(SPOTS[i][1], SPOTS[i][2])


func next_offer() -> String:
	if offers.is_empty():
		return "The board is empty."
	sel = (sel + 1) % offers.size()
	return describe(offers[sel])


func describe(o: Dictionary) -> String:
	var s: String = "%s. Pays %d credits." % [o["title"], o["pay"]]
	if float(o["limit"]) > 0.0:
		s += " %d hours to do it, late pays half." % int(o["limit"])
	return s


func accept(i := -1) -> String:
	if not active.is_empty():
		return "You already have a job. Finish it or drop it."
	if i < 0:
		i = sel
	if i >= offers.size():
		return "No such job."
	var o: Dictionary = offers[i].duplicate()
	offers.remove_at(i)
	sel = clampi(sel, 0, maxi(0, offers.size() - 1))
	o["stage"] = "pickup"
	o["accepted"] = _now()
	active = o
	return "Job taken. %s Pick up at %s." % [describe(o), SPOTS[o["from"]][0]]


func abandon() -> String:
	if active.is_empty():
		return "No job to drop."
	var life: ShipLife = main.systems.life
	if life and active.get("stage", "") == "deliver":
		life.state.hold.take("crate", int(active["crates"]))
	active = {}
	return "Job dropped. The crates are gone with it."


func at_pickup() -> bool:
	return not active.is_empty() and active["stage"] == "pickup" and _cap2().distance_to(spot_vec(active["from"])) < REACH


func at_drop() -> bool:
	return not active.is_empty() and active["stage"] == "deliver" and _cap2().distance_to(spot_vec(active["to"])) < REACH


func load_crates() -> String:
	if not at_pickup():
		return "Not at the pickup."
	var life: ShipLife = main.systems.life
	if life.state.hold.strapped:
		return "The straps are on. Take them off first."
	var t20: T20Ship = main.t20
	if _cap2().distance_to(t20.pos) > 40.0 and t20.phase == "parked":
		pass                                       # the crates ride on the pad truck; no need to be at the ship
	var k := life.state.hold.add("crate", int(active["crates"]))
	if k < int(active["crates"]):
		life.state.hold.take("crate", k)
		return "The hold has no room for %d crates." % int(active["crates"])
	active["stage"] = "deliver"
	return "Loaded %d crates. Deliver to %s." % [k, SPOTS[active["to"]][0]]


func unload_crates() -> String:
	if not at_drop():
		return "Not at the drop."
	var life: ShipLife = main.systems.life
	if life.state.hold.strapped:
		return "The straps are on. Take them off first."
	var n: int = int(active["crates"])
	if life.state.hold.count("crate") < n:
		return "Some crates are missing from the hold."
	life.state.hold.take("crate", n)
	return _pay()


func _pay() -> String:
	var pay: int = int(active["pay"])
	var note := ""
	if float(active["limit"]) > 0.0 and _now() - float(active["accepted"]) > float(active["limit"]):
		pay = int(pay * 0.5)
		note = " Late, half pay."
	main.systems.life.state.credits += pay
	var giver: String = active.get("giver", "")
	if giver != "" and main.people.by_id.has(giver):
		var p: Person = main.people.by_id[giver]
		main.people._deed(p, 6.0, "finished a job for")
	done_count += 1
	active = {}
	return "Delivered. %d credits.%s" % [pay, note]


## a job whose drop is beyond the pad (another place) finishes through here
func complete_remote(place: String) -> String:
	if active.is_empty() or active.get("remote", "") != place:
		return ""
	return _pay()


func status_line() -> String:
	if active.is_empty():
		return "No job. The board is outside the pad office."
	var o := active
	if o["stage"] == "pickup":
		return "Job: %d crates, pick up at %s, deliver to %s (%d credits)." % [o["crates"], SPOTS[o["from"]][0], SPOTS[o["to"]][0], o["pay"]]
	return "Job: deliver %d crates to %s (%d credits)." % [o["crates"], SPOTS[o["to"]][0], o["pay"]]


## a person pitches a job: it joins the offers (with them as giver) and is selected
func pitch(p: Person) -> String:
	if not PITCH.has(p.role):
		return ""
	if p.tie <= -10.0:
		return "I have nothing for you."
	for o in offers:
		if o.get("giver", "") == p.id:
			sel = offers.find(o)
			return "Still on the table: %s" % describe(o)
	var a := _rng.randi() % SPOTS.size()
	var b := (a + 1 + _rng.randi() % (SPOTS.size() - 1)) % SPOTS.size()
	var n := 1 + _rng.randi() % 3
	var pay := 40 + n * 15 + int(p.tie * 0.3)
	var o := {"id": "p_%s_%d" % [p.id, int(_now())], "kind": "std", "from": a, "to": b, "crates": n, "pay": pay, "limit": 0.0, "giver": p.id}
	o["title"] = "%s's job: %d crate%s from %s to %s" % [p.first, n, "" if n == 1 else "s", SPOTS[a][0], SPOTS[b][0]]
	offers.append(o)
	sel = offers.size() - 1
	return PITCH[p.role]


func pending_from(p: Person) -> bool:
	for o in offers:
		if o.get("giver", "") == p.id:
			return true
	return false


func accept_from(p: Person) -> String:
	for i in offers.size():
		if offers[i].get("giver", "") == p.id:
			return accept(i)
	return "Nothing offered."


func _process(_dt: float) -> void:
	_refresh()
