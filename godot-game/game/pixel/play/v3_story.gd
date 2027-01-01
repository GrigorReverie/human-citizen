class_name V3Story
extends Node
## Conversations with something at stake (Grigor 12-29: "Fallout style conversations"; his choice of window: Faces).
## Four people in Halden so far, tied to the real jobs: Juno when he carries the wreck's recorder, Rhea when Kesh is
## missing (and when she is home), Ruk of the Scour who sits down in town once he has something off "their" wreck, and
## Marlo, who hears everything. Those scenes are written here, in _node().
## Since 12-30 everyone else too (Grigor: "for that to be the way for all NPC", "not the same over many characters"):
## the rest of Halden, Kesh and the squad have their own scripts, V3Tales reads them. A person's page ("hub:nadia")
## opens unless one of the scenes here is on; the squad's opens with crew_talk("Rook"), Kesh's with talk:kesh.
##
## The rules (team, from the tappable mock-up): no dice. A reply is swayed by a trait (Nerve, Heart, Wits) or a skill
## (Mechanics, Medicine, Survey, Trade): enough of it works, one short half works, less backfires, and the words
## themselves get clumsier, so he sees it coming. A crew member within CREW_R who knows better says the line instead.
## What he did to one person opens or closes doors with the next. Under each reply V3Hints says what it is and how it will
## go (Grigor 12-30: "What are the chances"); what it did exactly is still shown after it.
## A trait or skill he uses himself grows: every LEARN uses, one step, up to LEVEL_MAX.
##
## The words live in _node(). A node: {say, fx: [ops], r: [replies], bye: his parting words, go: next node}.
## A reply: {t, go} | {k: trait or skill, n: how much it takes, w: [short, nearly, enough], go: [bad, half, good],
## crew: {Name: [what he asks, what they say]}, bon: [+-1, why], aim: what he is after, out: [[words, tone] x3] when V3Hints
## can't tell from the effects} | {t, bye: true} | {t, press: id} (the town's own talk);
## also fx: [ops] on the choice and why: what opened it.
## Ops: ["set", k, v] ["mem", text, tie] ["pay", share of the job's pay] ["money", n] ["item", id, n] ["accept"]
## ["scour", "pact"|"wary"|"angry"] ["clue", id] ["chip", text, bad] ["home"].

const TRAITS := {"nerve": "Nerve", "heart": "Heart", "wits": "Wits"}
const SKILLS := {"mech": "Mechanics", "med": "Medicine", "survey": "Survey", "trade": "Trade"}
const START := {"nerve": 2, "heart": 3, "wits": 2, "mech": 1, "med": 1, "survey": 1, "trade": 2}
const CREW := {"Kaia": {"survey": 3}, "Rook": {"mech": 3}, "Mira": {"med": 2, "survey": 2}, "Odile": {"trade": 3}, "Sefu": {"med": 3}, "Ines": {"survey": 2}, "Tomas": {"mech": 3}}
const LEVEL_MAX := 4
const LEARN := 3
const CREW_R := 16.0
const PACT_DAYS := 7
const MOOD_DAYS := 3
const RUK_AT := Vector2(124.8, -23.6)
const RUK_LOOK := [Color(0.62, 0.46, 0.36), Color(0.55, 0.50, 0.44), Color(0.30, 0.20, 0.17), Color(0.26, 0.24, 0.22), Color(0.12, 0.10, 0.09)]
const HELPED := ["locker", "calm", "route"]          # Rhea on his side

var main: Node3D
var play: Node
var lvl := START.duplicate()
var used := {}                 ## trait or skill -> times he leaned on it himself
var f := {}                    ## what happened: juno, juno_day, rhea, ruk, marlo, scour, scour_until ...
var mem: Array = []            ## [{who, text, tie, day}] what people remember of him
var at := {}                   ## the scene on screen: {who, node, rows}
var ruk := {}                  ## Ruk in town: his person entry (V3People), made once
var _hailed := false
var tales: V3Tales
var hints: V3Hints
var seen := {}                 ## a step of someone's talk -> the day he was last there
var turn := {}                 ## a person's page or news -> how many of its lines he has heard
var others := {}               ## the people who aren't V3People's: the squad (made here) and Kesh


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Story"
	tales = V3Tales.new(self)
	hints = V3Hints.new(self)


# ------------------------------------------------------------------ what sways a reply
func crew_near() -> Array:
	var out := []
	if play.crew == null or not play.on("crew"):
		return out
	for n in CREW:
		var nd: Node3D = play.crew.node_of(n)
		if nd == null or not nd.is_visible_in_tree() or (play.combat != null and play.combat.crew_down.has(n)):
			continue
		if nd.global_position.distance_to(main.captain.global_position) < CREW_R:
			out.append(n)
	return out


## {v: how good, by: "" (himself) or the crew member who is better}
## (only = the crew who have something to say about it)
func best(k: String, only := []) -> Dictionary:
	var v := int(lvl.get(k, 0))
	var by := ""
	if SKILLS.has(k):
		for n in crew_near():
			if not only.is_empty() and not only.has(n):
				continue
			var s := int(CREW[n].get(k, 0))
			if s > v:
				v = s
				by = n
	return {"v": v, "by": by}


func label_of(k: String) -> String:
	return TRAITS.get(k, SKILLS.get(k, k))


func _learn(k: String) -> Array:
	used[k] = int(used.get(k, 0)) + 1
	if int(used[k]) >= LEARN and int(lvl[k]) < LEVEL_MAX:
		used[k] = 0
		lvl[k] = int(lvl[k]) + 1
		return [["%s grows: %d of %d" % [label_of(k), lvl[k], LEVEL_MAX], false]]
	return []


# ------------------------------------------------------------------ what he did, and who heard
func day() -> int:
	return int(play.day)


func good() -> bool:
	return String(f.get("juno", "")) in ["cleared", "kind", "truth"]


## how the Scour take him: "" | "pact" (they let him pass) | "wary" (slower to act) | "angry" (no warning)
func scour() -> String:
	return String(f.get("scour", "")) if day() <= int(f.get("scour_until", -1)) else ""


func _base() -> int:
	var j: Dictionary = play.jobs.active
	return int(j["pay"]) if j.get("kind", "") == "salvage" else int(f.get("juno_base", 260))


func _share(k: float) -> int:
	return int(round(_base() * k / 10.0) * 10)


