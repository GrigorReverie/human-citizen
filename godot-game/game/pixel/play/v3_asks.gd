class_name V3Asks
extends Node
## What he can ask the squad for that has nothing to do with fighting (Grigor 12-30 "I want to be able to ask the squad
## to do more non military things"): an errand into Halden, something to eat or drink from the land, a repair, a
## breather, a word, or one of them taking the lead ("You take this one, Kaia", picked 12-24). Words: V3AsksWords.
##
## One window for all of it (V3AsksWindow, the shared conversation window): the five faces, six kinds of request under
## them, and up to three requests. A face picked = that person does it; nobody picked = whoever is best at it goes.
## Opened by tapping a squad member twice, ASK on the SQUAD button, or the rings.
##
## Camps belong to V3Camp: it lists what it offers with ask_items(who) and starts it with ask(id, who); busy(name),
## lend(name) and back(name) say who is free. All five are optional.
##
## Team rules: what it costs in time and credits is told before, what comes of it afterwards; everybody comes back by
## themselves; one voice at a time; a fight calls back whoever is near; nothing is drawn in the world but a small mark
## over somebody who needs his answer. Each place in Halden once a day. Nothing here runs while nobody is on a job.

signal opened
signal changed
signal closed

const COMMS := 60.0             ## m: this close to him they can be asked
const TOWN_R := 260.0           ## m from a door: they walk there
const STAY := 14.0              ## s indoors
const FIND_R := 54.0
const FIX_R := 140.0
const LEAD_R := 380.0
const SIT_R := 2.3
const REPAIR := {"Rook": 1.0, "Odile": 0.6, "Mira": 0.6}

var main: Node3D
var play: Node
var on := true
var open := ""                  ## "" | main | hear:<name> | favour:<step> | said
var who := ""                   ## the face picked, "" = the whole squad
var tab := "town"
var page := 0
var said_line := ""             ## what they just answered (the window's "said" step)
var chips: Array = []
var job := {}                   ## name -> {kind, stage, t, ...}
var ask := {}                   ## name -> {ask, at}: they are back and need his answer
var done := {}                  ## "place Name" -> true: the first visit's story is told
var day_of := {}                ## place -> the day somebody went
var led := {}                   ## name -> true: their walk in Halden is done
var tags := {}
var fav := ""                   ## "" | asked | promise | bolt | given | no
var runs := 0
var _finds := {}
var _clock := 0.0
var _look := 0.0
var _lent := {}                 ## who left the camp for one of his jobs
var _sit := {}                  ## {c: Vector2, t: s} while the squad takes five
var _lead_goal = null
var window: V3AsksWindow


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Asks"
	on = str(main.get("opts").get("asks", "1")) != "0"


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func _g(p: Vector2) -> Vector3:
	return Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)


func _pos(n: String) -> Vector2:
	var q: Vector3 = (play.crew.node_of(n) as Node3D).global_position
	return Vector2(q.x, q.z)


func _say(n: String, t: String) -> void:
	play.crew._say(n, t)


func _camp(fn: String) -> bool:
	return play.on("camp") and play.camp.has_method(fn)


# ------------------------------------------------------------------ who can be asked
func can_ask(n: String) -> bool:
	var c: Dictionary = play.crew.members().get(n, {})
	if c.is_empty() or not c["state"] in ["out", "order", "camp"] or not (c["node"] as Node3D).visible:
		return false
	return not job.has(n) and not ask.has(n) and not play.roles.task.has(n) and not play.crew.flown.has(n) and not play.roles._down(n) \
		and _pos(n).distance_to(_cap2()) < COMMS and not (_camp("busy") and play.camp.busy(n))


func all_free() -> Array:
	return V3AsksWords.ORDER.filter(can_ask)


## the best of those who are free ("" = nobody)
func _best(names: Array) -> String:
	for n in names + V3AsksWords.ORDER:
		if can_ask(n):
			return n
	return ""


func can_open() -> bool:
	return on and main.captain.visible and main._parked and not play.body.dead and not play.combat.in_fight()


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if not on or main == null:
		return
	delta = minf(delta, 0.1)
	_clock += delta
	if not job.is_empty():
		for n in job.keys():
			if job.has(n):
				_run(n, delta)
		_follow(delta)
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.4
	if open != "" and not can_open():
		close()
	for n in _lent.keys():
		if not job.has(n) and not play.roles.task.has(n):
			_lent.erase(n)
			if _camp("back"):
				play.camp.back(n)
	if play.combat.in_fight():
		for n in job.keys():
			if job[n]["kind"] != "town" or not job[n]["stage"] in ["in"]:
				_end(n)
	if fav == "" and runs > 0 and open == "" and can_open() and can_ask("Rook") and _town(_cap2()) < 60.0 and _clock > 20.0 and _pos("Rook").distance_to(_cap2()) < 12.0:
		fav = "asked"
		ask["Rook"] = {"favour": true, "at": _clock}
		_say("Rook", V3AsksWords.FAVOUR["call"])


static func _town(p: Vector2) -> float:
	return p.distance_to(Vector2(108, -30))


# ------------------------------------------------------------------ the window
func show(n := "", t := "") -> void:
	if not can_open():
		return
	if window == null:
		window = V3AsksWindow.new(main, self)
	if main.hud.talk == null:
		main.hud.talk = V3TalkWindow.new(main.hud)
	_finds = {}
	who = n
	page = 0
	chips = []
	open = "main"
	if ask.has(n):
		_hear(n)
	elif t != "":
		tab = t
	elif _items(tab, who).is_empty():
		for k in V3AsksWords.TABS:
			if not _items(k[0], who).is_empty():
				tab = k[0]
				break
	opened.emit()


