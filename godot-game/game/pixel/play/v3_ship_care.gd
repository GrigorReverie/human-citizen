class_name V3ShipCare
extends Node
## What the crew do for the ship and for each other while he walks about, sits in his seat or is out (Grigor, 2027-01-01, from
## his own list of ship functions: "maintenance, medical checkups"; before it: "life aboard should be able to be done while
## flying as well").
##  - MAINTENANCE: the engineer (Tomas, or Rook at half his pace) goes to whatever fails by himself, on his own feet
##    (ShipPosts asks errand()), and keeps a system from failing when it gets that far. Spare parts are the captain's to
##    give out: he taps what he wants done, or the whole list, and the engineer works through it. Without the part he
##    services it (V3ShipSys.SERVED).
##  - CHECKUPS: crew out with him get tired and hurt; aboard they rest and mend. Both show a little in how they shoot and
##    work (fit()). The medic (Sefu, or Mira at half his pace) sees to whoever is hurt by himself, to everyone or to one on
##    his word, and to the captain: he sits down on the table, hears how he is and picks what is done about it.
## It works for every ship with rooms, crew places (ShipKind.posts) and systems; the med bay is ShipKind.med. Where her rooms
## are not on show (he is in the seat in the air) the same work goes by the clock.

const FIX_S := 6.0
const SERVICE_S := 10.0
const REPAIR_S := 16.0
const EXAM_S := 7.0
const SELF_S := 4.0                  # the captain's own
const WALK_S := 10.0                 # s to get there when nobody sees them walk
const OWN_AT := 0.35                 # the engineer sees to it unasked from here ...
const OWN_TO := 0.52                 # ... and gets it this far without a part
const ASK_AT := 0.52
const WANTS := 0.9                   # below this it is on the list
const TIRE_H := 30.0                 # game hours out with him to worn out
const REST_H := 8.0
const MEND_H := 48.0
const FIT_H := 24.0
const TIRED := 0.7
const HURT := 0.25

var main: Node3D
var play: Node
var queue: Array = []                # systems he asked for, in order
var jobs := {}                       # name -> {do, id, at (errand), left, of, there, go}
var tired := {"Ines": 0.2, "Tomas": 0.3, "Sefu": 0.15, "Odile": 0.25, "Mira": 0.1, "Rook": 0.3, "Kaia": 0.2}
var hurt := {}                       # name -> 0..1
var seen := {}                       # name -> game hour of their last checkup
var patients: Array = []             # waiting for the med bay
var visit := {}                      # {who, medic, left}: who = a name or "captain"
var signed_till := -1.0
var _asked := {}                     # system -> true once he has been asked about it
var _own_t := 20.0
var _say_t := 0.0
var _hours := -1.0
var _hits := {}
var _down := {}
var _stocked := false
var _round := false                  # everyone is being seen: say so at the end
var _sit := 0.0                      # how far the captain is down on the table, 0..1
var _up := false
var _from := Vector2.ZERO


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "ShipCare"


# ------------------------------------------------------------------ who and what there is
func sys() -> V3ShipSys:
	return play.wear as V3ShipSys


## a ship with rooms, crew places and systems
func active() -> bool:
	return play != null and play.on("care") and play.on("wear") and play.on("crew") and main.sk.decks != null and sys() != null and not (main.sk.posts as Dictionary).is_empty()


func _posts() -> ShipPosts:
	return play.crew.posts


func aboard(n: String) -> bool:
	if play.combat != null and play.combat.crew_down.has(n):
		return false
	if _posts().on():
		return _posts().has(n) and not _posts()._leaving.has(n)
	return main.in_air() and (play.crew.home.has(n) or play.crew.flown.has(n))


## the best one aboard for a trade who has nothing else in hand ("" = nobody)
func worker(skill: String, free := true, but := "") -> String:
	var best := ""
	var k := 0.0
	for n in V3Roles.ROSTER:
		var s: float = play.roles.skill(n, skill)
		if s > k and n != but and aboard(n) and not (free and (jobs.has(n) or visit.get("who", "") == n)):
			best = n
			k = s
	return best


## who sees to the ship now ("" = nobody aboard who can)
func hand() -> String:
	return worker("engineer", false) if active() else ""


