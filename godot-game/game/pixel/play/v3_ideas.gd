class_name V3Ideas
extends Node
## The crew brings the captain ideas (Grigor 12-24 "I like the idea of them ... bringing me ideas. I like the
## disagreement, that way it gives me things to choose"; picked for the game 12-29: "Crew plans, alone and in pairs").
## Something is wrong in Halden, somebody there calls him over, and his squad each have a plan from their own skill.
## He picks one person's plan, or two people for a plan they make together; they walk over and do it, and the town
## remembers how. Words: V3IdeasWords. Tried first as a tappable mock-up (crew-ideas, 12-29).
##
## Team rules: some people and some pairs honestly have no plan; the one he doesn't pick never sulks; one voice at a
## time; what a plan costs in time and credits is told before, what comes of it only afterwards.
##
## The talk window (interface) needs only this:
##   signal opened / changed / closed      changed: ask view() again
##   view() -> {who, name, role, crew: bool, node, text, rows: [[id, words, tag]], faces: [{name, here, on}]}
##             faces is empty while the town person talks; rows are at most 4 and the way out is last
##   choose(id)     a row        pick(name)     a face        close()     a tap outside
## A mark over the person ("idea_door") opens it: play.press("idea:door").
## Links: idea=door|pump starts that one at once; ideas=0 none.

signal opened
signal changed
signal closed

const ARM_R := 62.0            ## m from the spot: it is set up before he can see it
const CALL_R := 24.0
const TALK_R := 5.0
const CREW_R := 45.0           ## crew this close to him can speak up
const PUMP_AFTER_H := 6.0      ## game hours after the door
const WORK_K := 1.1            ## real seconds of work per game minute of the plan (a game hour is about 67 s) ...
const WORK_MIN := 7.0
const WORK_MAX := 22.0
const WALK_MAX := 40.0         ## s: whoever still isn't at the spot by then works from where they are
const PRICE_DAYS := 3
const STORE := Vector2(126, -54)
const AT := {
	"door": {"spot": Vector2(126.5, -47.0), "from": Vector2(127.2, -45.6), "work": [Vector2(122.6, -48.8), Vector2(125.2, -48.8)], "face": Vector2(0, -1), "vent": Vector2(134.6, -54.5), "out": Vector2(129.5, -48.0)},
	"pump": {"spot": Vector2(71.0, -46.0), "from": Vector2(73.4, -44.8), "work": [Vector2(69.2, -46.2), Vector2(71.4, -46.0)], "face": Vector2(0, -1)},
}
const WELL := Vector2(84.5, -43.5)
const TOBY := Vector2(127.8, -47.0)

var main: Node3D
var play: Node
var on := true
var st := {}                     ## id -> {state: "" wait | call | open | work | soak | done, key, at_h, until}
var open := ""                   ## the problem whose window is up
var step := ""                   ## "talk:<node>" or "huddle"
var sel: Array = []              ## one or two names
var flags := {}                  ## things people told him (cheap)
var tag := {}                    ## problem -> what the town remembers: saved broke patch fixed well
var tag_day := 0
var job := {}                    ## {id, who: [names], plan, t, len, stage: go|do, next}
var tell: Array = []             ## [who, line]: said as soon as he is close enough to hear it
var toby := {}                   ## the townsfolk entry
var toby_rest := 0               ## the day Toby is on both feet again
var _clock := 0.0
var _look := 0.0
var _call_t := {}
var _gather_t := 0.0             ## s he is still calling them over: out of the rover first, then on him
var _held := {}                  ## townsperson id -> their role before they were asked to wait there
var _free_t := {}                ## townsperson id -> s till they go on with their day
var _walls: Array = []
var _drawn := {}
var _load := {}
var window: V3IdeasWindow


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Ideas"
	for id in AT:
		st[id] = {"state": "", "key": "", "at_h": 0.0, "until": 0.0}
	on = str(main.get("opts").get("ideas", "1")) != "0"


func hours() -> float:
	return float(play.day) * 24.0 + float(main.hour)


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func _g(p: Vector2) -> Vector3:
	return Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)


func _state(id: String) -> String:
	return st[id]["state"]