func close() -> void:
	if open == "":
		return
	open = ""
	who = ""
	chips = []
	closed.emit()


func pick(n: String) -> void:
	if open != "main" and open != "said":
		return
	var c: Dictionary = play.crew.members().get(n, {})
	if not can_ask(n) and not job.has(n) and not ask.has(n):
		return
	open = "main"
	who = "" if who == n else n
	page = 0
	chips = []
	if ask.has(who):
		_hear(who)
	changed.emit()


func set_tab(t: String) -> void:
	if open != "main" and open != "said":
		return
	open = "main"
	tab = t
	page = 0
	chips = []
	changed.emit()


func _hear(n: String) -> void:
	who = n
	open = "favour:start" if ask[n].has("favour") else "hear:" + n


func view() -> Dictionary:
	if open == "":
		return {}
	var W := V3AsksWords
	var bye := ["end", "Never mind.", ""]
	if open.begins_with("hear:"):
		var rows := []
		var a: Array = ask[who]["ask"]
		for i in a.size():
			var cr := int(a[i].get("cr", 0))
			rows.append(["ans:%d" % i, a[i]["t"], "%d credits" % cr if cr > 0 else ""])
		return _speaker(who).merged({"text": ask[who]["say"], "rows": rows, "faces": [], "tabs": []})
	if open.begins_with("favour:"):
		var f: Dictionary = W.FAVOUR[open.substr(7)]
		return _speaker("Rook").merged({"text": f["say"], "rows": (f["ask"] as Array).map(func(r): return ["fav:" + r["go"], r["t"], ""]), "faces": [], "tabs": []})
	var faces := []
	for n in W.ORDER:
		faces.append({"name": n, "here": can_ask(n) or job.has(n) or ask.has(n), "on": who == n})
	if who != "" and not can_ask(who) and not job.has(who):
		who = ""
	var tabs := []
	for k in W.TABS:
		tabs.append([k[0], k[1], not _items(k[0], who).is_empty(), k[0] == tab])
	var v := _speaker(who) if who != "" else {"who": "", "name": "Your squad", "role": "", "crew": true, "node": null}
	if job.has(who):
		var lead: bool = job[who]["kind"] == "lead"
		return v.merged({"text": W.BUSY if not lead else "Tired of looking at my back?", "faces": faces, "tabs": [],
			"rows": [["back", "I'll take it from here." if lead else "Leave it. Come back to me.", ""], ["end", "Carry on.", ""]]})
	if open == "said":
		return v.merged({"text": said_line, "rows": [bye if chips.is_empty() else ["end", "Good.", ""]], "faces": faces, "tabs": tabs})
	if all_free().is_empty():
		return v.merged({"text": "Nobody is close enough to ask.", "faces": faces, "tabs": [], "rows": [["gather", "Crew, to me.", ""], bye]})
	var it := _items(tab, who)
	var rows := it.duplicate()                # its own list: adding "Never mind" to it hid why there is nothing to ask
	if it.size() > 3:                         # two at a time and "Something else", so no row is ever left out
		var pages := (it.size() + 1) / 2
		rows = it.slice((page % pages) * 2, (page % pages) * 2 + 2)
		rows.append(["more", "Something else.", "%d of %d" % [page % pages + 1, pages]])
	rows.append(bye)
	var text: String = (W.HI[who][tab] if who != "" else W.ALL[tab]) if not it.is_empty() else _none(tab)
	return v.merged({"text": text, "rows": rows, "faces": faces, "tabs": tabs})


func _speaker(n: String) -> Dictionary:
	return {"who": n, "name": n, "role": play.roles.role_of(n), "crew": true, "node": play.crew.node_of(n)}


func _none(t: String) -> String:
	var x = V3AsksWords.NONE[t]
	if x is Dictionary:
		return x["far"] if _town(_cap2()) > TOWN_R else x["night"] if not _day() else x["done"]
	return x


func _day() -> bool:
	return main.hour >= 6.0 and main.hour < 22.0