func _pace(n: String, skill: String) -> float:
	return maxf(play.roles.skill(n, skill), 0.3) * fit(n)


## x how well they shoot and work: worn out or hurt, a little less
func fit(n: String) -> float:
	return clampf(1.0 - 0.25 * maxf(0.0, float(tired.get(n, 0.0)) - TIRED) / (1.0 - TIRED) - 0.3 * float(hurt.get(n, 0.0)), 0.65, 1.0)


## the medic has looked at the captain today
func signed_off() -> bool:
	return play.people != null and play.people.game_hours() < signed_till


# ------------------------------------------------------------------ each frame
func _process(dt: float) -> void:
	if main == null or play.people == null:
		return
	_health()
	if not active():
		if not jobs.is_empty() or not visit.is_empty():
			jobs.clear()
			visit = {}
			patients.clear()
			queue.clear()
		return
	if not _stocked:
		_stocked = true
		sys().state.supplies.add("medkit", 2)
	if _sit > 0.0 and not main.auto_busy():          # he stopped it with the button: up again first
		_get_up()
		main.walk_steps([{"k": "until", "max": 1e9, "fn": _table}], "Getting up")
	elif visit.get("who", "") == "captain" and not main.auto_busy():      # he went elsewhere on the way
		_visit_over()
	_say_t -= dt
	for n in jobs.keys():
		_work(n, dt)
	_engineer(dt)
	_medic(dt)


## ShipPosts: where this one is wanted now ([] = nowhere)
func errand(n: String) -> Array:
	return jobs[n]["at"] if jobs.has(n) else []


func seen_at(n: String, there: bool) -> void:
	if jobs.has(n):
		jobs[n]["there"] = there


func _give(n: String, what: String, id: String, at: Array, secs: float) -> void:
	jobs[n] = {"do": what, "id": id, "at": at, "left": secs, "of": secs, "there": false, "go": WALK_S}


func _work(n: String, dt: float) -> void:
	var j: Dictionary = jobs[n]
	if not aboard(n):
		jobs.erase(n)
		if j["do"] in ["service", "repair", "keep"] and bool(j.get("asked", false)):
			queue.push_front(j["id"])
		return
	if not _posts().on():                       # her rooms are not there to walk through: by the clock
		j["go"] -= dt
		j["there"] = j["go"] <= 0.0
	if not j["there"]:
		return
	match String(j["do"]):
		"fix", "service", "repair", "keep":
			j["left"] -= dt * _pace(n, "engineer")
			if j["left"] <= 0.0:
				jobs.erase(n)
				_done(n, j)
		"rest":
			j["left"] -= dt
			if j["left"] <= 0.0:
				jobs.erase(n)


# ------------------------------------------------------------------ the ship
## what a repair of it takes, and whether that is on the shelf
func _spare(id: String) -> String:
	return sys().by[id]["spare"]


func _have(id: String) -> int:
	return sys().state.supplies.count(_spare(id))


func wants(id: String) -> bool:
	return sys().faults.has(id) or float(sys().state.parts[id]) < (WANTS if _have(id) > 0 else V3ShipSys.SERVED - 0.02)


func busy_with(id: String) -> bool:
	return jobs.values().any(func(j): return j["id"] == id)


func _engineer(dt: float) -> void:
	var w := sys()
	for f in w.faults:                          # first of all what has gone wrong
		if busy_with(f) or play.kit.working == "repair_" + f:
			continue
		var n := worker("engineer")
		if n == "":                                # drop the less urgent
			n = worker("engineer", false)
			if n == "" or not jobs.has(n) or not jobs[n]["do"] in ["service", "repair", "keep"]:
				continue
			if jobs[n].get("asked", false):
				queue.push_front(jobs[n]["id"])
		_send(n, "fix", f, FIX_S)
		return
	var n := worker("engineer")
	if n == "":
		return
	while not queue.is_empty() and not wants(queue[0]):
		queue.pop_front()
	if not queue.is_empty():
		var id: String = queue.pop_front()
		if play.kit.working == "repair_" + id:
			queue.append(id)
			return
		_send(n, "repair" if _have(id) > 0 else "service", id, REPAIR_S if _have(id) > 0 else SERVICE_S)
		jobs[n]["asked"] = true
		return
	_own_t -= dt
	if _own_t > 0.0:
		return
	_own_t = 30.0
	for s in w.sys:
		if float(w.state.parts[s["id"]]) < OWN_AT:
			_send(n, "keep", s["id"], SERVICE_S)
			return
	var e: Array = w.entries()
	for s in e:
		if float(s["v"]) < ASK_AT and not _asked.has(s["id"].get_slice(":", 3)):
			_ask(n, s["id"].get_slice(":", 3))
			return