func _words(id: String) -> Dictionary:
	return V3IdeasWords.PROBLEMS[id]


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if not on or main == null or not play.people._bound:
		return
	delta = minf(delta, 0.1)
	_clock += delta
	if not _load.is_empty():
		_apply_load()
	if not job.is_empty():
		_work(delta)
	for id in _free_t.keys():
		_free_t[id] = float(_free_t[id]) - delta
		if float(_free_t[id]) <= 0.0:
			_release(id)
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.3
	if _clock < 4.0:
		return
	var want := str(main.get("opts").get("idea", ""))
	if AT.has(want) and _state(want) == "" and not flags.has("linked"):
		flags["linked"] = true
		begin(want, true)
	if _gather_t > 0.0:
		_gather()
	for id in AT:
		_tick(id)
	_tell()
	_toby_tick()
	if open != "" and (not main.captain.visible or play.combat.in_fight() or _cap2().distance_to(AT[open]["spot"]) > 22.0):
		close()


## "Crew, to me.": whoever sits in the rover steps out, and each comes to him as soon as they are on their feet
func _gather() -> void:
	_gather_t -= 0.3
	var m: Dictionary = play.crew.members()
	if m.values().any(func(c): return c["state"] in ["in", "walk"]):
		main.rover.dismount()
	for n in V3IdeasWords.ORDER:
		if m.has(n) and m[n]["state"] in ["out", "order"] and play.crew.orders.get(n, "") != "follow":
			play.crew.order(n, "follow")


func _quiet() -> bool:
	return main.captain.visible and main._parked and not play.body.dead and not play.combat.in_fight() and not main.storm.on


func _tick(id: String) -> void:
	var s: Dictionary = st[id]
	match s["state"]:
		"":
			var due: bool = id == "door" or (_state("door") == "done" and hours() >= float(st["door"]["at_h"]) + PUMP_AFTER_H)
			if due and _quiet() and _cap2().distance_to(AT[id]["spot"]) < ARM_R and not _inside_store():
				begin(id)
		"call":
			var pr: Dictionary = _giver(id)
			if _quiet() and play.people.shown(pr) and play.people.pos_of(pr).distance_to(main.captain.global_position) < CALL_R \
					and _clock - float(_call_t.get(id, -99.0)) > 40.0:
				_call_t[id] = _clock
				play.people.say(pr, _words(id)["call"])
		"soak":
			if hours() >= float(s["until"]):
				_finish(id)


func _giver(id: String) -> Dictionary:
	return play.people.by_id[_words(id)["from"]]


## the problem is there from now on (its person waits by it)
func begin(id: String, at_once := false) -> void:
	if not job.is_empty() and job["id"] == id:
		return
	st[id] = {"state": "call", "key": "", "at_h": hours(), "until": 0.0}
	tag.erase(id)
	_hold(id, at_once)
	if id == "door":
		_shut(true)
		_toby_in()
	_scenery()


# ------------------------------------------------------------------ the people of the town who are part of it
func _hold(id: String, at_once := false) -> void:
	var pr := _giver(id)
	var f: Dictionary = pr["folk"]
	var to: Vector2 = AT[id]["from"]
	if not _held.has(pr["id"]):
		_held[pr["id"]] = f["role"]
	_free_t.erase(pr["id"])
	f["stay"] = true                          # not home at night: this can't wait
	f["home_face"] = Vector2(0, 1)
	var cp := _cap2()
	if at_once or (cp.distance_to(f["p"]) > 40.0 and cp.distance_to(to) > 40.0) or not main.folk.awake or not (f["node"] as Node3D).visible:
		f["p"] = to
		f["legs"] = []
		f["role"] = "loiter"
		f["node"].visible = main.folk.awake
	else:
		f["role"] = "walker"                  # in his sight: they walk there, _arrive() stops them
		f["legs"] = [to]
		f["wait"] = 0.0
		f["to"] = to


func _arrive() -> void:
	for id in _held:
		var f: Dictionary = play.people.by_id[id]["folk"]
		if f.has("to") and (f["p"] as Vector2).distance_to(f["to"]) < 0.4:
			f["role"] = "loiter"
			f["legs"] = []
			f.erase("to")


func _release(id: String) -> void:
	_free_t.erase(id)
	if not _held.has(id):
		return
	var f: Dictionary = play.people.by_id[id]["folk"]
	f["role"] = _held[id]
	f["legs"] = []
	f["wait"] = 2.0
	f.erase("stay")
	f.erase("to")
	_held.erase(id)