## everything he could ask for under one heading, best first: [[id, his words, tag]]
func _items(t: String, n: String) -> Array:
	if n == "" and all_free().is_empty() or n != "" and not can_ask(n):
		return []
	var W := V3AsksWords
	var out := []
	match t:
		"town":
			if not _day() or _town(_cap2()) > TOWN_R:
				return out
			var ps := W.PLACES.keys().filter(func(p): return int(day_of.get(p, -1)) != int(play.day) and not job.values().any(func(j): return j.get("place", "") == p))
			ps.sort_custom(func(a, b): return _rank(a, n) < _rank(b, n))
			for p in ps:
				var w := n if n != "" else _best(W.PLACES[p]["best"])
				var cr := int(_errand(p, w).get("cr", 0))
				var time := _mins(_pos(w).distance_to(W.PLACES[p]["door"]) * 2.0 / 4.0 + STAY)
				out.append(["town:%s:%s" % [p, w], W.PLACES[p]["ask"], (w if n == "" else time) + (", %d credits" % cr if cr > 0 else "")])
		"find":
			var f := _find_spots()
			if n == "" and f.size() > 1 and all_free().size() > 1:
				out.append(["findall", W.FOUND_ALL, ""])
			for k in f:
				var w2 := n if n != "" else _best(W.FIND[k][3])
				out.append(["find:%s:%s" % [k, w2], W.FIND[k][0], w2 if n == "" else _mins(_pos(w2).distance_to(f[k]) * 2.0 / 3.0 + float(W.FIND[k][4]))])
		"fix":
			for id in play.kit.FIXES:
				var fx: Dictionary = play.kit.FIXES[id]
				if not play.kit.fix_broken(id) or play.roles.doing(id) or _cap2().distance_to(fx["pos"]) > FIX_R:
					continue
				var able: Array = play.roles.JOB_CREW.get(fx["job"], []).map(func(e): return e[0])
				var w3: String = n if n != "" and able.has(n) else "" if n != "" else play.roles.who_can(fx["job"])
				if w3 != "" and can_ask(w3):
					out.append(["fix:%s:%s" % [id, w3], "See to the %s." % String(fx["title"]).to_lower(), (w3 + ", p" if n == "" else "P") + "ays %d" % int(fx["pay"])])
			var bad := _ship_bad()
			var w4 := n if n != "" else _best(REPAIR.keys())
			if bad != "" and REPAIR.has(w4):
				out.append(["ship:" + w4, "See to the ship's %s." % String(play.wear.by[bad]["name"]).to_lower(), w4 if n == "" else ""])
			if n in ["", "Rook"] and can_ask("Rook") and play.roles.can_check_rover():
				out.append(["rover", "Look the rover over.", "Rook" if n == "" else ""])
			if _ship_near() and _dirt() > 0.6:
				var w5 := n if n != "" else _best(["Mira", "Sefu"])
				out.append(["wipe:" + w5, "Wipe the ship down.", w5 if n == "" else ""])
		"camp":
			if _camp("ask_items"):
				for e in play.camp.ask_items(n):
					out.append(["camp:" + String(e[0]), String(e[1]).trim_suffix(".") + ".", ""])
			var by_camp: bool = play.on("camp") and play.camp.is_up() and (play.camp.fire as Vector2).distance_to(_cap2()) < 25.0
			if not by_camp and not play.body.indoors():
				out.append(["sit", "Take five, everyone." if n == "" else "Sit down for a bit.", ""])
			if _day() and _town(_cap2()) < 160.0:
				out.append(["leave", "Take an hour off in Halden.", "Everyone" if n == "" else ""])
		"talk":
			if n == "":
				return [["how", "How is everyone?", ""]]
			if n == "Rook" and fav == "bolt":
				out.append(["bolt", "Here. For your girl.", ""])
			elif n == "Rook" and fav in ["asked", "no"]:
				out.append(["favour", "What was that small thing?", ""])
			out.append(["chat", "How are you holding up?", ""])
			out.append(["here", "What do you make of this place?", ""])
		"lead":
			for w6 in ([n] if n != "" else all_free()):
				if not job.values().any(func(j): return j["kind"] == "lead") and not _lead_to(w6).is_empty():
					out.append(["lead:" + w6, "You take this one, %s." % w6, ""])
	return out


func _rank(p: String, n: String) -> float:
	var b: Array = V3AsksWords.PLACES[p]["best"]
	var r := _cap2().distance_to(V3AsksWords.PLACES[p]["door"]) / 400.0
	if n != "":
		return r + (0.0 if b.has(n) else 1.0) + (0.0 if not done.has(p + " " + n) else 2.0)
	return r + (0.0 if can_ask(b[0]) else 1.0)


static func _mins(s: float) -> String:
	return "1 min" if s < 75.0 else "%d min" % roundi(s / 60.0)


func _errand(p: String, n: String) -> Dictionary:
	return V3AsksWords.AGAIN[p] if done.has(p + " " + n) else V3AsksWords.ERRANDS[p][n]


# ------------------------------------------------------------------ what lies about (looked at once, when he asks)
func _cell(kind: String, p: Vector2) -> String:
	return "%s:%d:%d" % [kind, int(floor(p.x / V3Body.CELL)), int(floor(p.y / V3Body.CELL))]


func _ready_at(kind: String, p: Vector2, again: float) -> bool:
	var k := _cell(kind, p)
	return not play.body.used.has(k) or play.body.hours() - float(play.body.used[k]) >= again


func _find_spots() -> Dictionary:
	if _finds.has("_"):
		return _finds["_"]
	var f := {}
	var c := _cap2()
	if main.in_ship(main.captain.global_position) == "" and not play.body.indoors() and not main.in_cave_dark:
		var r := 4.0
		while r <= FIND_R and f.size() < 3:
			var steps := int(TAU * r / 7.0)
			for i in steps:
				var p := c + Vector2.from_angle(TAU * i / steps) * r
				var k: Color = main.ground.kinds_at(p.x, p.y)
				var kind := "water" if k.g > 0.06 and k.g < 0.5 and WaterKind.at(main, p.x, p.y) == WaterKind.CLEAN else "forage" if k.r > 0.5 else "sample" if k.b > 0.5 else ""
				if kind == "" or f.has(kind) or main._solid(_g(p)):
					continue
				if kind == "water" or _ready_at(kind, p, 24.0 if kind == "forage" else 72.0):
					f[kind] = p
			r += 5.0
		var b := ValleyMap.WRECK - Vector2(48, 14)
		var a := V3Body.DEBRIS_A
		var t := clampf((c - a).dot(b - a) / (b - a).length_squared(), 0.32, 1.0)
		var q := a.lerp(b, t)
		if q.distance_to(c) < FIND_R and _ready_at("scrap", q, 48.0) and not main._solid(_g(q)):
			f["scrap"] = q
	_finds["_"] = f
	return f