func _send(n: String, what: String, id: String, secs: float) -> void:
	var s: Dictionary = sys().by[id]
	var at: Array = s.get("crew", [])
	if at.is_empty():
		var d := Vector2(s["pos"].x - s["stand"].x, s["pos"].z - s["stand"].z)
		at = [s.get("lv", "main"), s["stand"].x, s["stand"].z, d.normalized() if d.length() > 0.05 else Vector2(0, -1)]
	_give(n, what, id, at.slice(0, 4) + ["work", "working on the %s" % String(s["name"]).to_lower(), ShipPosts.JOG if what == "fix" else ShipPosts.WALK + 0.4], secs)


func _done(n: String, j: Dictionary) -> void:
	var w := sys()
	var id: String = j["id"]
	var nm := String(w.by[id]["name"]).to_lower()
	match String(j["do"]):
		"fix":
			if w.faults.has(id):
				w._stopped(id, n)
			return
		"keep":
			w.state.parts[id] = maxf(float(w.state.parts[id]), OWN_TO)
			return
		"repair":
			if w.state.supplies.take(_spare(id), 1) > 0:
				w.state.parts[id] = maxf(float(w.state.parts[id]), V3Wear.FIX_TO)
				w.dirt[id] = 0.0
				w._sound("breakers_on")
				_asked.erase(id)
				var left := _have(id)
				tell(n, "New %s in the %s. %s" % [Items.name_of(_spare(id)).to_lower(), nm, "That was the last one. Buy some more in town." if left == 0 else "She's at %d%%." % int(round(w.eff(id) * 100.0))])
				_list_end(n)
				return
	w.state.parts[id] = maxf(float(w.state.parts[id]), V3ShipSys.SERVED)
	w.dirt[id] = 0.0
	tell(n, "The %s is as good as I get it without a new %s." % [nm, Items.name_of(_spare(id)).to_lower()])
	_list_end(n)


func _list_end(n: String) -> void:
	if queue.is_empty() and bool(get_meta("list", false)):
		remove_meta("list")
		tell(n, "That's the whole list, Captain. She'll thank you.", true)


func _ask(n: String, id: String) -> void:
	_asked[id] = true
	var w := sys()
	var t := "The %s is down to %d%%. " % [String(w.by[id]["name"]).to_lower(), int(round(w.eff(id) * 100.0))]
	if id == "battery":
		t = "The batteries are down to %d%%. " % int(round(w.eff(id) * 100.0))
	var part := Items.name_of(_spare(id)).to_lower()
	t += "I have a %s for it. Say so and I'll fit it." % part if _have(id) > 0 else "I'm out of parts for it. We need a %s from town." % part
	tell(n, t)


## how far along, for the mark's ring
func ring(id: String) -> float:
	for j in jobs.values():
		if j["id"] == id and j["there"]:
			return clampf(1.0 - float(j["left"]) / float(j["of"]), 0.02, 1.0)
	return 0.0


## that one next
func first(id: String) -> String:
	if not sys().by.has(id):
		return ""
	var n := hand()
	if n == "":
		return "Nobody aboard can see to it."
	if busy_with(id):
		return "%s is on it." % n
	if not wants(id):
		return "The %s needs nothing now." % String(sys().by[id]["name"]).to_lower()
	queue.erase(id)
	queue.push_front(id)
	return "%s will see to the %s." % [n, String(sys().by[id]["name"]).to_lower()]