func _toby() -> Dictionary:
	if toby.is_empty():
		main.folk._add("loiter", TOBY, Vector2(0, 1), main.folk.LOOKS[0])
		toby = main.folk.folk[-1]
		if main.folk.has_method("wear"):          # Halden's clothes: Halvar's outfit, as on his portrait
			main.folk.wear(toby, "toby")
		toby["who"] = "toby"
		var pr := {"id": "toby", "name": "Toby", "role": "Depot hand", "group": "Locals", "folk": toby, "tie": 0.0, "met": false,
			"last_talk": -99.0, "greet_t": -999.0, "said": [], "home": false}
		play.people.by_id["toby"] = pr
		play.people.people.append(pr)
	return toby


func _store() -> int:
	for i in main.scatter.inside.size():
		if main.scatter.inside[i]["id"] == "town_store":
			return i
	return -1


func _inside_store() -> bool:
	return Rect2(STORE - Vector2(7.5, 4.5), Vector2(15, 9)).grow(0.6).has_point(_cap2())


func _toby_in() -> void:
	var f := _toby()
	f["bld"] = _store()                      # indoors: seen only from inside, and nobody gets in
	f["role"] = "kneel"
	f["p"] = Vector2(124.0, -51.2)
	f["node"].visible = false


func _toby_out() -> void:
	var f := _toby()
	f.erase("bld")
	f["p"] = TOBY
	f["home_face"] = Vector2(-0.3, 1)
	f["face"] = Vector2(-0.3, 1)
	f["role"] = "kneel"
	f["node"].visible = main.folk.awake


func _toby_tick() -> void:
	_arrive()
	if toby.is_empty() or toby.has("bld"):
		return
	toby["role"] = "kneel" if int(play.day) < toby_rest else "loiter"
	var h: float = main.hour
	if main.folk.awake and h >= 6.0 and h < 22.0 and not main.storm.on:
		toby["node"].visible = true              # (the town's people come back in the morning the same way)


## the store's two doors: shut while the problem lasts
func _shut(yes: bool) -> void:
	for r in _walls:
		main.scatter.solids.erase(r)
	_walls.clear()
	if yes:
		_walls = [Rect2(121.2, -49.8, 4.6, 0.6), Rect2(128.7, -49.8, 1.6, 0.6)]
		main.scatter.solids.append_array(_walls)


## what a plan leaves behind: the wrecked door's sheet by the wall, the old survey well with its hand pump
func _scenery() -> void:
	_piece("ideas_sheet", "scrap_sheet", Vector2(120.6, -47.9), tag.get("door", "") == "broke")
	_piece("ideas_well", "crk_intake", WELL, tag.get("pump", "") == "well")


func _piece(key: String, id: String, at: Vector2, yes: bool) -> void:
	if yes == _drawn.has(key):
		return
	if yes:
		_drawn[key] = true
		main.pieces.begin_chunk(key)
		main.pieces.add(id, _g(at), 1.0)
		main.pieces.end_chunk()
	else:
		_drawn.erase(key)
		main.pieces.drop_chunk(key)
	main.hf.mark_dirty()


## clean water to fill the canteen from (V3Body.near_water)
func well_near(p: Vector2) -> bool:
	return tag.get("pump", "") == "well" and p.distance_to(WELL) < 3.5


## what Halden's traders charge him for a few days: they saw what he did to the depot, or for Toby
func price_k() -> float:
	if tag.is_empty() or int(play.day) >= tag_day + PRICE_DAYS:
		return 1.0
	return {"broke": 1.25, "saved": 0.85}.get(tag.get("door", ""), 1.0)


# ------------------------------------------------------------------ who is there
func _here(n: String) -> bool:
	return play.roles._free(n) and not play.roles.task.has(n) and play.roles._dist(n) < CREW_R


func here() -> Array:
	return V3IdeasWords.ORDER.filter(_here)


static func key_of(who: Array) -> String:
	return " ".join(V3IdeasWords.ORDER.filter(func(n): return who.has(n)))


## the plan of one or two people for this problem ({} if none picked), its price as it is for him today
func plan(id: String, who: Array) -> Dictionary:
	if who.is_empty():
		return {}
	var w := _words(id)
	var p: Dictionary = (w["plans"] if who.size() == 1 else w["pairs"]).get(key_of(who), {}).duplicate()
	if int(p.get("cr", 0)) == 220 and flags.has("cheap"):
		p["cr"] = 150                         # Wenna squares it with Ama
	return p


# ------------------------------------------------------------------ the window
func talk(id: String) -> void:
	if not _state(id) in ["call", "open"]:
		return
	if window == null:
		window = V3IdeasWindow.new(main, self)
	if main.hud.talk == null:
		main.hud.talk = V3TalkWindow.new(main.hud)
	open = id
	sel = []
	step = "huddle" if _state(id) == "open" else "talk:start"
	opened.emit()


