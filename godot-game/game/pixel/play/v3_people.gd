class_name V3People
extends Node
## Halden's people as people (gameplay port round G2, 2026-12-20): the townsfolk the world track walks round the
## town (pixel/townsfolk.gd) get a name, a role, things to say, a memory of the captain and a tie to him, the way
## Version 2's pad people had (scripts/people.gd, NPC Life). Nothing is drawn over the live view; the interface
## track draws the bubbles from the said signal and the hold ring from items_for().
##
## Talking (Wren's lines, the old SMALL table plus the valley's own): TALK gives a line by role and by how well they
## know him; ASK AROUND gives a clue, words only and never a map marker (the wreck, the cave, the forest clearing,
## the seep pool, the mesa, and where a missing person was last seen); WORK? gives a pitch when that person has a
## job for him (V3Jobs). Passing close, some greet him (with a cooldown per person, warmer the better the tie).
##
## Life: walkers and loiterers go home at night (22:00 to 6:00) and come back in the morning; the watch guard keeps
## her post; the cantina keeps its people. Ties: -100..100; a first talk +3, later talks +1 (once a game hour),
## a job done +10 with the giver and +3 with everyone in town; a tie drifts slowly back toward zero over the days.

signal said(who: Node3D, name: String, text: String)

const TALK_R := 3.2
const GREET_R := 4.5
const GREET_CD := 90.0          ## seconds between two greetings from the same person
const NIGHT_FROM := 22.0
const NIGHT_TO := 6.0

## who is who, in the order townsfolk.gd casts its outdoor people
const OUTDOOR := [
	["nadia", "Nadia", "Drifter", "Drifters"],
	["halvar", "Halvar", "Pad crew", "Locals"],
	["senna", "Senna", "Cargo hand", "Locals"],
	["juno", "Juno", "Mechanic", "Locals"],
	["rhea", "Rhea", "Watch guard", "Union Watch"],
	["wenna", "Wenna", "Pad crew", "Locals"],
	["petr", "Petr", "Settler", "Locals"],
	["ama", "Ama", "Depot hand", "Locals"],
	["lio", "Lio", "Prospector", "Locals"],
	["doran", "Doran", "Mechanic", "Locals"],
	["teodor", "Teodor", "Trader", "Corrie Traders' Guild"],
	["saba", "Saba", "Trader", "Corrie Traders' Guild"],
]
## people inside the walk-in rooms, by building
const INDOOR := {
	"town_cantina": [["marlo", "Marlo", "Bartender"], ["bex", "Bex", "Settler"], ["oren", "Oren", "Drifter"], ["cass", "Cass", "Prospector"]],
	"town_office": [["ivo", "Ivo", "Clerk"]],
	"town_hab": [["tamsin", "Tamsin", "Settler"]],
	"town_cabin": [["gus", "Gus", "Settler"]],
	"town_conthome": [["yara", "Yara", "Settler"]],
	"town_garage": [["kofi", "Kofi", "Mechanic"]],
}
## the rest of the people indoors, in the order townsfolk.gd meets them: the office, the clinic, the shed, the cantina's
## card table, the hab's cot, the garage, the greenhouse (12-30: eleven people shared four names)
const SPARE := [["ansel", "Ansel", "Settler"], ["miri", "Miri", "Doctor"], ["niko", "Niko", "Clinic desk"], ["lena", "Lena", "Clinic aide"],
	["brann", "Brann", "Smith"], ["vella", "Vella", "Tinkerer"], ["dax", "Dax", "Card player"], ["runa", "Runa", "Night walker"],
	["emil", "Emil", "Garage hand"], ["suri", "Suri", "Grower"], ["jory", "Jory", "Seed keeper"]]