func all() -> String:
	var l: Array = sys().entries().map(func(e): return String(e["id"]).get_slice(":", 3)).filter(func(id): return wants(id) and not busy_with(id))
	if l.is_empty():
		return "Nothing needs doing. She's in good shape."
	queue = l
	set_meta("list", true)
	return "%s works through the list, worst first." % hand()


func open_list() -> String:
	var n := hand()
	if n == "":
		return "Nobody aboard can see to her systems."
	var out := []
	var todo := 0
	for e in sys().entries():
		var id := String(e["id"]).get_slice(":", 3)
		e["id"] = "p:care:do:" + id
		if busy_with(id):
			e["value"] = "working on it"
		elif queue.has(id):
			e["value"] = "on the list, number %d" % (queue.find(id) + 1)
		elif wants(id):
			todo += 1
			e["value"] += " · %s: %d" % [Items.name_of(_spare(id)).to_lower(), _have(id)]
		out.append(e)
	if todo > 1:
		out.push_front({"id": "p:care:all", "label": "Work through the list", "icon": "wrench", "tone": "", "value": "%d jobs, worst first" % todo})
	elif not queue.is_empty():
		out.push_front({"id": "p:care:stop", "label": "Leave the rest", "icon": "close", "tone": "", "value": "%d still on the list" % queue.size()})
	_open("%s: what first?" % n, out)
	return ""


## on a system's own mark
func sys_items(id: String) -> Array:
	var n := hand()
	if n == "" or play.kit.working == "repair_" + id:
		return []
	if busy_with(id) or queue.has(id):
		return [["%s: ON IT" % n.to_upper(), "care:do:" + id, false]]
	return [["%s: DO IT" % n.to_upper(), "care:do:" + id, false]] if wants(id) else []


# ------------------------------------------------------------------ the crew's health
func _health() -> void:
	var h: float = play.people.game_hours()
	var dh := maxf(0.0, h - _hours) if _hours >= 0.0 else 0.0
	_hours = h
	var cb = play.combat
	for n in V3Roles.ROSTER:
		if cb != null:
			var hit := int(cb.crew_hits.get(n, 0))
			if hit > int(_hits.get(n, 0)):
				hurt[n] = minf(1.0, float(hurt.get(n, 0.0)) + 0.12 * (hit - int(_hits.get(n, 0))))
			_hits[n] = hit
			if cb.crew_down.has(n) and not _down.has(n):
				hurt[n] = maxf(0.6, float(hurt.get(n, 0.0)))
				_down[n] = true
			elif not cb.crew_down.has(n):
				_down.erase(n)
		if dh <= 0.0:
			continue
		var was := float(tired.get(n, 0.0))
		var out: bool = play.crew != null and play.crew.members().has(n) and not play.crew.flown.has(n) and not _posts().has(n)
		# (a jump of the clock is a night or a nap: everybody slept)
		tired[n] = clampf(was + (dh / TIRE_H if out and dh < 1.5 else -dh / REST_H), 0.0, 1.0)
		hurt[n] = maxf(0.0, float(hurt.get(n, 0.0)) - dh / MEND_H)
		if was < 0.85 and tired[n] >= 0.85 and _say_t <= 0.0 and play.crew.node_of(n) != null:
			_say_t = 180.0
			play.crew._say(n, "I'll keep going, Captain. But I could use a bunk.")


func word(n: String) -> String:
	var h := float(hurt.get(n, 0.0))
	var t := float(tired.get(n, 0.0))
	if h >= 0.5:
		return "hurt"
	if h >= HURT:
		return "bruised"
	if t >= TIRED:
		return "worn out"
	return "a bit tired" if t >= 0.45 else "fit"


func tone(n: String) -> String:
	return "bad" if float(hurt.get(n, 0.0)) >= 0.5 else "worn" if word(n) in ["bruised", "worn out"] else "fine"