func _do(ops: Array, pr: Dictionary) -> Array:
	var chips := []
	for o in ops:
		match String(o[0]):
			"set":
				f[o[1]] = o[2]
				f[String(o[1]) + "_day"] = day()
			"mem":
				play.people.bump(pr, float(o[2]))
				pr["met"] = true
				mem.append({"who": pr["id"], "text": o[1], "tie": o[2], "day": day()})
				if mem.size() > 24:
					mem.pop_front()
				var bad: bool = float(o[2]) <= -10.0
				if o.size() < 4 or not o[3]:
					chips.append(["%s %s" % [pr["name"], "won't forget this" if bad else "will remember this"], bad])
			"tie":
				if play.people.by_id.has(o[1]):
					play.people.bump(play.people.by_id[o[1]], float(o[2]))
			"town" when pr.has("place"):               # a generated place: its own people hear of it
				play.people.town_deed(pr["id"], 4.0 * float(o[1]))
				play.factions.town[pr["place"]] = clampf(float(play.factions.town.get(pr["place"], 0.0)) + 2.0 * float(o[1]), -100.0, 100.0)
			"town":
				play.jobs.standing = clampf(play.jobs.standing + float(o[1]), 0.0, 100.0)
			"take":
				play.kit.pack.take(o[1], int(o[2]))
			"pay":
				f["juno_base"] = _base()
				var n := _share(float(o[1]))
				if play.jobs.active.get("kind", "") == "salvage":
					play.jobs.active["pay"] = n
					var before: int = play.jobs.credits
					play.jobs._pay()
					n = play.jobs.credits - before
				chips.append(["+%d credits" % n, false])
			"home":
				var had: int = play.jobs.credits
				if play.jobs.active.get("kind", "") == "find":
					if o.size() > 1:
						play.jobs.active["pay"] = int(o[1])
					play.jobs._end_find(true)
					play.jobs._pay()
				if play.jobs.credits > had:
					chips.append(["+%d credits" % (play.jobs.credits - had), false])
			"money":
				play.jobs.credits = maxi(0, play.jobs.credits + int(o[1]))
				chips.append([("+%d credits" if int(o[1]) > 0 else "-%d credits") % absi(int(o[1])), int(o[1]) < 0])
			"item":
				var k: int = play.kit.pack.add(o[1], int(o[2]))
				if k < int(o[2]) and play.kit.rover_box != null:
					play.kit.rover_box.add(o[1], int(o[2]) - k)
				var nm := Items.name_of(o[1])
				chips.append([("%d %ss" % [o[2], nm.to_lower()] if int(o[2]) > 1 else nm) + ("" if k == int(o[2]) else ", left with the rover"), false])
			"accept":
				if play.jobs.active.is_empty():
					play.jobs.accept_from(pr["id"])
				_heard_of_kesh()
			"scour":
				f["scour"] = o[1]
				f["scour_until"] = day() + (PACT_DAYS if o[1] == "pact" else MOOD_DAYS)
				chips.append([{"pact": "The Scour let you pass, for a week", "wary": "The Scour think twice, for three days",
					"angry": "The Scour won't warn you first"}[o[1]], o[1] == "angry"])
			"clue":
				if not play.people.clues_known.has(o[1]):
					play.people.clues_known.append(o[1])
					play.people.told_by[o[1]] = pr["name"]
				if o[1] == "cave":
					_heard_of_kesh()
			"ev":
				play.encounters.event(pr, o.slice(1))
			"chip":
				chips.append([o[1], o.size() > 2 and bool(o[2])])
	return chips


## he knows where Kesh went: the job line and a rough ring on the wrist map (V3Jobs.hear, does nothing unless she is lost)
func _heard_of_kesh() -> void:
	if play.jobs.has_method("hear"):
		play.jobs.call("hear")


# ------------------------------------------------------------------ the window's side
## what someone opens with when he walks up: a view {line, items, chips, you} or {} (the town's own talk)
## (head = what he came for: "talk", "ask" for news, "job_pitch" for work, "job_hand")
func opening(pr: Dictionary, head := "talk") -> Dictionary:
	var n := _first(pr)
	var id := String(pr["id"])
	if n == "" and tales.has(id) and head != "job_hand":
		_met_again(pr)
		if float(pr["tie"]) <= -30.0 and (tales.all()[id] as Dictionary).has("cold"):
			n = "cold:" + id
		elif head == "ask" and tales.news_left(id, pr):
			n = "news:" + id
		elif head == "job_pitch" and not offer(pr).is_empty():
			n = "work:" + id
		else:
			n = "hub:" + id
	return {} if n == "" else _show(pr, n, [], [])


## the first talk warms them, later ones a little, once a game hour (V3People.talk's rule). "met" itself waits until
## their first words are out
func _met_again(pr: Dictionary) -> void:
	var now: float = play.people.game_hours()
	if pr.get("met", false) and now - float(pr.get("last_talk", -99.0)) >= 1.0:
		play.people.bump(pr, 1.0)
	pr["last_talk"] = now


## what he can say to them after a line that came from somewhere else (a job's), their own page's replies; [] = none
func rows_for(pr: Dictionary) -> Array:
	var id := String(pr["id"])
	if pr.has("job") or (play.jobs.book.on() and play.jobs.book.verb() == "tell" and play.jobs.active["giver"] == id and _telling):
		return play.jobs.book.rows(pr)               # somebody a job made (V3JobRun), or the one waiting to hear what he found out
	if not tales.has(id) or not play.on("story"):
		return []
	return _show(pr, "mute:" + id, [], [], false)["items"]


var _telling := false                 ## (V3JobRun turns it on) he has said "about what happened": his answers are up


func rows_max() -> int:
	var hud = main.get("hud")
	return V3Tales.ROWS if hud == null or hud.talk == null else hud.talk.rows_max()


## the job he holds, or work this person has for him: first on their page. lead = what they say that brings it up
## (mute = they can't, a line of theirs is on screen already)
func job_rows(pr: Dictionary, mute := false) -> Array:
	var id := String(pr["id"])
	if id == "kesh":
		return _kesh_rows()
	if pr.get("kind", "") == "crew":
		return []
	var out := []
	_telling = false
	var bk: Array = play.jobs.book.rows(pr)
	if play.jobs.book.on() and play.jobs.book.verb() == "tell" and not bk.is_empty():      # three answers to choose from: a page of its own
		bk = [["About what happened at %s." % play.jobs.active["say"]["where"], "job_run:about:" + id]]
	for b in bk:
		out.append({"t": b[0], "press": b[1]})
	for c in play.jobs.talk_chips(pr):
		out.append({"t": c[2], "press": c[1], "lead": "And what's that case you're carrying? It isn't one of ours." if String(c[1]).begins_with("job_case_sell") else ""})
	if play.jobs.active.get("giver", "") == id and not out.any(func(r): return String(r["press"]).begins_with("job_hand")):
		for it in play.jobs.items_for_person(pr):
			if String(it[1]).begins_with("job_hand"):
				out.push_front({"t": "Here's what you sent me for.", "press": it[1]})
	if out.is_empty() and not offer(pr).is_empty():
		out.append({"t": "Got any work for a ship?" if mute else "I've got a ship. What's the job?", "go": "work:" + id, "lead": _deal_words(id)["lead"]})
	var asks = play.get("asks")
	if id == "kofi" and asks != null and asks.has_method("wants_bolt") and asks.wants_bolt():      # Rook's favour (V3Asks)
		out.append({"t": "Rook wants a bolt for his girl. Got one that's a bit strange?", "press": "say:bolt:kofi"})
	return out.slice(0, 2)


func _deal_words(id: String) -> Dictionary:
	if PlaceFolk.person(id).has("kit"):
		return TalkKits.WORK.get(PlaceFolk.person(id)["kit"]["key"], JobBook.DEAL)
	return V3FolkMore.WORK.get(id, JobBook.DEAL)


func offer(pr: Dictionary) -> Dictionary:
	if play.jobs.active.is_empty():
		for o in play.jobs.offers:
			if o["giver"] == pr["id"]:
				return o
	return {}


## the squad's own window (V3Asks) can open for this one
func can_ask(pr: Dictionary) -> bool:
	var asks = play.get("asks")
	return pr.get("kind", "") == "crew" and asks != null and asks.can_open()


## a real talk with one of the squad: false when they can't (V3Asks then says its own short line)
## radio = from his watch (Grigor 12-31): wherever they are, with him or at the ship
func crew_talk(who: String, radio := false) -> bool:
	if not CREW.has(who) or play.crew == null or not play.on("crew") or not play.on("story") or not main.captain.visible and not radio \
			or (play.combat != null and (play.combat.in_fight() or play.combat.crew_down.has(who))):
		return false
	var nd: Node3D = play.crew.node_of(who) if play.crew.node_of(who) != null else play.crew.home_node(who)
	if nd == null or not radio and (not nd.is_visible_in_tree() or nd.global_position.distance_to(main.captain.global_position) > V3People.TALK_R + 2.5):
		return false
	main.convo_say("talk:" + who.to_lower())
	return main.hud.talking()