## Version 2's small talk by role (Wren), plus Sennet Wash lines
const SMALL := {
	"Pad crew": ["Lamp six is out again. Dust in the housing.", "A ship your size wants the whole ring. We keep people off it when you move.", "Wind comes down the wash at dusk. Tie down anything light."],
	"Mechanic": ["Your rear gear takes the weight when she kneels. Seals looked dry to me.", "Parts come in on the Corrie run. Slowly.", "That rover of yours pulls left. I can hear it from here."],
	"Cargo hand": ["Crates are a metre and a quarter a side. Four fit across your ramp.", "Manifests first, lifting second. That is the rule here.", "The forest camp eats crates. Always short of something."],
	"Clerk": ["Docking is by the day. The Guild keeps the book.", "Notices go on the board. Work, lost dogs, the lot.", "Sign here, and here. Nobody reads the rest."],
	"Watch guard": ["Quiet shift. I like them quiet.", "The Watch keeps the ring clear and the office honest.", "Lamps on the road come on at the golden hour. Saves the eyes."],
	"Trader": ["Everything in this town has a price and I know most of them.", "Empty hold? We should talk when you are buying.", "Water filters, seals, cable. The flats eat all three."],
	"Depot hand": ["Stock is counted twice a day. Short a crate and I hear about it.", "Parts, water, rations. If it is not on the shelf it is two weeks out."],
	"Bartender": ["Water is free. Everything else has a price.", "People come in off the flats and tell me where they have been. I listen.", "Sit. You look like you flew here with the windows open."],
	"Prospector": ["I read the rock, not the map. Maps lie about caves.", "Steep ground, cold air coming out of it: that is a cave.", "The banded rock by the creek holds water under it. Dig a hand down."],
	"Settler": ["We came out here for the quiet. You are not quiet, Captain.", "Dust is the only neighbour I trust.", "The grazers come down to the creek at dusk. Leave them be."],
	"Drifter": ["Any work going on that ship of yours?", "I have crewed worse than a Brask Heavy.", "I walked in from the forest once. Never again."],
	"Surveyor": ["I only meant to look at the ledge. The ground had other ideas.", "Thank you. I could not have walked that."],
}
const GREETS := [["Captain.", "Hm."], ["Captain.", "Morning, Captain.", "Back again?"], ["Good to see you, Captain.", "Captain! Over here.", "There you are."]]
const COLD := ["Not now.", "I have nothing for you.", "Keep walking."]

## clues: words about places, never markers (Version 2's rule). want = the place it points at.
const CLUES := [
	{"id": "wreck", "place": "wreck", "who": ["Prospector", "Mechanic", "Drifter"], "text": "A hauler came down past the mesa, north-east. Follow the junk it shed. The crows know where."},
	{"id": "cave", "place": "cave", "who": ["Prospector", "Settler", "Bartender"], "text": "There's a slot canyon in the red ledge north of the flats, past the end of Halden's road. A line of cairns leads to it. Cold air comes out of it at dawn."},
	{"id": "clearing", "place": "clearing", "who": ["Cargo hand", "Pad crew", "Drifter"], "text": "Follow the creek up, north-east, until the air turns cold. The trees open into a clearing big enough for your ship."},
	{"id": "pool", "place": "pool", "who": ["Settler", "Watch guard", "Depot hand"], "text": "The creek ends in a seep pool out west. Grazers drink there at dusk."},
	{"id": "scour", "place": "scour", "who": ["Watch guard", "Bartender", "Trader"], "text": "There's a Scour crew camped east of the crashed hauler, stripping it. They shoot at lights. Go quiet, or don't go."},
	{"id": "survey3", "place": "cave", "who": ["Clerk", "Bartender", "Settler"], "text": "Before Halden there was a survey party. Went into Lowhollow with a case of instruments and never came out. Past the scree, they say. Take spare cells, and an air can."},
	{"id": "quietreach", "place": "w_cave_root", "who": ["Sawyer", "Crane hand", "Forager", "Drifter"], "text": "South-west of Tarrow Mill the ground rings hollow. There's a mossy shelf of rock with a way down under it. The mill hands kept rope in there once. If the low part is flooded, hold your breath or go home."},
	{"id": "embervault", "place": "w_cave_salt", "who": ["Block cutter", "Salt raker", "Brine keeper", "Prospector"], "text": "The first cutters didn't work the pans, they went under. A white ledge out on the flats, south-west of the saltworks. They said the walls held a fire that never burnt anybody."},
	{"id": "mesa", "place": "mesa", "who": ["Clerk", "Trader", "Watch guard"], "text": "The flat-top on the north rim is the old survey mark. You see the whole wash from up there."},
]