func open_health() -> String:
	var m := worker("medic", false)
	if m == "":
		return "No medic aboard."
	var l := V3Roles.ROSTER.keys()
	l.sort_custom(func(a, b): return float(hurt.get(a, 0.0)) * 2.0 + float(tired[a]) > float(hurt.get(b, 0.0)) * 2.0 + float(tired[b]))
	var out := [{"id": "p:care:check", "label": "You", "icon": "person", "tone": _my_tone(), "value": "sit down with %s" % m}]
	out.append({"id": "p:care:round", "label": "See everyone aboard", "icon": "medkit", "tone": "", "value": "one after another"})
	for n in l:
		var v := word(n)
		if visit.get("who", "") == n:
			v = "in the med bay"
		elif patients.has(n):
			v += " · waiting"
		elif not aboard(n):
			v += " · not aboard"
		elif _hours - float(seen.get(n, -99.0)) < FIT_H:
			v += " · seen today"
		out.append({"id": "p:care:see:" + n, "label": n, "icon": "person", "tone": tone(n), "value": v})
	_open("Crew health", out)
	return ""


func _my_tone() -> String:
	var b = play.body
	return "bad" if b.health() < 0.45 or b.injury in b.HURTS else "worn" if b.wound > 0.05 or b.rest < 0.3 else "fine"


func see(n: String) -> String:
	var m := worker("medic", false, n)
	if m == "":
		return "No medic aboard."
	if not aboard(n):
		return "%s isn't aboard." % n
	if n == m:
		return "%s: I'm fine, Captain. I'd know." % m
	if not _free_to_go(n):
		return "%s can't leave the controls in the air." % n
	if visit.get("who", "") == n or patients.has(n):
		return "%s is already on the list." % n
	patients.push_front(n)
	return "%s is called to the med bay." % n


func round_all() -> String:
	var m := worker("medic", false)
	if m == "":
		return "No medic aboard."
	patients = V3Roles.ROSTER.keys().filter(func(n): return n != m and aboard(n) and visit.get("who", "") != n and _free_to_go(n))
	patients.sort_custom(func(a, b): return float(hurt.get(a, 0.0)) + float(tired[a]) > float(hurt.get(b, 0.0)) + float(tired[b]))
	_round = not patients.is_empty()
	return "%s sees everyone, one after another." % m if _round else "There's nobody else aboard."


## whoever holds the ship in the air stays there
func _free_to_go(n: String) -> bool:
	return not (main.in_air() and play.roles.ROSTER[n]["skill"] == "pilot")


func _medic(dt: float) -> void:
	if visit.is_empty():
		for n in hurt:                              # the medic calls them in unasked
			if float(hurt[n]) >= HURT and aboard(n) and _free_to_go(n) and not patients.has(n) and _hours - float(seen.get(n, -99.0)) > 12.0 and worker("medic", false, n) != "":
				patients.append(n)
		while not patients.is_empty() and not aboard(patients[0]):
			patients.pop_front()
		if patients.is_empty():
			if _round:
				_round = false
				_sum_up()
			return
		var p := ""
		for n in patients:                          # (who has a repair in hand comes later)
			if not jobs.has(n) or jobs[n]["do"] == "rest":
				p = n
				break
		if p == "":
			return
		var m := worker("medic", true, p)
		if m == "":
			if worker("medic", false, p) == "":
				patients.clear()
			return
		patients.erase(p)
		visit = {"who": p, "medic": m, "left": EXAM_S}
		_give(m, "see", "", main.sk.med["medic"], 1e9)
		_give(p, "sit", "", main.sk.med["patient"], 1e9)
		return
	var who: String = visit["who"]
	var md: String = visit["medic"]
	if not jobs.has(md) or who != "captain" and not jobs.has(who):
		_visit_over()
		return
	if who == "captain":
		return                                      # (_table runs that one)
	if jobs[md]["there"] and jobs[who]["there"]:
		visit["left"] -= dt * _pace(md, "medic")
		if visit["left"] <= 0.0:
			_seen_to(who, md)


func _visit_over() -> void:
	for n in [visit.get("who", ""), visit.get("medic", "")]:
		if jobs.has(n) and jobs[n]["do"] in ["see", "sit"]:
			jobs.erase(n)
	visit = {}


func medkits() -> int:
	var st := sys().state
	return st.supplies.count("medkit") + st.locker.count("medkit") + play.kit.pack.count("medkit")


func _take_kit() -> bool:
	var st := sys().state
	return st.supplies.take("medkit", 1) > 0 or st.locker.take("medkit", 1) > 0 or play.kit.pack.take("medkit", 1) > 0