## someone he can talk to who isn't one of V3People's: the squad, Kesh while she is about. {} = nobody
func person(id: String) -> Dictionary:
	var who := id.capitalize()
	if CREW.has(who) and play.crew != null:
		if not others.has(id):
			others[id] = {"id": id, "name": who, "role": play.roles.role_of(who), "group": "Crew", "kind": "crew", "tie": 40.0, "met": false,
				"last_talk": -99.0, "greet_t": 1e9, "said": []}
			_from_save(id)
		others[id]["node"] = play.crew.node_of(who) if play.crew.node_of(who) != null else play.crew.home_node(who)     # (at the ship: on the radio)
		return others[id]
	if play.jobs.book.folk.has(id):
		return play.jobs.book.person(id)
	if id == "kesh" and not play.jobs.kesh.is_empty():
		if not others.has(id):
			others[id] = {"id": id, "name": "Kesh", "role": "Surveyor", "group": "Locals", "kind": "town", "tie": 10.0, "met": false,
				"last_talk": -99.0, "greet_t": 1e9, "said": []}
			_from_save(id)
		others[id]["node"] = play.jobs.kesh["node"]
		return others[id]
	return {}


func _from_save(id: String) -> void:
	if _ties.has(id):
		others[id]["tie"] = float(_ties[id][0])
		others[id]["met"] = bool(_ties[id][1])


## what can be done for Kesh now, and how she brings it up (Grigor 12-30, by the cave: "It is giving me an option to go get
## a case but the dialog doesn't mention it"): the first row carries her words, every row says by itself what it is about
func _kesh_rows() -> Array:
	var ids := []
	for m in play.jobs._kesh_markers():
		for it in m["items"]:
			ids.append(String(it[1]))
	var st := String(play.jobs.kesh.get("state", ""))
	var out := []
	if ids.has("job_case"):
		out.append({"t": "I'll go down and get that case for you.", "press": "job_case",
			"lead": "The old survey left a case down in that cave. I was so close, and now I can't climb."})
	if ids.has("job_follow"):
		if play.jobs._has_case():
			out.append({"t": "I've got the case. Come on, let's go home.", "press": "job_follow", "lead": "Is that the old survey's case, under your arm? It is. It IS!"})
		elif st == "wait":
			out.append({"t": "Leave the case. I'm taking you home.", "press": "job_follow", "lead": "It's a bad climb, though. I wouldn't think less of you for leaving it."})
		elif ids.has("job_case"):
			out.append({"t": "Leave the case. I'm taking you home.", "press": "job_follow"})
		else:
			out.append({"t": "Lean on me. I'm taking you home.", "press": "job_follow", "lead": "I can't put any weight on this leg, so I'm not walking out by myself."})
	if ids.has("job_lift"):
		out.append({"t": "Let me fly you home.", "press": "job_lift", "lead": "My camp's up at Fernhollow, in the forest. It's a long way on one leg."})
	return out


## a row was tapped: id "tale:<row>:<person>". The next view, or {} when it is over
func press(id: String, pr: Dictionary) -> Dictionary:
	var p := id.split(":")
	var k := int(p[1])
	if at.is_empty() or at["who"] != pr["id"] or k >= (at["rows"] as Array).size():
		return {}
	var r: Dictionary = at["rows"][k]
	var chips := _do(r.get("fx", []), pr)
	if r.has("k") and String(r["by"]) == "":
		chips.append_array(_learn(r["k"]))
	var you: Array = [r["by"], r["answer"], true] if String(r.get("by", "")) != "" and r.has("answer") else ["You", r["words"], false]
	if bool(r.get("quiet", false)):
		you = []
	return _show(pr, r["to"], chips, you)


## (show = false: only the rows are wanted, nothing is said or done)
func _show(pr: Dictionary, n: String, chips: Array, you: Array, show := true) -> Dictionary:
	var nd := _step(n, pr)
	if nd.is_empty():
		push_warning("story: no node " + n)
		return {}
	var line: String = nd["say"]                 # said before its effects count (prices are the ones on the table)
	if show and n.begins_with("hub:") and bool(pr.get("met", false)) and pr.get("kind", "") != "crew" and pr.get("group", "") != "Crew" and not pr.has("job"):
		var heard: String = play.factions.gossip(pr.get("place", "halden"))      # what came up the road about him
		if heard != "":
			line = heard + " " + line
	if show:
		chips = chips + _do(nd.get("fx", []), pr)
		if ":" in n and not bool(pr.get("met", false)):
			pr["met"] = true
			play.people.bump(pr, 3.0)
	var rows := []
	var items := []
	var id: String = pr["id"]
	for r0 in nd.get("r", []):
		var r: Dictionary = r0
		if r.has("on") and not bool(r["on"]):
			continue
		var tag := String(r.get("why", ""))
		var crew := false
		var hint := []
		if r.has("k"):
			var b := best(r["k"], r["crew"].keys() if r.has("crew") and not (r["crew"] as Dictionary).is_empty() else ["nobody"])
			var bon: Array = r.get("bon", [])
			var v: int = int(b["v"]) + (int(bon[0]) if not bon.is_empty() else 0)
			var how := 2 if v >= int(r["n"]) else (1 if v == int(r["n"]) - 1 else 0)
			var say: Array = r.get("crew", {}).get(b["by"], [])
			crew = b["by"] != "" and not say.is_empty()
			r["by"] = b["by"] if crew else ""
			r["to"] = r["go"][how]
			r["words"] = say[0] if crew else r["w"][how]
			if crew:
				r["answer"] = say[1]
			tag = "%s, %s" % [b["by"], label_of(r["k"]).to_lower()] if crew else label_of(r["k"])
			tag += "\n%d of %d" % [mini(v, int(r["n"])), int(r["n"])]
			if not bon.is_empty():
				tag += "\n" + String(bon[1])
			hint = hints.check(r, how, pr, crew_near())
		else:
			r["words"] = r["t"]
			r["to"] = r.get("go", "")
			hint = hints.plain(r, pr)
		var rid := "tale:%d:%s" % [rows.size(), id]
		if r.get("bye", false):
			rid = "bye:" + id
		elif r.has("press"):
			rid = String(r["press"])
		items.append([r["words"], rid, r["words"], tag, crew, hint])
		rows.append(r)
	if items.is_empty():
		if nd.has("go"):
			rows.append({"words": "Go on.", "to": nd["go"], "quiet": true})
			items.append(["Go on.", "tale:0:" + id, "Go on.", "", false])
		else:
			items.append(["Bye", "bye:" + id, nd.get("bye", "See you around."), "", false])
	at = {"who": id, "node": n, "rows": rows}
	if show:
		play.people._face(pr)
		play.people.log.append([pr["name"], line])
	return {"line": line, "items": items, "chips": chips, "you": you, "free": tales.has(n) or ":" in n}


## he walked off in the middle of somebody's own talk, nothing chosen: they will bring it up again
func left() -> void:
	var n := String(at.get("node", ""))
	if tales.has(n) and (tales.all()[n]["fx"] as Array).is_empty():
		seen.erase(n)