func _ship_near() -> bool:
	return main._parked and _cap2().distance_to(Vector2(main._ship_at.x, main._ship_at.z)) < FIX_R


func _ship_bad() -> String:
	if not _ship_near() or not play.on("wear") or not play.wear.has_method("service"):
		return ""
	for id in play.wear.faults:
		return id
	var w: String = play.wear.worst()
	return w if play.wear.by.has(w) and play.wear.eff(w) < V3ShipSys.SERVED - 0.02 else ""


func _dirt() -> float:
	var d := 0.0
	if play.on("wear"):
		for k in play.wear.dirt:
			d = maxf(d, float(play.wear.dirt[k]))
	return d


# ------------------------------------------------------------------ his choice
func choose(id: String) -> void:
	if open == "":
		return
	var a := id.split(":")
	match a[0]:
		"end":
			close()
		"more":
			page += 1
			changed.emit()
		"gather":
			close()
			for n in V3AsksWords.ORDER:
				if play.crew.members().has(n) and not job.has(n) and play.crew.members()[n]["state"] in ["out", "order"]:
					play.crew.order(n, "follow")
		"back":
			var n0 := who
			close()
			call_back(n0)
		"town":
			var e := _errand(a[1], a[2])
			if int(e.get("cr", 0)) > play.jobs.credits:
				_answer(V3AsksWords.NO_CREDITS % [int(e["cr"]), play.jobs.credits])
				return
			close()
			send_town(a[2], a[1])
		"find":
			close()
			send_find(a[2], a[1])
		"findall":
			close()
			var said := false
			for k in _find_spots():
				var w := _best(V3AsksWords.FIND[k][3])
				if w != "":
					send_find(w, k, said)
					said = true
		"fix":
			close()
			_lend(a[2])
			play.roles.do_job(a[2], a[1])
		"rover":
			close()
			_lend("Rook")
			play.roles.check_rover()
		"ship", "wipe":
			close()
			_send_ship(a[1], a[0])
		"camp":
			var w2 := who
			close()
			var r: String = play.camp.ask(id.substr(5), w2)
			if r != "":
				play.note(r)
		"sit":
			var l: Array = [who] if who != "" else all_free()
			close()
			sit(l)
		"leave":
			var l2: Array = [who] if who != "" else all_free()
			close()
			for i in l2.size():
				_start(l2[i], "leave", V3AsksWords.LEAVE_AT[l2[i]], {"stay": randf_range(40.0, 65.0)})
			_say(l2[0], V3AsksWords.LEAVE_GO[l2[0]])
		"how":
			_answer(_how())
		"chat":
			var w3 := who
			if play.story != null and play.on("story") and play.story.has_method("crew_talk"):      # a real conversation (V3Story)
				close()
				if play.story.crew_talk(w3):
					return
				show(w3, "talk")
			_answer(_chat(w3))
		"here":
			_answer(V3AsksWords.HERE[_ground()][who])
		"favour":
			open = "favour:start"
			changed.emit()
		"fav":
			_favour(a[1])
		"bolt":
			fav = "given"
			_answer(V3AsksWords.FAVOUR["given"])
		"lead":
			close()
			lead(a[1])
		"ans":
			_reply(int(a[1]))


func _answer(line: String) -> void:
	said_line = line
	open = "said"
	changed.emit()


func _how() -> String:
	var worst := ""
	for n in V3AsksWords.ORDER:
		if int(play.combat.crew_hits.get(n, 0)) > 0:
			worst = n
	if worst != "":
		return "%s took a knock and won't say so. The rest of us are fine." % worst
	if play.body.air_temp > 33.0:
		return "Hot. Everybody's hot. Nobody's complaining, except Rook."
	return "All good here, Captain. Better when you sit down now and then." if play.body.rest < 0.4 else "All good here, Captain."


func _chat(n: String) -> String:
	var c: Dictionary = V3AsksWords.CHAT[n]
	var pool: Array = (c["base"] as Array).duplicate()
	var idea: Dictionary = play.ideas.tag if play.on("ideas") else {}
	for k in ["child", "given"]:
		if c.has(k) and (tags.has(k) or fav == k):
			pool.push_front(c[k])
	if idea.has("pump") and c.has("pump"):
		pool.push_front(c["pump"])
	if c.has(idea.get("door", "")):
		pool.push_front(c[idea["door"]])
	var i := int(tags.get("chat_" + n, 0))
	tags["chat_" + n] = i + 1
	return pool[i % pool.size()]


func _ground() -> String:
	var c := _cap2()
	if _town(c) < 95.0:
		return "halden"
	if play.body.near_water(8.0):
		return "water"
	var k: Color = main.ground.kinds_at(c.x, c.y)
	return "forest" if k.r > 0.5 else "rock" if k.b > 0.5 else "open"


func _favour(s: String) -> void:
	if s == "many":
		open = "favour:many"
		changed.emit()
		return
	fav = "promise" if s == "yes" else "no"
	ask.erase("Rook")
	who = "Rook"
	_answer(V3AsksWords.FAVOUR[s])


## Kofi's chip and answer (V3Talk): the bolt Rook asked for
func wants_bolt() -> bool:
	return on and fav == "promise"


func kofi_bolt() -> String:
	fav = "bolt"
	play.note("A left-handed bolt. Rook will want to see it.")
	return V3AsksWords.FAVOUR["kofi"]