func _seen_to(n: String, md: String) -> void:
	_visit_over()
	seen[n] = _hours
	var h := float(hurt.get(n, 0.0))
	var t := ""
	if h >= 0.5:
		var kit := _take_kit()
		hurt[n] = h * (0.25 if kit else 0.6)
		t = "%s is patched up and on light duty." % n if kit else "I did what I could for %s. We need med kits." % n
		if play.combat != null:
			play.combat.crew_hits[n] = 0
			_hits[n] = 0
	elif h >= HURT:
		hurt[n] = h * 0.3
		t = "%s has some bruises. Strapped and sent off." % n
	elif float(tired.get(n, 0.0)) >= TIRED:
		t = "%s is worn out. I sent them to lie down." % n
	else:
		t = "%s is fit." % n
	if float(tired.get(n, 0.0)) >= TIRED or h >= 0.5:
		tired[n] = minf(float(tired[n]), 0.55)
		if main.sk.med.has("rest") and not jobs.values().any(func(j): return j["do"] == "rest"):
			_give(n, "rest", "", main.sk.med["rest"], 45.0)
	if not _round or h >= HURT:
		tell(md, t)


func _sum_up() -> void:
	var m := worker("medic", false)
	if m == "":
		return
	var bad: Array = V3Roles.ROSTER.keys().filter(func(n): return tone(n) != "fine")
	tell(m, "That's everybody seen. All fit to work, Captain." if bad.is_empty() else "That's everybody seen. Go easy on %s for a day." % " and ".join(bad.slice(0, 3)), true)


# ------------------------------------------------------------------ the captain on the table
func check_me() -> String:
	var m := worker("medic", false)
	if m == "":
		return "No medic aboard. Call Sefu back to the ship."
	if main.aboard_parked or not main.captain.visible:
		return "Get out of the seat first. %s%s is in the med bay." % ["Ines can hold her. " if main.in_air() else "", m]
	if play.combat != null and play.combat.in_fight():
		return "Not now."
	if visit.get("who", "") == "captain" or main.auto_busy():
		return ""
	var st: Array = sys().way_to(sys().spot("exam"))
	if st.is_empty() and Vector2(main.captain.position.x - main._ship_at.x - main.sk.med["patient"][1], main.captain.position.z - main._ship_at.z - main.sk.med["patient"][2]).length() > 1.4:
		return "%s is in the med bay. There's no way in from here." % m
	if not visit.is_empty():                       # whoever sits there makes room
		patients.push_front(visit["who"])
		_visit_over()
	if jobs.has(m):
		if jobs[m].get("asked", false):
			queue.push_front(jobs[m]["id"])
		jobs.erase(m)
	_shut()
	visit = {"who": "captain", "medic": m, "left": SELF_S}
	_give(m, "see", "", main.sk.med["medic"], 1e9)
	_sit = 0.0
	_up = false
	st.append({"k": "until", "max": 1e9, "fn": _table, "table": true})
	main.walk_steps(st, "Checkup")
	return ""


## one frame of sitting there; true = he is back on his feet
func _table() -> bool:
	var dt := get_process_delta_time()
	var e: Array = main.sk.med["patient"]
	var face: Vector2 = e[3]
	var cs: CaptainSprite = main.cs
	var dk: ShipDecks = main.sk.decks
	if _sit <= 0.0 and not _up:
		_from = Vector2(main.captain.position.x - main._ship_at.x, main.captain.position.z - main._ship_at.z)
	_sit = clampf(_sit + (-dt if _up else dt) / LadderRide.SIT_T, 0.0, 1.0)
	var y: float = dk.y_at(e[0], _from.x, _from.y)
	var on_floor := Vector3(_from.x, main.sk.floor_y if is_nan(y) else y, _from.y)
	var mark := LadderRide.seat_mark(Vector3(e[1], float(String(e[4]).get_slice(":", 1)) - LadderRide.HIP, e[2]), face)
	main.captain.position = main._ship_at + on_floor.lerp(mark, LadderRide.seat_step(_sit))
	cs.facing = V3Crew._turn(cs.facing, face, dt * 1.5) if _sit < 1.0 else face
	main.captain.facing = cs.facing
	LadderRide.sit_on(cs, _sit if _sit < 1.0 else 1.0, dt)
	if _up:
		if _sit <= 0.0:
			LadderRide.done_on(cs)
			main.captain.position = main._ship_at + on_floor
			return true
		return false
	var md: String = visit.get("medic", "")
	if visit.get("who", "") != "captain" or not aboard(md):       # the medic was called away
		_get_up()
		return false
	if main._stick.length() > 0.3 and _sit >= 1.0:
		_get_up()
		return false
	if _sit >= 1.0 and jobs.has(md) and jobs[md]["there"] and not visit.get("told", false):
		visit["left"] -= dt * _pace(md, "medic")
		if visit["left"] <= 0.0:
			visit["told"] = true
			_report()
	elif visit.get("told", false) and not main.hud.talking():
		_get_up()
	return false