## a step by name: the scenes below, or a person's own script
func _step(n: String, pr: Dictionary) -> Dictionary:
	var p := n.split(":")
	if p.size() == 2:
		var id := p[1]
		match p[0]:
			"hub", "back":
				return tales.hub(id, pr, p[0] == "back")
			"mute":
				return tales.hub(id, pr, true, true)
			"cold":
				return tales.cold(id, pr)
			"sorry":
				pr["tie"] = maxf(float(pr["tie"]) + 6.0, -24.0)
				return {"say": (tales.all()[id]["cold"] as Array)[1], "r": [{"t": "Can I ask you something?", "go": "back:" + id}, {"t": "Thank you.", "bye": true}]}
			"news":
				return _news(id, pr)
			"work":
				return _work(id, pr)
			"take", "yes", "no", "later":
				return _deal(p[0], id, pr)
	if n.ends_with("_news") and tales.has(n):
		return _news(n.trim_suffix("_news"), pr)
	if tales.has(n):
		return tales.node(n, pr)
	var nd := _node(n)
	if n.begins_with("marlo_") and not nd.is_empty() and not nd.has("r"):
		nd["r"] = [{"t": "Something else.", "go": "back:marlo"}, {"t": nd.get("bye", "Thanks, Marlo."), "bye": true}]
	return nd


## what they have heard: a word about Kesh while she is missing comes first
func _news(id: String, pr: Dictionary) -> Dictionary:
	var rum: Array = play.people.extra_lines.get(id, [])
	if not rum.is_empty() and play.jobs.kesh.get("state", "") == "lost" and not seen.has("rumour_" + id):
		seen["rumour_" + id] = day()
		_heard_of_kesh()
		return {"say": rum[0], "r": [{"t": "Anything else?", "go": "back:" + id}, {"t": "Thanks. That's where we'll look.", "bye": true}]}
	return tales.node(id + "_news", pr)


func _work(id: String, pr: Dictionary) -> Dictionary:
	var o := offer(pr)
	if o.is_empty():
		return tales.hub(id, pr, true)
	var ask := _more(o)
	var r := [{"t": "I'll take it.", "go": "take:" + id}]
	if not o.has("haggled"):
		var warm := float(pr["tie"]) >= V3Talk.HAGGLE_TIE
		r.append({"k": "trade", "n": 3, "aim": "Get %d instead of %d" % [ask, int(o["pay"])], "w": ["Um, %d?" % ask, "Could you do %d?" % ask, "Fuel, wear, and a crew that eats. %d." % ask],
			"go": ["yes:" + id if warm else "no:" + id, "yes:" + id if warm else "no:" + id, "yes:" + id]})
	r.append({"t": "Not today.", "go": "later:" + id})
	return {"say": "%s %d credits." % [o["text"] if o["kind"] == "book" else V3Jobs.PITCH.get(id, o.get("text", "")), int(o["pay"])], "r": r}


func _more(o: Dictionary) -> int:
	return int(round(float(o["pay"]) * (1.0 + V3Talk.HAGGLE) / 10.0) * 10)


func _deal(what: String, id: String, pr: Dictionary) -> Dictionary:
	var w: Dictionary = _deal_words(id)
	var o := offer(pr)
	var bye := {"t": "I'll be on my way.", "bye": true}
	match what:
		"take":
			if play.jobs.accept_from(id) != "":
				return {"say": w["take"], "r": [{"t": "Before I go.", "go": "back:" + id}, bye]}
		"yes":
			if not o.is_empty():
				o["haggled"] = true
				o["pay"] = _more(o)
				return {"say": String(w["yes"]) % int(o["pay"]), "r": [{"t": "Then it's a deal.", "go": "take:" + id}, {"t": "Let me think.", "bye": true}]}
		"no":
			if not o.is_empty():
				o["haggled"] = true
				play.people.bump(pr, -2.0)
				return {"say": w["no"], "r": [{"t": "Fine. I'll take it anyway.", "go": "take:" + id}, {"t": "Then no.", "bye": true}]}
	return {"say": w["later"], "r": [{"t": "Something else.", "go": "back:" + id}, bye]}


# ------------------------------------------------------------------ which scene, if any
func _first(pr: Dictionary) -> String:
	var j: Dictionary = play.jobs.active
	match String(pr["id"]):
		"juno":
			var s := String(f.get("juno", ""))
			if j.get("kind", "") == "salvage" and j.get("stage", "") == "carry" and s == "":
				return "juno_1"
			if s != "" and day() > int(f.get("juno_day", 0)) and not f.has("juno_2"):
				return {"cleared": "juno_2good", "kind": "juno_2kind", "truth": "juno_2truth", "lied": "juno_2lied", "sold": "juno_2sold", "cold": "juno_2cold"}[s]
		"rhea":
			var s2 := String(f.get("rhea", ""))
			if j.get("kind", "") == "find":
				if not play.jobs.items_for_person(pr).is_empty():
					return "rhea_home"
				if s2 == "" and play.jobs.kesh.get("state", "") == "lost":
					return "rhea_1"
				if s2 in HELPED and day() > int(f.get("rhea_day", 0)) and not f.has("rhea_2"):
					return "rhea_2kit"
			elif j.is_empty() and play.jobs.offers.any(func(o): return o["giver"] == "rhea" and o["kind"] == "find"):
				if s2 == "":
					return "rhea_1"
				if s2 == "none":
					return "rhea_2none" if day() > int(f.get("rhea_day", 0)) else "rhea_after"
		"ruk":
			return "ruk_after" if f.has("ruk") else "ruk_1"
	return ""