func _reply(i: int) -> void:
	var a: Dictionary = ask[who]["ask"][i]
	if int(a.get("cr", 0)) > play.jobs.credits:
		play.note(V3AsksWords.NO_CREDITS % [int(a["cr"]), play.jobs.credits])
		return
	ask.erase(who)
	chips = _pay(a, who)
	_answer(a["say"])


# ------------------------------------------------------------------ what comes of it
func _pay(e: Dictionary, _n: String) -> Array:
	var out := []
	var cr := mini(int(e.get("cr", 0)), int(play.jobs.credits))
	var got: Dictionary = e.get("got", {})
	for id in got:
		var k := give(id, int(got[id]))
		if k > 0:
			out.append(["%d %s" % [k, Items.name_of(id)], false])
		if k < int(got[id]):
			out.append(["No room for %d %s" % [int(got[id]) - k, Items.name_of(id)], true])
	if e.get("sell", false):
		for id in V3Body.SELLS:
			if id in ["scrap", "sample"]:
				var c: int = play.kit.pack.take(id, 99) + play.kit.rover_box.take(id, 99)
				if c > 0:
					cr -= int(V3Body.SELLS[id][1]) * c
					out.append(["Sold %d %s" % [c, Items.name_of(id)], false])
		if cr == 0:
			cr = -12
	if cr != 0:
		play.jobs.credits -= cr
		out.append(["%+d credits" % -cr, cr > 0])
	if e.has("rough"):
		var id2: String = e["rough"]
		if not play.world.known.has(id2) and not play.world.rough.has(id2):
			play.world.rough_mark(id2, play.world.PLACES[id2]["at"], String(play.world.PLACES[id2]["name"]) + "?")
			out.append(["New on your map: %s" % play.world.PLACES[id2]["name"], false])
	var t := int(e.get("town", 0))
	if t > 0:
		play.people.town_deed("", 12.0 * t)
		play.jobs.standing = clampf(play.jobs.standing + 2.0 * t, 0.0, 100.0)
		out.append(["Halden likes you more", false])
	if e.has("tag"):
		tags[e["tag"]] = true
	return out


## into his pack, else the rover's box, else the ship's shelf; how many found room
func give(id: String, n: int) -> int:
	var k: int = play.kit.pack.add(id, n)
	if k < n:
		k += play.kit.rover_box.add(id, n - k)
	if k < n and _ship_near():
		k += play.kit.brask.supplies.add(id, n - k)
	return k


# ------------------------------------------------------------------ on their way
## somebody settled at the camp: the camp lets them go first (V3Camp), and has them back afterwards
func _lend(n: String) -> bool:
	if not _camp("lend") or play.crew.members()[n]["state"] != "camp":
		return true
	if not play.camp.lend(n):
		return false
	_lent[n] = true
	return true


func _start(n: String, kind: String, at: Vector2, more := {}) -> bool:
	if not can_ask(n):
		return false
	if not _lend(n):
		return false
	var c: Dictionary = play.crew.members()[n]
	if not play.crew.orders.has(n):
		play.crew.orders[n] = "follow"
	c["state"] = "order"
	c["busy"] = true                          # MOUNT UP leaves them to it
	job[n] = {"kind": kind, "stage": "go", "t": 0.0, "to": at, "was": play.crew.orders[n], "max": _pos(n).distance_to(at) / 1.4 + 25.0}
	job[n].merge(more)
	play.roles.task[n] = {"kind": "ask", "who": "ask_" + kind, "at": _g(at), "t": 0.0, "stage": ""}
	return true


func send_town(n: String, p: String) -> bool:
	if not _start(n, "town", V3AsksWords.PLACES[p]["door"], {"place": p, "stay": STAY}):
		return false
	day_of[p] = int(play.day)
	_say(n, V3AsksWords.GOING[n])
	return true


func send_find(n: String, k: String, quiet := false) -> bool:
	var at: Vector2 = _find_spots().get(k, Vector2.INF)
	if at == Vector2.INF or not _start(n, "find", at, {"what": k, "stay": float(V3AsksWords.FIND[k][4])}):
		return false
	if not quiet:
		_say(n, V3AsksWords.FIND_GOING[n])
	return true


func _send_ship(n: String, kind: String) -> void:
	var bad := _ship_bad()
	var foot := Vector2(main._ship_at.x + main.sk.foot.x, main._ship_at.z + main.sk.foot.z)
	var to := foot
	if kind == "ship" and bool(play.wear.by[bad].get("out", false)):
		var s: Vector3 = play.wear.by[bad]["stand"]
		to = Vector2(main._ship_at.x + s.x, main._ship_at.z + s.z)
	if _start(n, kind, to, {"part": bad, "stay": 14.0 / float(REPAIR.get(n, 1.0))}):
		_say(n, V3AsksWords.FIND_GOING[n] if kind == "wipe" else "On it, Captain.")


func sit(names: Array) -> void:
	var c := _cap2()
	_sit = {"c": c, "t": 0.0}
	for i in names.size():
		var a := TAU * (i + 0.5) / maxi(names.size(), 3) + 0.4
		for k in 12:                           # an open place in the ring, or a little further out
			var p := c + Vector2.from_angle(a + 0.22 * (k % 4)) * (SIT_R + 0.8 * (k / 4))
			if not main._solid(_g(p)) and not job.values().any(func(o): return o["kind"] == "sit" and (o["to"] as Vector2).distance_to(p) < 1.2):
				if _start(names[i], "sit", p):
					play.roles.task[names[i]]["stop"] = 0.2
				break
	if names.size() > 1:
		play.body.start_rest()
	if job.has(names[0]):
		_say(names[0], V3AsksWords.SIT_GO[names[0]])