var main: Node3D
var play: Node
var by_id := {}               ## id -> person {id, name, role, group, folk (townsfolk entry), tie, met, last_talk, greet_t, said: [last lines]}
var people: Array = []        ## the same, in order
var clues_known: Array = []   ## clue ids he has heard
var told_by := {}             ## clue id -> who told him
var log: Array = []           ## last lines heard: [name, text]
var extra_lines := {}         ## id -> lines a job adds for a while (rumours of a lost person)
var _rng := RandomNumberGenerator.new()
var convo: V3Talk                ## reply choices that lead somewhere (round G8 conversations)
var _bound := false
var _hour_last := -1.0
var _t := 0.0


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "People"
	_rng.seed = 6211
	convo = V3Talk.new(self)


## gives the townsfolk their names once the town is cast (townsfolk.gd builds its people in setup)
func _bind() -> void:
	var folk = main.get("folk")
	if folk == null or folk.folk.is_empty():
		return
	_bound = true
	var oi := 0
	var spare := 0
	var used := {}
	for f in folk.folk:
		var d: Array
		if f.has("bld"):
			var b: Dictionary = main.scatter.inside[int(f["bld"])]
			var list: Array = INDOOR.get(b["id"], [])
			var k: int = int(used.get(b["id"], 0))
			used[b["id"]] = k + 1
			if k < list.size():
				d = list[k] + ["Locals"]
			else:
				d = _spare(spare)
				spare += 1
		elif oi < OUTDOOR.size():
			d = OUTDOOR[oi]
			oi += 1
		else:
			d = _spare(spare)
			spare += 1
		var pr := {"id": d[0], "name": d[1], "role": d[2], "group": d[3], "folk": f, "tie": 0.0, "met": false,
			"last_talk": -99.0, "greet_t": -999.0, "said": [], "home": false}
		f["who"] = d[0]
		by_id[d[0]] = pr
		people.append(pr)


## someone of a generated place comes up as he nears it (Townsfolk.arrive), and is remembered when he is far away
var away := {}                ## id -> {tie, met, last_talk} of everyone he has met somewhere else
func settle(e: Dictionary, f: Dictionary) -> void:
	var was: Dictionary = away.get(e["id"], {})
	var first: float = play.factions.first_tie(e["place"])           # his name got here before him
	var pr := {"id": e["id"], "name": e["name"], "role": e["role"], "group": e["group"], "folk": f, "tie0": first, "tie": float(was.get("tie", first)), "met": bool(was.get("met", false)),
		"last_talk": float(was.get("last_talk", -99.0)), "greet_t": -999.0, "said": [], "home": false, "place": e["place"], "pass": e["kit"]["pass"], "seen": e["kit"]["seen"]}
	f["who"] = e["id"]
	by_id[e["id"]] = pr
	people.append(pr)
	V3Tales.learn(e["id"], e["script"])
	V3TalkWindow.guests[e["id"]] = int(e["face"])


func unsettle(id: String) -> void:
	if not by_id.has(id):
		return
	var pr: Dictionary = by_id[id]
	if pr["met"] or absf(float(pr["tie"]) - float(pr.get("tie0", 0.0))) > 0.01:
		away[id] = {"tie": pr["tie"], "met": pr["met"], "last_talk": pr["last_talk"]}
	people.erase(pr)
	by_id.erase(id)


func _spare(k: int) -> Array:
	var d: Array = SPARE[k % SPARE.size()]
	return [d[0] + (str(k) if k >= SPARE.size() else ""), d[1], d[2], "Locals"]


func node_of(pr: Dictionary) -> Node3D:
	return pr["folk"]["node"] if pr.has("folk") else pr.get("node")