# ------------------------------------------------------------------ the words (Wren)
func _node(n: String) -> Dictionary:
	var juno := String(f.get("juno", ""))
	var rhea := String(f.get("rhea", ""))
	var word: Array = [-1, "Rhea heard about Juno"] if juno in ["cold", "sold"] else []
	match n:
		# ---------------------------------------------------------- JUNO, with the recorder in his pack
		"juno_1":
			return {"say": "You came in from the wreck side. You found it, didn't you? Oriel's flight recorder.", "r": [
				{"t": "I found it. I listened to the end.", "go": "juno_told"},
				{"k": "wits", "n": 3, "aim": "Make her believe it's blank", "out": [["she'll see through it", "bad"], ["she'll see through it", "bad"], ["she'll believe you, for now", "some"]], "w": ["It's, uh, blank. Mostly blank.", "It's blank, I think. Sand, probably.", "It's blank. Sand got into the drum. I'm sorry."],
					"go": ["juno_caught", "juno_caught", "juno_lied"]},
				{"t": "What is it worth to you?", "go": "juno_deal"},
				{"t": "Another time, Juno.", "bye": true}]}
		"juno_told":
			return {"say": "Then say it plain. I fitted her intake seal myself, the week before she went down.", "r": [
				{"k": "mech", "n": 3, "aim": "Show her it wasn't her seal", "w": ["It can't be the seal. Those things are tough, right?", "I don't think it was the seal. It sounded like the intake.",
					"Your seal held. She flew into dust two tonnes over, and the intake choked."], "go": ["juno_guess", "juno_near", "juno_cleared"],
					"crew": {"Rook": ["Rook, tell her about the seal.", "Your seal held. You can hear it hold. She was two tonnes over in heavy dust, and the intake choked."]}},
				{"k": "heart", "n": 3, "aim": "Give her some comfort", "w": ["At least it was quick.", "She didn't sound scared. Not until the end.", "She talked about you, near the end. She was laughing."],
					"go": ["juno_quick", "juno_plain", "juno_kind"]},
				{"t": "An intake alarm. Then nothing. That's all there is.", "go": "juno_plain"}]}
		"juno_cleared":
			return {"fx": [["set", "juno", "cleared"], ["mem", "You proved it wasn't her fault", 30], ["pay", 1.2]],
				"say": "Two tonnes. She never could say no to a load. I haven't slept a night through since. Take this. No, take it.", "bye": "Get some sleep, Juno."}
		"juno_near":
			return {"fx": [["set", "juno", "truth"], ["mem", "You were honest when you weren't sure", 12], ["pay", 1.0]],
				"say": "Sounded like. Hm. I'll pull that intake myself, when I can face it. Thanks for not dressing it up.", "bye": "If you want company for it, call me."}
		"juno_guess":
			return {"fx": [["set", "juno", "cold"], ["mem", "You guessed about her friend's death", -12], ["pay", 0.6]],
				"say": "Tough, right. You don't know what an intake seal does, do you? Leave it on the bench.", "bye": "I'm sorry."}
		"juno_quick":
			return {"fx": [["set", "juno", "cold"], ["mem", "At least it was quick, you said", -10], ["pay", 0.6]],
				"say": "Quick. Right. That's a great comfort, Captain. Your money's on the bench.", "bye": "That came out wrong."}
		"juno_kind":
			return {"fx": [["set", "juno", "kind"], ["mem", "You gave her Oriel's laugh back", 25], ["pay", 1.0]],
				"say": "Laughing. Was it the one about the goat? It was, wasn't it. Every flight. Thank you, Captain.", "bye": "She told it well."}
		"juno_plain":
			return {"fx": [["set", "juno", "truth"], ["mem", "You told her straight", 14], ["pay", 1.0]],
				"say": "Then nothing. All right. I'd rather have that than a nice story. Leave it with me.", "bye": "I'll leave you with it."}
		"juno_lied":
			return {"say": "Blank. Then at least I can stop waiting for it. Can I have it anyway? Just to keep.", "r": [
				{"t": "Of course. It's yours.", "go": "juno_gave"},
				{"t": "I'll hold on to it. There's nothing left to keep.", "go": "juno_kept"},
				{"t": "Juno, wait. That wasn't true. It isn't blank.", "go": "juno_owned"}]}
		"juno_gave":
			return {"fx": [["set", "juno", "lied"], ["set", "gave", true], ["mem", "You brought back a blank recorder", 4], ["pay", 0.5]],
				"say": "Thank you. For the trouble, here. It was a long walk for nothing.", "bye": "It was no trouble."}
		"juno_kept":
			return {"fx": [["set", "juno", "lied"], ["mem", "You kept the recorder", 0], ["pay", 0.5]],
				"say": "If you say so. Here, for the trouble. It was a long walk for nothing.", "bye": "Take care, Juno."}
		"juno_owned":
			return {"say": "Not true. You looked me in the eye for that. Go on, then. All of it, this time.", "go": "juno_told"}
		"juno_caught":
			return {"say": "There's a red light on it, Captain. Blank ones don't blink.", "r": [
				{"t": "I didn't want you to hear it. I'm sorry.", "go": "juno_owned2"},
				{"k": "nerve", "n": 3, "aim": "Make her drop it", "w": ["Do you want it or not?", "Let it go, Juno. Please.", "Some things you're better off not hearing. I mean that."],
					"go": ["juno_shut", "juno_shut", "juno_warned"]}]}
		"juno_owned2":
			return {"say": "That's mine to decide, not yours. Say it.", "go": "juno_told"}
		"juno_warned":
			return {"say": "You mean that. It's that bad?", "r": [
				{"t": "It's the sound of someone dying. You asked me, so I'm telling you.", "go": "juno_plain"}, {"t": "Yes. Let me carry it.", "go": "juno_kept"}]}
		"juno_shut":
			return {"fx": [["set", "juno", "cold"], ["mem", "You lied to her and got caught", -25], ["pay", 0.4]],
				"say": "Take what I owe you and get out of my yard. Leave what's hers.", "bye": "(Leave the recorder and go.)"}
		"juno_deal":
			return {"say": "I said I'd pay, and I will. She was my friend, though, and that's the first thing you ask.", "r": [
				{"k": "trade", "n": 3, "aim": "Name your price", "out": [["she'll pay little, and hate you for it", "bad"], ["she'll pay, and resent it", "bad"], ["she'll pay well, and resent it", "some"]], "w": ["%d?" % _share(2.4), "A salvage run costs. Say %d?" % _share(1.2), "A salvage run costs what it costs. %d, and it's yours." % _share(1.5)],
					"go": ["juno_soldbad", "juno_sold2", "juno_sold"],
					"crew": {"Odile": ["Odile, what do we ask for a run like that?", "Fuel, two days, the wear on us. %d covers it and not a credit over." % _share(1.5)]}},
				{"t": "Forget I said that. It's yours.", "go": "juno_told"}]}
		"juno_sold":
			return {"fx": [["set", "juno", "sold"], ["mem", "You sold her a friend's last words", -8], ["pay", 1.5]],
				"say": "%d. Fine. It's a fair price. That's the worst part." % _share(1.5), "bye": "It's all on there."}
		"juno_sold2":
			return {"fx": [["set", "juno", "sold"], ["mem", "You sold her a friend's last words", -8], ["pay", 1.2]],
				"say": "%d. Here. Count it somewhere else." % _share(1.2), "bye": "It's all on there."}
		"juno_soldbad":
			return {"fx": [["set", "juno", "sold"], ["mem", "You named a price like that for a friend", -20], ["pay", 0.8]],
				"say": "I fix pumps, Captain. %d is what I have. Take it and go." % _share(0.8), "bye": "(Take the money.)"}
		# the next day and after, once
		"juno_2good":
			return {"fx": [["set", "juno_2", true], ["mem", "You asked how she slept", 4], ["item", "cell", 2]],
				"say": "I slept, Captain. First time since. These are for you, out of my own lamp box. Don't argue.", "bye": "I wouldn't dare."}
		"juno_2kind":
			return {"fx": [["set", "juno_2", true], ["mem", "You came back to check on her", 6]],
				"say": "I played it again this morning. It's a terrible joke. Come by any time, the kettle works.", "bye": "I'll hold you to that."}
		"juno_2truth":
			return {"fx": [["set", "juno_2", true], ["mem", "She got there on her own", 6]],
				"say": "I pulled the intake. Packed solid with sand. It wasn't my seal. I got there because you gave it to me straight.", "bye": "I'm glad you looked."}
		"juno_2lied":
			return {"fx": [["set", "juno_2", true]], "say": "I found another drum to play it on. It isn't blank, Captain. It was never blank." if f.has("gave") else
				"Cass saw you carry it off the wreck. Says it was blinking the whole way.", "r": [
				{"k": "heart", "n": 3, "aim": "Explain why you lied", "out": [["will backfire", "bad"], ["she'll forgive most of it", "good"], ["she'll forgive most of it", "good"]], "w": ["You weren't supposed to find out.", "I thought it would hurt. I should have asked you.", "I heard her die, Juno. I couldn't find a way to hand you that."],
					"go": ["juno_shut2", "juno_mend", "juno_mend"]},
				{"t": "I lied. I've no good reason for it.", "go": "juno_mend"},
				{"t": "Would you rather I'd said it?", "go": "juno_shut2"}]}
		"juno_mend":
			return {"fx": [["set", "juno", "truth"], ["mem", "You lied, then owned it", -6]],
				"say": "Next time let me be the one who decides what I can take. That's all. That's the whole thing.", "bye": "Next time I will."}
		"juno_shut2":
			return {"fx": [["set", "juno", "cold"], ["mem", "You lied about Oriel", -35]],
				"say": "You let me thank you for it. Don't come by here again.", "bye": "(Go.)"}
		"juno_2sold":
			var back := int(_share(0.6))
			return {"fx": [["set", "juno_2", true]], "say": "You got your money. Did you listen to all of it, before you set a price?", "r": [
				{"on": play.jobs.credits >= back, "t": "Take it back. All of it.", "fx": [["money", -back]], "go": "juno_repaid"},
				{"t": "It was a fair price.", "go": "juno_fair"}]}
		"juno_repaid":
			return {"fx": [["set", "juno", "truth"], ["mem", "You gave the money back", 16]],
				"say": "Half. Keep half, you did walk out there. Hm. You're not all bad.", "bye": "Only mostly."}
		"juno_fair":
			return {"fx": [["set", "juno", "cold"], ["mem", "A fair price, you said", -10]],
				"say": "It was. Next repair, you'll find mine are fair too.", "bye": "Understood."}
		"juno_2cold":
			return {"fx": [["set", "juno_2", true]], "say": "Not now.", "bye": "(Leave her be.)"}

		# ---------------------------------------------------------- RHEA, while Kesh is missing
		"rhea_1":
			var pre := ""
			if good():
				pre = "Juno came past with her shoulders down for once. Whatever you said to her, good. "
			elif juno == "sold":
				pre = "Juno says you run a shop now. "
			elif juno == "cold":
				pre = "I heard Juno from here. "
			var med: bool = int(best("med")["v"]) >= int(best("survey")["v"])
			return {"say": pre + "Kesh is two days overdue from the red ledge, and I can't leave this post.", "r": [
				{"on": good(), "why": "You did right by Juno", "t": "Ask Juno if I keep my word. Then lend me what I need.", "go": "rhea_trust"},
				{"on": not good(), "k": "nerve", "n": 3, "bon": word, "aim": "Get what you need from Rhea", "w": ["I'll find her. I mean, how hard can a cave be?", "I'll go. I could use some gear, if you have it.",
					"Hold your post. I'll bring her home, and you can shout at us both."], "go": ["rhea_no", "rhea_bit", "rhea_locker"]},
				{"on": med, "k": "med", "n": 3, "aim": "Calm her down about Kesh", "w": ["People last ages without water. Three hours? Three days?", "She had water with her. That buys time, I think.",
					"Two days with water is a bad week. It isn't a funeral."], "go": ["rhea_no", "rhea_bit", "rhea_calm"],
					"crew": {"Sefu": ["Sefu, how long does she have?", "With water, four days before I start to worry. She is thirsty and angry. That is all."],
						"Mira": ["Mira, how long does she have?", "If she kept her water, she has time. I can't promise more than that."]}},
				{"on": not med, "k": "survey", "n": 3, "aim": "Show her you know the way in", "w": ["It's a big red rock. We'll walk round it.", "There's a way in on the north side, I heard.",
					"Cold air comes out of the slot at dawn. That's where she went in."], "go": ["rhea_no", "rhea_bit", "rhea_route"],
					"crew": {"Kaia": ["Kaia, where did she go in?", "There is a slot, and it breathes cold at dawn. Nobody surveys that rock and walks past it."],
						"Mira": ["Mira, what does the rock say?", "There's a draught out of that slot. It's where I would start."]}},
				{"t": "We'll go and look.", "go": "rhea_bit"},
				{"t": "I hope she turns up.", "go": "rhea_hope"} if best("nerve")["v"] < 4 else {"t": "Then leave it. Come with me.", "go": "rhea_come"}]}
		"rhea_come":
			return {"say": "My orders are four lines long. I've read them all day. None of them say Kesh. I still can't.", "go": "rhea_locker"}
		"rhea_trust":
			return {"fx": [["set", "rhea", "locker"], ["mem", "Juno vouched for you", 12], ["item", "rope", 1], ["item", "cell", 2], ["accept"]],
				"say": "I don't need to ask. Rope and cells, out of the Watch locker. Past the end of the road, the stones lead you in.", "bye": "We'll bring her back."}
		"rhea_locker":
			return {"fx": [["set", "rhea", "locker"], ["mem", "You took the walk so she could stay", 10], ["item", "rope", 1], ["item", "cell", 2], ["accept"]],
				"say": "I've been saving up the shouting. Take the rope from the Watch locker, and two cells.", "bye": "Save some for me."}
		"rhea_calm":
			return {"fx": [["set", "rhea", "calm"], ["mem", "You let her breathe again", 12], ["item", "rope", 1], ["item", "medkit", 1], ["accept"]],
				"say": "A bad week. I can stand here for a bad week. Take a rope, and the med kit. Bring me the rest of her.", "bye": "All of her. Promise."}
		"rhea_route":
			return {"fx": [["set", "rhea", "route"], ["mem", "You read the rock", 10], ["item", "rope", 1], ["clue", "cave"], ["chip", "Knows: Kesh went in at the slot", false], ["accept"]],
				"say": "She said that. Cold air. I told her it was nothing. Take the rope. The stones on the ground lead you in.", "bye": "We'll start there."}
		"rhea_bit":
			return {"fx": [["set", "rhea", "locker"], ["mem", "You said you would go", 4], ["item", "rope", 1], ["accept"]],
				"say": "Going is more than Corrie has offered. There's a rope in the locker. It's an old one.", "bye": "An old one will do."}
		"rhea_no":
			return {"fx": [["set", "rhea", "none"], ["mem", "You made light of Kesh", -10]],
				"say": "She said something like that too. I'll wait for the Corrie patrol. Go fly your ship.", "bye": "Rhea, I didn't mean it like that."}
		"rhea_hope":
			return {"fx": [["set", "rhea", "none"], ["mem", "You hoped, and walked on", -3]], "say": "So do I, Captain. All day.", "bye": "(Walk on.)"}
		"rhea_after":
			return {"say": "I'm working. The notice is on the board, if you change your mind.", "r": [
				{"t": "I've changed it. Give me the rope.", "fx": [["set", "rhea", "locker"], ["mem", "You came back for Kesh", 8], ["item", "rope", 1], ["accept"]], "go": "rhea_2sorry"},
				{"t": "Right.", "bye": true}]}
		"rhea_2kit":
			return {"fx": [["set", "rhea_2", true]], "say": "She's had another night in that rock. " + ("A bad week, you said. I'm counting." if rhea == "calm" else
				("You know the way in. Use it." if rhea == "route" else "My rope isn't doing her any good on your belt.")), "bye": "We leave now."}
		"rhea_2none":
			return {"say": "I sent word to Corrie. Four days, they say. Four.", "r": [
				{"t": "I was wrong. Give me the rope.", "fx": [["set", "rhea", "locker"], ["mem", "You came back for Kesh", 12], ["item", "rope", 1], ["accept"]], "go": "rhea_2sorry"},
				{"t": "Then she waits four days.", "fx": [["set", "rhea", "none"], ["mem", "You left Kesh for the patrol", -15]], "go": "rhea_2cold"}]}
		"rhea_2sorry":
			return {"say": "I don't have time to be angry with you. Here. Go.", "bye": "Going."}
		"rhea_2cold":
			return {"say": "Remember you said that. I will.", "bye": "(Walk on.)"}
		# Kesh is standing there
		"rhea_home":
			var p := int(play.jobs.active.get("pay", 500))
			return {"say": "Kesh! You're filthy. You're alive. Sit down before you fall down. Captain, the Watch owes you %d." % p, "r": [
				{"on": rhea in HELPED, "why": "You promised", "t": "I said I'd bring her home. Now you can shout at her.", "go": "rhea_kept"},
				{"k": "heart", "n": 3, "aim": "Make her laugh", "out": [["she'll just pay you", "flat"], ["she'll just pay you", "flat"], ["will work", "good"]], "w": ["She's heavier than she looks.", "She walked most of it herself.", "She kept asking if you were angry. Go and be angry with her."],
					"go": ["rhea_paid", "rhea_paid", "rhea_laugh"]},
				{"t": "Keep the money. Buy her a rope.", "go": "rhea_free"},
				{"t": "%d is what we said." % p, "go": "rhea_paid"}]}
		"rhea_kept":
			return {"fx": [["set", "rhea_home", true], ["mem", "You kept your word about Kesh", 20], ["home"]],
				"say": "I had a whole speech. I can't remember a word of it. Thank you, Captain.", "bye": "Save it for her."}
		"rhea_laugh":
			return {"fx": [["set", "rhea_home", true], ["mem", "You brought Kesh home, and made her laugh", 22], ["home"]],
				"say": "Angry? I'm furious. Look at me. I can't stop smiling. Take your money before I hug somebody.", "bye": "I'll take the money."}
		"rhea_free":
			return {"fx": [["set", "rhea_home", true], ["mem", "You wouldn't take the Watch's money", 35], ["home", 0], ["chip", "Halden will hear about that", false]],
				"say": "Nobody turns the Watch down. Fine. A rope, and it's got your name on it. Every road I stand on is open to you.", "bye": "Look after her."}
		"rhea_paid":
			return {"fx": [["set", "rhea_home", true], ["mem", "You brought Kesh home", 12], ["home"]],
				"say": "Counted twice. You did what Corrie wouldn't. I won't forget that.", "bye": "Any time."}

		# ---------------------------------------------------------- RUK, in Halden's shade, while he carries the recorder
		"ruk_1":
			var eyes: bool = "Kaia" in crew_near()
			return {"say": "Stand easy, Captain. You took something off a wreck of ours. I'm only asking nicely because of the shade.", "r": [
				{"k": "wits", "n": 3, "bon": [1, "Kaia is watching him"] if eyes else [], "aim": "Scare him off", "out": [["will backfire", "bad"], ["he'll doubt you", "flat"], ["will work", "good"]], "w": ["There are, uh, a lot of us. On the roofs.", "You're being watched, you know.",
					"My scout has had you in her glass since you walked in. Give her a wave."], "go": ["ruk_roofs", "ruk_shrug", "ruk_ran"]},
				{"on": rhea in HELPED or f.has("rhea_home"), "why": "Rhea trusts you", "t": "The Watch is standing right there. Shall I call her over?", "go": "ruk_watch"},
				{"on": not (rhea in HELPED or f.has("rhea_home")), "k": "nerve", "n": 3, "aim": "Send him away", "out": [["will backfire", "bad"], ["he'll doubt you", "flat"], ["will work", "good"]], "w": ["Could you leave? Please?", "It wasn't yours. You should go.",
					"It was never yours. Finish your water and walk."], "go": ["ruk_please", "ruk_shrug", "ruk_backed"]},
				{"t": "You strip wrecks. I fly past them. We could help each other.", "go": "ruk_pact1"},
				{"t": "Enjoy the shade.", "bye": true}]}
		"ruk_roofs":
			return {"fx": [["set", "ruk", "hostile"], ["mem", "You bluffed badly", -15], ["scour", "angry"]],
				"say": "I counted the roofs on the way in. Nobody. I'll tell Vess you're funny. See you by the wreck.", "bye": "(Watch him smile.)"}
		"ruk_shrug":
			return {"fx": [["set", "ruk", "wary"], ["mem", "You didn't scare him", -3]],
				"say": "Maybe. Maybe not. I'll finish my water, and we'll both wonder.", "bye": "Drink up."}
		"ruk_ran":
			return {"fx": [["set", "ruk", "ran"], ["mem", "You had him before he sat down", 6], ["scour", "wary"]],
				"say": "Long glass on that one. All right. Nobody saw me, and I didn't see any recorder.", "bye": "Mind the step."}
		"ruk_watch":
			return {"fx": [["set", "ruk", "ran"], ["mem", "The Watch stands with you", -4], ["scour", "wary"]],
				"say": "Rhea? She doesn't stand by anybody. Hm. She is looking, though. I was leaving anyway.", "bye": "You were."}
		"ruk_please":
			var toll := mini(100, int(play.jobs.credits))
			return {"fx": [["set", "ruk", "hostile"], ["mem", "You said please", -10], ["money", -toll], ["scour", "angry"]],
				"say": "Please! The captain said please. %d for the lesson, then, and I'll say hello by the wreck." % toll, "bye": "(Pay him.)"}
		"ruk_backed":
			return {"fx": [["set", "ruk", "backed"], ["mem", "You didn't blink", 8], ["scour", "wary"]],
				"say": "Finish my water, he says. You've done this before. Fine. The recorder's no use to us.", "bye": "Then we're done."}
		"ruk_pact1":
			return {"say": "Now that's a grown-up sentence. Two hundred, and nobody shoots at your lamps this week.", "r": [
				{"on": play.jobs.credits >= 200, "t": "Two hundred. Done.", "fx": [["money", -200]], "go": "ruk_pact"},
				{"on": play.jobs.credits >= 150, "k": "trade", "n": 3, "aim": "Get a better price", "out": [["he'll call it off", "bad"], ["150 credits instead of 200", "some"], ["50 credits instead of 200", "good"]], "w": ["How about, um, ten?", "A hundred and fifty?", "Fifty, and I don't tell the Watch where you drink."], "go": ["ruk_ten", "ruk_mid", "ruk_fifty"],
					"crew": {"Odile": ["Odile, is two hundred fair?", "For a week of not shooting? He drinks alone and his boots are split. Fifty."]}},
				{"t": "No. I've changed my mind.", "go": "ruk_shrug"}]}
		"ruk_ten":
			return {"fx": [["set", "ruk", "wary"], ["mem", "You offered him ten", -8]], "say": "Ten. I've been robbed by better. No deal, Captain.", "bye": "Worth a try."}
		"ruk_mid":
			return {"fx": [["money", -150]], "say": "A hundred and fifty. You blinked, but I like the company.", "go": "ruk_pact"}
		"ruk_fifty":
			return {"fx": [["money", -50]], "say": "Split boots. Ouch. Fifty, then. You keep sharp people.", "go": "ruk_pact"}
		"ruk_pact":
			return {"fx": [["set", "ruk", "pact"], ["mem", "You have an arrangement", 15], ["scour", "pact"]],
				"say": "So. Walk past our fire as loud as you like. Draw on one of us and it's off. You didn't hear any of this from me.", "bye": "Hear what?"}
		"ruk_after":
			return {"say": "We've said our piece. Don't stand so close." if String(f.get("ruk", "")) == "pact" else "Still finishing my water.", "bye": "(Leave him.)"}

		# ---------------------------------------------------------- MARLO, behind the bar
		"marlo_talk":
			var a := []
			var late := day() > int(f.get("juno_day", 0))
			match juno:
				"cleared": a.append("Juno's telling everyone you listened to a dead engine and gave her back her sleep.")
				"kind": a.append("Juno was laughing at the pump. Nobody's heard that in a year.")
				"truth": a.append("Juno says you talk straight. From her, that's a medal.")
				"lied": a.append("Juno's been very quiet since breakfast. I'd go and see her." if late else "Juno says you went out there for nothing and were decent about it.")
				"sold": a.append("They say you charged Juno for a dead friend's voice. I'd fix that.")
				"cold": a.append("Juno won't say your name. In this town, that says plenty.")
			if f.has("rhea_home"):
				a.append("And Kesh is snoring in the Watch bunk. Best news this month.")
			else:
				match rhea:
					"none": a.append("Rhea thinks you don't care about Kesh. I'd change that, if I were you.")
					"locker": a.append("The Watch lent you its rope. It doesn't lend people its time of day.")
					"calm": a.append("Rhea ate something today. I hear that was you.")
					"route": a.append("Rhea says you can read rock.")
			if a.size() < 2:
				match String(f.get("ruk", "")):
					"hostile": a.append("And the one in the scarf left laughing. I didn't like it.")
					"pact": a.append("And you talk with the Scour now. People saw.")
					"ran": a.append("And somebody ran that scarf off my shade. Thank you.")
					"backed": a.append("And you stared down a Scour and never raised your voice.")
			for q in V3Tales.SAID:
				if a.size() < 2 and tales.holds(q[0], {}):
					a.append(q[1] if not a.is_empty() else _cap(String(q[1]).trim_prefix("And ")))
			return {"say": "Nothing yet. You've a clean slate, Captain. Go and dirty it." if a.is_empty() else " ".join(a), "bye": "Good to know."}
		"marlo_bad":
			return {"fx": [["set", "marlo", "ok"], ["mem", "You look terrible, you said", -2]], "say": "Ha! And you smell of rover. We'll get on.", "bye": "I think we will."}
		"marlo_ok":
			return {"fx": [["set", "marlo", "ok"], ["mem", "You asked about his day", 3]], "say": "They're all long. This planet's slow on its feet.", "bye": "Keep pouring."}
		"marlo_open":
			return {"fx": [["set", "marlo", "open"], ["mem", "You asked who he talks to", 14]],
				"say": "Hm. The glasses, mostly. Nobody's asked me that in years. Come back when it's quiet, and ask me about Kesh." if not play.flags.get("kesh_home", false) else
				"Hm. The glasses, mostly. Nobody's asked me that in years.", "bye": "I will." if not play.flags.get("kesh_home", false) else "You can start with me."}
		"marlo_kesh":
			if String(f.get("marlo", "")) == "open" or good():
				return {"fx": [["clue", "cave"], ["chip", "Knows: Kesh had no rope", false]],
					"say": "For you, yes. She was all about that slot in the red ledge. Bought no rope. I offered. If she's stuck, she's near the way in.", "bye": "Thanks, Marlo."}
			return {"say": "Lots of people ask me lots of things. Do somebody in this town a good turn first.", "bye": "Fair enough."}
	return {}