## he wants them now: they drop it and come (what was bought on the way is never lost: it is paid on coming back)
func call_back(n: String) -> void:
	if not job.has(n):
		return
	var j: Dictionary = job[n]
	if j["kind"] == "lead":
		_say(n, V3AsksWords.LEAD_END[n])
	else:
		_say(n, V3AsksWords.BACK[n])
		if j["kind"] == "town" and j["stage"] != "back":
			day_of.erase(j["place"])
	_end(n)


## he goes over to another of his ships: whoever was seeing to this one lets it be
func other_ship() -> void:
	for n in job.keys():
		if job[n].get("kind", "") in ["ship", "wipe"] and job[n].get("stage", "") != "back":
			_end(n)


func _end(n: String) -> void:
	var j: Dictionary = job.get(n, {})
	job.erase(n)
	if play.roles.task.get(n, {}).get("kind", "") == "ask":
		play.roles.task.erase(n)
	var c: Dictionary = play.crew.members().get(n, {})
	c.erase("busy")
	if j.get("hid", false) and not play.crew.flown.has(n):
		(c["node"] as Node3D).visible = true
	if j.get("kind", "") == "lead":
		_stop_follow()


func _run(n: String, delta: float) -> void:
	var j: Dictionary = job[n]
	var t: Dictionary = play.roles.task.get(n, {})
	if t.get("kind", "") != "ask" or play.crew.flown.has(n) or play.crew.orders.get(n, "") != j["was"] and play.crew.orders.get(n, "") != "follow":
		_end(n)                                # hurt, sent somewhere else, or taken aboard
		return
	j["t"] = float(j["t"]) + delta
	var nd: Node3D = play.crew.node_of(n)
	var cs = play.crew.members()[n]["cs"]
	match j["stage"]:
		"go":
			if j["kind"] == "lead":
				_lead_step(n, j, t)
			elif float(j["t"]) > float(j["max"]) and _pos(n).distance_to(j["to"]) > 6.0:
				if _pos(n).distance_to(_cap2()) > 30.0:       # held up somewhere out of his sight: they found a way
					nd.global_position = t["at"]
				else:
					_say(n, "I can't get through that way, Captain.")
					if j["kind"] == "town":
						day_of.erase(j["place"])
					_end(n)
			elif play.roles._near(n, t["at"], 0.4 if j["kind"] == "sit" else 1.7) or float(j["t"]) > float(j["max"]):
				j["stage"] = "in"
				j["t"] = 0.0
				if j["kind"] == "town" and V3AsksWords.PLACES[j["place"]]["bld"] != "":
					nd.visible = false
					j["hid"] = true
				elif j["kind"] in ["find", "ship", "wipe", "sit"]:
					t["t"] = 1.0               # down at it
					t["act"] = "rest" if j["kind"] == "sit" else "work"
		"in":
			if j["kind"] == "sit":
				var c: Vector2 = _sit["c"]
				cs.facing = (c - _pos(n)).normalized()
				j["rest"] = float(j.get("rest", 0.0)) + delta
				if float(j["rest"]) > 25.0:
					j["rest"] = 0.0
					if int(play.combat.crew_hits.get(n, 0)) > 0:
						play.combat.crew_hits[n] = int(play.combat.crew_hits[n]) - 1
				if _cap2().distance_to(c) > 6.0 or not main.captain.visible:
					if not job.keys().any(func(m): return m != n and job[m]["kind"] == "sit"):      # the last one up says it
						_say(n, V3AsksWords.SIT_UP[n])
					_end(n)
				return
			var here: bool = j.get("hid", false) and main.walk_in != null and main.walk_in.is_inside(V3AsksWords.PLACES[j["place"]]["bld"])
			if float(j["t"]) < float(j["stay"]) and not here:
				return
			t["t"] = 0.0
			t.erase("act")
			nd.visible = true
			j["hid"] = false
			_did(n, j)
			j["stage"] = "back"
			j["t"] = 0.0
		"back":
			_come(n, j, t)


## the work itself, where they were sent
func _did(n: String, j: Dictionary) -> void:
	match j["kind"]:
		"find":
			if j["what"] in ["forage", "scrap", "sample"]:
				play.body.used[_cell(j["what"], j["to"])] = play.body.hours()
		"ship":
			var part: String = j["part"]
			if play.wear.by.has(part) and _ship_near():
				play.wear.faults.erase(part)
				play.wear.state.parts[part] = maxf(float(play.wear.state.parts[part]), V3ShipSys.SERVED)
				play.wear.dirt[part] = 0.0
		"wipe":
			play.wear.clean()


## walking back to him; whoever can't reach him waits where they are and says so
func _come(n: String, j: Dictionary, t: Dictionary) -> void:
	var rv = main.rover
	if main.captain.visible and main._parked:
		var d := _pos(n).distance_to(_cap2())
		if j.has("wait") and d > COMMS * 1.5:
			return
		j.erase("wait")
		t["at"] = main.captain.global_position
		if d < 4.2 or float(j["t"]) > 90.0 and d < COMMS:
			_report(n, j)
		return
	if rv != null and rv.aboard and _pos(n).distance_to(Vector2(rv.global_position.x, rv.global_position.z)) < 14.0 and absf(float(rv.speed)) < 1.0:
		_report(n, j)
		if not ask.has(n):
			rv.mount_up([n])
		return
	if not j.has("wait"):
		j["wait"] = true
		t["at"] = play.crew.node_of(n).global_position
		_say(n, V3AsksWords.WAIT if _town(_pos(n)) < 100.0 else V3AsksWords.WAIT_HERE)