func pos_of(pr: Dictionary) -> Vector3:
	var n := node_of(pr)
	return n.global_position if n != null else Vector3.INF


func shown(pr: Dictionary) -> bool:
	var n := node_of(pr)
	return n != null and n.is_visible_in_tree()


## people standing within r of the captain, nearest first
func near(r := TALK_R) -> Array:
	var out := []
	if not main.captain.visible:
		return out
	var cp: Vector3 = main.captain.global_position
	for pr in people:
		if not shown(pr):
			continue
		var d: float = pos_of(pr).distance_to(cp)
		if d <= r:
			out.append([d, pr])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(x): return x[1])


func game_hours() -> float:
	return float(play.day) * 24.0 + float(main.hour)


# ------------------------------------------------------------------ talk
func say(pr: Dictionary, text: String) -> void:
	log.append([pr["name"], text])
	if log.size() > 30:
		log.pop_front()
	var s: Array = pr["said"]
	s.append(text)
	if s.size() > 5:
		s.pop_front()
	said.emit(node_of(pr), pr["name"], text)


func _pick(pr: Dictionary, pool: Array) -> String:
	var fresh := pool.filter(func(l): return not (pr["said"] as Array).has(l))
	if fresh.is_empty():
		fresh = pool
	return fresh[_rng.randi() % fresh.size()]


func talk(pr: Dictionary) -> String:
	var now := game_hours()
	if float(pr["tie"]) <= -30.0:
		var c := _pick(pr, COLD)
		say(pr, c)
		return c
	if not pr["met"]:
		pr["met"] = true
		bump(pr, 3.0)
	elif now - float(pr["last_talk"]) >= 1.0:
		bump(pr, 1.0)
	pr["last_talk"] = now
	var pool: Array = []
	pool.append_array(extra_lines.get(pr["id"], []))
	if pool.is_empty() or _rng.randf() < 0.4:
		pool = SMALL.get(pr["role"], SMALL["Settler"])
	var line := _pick(pr, pool)
	say(pr, line)
	_face(pr)
	return line


func ask_around(pr: Dictionary) -> String:
	if float(pr["tie"]) <= -10.0:
		var c := _pick(pr, COLD)
		say(pr, c)
		return c
	_face(pr)
	# a job's rumour first (a missing person), then the place clues this role knows, then any
	var rum: Array = extra_lines.get(pr["id"], [])
	if not rum.is_empty() and _rng.randf() < 0.7:
		var r := _pick(pr, rum)
		say(pr, r)
		return r
	var pick := {}
	for c in CLUES:
		if not clues_known.has(c["id"]) and (c["who"] as Array).has(pr["role"]):
			pick = c
			break
	if pick.is_empty():
		for c in CLUES:
			if not clues_known.has(c["id"]):
				pick = c
				break
	if pick.is_empty():
		var l := "You know this wash as well as I do now, Captain."
		say(pr, l)
		return l
	clues_known.append(pick["id"])
	told_by[pick["id"]] = pr["name"]
	say(pr, pick["text"])
	return pick["text"]


func _face(pr: Dictionary) -> void:
	var f: Dictionary = pr.get("folk", {})
	if f.is_empty():
		return
	var d: Vector3 = main.captain.global_position - pos_of(pr)
	if Vector2(d.x, d.z).length() > 0.1:
		f["face"] = Vector2(d.x, d.z).normalized()
		f["look_t"] = 4.0


func bump(pr: Dictionary, delta: float) -> void:
	pr["tie"] = clampf(float(pr["tie"]) + delta, -100.0, 100.0)


## the captain helped the town: the giver much, everyone who lives there a little
func town_deed(giver_id: String, delta := 10.0) -> void:
	var where: String = by_id.get(giver_id, {}).get("place", "")
	for pr in people:
		if pr.get("place", "") != where:
			continue
		bump(pr, delta if pr["id"] == giver_id else delta * 0.3)