func close() -> void:
	if open == "":
		return
	open = ""
	step = ""
	sel = []
	closed.emit()


func _go(s: String) -> void:
	if s == "end":
		close()
		return
	step = s if s == "huddle" else "talk:" + s
	if s == "huddle":
		st[open]["state"] = "open"
	else:
		var nd: Dictionary = _words(open)["talk"][s]
		if nd.has("flag"):
			flags[nd["flag"]] = true
	changed.emit()


func pick(n: String) -> void:
	if step != "huddle" or not _here(n):
		return
	if sel.has(n):
		sel.erase(n)
	else:
		sel.append(n)
		if sel.size() > 2:
			sel.pop_front()
	changed.emit()


func choose(rid: String) -> void:
	if open == "":
		return
	if rid == "end":
		close()
	elif rid.begins_with("go:"):
		_go(rid.substr(3))
	elif rid.begins_with("with:"):
		sel = [sel[0], rid.substr(5)]
		changed.emit()
	elif rid == "gather":
		_gather_t = 12.0
		close()
	elif rid == "do":
		start(open, sel.duplicate())


func view() -> Dictionary:
	if open == "":
		return {}
	var w := _words(open)
	if step != "huddle":
		var s: Dictionary = w["talk"][step.substr(5)]
		var rows := []
		for r in s["replies"]:
			if r.has("need") and not _here(r["need"]) or r.has("done") and tag.get(r["done"], "") == "":
				continue
			rows.append(["end" if r["go"] == "end" else "go:" + r["go"], r["t"], r.get("tag", "")])
		return _speaker(s["who"]).merged({"text": s["say"], "rows": rows, "faces": []})
	var faces := []
	for n in V3IdeasWords.ORDER:
		faces.append({"name": n, "here": _here(n), "on": sel.has(n)})
	sel = sel.filter(_here)
	var p := plan(open, sel)
	var leave := ["end", "Not now.", ""]
	if here().is_empty():
		return _speaker(w["from"]).merged({"text": "Where's your crew, Captain?", "rows": [["gather", "Crew, to me.", ""], leave], "faces": faces})
	if p.is_empty():
		return {"who": "", "name": w["title"], "role": "", "crew": false, "node": null, "faces": faces, "rows": [leave],
			"text": "Tap one for their plan. Tap two for a plan they make together."}
	var by: String = p.get("by", sel[0])
	var v := _speaker(by)
	if sel.size() == 2:
		v["name"] = "%s and %s" % [by, sel[0] if sel[1] == by else sel[1]]
		v["role"] = ""
	var text: String = p["say"]
	var rows2 := []
	if not p.has("no"):
		var cr := int(p.get("cr", 0))
		if cr > play.jobs.credits:
			text += " But we don't have %d credits." % cr
		else:
			rows2.append(["do", "Do it.", _span(int(p["min"])) + (", %d credits" % cr if cr > 0 else "")])
	if p.has("not") and _here(p["not"][0]):
		rows2.append(["with:" + p["not"][0], "%s: %s" % [p["not"][0], p["not"][1]], "Take both"])
	rows2.append(leave)
	return v.merged({"text": text, "rows": rows2, "faces": faces})


func _speaker(who: String) -> Dictionary:
	if V3IdeasWords.ORDER.has(who):
		return {"who": who, "name": who, "role": play.roles.role_of(who), "crew": true, "node": play.crew.node_of(who)}
	var pr: Dictionary = play.people.by_id[who]
	return {"who": who, "name": pr["name"], "role": pr["role"], "crew": false, "node": play.people.node_of(pr)}


static func _span(m: int) -> String:
	return "Until morning" if m >= 600 else "1 h 30 min" if m == 90 else "1 hour" if m == 60 else "%d min" % m