func _get_up() -> void:
	_up = true
	_shut()
	if visit.get("who", "") == "captain":
		_visit_over()


func _bad() -> bool:
	var b = play.body
	return b.injury in b.HURTS or b.wound > 0.05


func _report(you := [], after := "", chips := []) -> void:
	var b = play.body
	var md: String = visit["medic"]
	var l := []
	match String(b.injury):
		"leg": l.append("That ankle is sprained.")
		"arm": l.append("You've torn something in that arm.")
		"bleed": l.append("You're still bleeding. Hold still.")
	if b.wound > 0.05 and b.injury != &"bleed":
		l.append("That cut needs closing.")
	if b.hp < 0.5:
		l.append("You've lost more blood than you think.")
	if b.rest < 0.35:
		l.append("You've been up too long.")
	if b.water < 0.35 and b.food < 0.35:
		l.append("And you need water and a meal.")
	elif b.water < 0.35:
		l.append("And you're dry. Drink something.")
	elif b.food < 0.35:
		l.append("And you haven't eaten.")
	if not _bad() and not signed_off():
		signed_till = play.people.game_hours() + FIT_H
		chips = chips + [["Fit for a day: you tire slower and heal faster", false]]
	if l.is_empty():
		l.append("Heart, lungs, eyes: all good. I've nothing to do here, and I like it that way." if after == "" else "That's you done.")
	var rows := []
	if _bad():
		if medkits() > 0:
			rows.append(["kit", "Patch me up.", "1 of %d med kits" % medkits(), false])
		rows.append(["hands", "Do what you can without a kit.", "Half healed", false])
	if b.rest < 0.6 or b.hp < 0.6:
		rows.append(["lie", "I'll lie down here for a while.", "", false])
	if b.water < 0.5 or b.food < 0.5:
		rows.append(["feed", "Anything to eat and drink in here?", "", false])
	if rows.size() < 4:
		rows.append(["crew", "How is everyone else?", "", false])
	rows.append(["bye", "Thank you, %s." % md, "", false, true])
	_talk(md, (after + " " if after != "" else "") + " ".join(l), rows, you, chips)


func _talk(md: String, line: String, rows: Array, you := [], chips := []) -> void:
	var o := {"pick": _picked}
	if not you.is_empty():
		o["you"] = you
	if not chips.is_empty():
		o["chips"] = chips
	var nd: Node3D = play.crew.node_of(md) if play.crew.node_of(md) != null else play.crew.home_node(md)
	main.hud.talk.open({"id": md.to_lower(), "name": md, "role": play.roles.role_of(md), "kind": "crew", "node": nd}, line, rows, o)