func items_for(pr: Dictionary) -> Array:
	var id: String = pr["id"]
	if play.ideas != null and play.ideas.of_person(id) != "":        # something is wrong: that comes first (V3Ideas)
		return [["WHAT'S WRONG?", "idea:" + play.ideas.of_person(id), true]]
	var out := [["TALK", "talk:" + id, true], ["ASK AROUND", "ask:" + id, false]]
	var jobs = play.get("jobs")
	if jobs != null:
		out.append_array(jobs.items_for_person(pr))
	return out


## the interface's reply chips after they answer: [[chip text, press id, his line]] (at most 4, Bye last)
func replies(pr: Dictionary) -> Array:
	return convo.replies(pr)


func press(id: String) -> String:
	var parts := id.split(":")
	if parts.size() == 3 and parts[0] == "say" and by_id.has(parts[2]):
		return convo.press(parts[1], by_id[parts[2]])
	if parts.size() != 2 or not by_id.has(parts[1]):
		return ""
	var pr: Dictionary = by_id[parts[1]]
	match parts[0]:
		"talk":
			pr["conv"] = "open"
			return talk(pr)
		"ask":
			return convo.press("news", pr)
	return ""


# ------------------------------------------------------------------ the frame: routines, greetings, slow forgetting
func _process(delta: float) -> void:
	if main == null:
		return
	if not _bound:
		_bind()
		apply_load()
		return
	_t += delta
	var h: float = main.hour
	var night := h >= NIGHT_FROM or h < NIGHT_TO
	for pr in people:
		var f: Dictionary = pr["folk"]
		if f.has("bld") or f.has("at"):          # (in a generated place they walk home themselves: Townsfolk)
			continue
		var goes_home: bool = night and pr["role"] != "Watch guard" and not f.has("stay")
		pr["home"] = goes_home
		if goes_home:
			(f["node"] as Node3D).visible = false
	# a day passed: ties drift a little back toward zero
	if _hour_last >= 0.0 and h < _hour_last - 12.0:
		for pr in people:
			pr["tie"] = float(pr["tie"]) * 0.97
	_hour_last = h
	# greetings as he passes
	if main.captain.visible:
		for pr in near(GREET_R):
			if _t - float(pr["greet_t"]) < GREET_CD:
				continue
			pr["greet_t"] = _t
			var heard: String = play.factions.gossip(pr.get("place", "halden")) if pr["met"] else ""
			if heard != "" and float(pr["tie"]) > -15.0:
				say(pr, heard)
				continue
			if _rng.randf() > 0.4 + clampf(float(pr["tie"]) / 100.0, 0.0, 0.5):
				continue
			if float(pr["tie"]) <= -15.0:
				continue
			var tier := clampi(int(float(pr["tie"]) / 12.0), 0, 2) if pr["met"] else 0
			say(pr, pr["pass"][tier] if pr.has("pass") else V3FolkMore.PASS[pr["id"]][tier] if V3FolkMore.PASS.has(pr["id"]) else _pick(pr, GREETS[tier]))


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var d := {}
	for id in away:
		d[id] = {"tie": away[id]["tie"], "met": away[id]["met"]}
	for pr in people:
		if pr["met"] or absf(float(pr["tie"]) - float(pr.get("tie0", 0.0))) > 0.01:
			d[pr["id"]] = {"tie": pr["tie"], "met": pr["met"]}
	return {"ties": d, "clues": clues_known, "told": told_by}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	_pending_load = d


var _pending_load := {}
func apply_load() -> void:
	if _pending_load.is_empty() or not _bound:
		return
	var t: Dictionary = _pending_load.get("ties", {})
	for id in t:
		if by_id.has(id):
			by_id[id]["tie"] = float(t[id].get("tie", 0.0))
			by_id[id]["met"] = bool(t[id].get("met", false))
		elif not PlaceFolk.person(id).is_empty() or not RoadKits.kit(id).is_empty():
			away[id] = {"tie": float(t[id].get("tie", 0.0)), "met": bool(t[id].get("met", false)), "last_talk": -99.0}
	clues_known = Array(_pending_load.get("clues", []))
	told_by = Dictionary(_pending_load.get("told", {}))
	_pending_load = {}