# ------------------------------------------------------------------ doing it
func start(id: String, who: Array) -> bool:
	var p := plan(id, who)
	if p.is_empty() or p.has("no") or not job.is_empty() or int(p.get("cr", 0)) > play.jobs.credits or not who.all(_here):
		return false
	close()
	play.jobs.credits -= int(p.get("cr", 0))
	st[id]["state"] = "work"
	st[id]["key"] = key_of(who)
	job = {"id": id, "who": who, "plan": p, "t": 0.0, "stage": "go", "next": 0.6, "len": clampf(float(p["min"]) * WORK_K, WORK_MIN, WORK_MAX)}
	var spots: Array = AT[id]["work"]
	for i in who.size():
		var at: Vector2 = AT[id]["vent"] if id == "door" and who[i] == "Kaia" else spots[i]
		play.roles.task[who[i]] = {"kind": "idea", "who": "idea_" + id, "at": _g(at), "t": 0.0, "stage": ""}
	# one of the others answers, and never sulks
	var left := here()
	var o: String = p["not"][0] if p.has("not") and left.has(p["not"][0]) else (left[0] if not left.is_empty() else "")
	if o != "":
		play.crew._say(o, V3IdeasWords.FAIR[o])
	return true


func _work(delta: float) -> void:
	var id: String = job["id"]
	for n in job["who"]:
		if play.roles.task.get(n, {}).get("kind", "") != "idea":     # shot down, or sent aboard: the plan is off for now
			_stop_work("open")
			play.note("%s had to leave it. The plan can still be done." % n)
			return
	job["t"] = float(job["t"]) + delta
	if job["stage"] == "go":
		var all_there := true
		for n in job["who"]:
			var t: Dictionary = play.roles.task[n]
			if play.roles._near(n, t["at"], 1.9) or float(job["t"]) > WALK_MAX:
				_settle(id, n, t)
			else:
				all_there = false
		if all_there:
			job["stage"] = "do"
			job["t"] = 0.0
		return
	for n in job["who"]:
		_settle(id, n, play.roles.task[n])
	job["next"] = float(job["next"]) - delta
	if float(job["next"]) <= 0.0:
		job["next"] = randf_range(0.7, 1.9)
		_noise(id, ["impact_metal", "clunk", "creak"][randi() % 3] if id == "door" else ["clunk", "tick", "impact_metal"][randi() % 3], 0.6)
	if float(job["t"]) >= float(job["len"]):
		if int(job["plan"]["min"]) >= 600:
			# it has to sit overnight: they come back to him, it is ready at seven
			st[id]["until"] = (floorf((hours() + 6.0 - 7.0) / 24.0) + 1.0) * 24.0 + 7.0
			var who: Array = job["who"]
			_stop_work("soak")
			play.crew._say(who[0], "That's all we can do tonight. It'll be ready in the morning.")
		else:
			_finish(id)


## at the spot: down on one knee, facing the work; whoever went in by the roof is out of sight
func _settle(id: String, n: String, t: Dictionary) -> void:
	t["t"] = 1.0
	var cs = play.crew.members()[n]["cs"]
	cs.facing = AT[id]["face"]
	if id == "door" and n == "Kaia":
		(play.crew.node_of(n) as Node3D).visible = false


func _noise(id: String, snd: String, vol: float) -> void:
	var k := clampf(1.0 - _cap2().distance_to(AT[id]["spot"]) / 45.0, 0.0, 1.0)
	if k > 0.02:
		play.sound.play(snd, vol * k, randf_range(0.85, 1.1))


func _stop_work(state: String) -> void:
	var id: String = job["id"]
	for n in job["who"]:
		if play.roles.task.get(n, {}).get("kind", "") == "idea":
			play.roles.task.erase(n)
		if id == "door" and n == "Kaia" and not play.crew.flown.has(n):
			var nd: Node3D = play.crew.node_of(n)
			if not nd.visible and not play.combat.crew_down.has(n):
				nd.global_position = _g(AT[id]["out"])       # out through the side door
			nd.visible = true
	job = {}
	st[id]["state"] = state


func _finish(id: String) -> void:
	var key: String = st[id]["key"]
	var p := plan(id, Array(key.split(" ")))
	if not job.is_empty() and job["id"] == id:
		_stop_work("done")
	st[id]["state"] = "done"
	st[id]["at_h"] = hours()
	tag[id] = p["tag"]
	var bad: Array = p.get("bad", [])
	if id == "door":
		tag_day = int(play.day)
		toby_rest = int(play.day) + (1 if not bad.has("Toby has to rest") else 3)
		_shut(false)
		_toby_out()
		_noise(id, "door", 1.0)
		if tag[id] == "broke":
			_noise(id, "impact_metal", 1.0)
		if bad.has("Kaia came down hard"):
			play.combat.crew_hits["Kaia"] = maxi(2, int(play.combat.crew_hits.get("Kaia", 0)))   # whoever is the medic sees to it
	else:
		_noise(id, "drip", 1.0)
	_scenery()
	var from: String = _words(id)["from"]
	play.people.town_deed(from, 4.0 * float(p["town"]))
	play.jobs.standing = clampf(play.jobs.standing + 2.0 * float(p["town"]), 0.0, 100.0)
	_free_t[from] = 75.0
	play.note(". ".join(p["good"] + bad) + ".")
	if id == "door":
		play.note("Halden's traders ask a quarter more for three days. It was the depot's only door." if tag[id] == "broke" else "Halden's traders give you a better price for three days.")
	tell.append(p["after"].duplicate())