static func _cap(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


# ------------------------------------------------------------------ Ruk comes to town
func _ruk_wanted() -> bool:
	var cb = play.combat
	if cb == null or cb.cleared or cb.fought or not play.on("combat"):
		return false
	var j: Dictionary = play.jobs.active
	if f.has("ruk"):
		return false                       # he has said his piece: gone once nobody looks
	var h := float(main.hour)
	return j.get("kind", "") == "salvage" and j.get("stage", "") == "carry" and h > 6.5 and h < 21.0


func _make_ruk() -> void:
	var n := Node3D.new()
	n.name = "RukInTown"
	add_child(n)
	var cs := CaptainSprite.new()
	cs.ghost_on = false
	cs.camera = main.rig.camera
	n.add_child(cs)
	var names := ["look_skin", "look_hair", "look_jacket", "look_pants", "look_harness"]
	for i in 5:
		var c: Color = RUK_LOOK[i]
		cs._mat.set_shader_parameter(names[i], Vector4(c.r, c.g, c.b, 1.0))
	n.position = Vector3(RUK_AT.x, main.ground.height_at(RUK_AT.x, RUK_AT.y), RUK_AT.y)
	n.visible = false
	var folk := {"node": n, "cs": cs, "p": RUK_AT, "face": Vector2(0.2, 1.0).normalized(), "look_t": 0.0, "bld": -1}
	ruk = {"id": "ruk", "name": "Ruk", "role": "Scour raider", "group": "Scour", "folk": folk, "tie": float(f.get("ruk_tie", 0.0)), "met": false,
		"last_talk": -99.0, "greet_t": 1e9, "said": [], "home": false}
	play.people.by_id["ruk"] = ruk
	play.people.people.append(ruk)


func _process(delta: float) -> void:
	if main == null or play.people == null or not play.people._bound or play.combat == null:
		return
	if play.combat.fought and scour() == "pact":
		f["scour"] = "angry"                 # he drew on them: the arrangement is off
	var want := _ruk_wanted()
	if ruk.is_empty():
		if not want:
			return
		_make_ruk()
	var n: Node3D = ruk["folk"]["node"]
	var cp: Vector3 = main.captain.global_position
	var d := Vector2(cp.x - RUK_AT.x, cp.z - RUK_AT.y).length()
	if want and not n.visible and d < 150.0 and d > 26.0:
		n.visible = true                     # he is simply there when the town comes into view
		_hailed = false
	elif not want and n.visible and (d > 26.0 or not main.captain.visible):
		n.visible = false
	if not n.visible:
		return
	var cs: CaptainSprite = ruk["folk"]["cs"]
	if d < 9.0 and main.captain.visible:
		cs.facing = cs.facing.slerp(Vector2(cp.x - n.position.x, cp.z - n.position.z).normalized(), minf(1.0, delta * 4.0))
		if not _hailed and not f.has("ruk"):
			_hailed = true
			play.people.said.emit(n, "Ruk", "Captain. A word, in the shade.")
	cs.drive(delta, 0.0, 0)


## the settings' test row: nobody remembers a thing, and Juno's recorder is in his pack (Ruk turns up for it too)
func try_out() -> String:
	var j = play.jobs
	if not j.active.is_empty() and j.active.get("kind", "") != "salvage":
		return "Finish or drop your job first."
	f = {}
	mem = []
	at = {}
	seen = {}
	turn = {}
	_hailed = false
	play.flags.erase("kesh_home")
	for id in ["juno", "rhea", "ruk", "marlo"]:
		if play.people.by_id.has(id):
			play.people.by_id[id]["tie"] = 0.0
	j.active = {}
	j._refresh(true)
	for i in range(j.offers.size() - 1, -1, -1):
		if j.offers[i]["kind"] == "salvage":
			j.offers.remove_at(i)
	j.active = {"id": "try", "kind": "salvage", "sub": "", "title": "Flight recorder from the wreck", "pay": 260, "giver": "juno",
		"text": V3Jobs.TEXT["salvage"], "accepted_at": j.game_hours(), "stage": "carry", "cracked": 0}
	return "The recorder is in your pack. Juno is by the power unit, and somebody in a red scarf is asking for you."


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	if not ruk.is_empty():
		f["ruk_tie"] = ruk["tie"]
	var ot := _ties.duplicate()
	for id in others:
		ot[id] = [others[id]["tie"], others[id]["met"]]
	return {"lvl": lvl, "used": used, "f": f, "mem": mem, "seen": seen, "turn": turn, "others": ot}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	for k in d.get("lvl", {}):
		if START.has(k):
			lvl[k] = clampi(int(d["lvl"][k]), 0, LEVEL_MAX)
	used = Dictionary(d.get("used", {}))
	f = Dictionary(d.get("f", {}))
	mem = Array(d.get("mem", []))
	seen = Dictionary(d.get("seen", {}))
	turn = Dictionary(d.get("turn", {}))
	_ties = Dictionary(d.get("others", {}))


var _ties := {}                ## from a save, until the squad is out