func _picked(id: String, words := "") -> void:
	var b = play.body
	var you := ["You", words, false]
	match id:
		"kit":
			if _take_kit():
				b.wound = 0.0
				b.injury = &""
				b.hp = minf(1.0, b.hp + 0.45)
			_report(you, "Cleaned, closed and bound.")
		"hands":
			b.wound *= 0.4
			if b.injury == &"bleed":
				b.injury = &""
			b.hp = minf(1.0, b.hp + 0.1)
			if b.wound <= 0.05 and not b.injury in b.HURTS:
				_report(you, "It will hold.")
			else:
				_talk(visit["medic"], "It will hold, but it isn't healed. Bring me a med kit and I'll finish it.", [["bye", "Good enough. Thank you.", "", false, true]], you)
		"feed":
			var st := sys().state.supplies
			var ate: bool = b.food < 0.5 and st.take("meal", 1) > 0
			var drank: bool = b.water < 0.5 and st.take("water", 1) > 0
			if ate:
				b.food = minf(1.0, b.food + 0.6)
			if drank:
				b.water = 1.0
			if ate or drank:
				_report(you, "Here. Slowly.")
			else:
				_talk(visit["medic"], "The shelf is empty. We need to stock up in town.", [["bye", "I'll see to it.", "", false, true]], you)
		"lie":
			_shut()
			_get_up()
			b.hp = minf(1.0, b.hp + 0.25)
			play.note(b.sleep())
		"crew":
			var bad: Array = V3Roles.ROSTER.keys().filter(func(n): return tone(n) != "fine")
			var t := "All fit. Tired after a day out, but that's the job."
			if not bad.is_empty():
				t = " ".join(bad.slice(0, 3).map(func(n): return "%s is %s." % [n, word(n)]))
			_talk(visit["medic"], t, [["round", "See everyone aboard, please.", "", false], ["bye", "Thank you, %s." % visit["medic"], "", false, true]], you)
		"round":
			_get_up()
			play.note(round_all())
		_:
			_get_up()


# ------------------------------------------------------------------ for the interface
func med_items() -> Array:
	return [["CHECKUP", "care:check", true], ["CREW HEALTH", "care:health", false]] if active() and not main.sk.med.is_empty() and worker("medic", false) != "" else []


## on their own mark and on his watch
func items(n: String) -> Array:
	if not active() or not aboard(n):
		return []
	if n == hand():
		return [["MAINTENANCE", "care:list", false]]
	return med_items().map(func(i): return [i[0], i[1], false]) if n == worker("medic", false) else []


func press(id: String) -> String:
	if not active():
		return "That needs a ship with her crew aboard."
	var a := id.split(":")
	var k := a[2] if a.size() > 2 else ""
	match a[1]:
		"list": return open_list()
		"do": return first(k)
		"all": return all()
		"stop":
			queue.clear()
			remove_meta("list")
			return "%s finishes what's in hand and leaves the rest." % hand()
		"check": return check_me()
		"health": return open_health()
		"see": return see(k)
		"round": return round_all()
	return ""


func _shut() -> void:
	if main.hud.talking():
		main.hud.talk.close()
	if main.hud.device.is_open():
		main.hud.device.close()


func _open(title: String, rows: Array) -> void:
	if main.hud.device.is_open():
		main.hud.device.close()
	main.hud.open_stack(title, rows)


## one of them to him: over their head when he is near, else over the radio. One at a time, unless it is the last word
func tell(n: String, t: String, last := false) -> void:
	if _say_t > 0.0 and not last:
		return
	_say_t = 9.0
	var nd: Node3D = play.crew.node_of(n) if play.crew.node_of(n) != null else play.crew.home_node(n)
	if nd != null and nd.is_visible_in_tree() and main.captain.visible and nd.global_position.distance_to(main.captain.global_position) < 16.0:
		play.crew._say(n, t)
	else:
		main.hud.toast("%s: %s" % [n, t], 4.5)


# ------------------------------------------------------------------ save
func save_state() -> Dictionary:
	return {"queue": queue + jobs.values().filter(func(j): return j.get("asked", false)).map(func(j): return j["id"]), "tired": tired.duplicate(), "hurt": hurt.duplicate(),
		"seen": seen.duplicate(), "till": signed_till, "asked": _asked.keys(), "stocked": _stocked}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	queue = []
	for id in d.get("queue", []):
		if V3ShipSys.FAULTS.has(id):
			queue.append(String(id))
	for k in ["tired", "hurt", "seen"]:
		if d.get(k) is Dictionary:
			for n in d[k]:
				if V3Roles.ROSTER.has(n):
					get(k)[n] = float(d[k][n])
	signed_till = float(d.get("till", -1.0))
	for id in d.get("asked", []):
		_asked[id] = true
	_stocked = bool(d.get("stocked", false))