## the line that belongs to it is said when he is near enough to hear it, one voice at a time
func _tell() -> void:
	if tell.is_empty() or open != "" or not _quiet():
		return
	var who: String = tell[0][0]
	var crew: bool = V3IdeasWords.ORDER.has(who)
	var nd: Node3D = play.crew.node_of(who) if crew else play.people.node_of(play.people.by_id[who])
	if nd == null or not nd.is_visible_in_tree() or nd.global_position.distance_to(main.captain.global_position) > 26.0:
		return
	var l: Array = tell.pop_front()
	if crew:
		play.crew._say(who, l[1])
	else:
		play.people.say(play.people.by_id[who], l[1])


# ------------------------------------------------------------------ for the interface and the rings
func markers() -> Array:
	var out := []
	if not on or open != "" or not main.captain.visible or play.combat.in_fight():
		return out
	for id in AT:
		if _state(id) in ["call", "open"] and play.people.shown(_giver(id)):
			var pr := _giver(id)
			out.append({"key": "idea_" + id, "pos": play.people.pos_of(pr) + Vector3(0, 2.5, 0), "icon": "talk", "r": TALK_R,
				"items": [["TALK TO %s" % String(pr["name"]).to_upper(), "idea:" + id, true]], "name": pr["name"]})
	return out


## the problem this townsperson is waiting with, "" if none (their own tap and ring open it too)
func of_person(pid: String) -> String:
	for id in AT:
		if on and _words(id)["from"] == pid and _state(id) in ["call", "open"]:
			return id
	return ""


## on a crew member's ring while a problem he knows about is close by
func crew_items(n: String) -> Array:
	for id in AT:
		if on and _state(id) == "open" and _cap2().distance_to(AT[id]["spot"]) < 20.0 and _here(n):
			return [["WHAT WOULD YOU DO?", "idea:%s:%s" % [id, n], true]]
	return []


func press(id: String) -> String:
	var p := id.split(":")
	if p.size() < 2 or not AT.has(p[1]):
		return ""
	if p[0] == "idea_test":                 # the device's test row: this problem, now, from the start
		if not job.is_empty():
			return "The crew is still busy with the last one."
		if p[1] == "pump":
			_release("wenna")
		begin(p[1], true)
		flags.erase("cheap")
		return "%s is waiting %s in Halden." % [_giver(p[1])["name"], "by the depot" if p[1] == "door" else "under the water tower"]
	talk(p[1])
	if p.size() > 2 and step == "huddle":
		sel = []
		pick(p[2])
	return ""


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var s := st.duplicate(true)
	for id in s:
		if s[id]["state"] == "work":
			s[id]["state"] = "open"           # saved in the middle of it: they start over (what it cost is given back)
	var d := {"st": s, "flags": flags, "tag": tag, "tag_day": tag_day, "rest": toby_rest}
	if not job.is_empty():
		d["back"] = int(job["plan"].get("cr", 0))
	return d


func load_state(d) -> void:
	if typeof(d) == TYPE_DICTIONARY:
		_load = d


func _apply_load() -> void:
	var d := _load
	_load = {}
	for id in AT:
		var s = d.get("st", {}).get(id)
		if typeof(s) == TYPE_DICTIONARY:
			st[id] = {"state": str(s.get("state", "")), "key": str(s.get("key", "")), "at_h": float(s.get("at_h", 0.0)), "until": float(s.get("until", 0.0))}
	flags = Dictionary(d.get("flags", {}))
	tag = Dictionary(d.get("tag", {}))
	tag_day = int(d.get("tag_day", 0))
	toby_rest = int(d.get("rest", 0))
	play.jobs.credits += int(d.get("back", 0))
	for id in AT:
		if _state(id) in ["call", "open"]:
			_hold(id)
	if _state("door") in ["call", "open"]:
		_shut(true)
		_toby_in()
	elif _state("door") == "done":
		_toby_out()
	_scenery()