func _report(n: String, j: Dictionary) -> void:
	_end(n)
	runs += 1
	var W := V3AsksWords
	match j["kind"]:
		"town":
			var p: String = j["place"]
			var first := not done.has(p + " " + n)
			var e := _errand(p, n)
			done[p + " " + n] = true
			if p == "garage" and fav == "promise":
				fav = "bolt"
				play.note(W.FAVOUR["fetched"])
			if e.has("ask"):
				if e.has("rough"):
					_pay({"rough": e["rough"]}, n)
				ask[n] = {"say": e["say"], "ask": e["ask"], "at": _clock}
				_say(n, W.WORD[n])
				return
			var line: String = e["say"] if first else e["say"][randi() % e["say"].size()]
			if e.has("board"):
				line += " " + _board()
			_say(n, line)
			_note(_pay(e, n))
		"find":
			var k: String = j["what"]
			_say(n, W.FOUND[k][n])
			if k == "water":
				var full: bool = play.body.canteen >= play.body.canteen_max()
				play.body.canteen = play.body.canteen_max()
				_note([["Canteen filled", false]] if not full else _pay({"got": {"water": 2}}, n))
			else:
				var many: int = int(W.FIND[k][2]) + (1 if (W.FIND[k][3] as Array).has(n) else 0)
				var had := give(W.FIND[k][1], many)
				_note([["%d %s" % [had, Items.name_of(W.FIND[k][1])], false]] if had > 0 else [[W.NO_ROOM, true]])
		"ship":
			_say(n, (W.FIXED["ship"].get(n, W.FIXED["ship"]["*"]) as String) % String(play.wear.by.get(j["part"], {"name": "repairs"})["name"] if play.wear is V3ShipSys else "repairs").to_lower())
		"wipe":
			_say(n, W.FIXED["wipe"]["*"])
		"leave":
			if not job.values().any(func(o): return o["kind"] == "leave" and o["stage"] == "back" and o.has("told")):
				_say(n, W.LEAVE_BACK[n])
			play.people.town_deed("", 1.5)
			play.combat.crew_hits[n] = maxi(0, int(play.combat.crew_hits.get(n, 0)) - 1)


func _note(c: Array) -> void:
	if not c.is_empty():
		play.note(". ".join(c.map(func(e): return String(e[0]).trim_suffix("."))) + ".")


func _board() -> String:
	var o: Array = play.jobs.offers.filter(func(e): return e.get("home", "halden") == "halden")
	if o.is_empty():
		return "Nothing on it today."
	var b: Dictionary = o[0]
	for e in o:
		if int(e["pay"]) > int(b["pay"]):
			b = e
	var pr: Dictionary = play.people.by_id.get(b["giver"], {})
	return "Best of it: \"%s\", %d credits%s." % [b["title"], int(b["pay"]), ", ask " + pr["name"] if not pr.is_empty() else ""]


# ------------------------------------------------------------------ you take this one
## where they would take him: {to, place id or ""}; in Halden their own walk first
func _lead_to(n: String) -> Dictionary:
	var c := _cap2()
	var to: Vector2 = V3AsksWords.LEAD[n]["to"]
	if not led.has(n) and _town(c) < 130.0 and _day() and to.distance_to(c) < 170.0:
		return {"to": to, "place": ""}
	var best := {}
	var bd := INF
	for id in play.world.PLACES:
		var p: Dictionary = play.world.PLACES[id]
		var d: float = c.distance_to(p["at"])
		if p["kind"] in ["pad", "town", "hostile"] or d < 30.0 or d > LEAD_R or not play.world.charted(p["at"]):
			continue
		d *= 0.5 if not play.world.known.has(id) else 1.0
		d += 40.0 * absf(float((n + id).hash() % 100) / 100.0)        # not everybody picks the same one
		if d < bd:
			bd = d
			best = {"to": p["at"], "place": id}
	return best


func lead(n: String) -> bool:
	var l := _lead_to(n)
	if l.is_empty() or not _start(n, "lead", l["to"], {"place": l["place"], "auto": true, "steps": []}):
		return false
	job[n]["len"] = maxf(1.0, _pos(n).distance_to(l["to"]))
	var W := V3AsksWords
	if l["place"] == "":
		_say(n, W.LEAD[n]["say"])
	elif play.world.known.has(l["place"]):
		_say(n, W.LEAD_KNOWN[n] % play.world.PLACES[l["place"]]["name"])
	else:
		var way: String = V3World.dir_word((l["to"] as Vector2) - _cap2())
		var s: String = W.LEAD_NEW[n] % way
		_say(n, s.substr(0, 1).to_upper() + s.substr(1))
	return true


func leader() -> String:
	for n in job:
		if job[n]["kind"] == "lead":
			return n
	return ""


func _lead_step(n: String, j: Dictionary, t: Dictionary) -> void:
	var here := _pos(n)
	var d := here.distance_to(_cap2())
	var left := here.distance_to(j["to"])
	if not main.captain.visible or not main._parked or d > 80.0:
		call_back(n)
		return
	var near := 9.0 if j["place"] != "" else 2.2
	if left < near or j.has("stuck") and left < 12.0:
		t["at"] = _g(here)
		if d < 6.0:
			_lead_there(n, j)
		return
	# they wait for him: off again once he has caught up
	j["held"] = d > (6.0 if j.get("held", false) else 10.0)
	t["at"] = _g(here) if j["held"] else _g(j["to"])
	if j["held"]:
		j["still"] = float(j["t"])             # standing to wait is not being stuck
	if not j["held"]:
		if here.distance_to(j.get("last", Vector2.INF)) > 1.0:
			j["last"] = here
			j["still"] = float(j["t"])
		elif float(j["t"]) - float(j.get("still", 0.0)) > 20.0:
			j["stuck"] = true
			if left >= 12.0:
				_say(n, "No way through here. My mistake, Captain.")
				_end(n)
				return
	if not j.has("half") and left < float(j["len"]) * 0.5:
		j["half"] = true
		_say(n, V3AsksWords.LEAD[n]["way"] if j["place"] == "" else V3AsksWords.LEAD_WAY[n])


func _lead_there(n: String, j: Dictionary) -> void:
	_end(n)
	runs += 1
	if j["place"] == "":
		led[n] = true
		ask[n] = {"say": V3AsksWords.LEAD[n]["at"], "ask": V3AsksWords.LEAD[n]["ask"], "at": _clock}
		show(n)
		return
	_say(n, V3AsksWords.LEAD_AT[n])
	play.world.find(j["place"], n + " showed you")


## he walks after them by himself until he touches the stick or taps the land (then he walks as he likes, they wait)
func _follow(delta: float) -> void:
	var n := leader()
	if n == "" or not job[n]["auto"]:
		return
	var ctl = main.ctl
	var foot: Array = job[n]["steps"]
	if foot.is_empty() or _pos(n).distance_to(foot[-1]) > 1.0:
		foot.append(_pos(n))
	if main.hud.stick_on or _lead_goal != null and ctl.goto != null and ctl.goto != _lead_goal:
		job[n]["auto"] = false
		_stop_follow(ctl.goto == _lead_goal)
		return
	var d := _pos(n).distance_to(_cap2())
	if d < 3.4:
		_stop_follow()
		return
	if d < 4.6 and _lead_goal == null:
		return
	var nd: Node3D = play.crew.node_of(n)
	# in their footsteps: whatever way they found is open to him too
	var steps: Array = job[n]["steps"]
	var off := _cap2().distance_to(steps[0]) if not steps.is_empty() else 0.0
	if steps.size() > 1 and (off < 0.55 or off < 2.5 and main.walker().clear(main.captain.global_position, _g(steps[1]))):
		steps.pop_front()                      # never cut a corner they walked round
	_lead_goal = main.walker().steer("captain_lead", main.captain.global_position, _g(steps[0]) if not steps.is_empty() else nd.global_position, delta)
	if _cap2().distance_to(job[n].get("him", Vector2.INF)) > 0.4:
		job[n]["him"] = _cap2()
		job[n]["him_t"] = 0.0
	job[n]["him_t"] += delta
	if float(job[n]["him_t"]) > 2.5:           # caught on a stall's corner they got round: let him through, as the crew are
		job[n]["him_t"] = 0.0
		main._free_t = 1.2
	if ctl.goto == null:
		ctl._stuck_t = 0.0                     # a fresh start each time, or one bump would hold him for good
	ctl.goto = _lead_goal
	ctl.goto_lead = true
	ctl.follow = true
	ctl.goto_run = d > 7.0


func _stop_follow(drop := true) -> void:
	if _lead_goal != null and drop:
		main.ctl.goto = null
		main.ctl.goto_lead = false
		main._stick = Vector2.ZERO
	main.ctl.follow = false
	_lead_goal = null


# ------------------------------------------------------------------ for the interface
func markers() -> Array:
	var out := []
	if not on or open != "" or not main.captain.visible or play.combat.in_fight():
		return out
	for n in ask:
		var nd: Node3D = play.crew.node_of(n)
		if nd != null and nd.visible and _pos(n).distance_to(_cap2()) < 25.0:
			out.append({"key": "idea_ask_" + n, "pos": nd.global_position + Vector3(0, 2.3, 0), "icon": "talk", "r": 25.0,
				"items": [["HEAR %s OUT" % n.to_upper(), "asks:" + n, true]], "name": n})
	return out


## on their ring
func crew_items(n: String) -> Array:
	if not can_open():
		return []
	if ask.has(n):
		return [["HEAR THEM OUT", "asks:" + n, true]]
	return [["ASK SOMETHING", "asks:" + n, false]] if can_ask(n) or job.has(n) else []


func self_items() -> Array:
	return [["ASK THE SQUAD", "asks", false]] if can_open() and not all_free().is_empty() else []


func press(id: String) -> String:
	var a := id.split(":")
	var n := a[1] if a.size() > 1 else ""
	if not can_open():
		return "Not now."
	show(n if V3AsksWords.ORDER.has(n) else "", a[2] if a.size() > 2 else "")
	return ""


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var a := {}
	for n in ask:
		a[n] = ask[n].duplicate(true)
	return {"done": done, "day": day_of, "led": led, "tags": tags, "fav": fav, "runs": runs, "ask": a}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	done = Dictionary(d.get("done", {}))
	day_of = Dictionary(d.get("day", {}))
	led = Dictionary(d.get("led", {}))
	tags = Dictionary(d.get("tags", {}))
	fav = str(d.get("fav", ""))
	runs = int(d.get("runs", 0))
	ask = Dictionary(d.get("ask", {}))
