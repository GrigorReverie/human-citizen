class_name V3JobRun
extends Node
## Plays the library's jobs (JobBook): one job at a time, any recipe, any place, any people. V3Jobs keeps the board, the
## pay and the save; the job he holds is V3Jobs.active with kind "book", and everything this needs to go on is plain data
## in it, so a save in the middle of any step carries on.
##
## Each step is one verb, written once here:
##   ask     _knows / _hear            search  _spots, _look
##   meet    rows() of the person      haul    V3Cargo with a "to"
##   bring   _follow, _ride            scan    _scanned
##   work    _work                     clear   V3Combat.pitch
##   hand, tell                        rows() of the giver
##
## Where things stand is settled only as he comes near (NEAR_R): out there the rocks and buildings are not up yet, and
## nobody must end up standing inside one. Nothing here draws in the live view: the things to search are real things
## lying about, the wrist map gets a rough ring or a guide line, and people talk in the ordinary conversation window.

signal ended(job: Dictionary, how: String)      ## how: good | word | gave | half; job["for"] / ["against"] = whose side (factions)

const NEAR_R := 130.0
const PITCH_R := 230.0          ## raiders settle in from this far, well before he can see them
const HAND_R := 9.0
const LAG_R := 16.0
const LEFT_R := 70.0
const WORK_S := 24.0
const WORK_R := 45.0
const LOOK_R := 3.0
const KNOWERS := 3
const BUY := 60

var main: Node3D
var play: Node
var jobs                        ## V3Jobs
var places: JobPlaces
var folk := {}                  ## id -> {id, name, role, node, cs, st, said ...}: st wait | with | aboard | work | home
var later: Array = []           ## what came of the last jobs: [[recipe, opts]], first on the next board
var said_at := {}
var _work_t := 0.0
var _ride_t := 0.0
var _go_home := false
var _near_t := 0
var _slow := 0.0


func setup(m: Node3D, p: Node, j) -> void:
	main = m
	play = p
	jobs = j
	name = "JobRun"
	places = JobPlaces.new(m, p)


# ------------------------------------------------------------------ the offers
## n offers for a town, no two of a shape, no person or place twice; what came of his last jobs comes first
func offers_for(home: String, n: int, rng: RandomNumberGenerator, busy_givers := []) -> Array:
	var out := []
	n = play.factions.offers(home, n)
	var givers: Array = places.people(home).filter(func(g): return not busy_givers.has(g[0]))
	var taken := {"who": {}, "where": {}}
	var bag: Array = later.duplicate()
	var shapes := JobBook.ids()
	for i in range(shapes.size() - 1, 0, -1):
		var k := rng.randi() % (i + 1)
		var t = shapes[i]
		shapes[i] = shapes[k]
		shapes[k] = t
	for s in shapes:
		bag.append([s, {}])
	var used := {}
	for b in bag:
		if out.size() >= n or givers.is_empty():
			break
		if used.has(b[0]) or (b[0] == "clear" and not _scour_free()):
			continue
		var opts: Dictionary = (b[1] as Dictionary).duplicate()
		if opts.has("where") and not places.has(opts["where"]):
			continue
		opts["taken"] = taken
		var o := JobBook.offer(b[0], home, givers, places, rng, opts)
		if o.is_empty():
			continue
		o["pay"] = int(float(o["pay"]) * play.factions.pay(home) / 10.0) * 10
		used[b[0]] = true
		taken["where"][o["where"]] = true
		if o.has("who"):
			taken["who"][o["who"]] = true
		givers = givers.filter(func(g): return g[0] != o["giver"])
		out.append(o)
	return out


## the Scour are at home by the wreck and not in a truce with him
func _scour_free() -> bool:
	var cb = play.combat
	return cb != null and play.on("combat") and not cb.cleared and not cb.fought and V3Combat.CAMP == V3Combat.HOME and (play.story == null or play.story.scour() != "pact")


# ------------------------------------------------------------------ the job he holds
func on() -> bool:
	return jobs.active.get("kind", "") == "book"


func job() -> Dictionary:
	return jobs.active


func step() -> Array:
	if not on():
		return [""]
	var st: Array = JobBook.RECIPES[job()["recipe"]]["steps"]
	return st[mini(int(job().get("step", 0)), st.size() - 1)]


func verb() -> String:
	if on() and job().has("word"):
		return "hand"                    # they stay: what is left is to tell the giver
	return step()[0]


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


## where he is, on foot or in what he rides
func _here() -> Vector2:
	var t: Node3D = main.captain if main.captain.visible else main.rig.target
	return Vector2(t.global_position.x, t.global_position.z)


func _v(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _where() -> Vector2:
	return places.at(job()["where"])


func _w(t: String) -> String:
	var s := JobBook._cap(JobBook.words(t, job()))
	return s


func start() -> void:
	var j := job()
	j["step"] = 0
	j["seed"] = randi() % 100000
	play.world.waypoint = null
	match verb():
		"ask":
			j["asked"] = []
			j["knows"] = _knowers()
			if (j["knows"] as Array).is_empty():
				_hear()
		"haul":
			_mark()
			var pile := places.spot(j["home"], "stack")
			play.cargo.start(int(j["n"]), {}, pile if pile != Vector2.INF else V3Cargo.STACK)
			var to := _where()
			play.cargo.to = {"at": [to.x, to.y], "name": j["say"]["where"], "title": places.name_of(j["where"]), "who": j["say"]["who"]}
		"work":
			_mark()
			var b := places.spot(j["home"], "board")
			var at := _open_spots(b, 1, 3.5, 14.0, int(j["seed"]))
			_make(j["who"], at[0] if not at.is_empty() else b, "wait")
		_:
			_mark()
	_crew_word()


## the way there: the guide line for a place he knows, a rough ring on the wrist map for one he doesn't
func _mark() -> void:
	var id: String = job()["where"]
	if play.world.known.has(id):
		play.world.guide_me(id)
	else:
		play.world.rough_mark(id, places.at(id), places.name_of(id) + "?")


## finished or dropped: clean up. People stay where they are till he has gone (dropped ones too)
func stop() -> void:
	var j := job()
	if j.has("where") and not play.world.known.has(j["where"]):
		play.world.rough.erase(j["where"])
	if j.get("recipe", "") == "haul":
		pass                                # (V3Cargo keeps the delivered crates by their fire until the next load)
	_drop_spots()
	if j.get("recipe", "") == "clear" and V3Combat.CAMP != V3Combat.HOME and not play.combat.cleared:
		_go_home = true
	for id in folk:
		if folk[id]["st"] in ["with", "aboard"]:
			if folk[id]["st"] == "aboard":
				_put(folk[id], jobs._spot_by_him())
				folk[id]["node"].visible = true
			folk[id]["st"] = "home"


func _finish(how: String, line := "", note := "") -> String:
	var j := job().duplicate(true)
	var giver: Dictionary = play.people.by_id.get(j["giver"], {})
	if line != "" and not giver.is_empty() and play.people.shown(giver):
		play.people.say(giver, _w(line))
	var next: Dictionary = JobBook.RECIPES[j["recipe"]].get("next", {})
	var key: String = j.get("cause", "") if how == "good" and j.has("cause") else how
	if next.has(key):
		var opts := {"giver": j["giver"]}
		for s in next[key][1]:
			if j.has(s):
				opts[s] = j[s]
		later.append([next[key][0], opts])
		if later.size() > 3:
			later.pop_front()
	stop()
	var k: float = {"good": 1.0, "word": 0.6, "half": 0.5, "gave": 0.0}[how]
	job()["pay"] = int(float(j["pay"]) * k / 10.0) * 10
	var t: String = jobs._pay(note) if k > 0.0 else _close(j)
	play.factions.did(j["home"], j["recipe"], how, j["say"].merged({"thing": JobBook.THINGS[j["thing"]]["name"]} if j.has("thing") else {}))
	ended.emit(j, how)
	return t


## over, and nobody pays
func _close(j: Dictionary) -> String:
	jobs.active = {}
	var pr: Dictionary = play.people.by_id.get(j["giver"], {})
	if not pr.is_empty():
		play.people.bump(pr, -4.0)
	return ""


func _next_step() -> void:
	job()["step"] = int(job()["step"]) + 1


# ------------------------------------------------------------------ what the wrist device says
func line() -> String:
	var j := job()
	match verb():
		"ask":
			return _w("ask people in {home} where {who} went")
		"meet":
			return _w("{who} went to {where}: {way}")
		"bring":
			var p: Dictionary = folk.get(j["who"], {})
			if p.get("left", false):
				return _w("{who} is waiting where you left {them}")
			return _w("bring {who} back to {giver} in {home}")
		"work":
			return _w("{who} is by the job board. Take {them} to {where}: {way}") if folk.has(j["who"]) and folk[j["who"]]["st"] == "wait" else _w("take {who} to {where} and stay close: {way}")
		"search":
			if step()[1] == "clue":
				var c := (j.get("got", []) as Array).size()
				return _w("look round {where}: {way}") + (" · %d of 3 clues" % c if c > 0 else "")
			return _w("search {where} for {thing}: {way}")
		"haul":
			return play.cargo.progress()
		"scan":
			return _w("scan {where}, any scan that reaches: {way}")
		"clear":
			return _w("drive the Scour out of {where}: {way}")
		"tell":
			return _w("tell {giver} what happened at {where}")
	if j.has("word"):
		return _w("tell {giver} that {who} is staying")
	return _w("take {thing} to {giver}") if j.has("thing") else _w("tell {giver} that {where} is clear")


# ------------------------------------------------------------------ people made for a job
func person(id: String) -> Dictionary:
	return folk.get(id, {})


func _make(id: String, at: Vector2, st: String) -> void:
	if folk.has(id):
		(folk[id]["node"] as Node3D).queue_free()
	var c: Dictionary = JobBook.cast(places.planet())[id]
	var n := Node3D.new()
	n.name = "Job_" + String(c["name"])
	add_child(n)
	var cs := CaptainSprite.new()
	cs.ghost_on = false
	cs.camera = main.rig.camera
	cs.set_meta("folk", FolkLooks.id(places.planet(), c["look"]))
	n.add_child(cs)
	cs.thin = CaptainSprite.lean
	cs.facing = Vector2(0.6, 0.8)
	if job().get("twist", "") == "hurt":
		cs.health = &"leg"
	folk[id] = {"id": id, "name": c["name"], "role": c["role"], "group": "Travellers", "kind": "town", "tie": 5.0, "met": false, "last_talk": -99.0,
		"greet_t": 1e9, "said": [], "node": n, "cs": cs, "st": st, "job": true}
	_put(folk[id], at)


func _put(p: Dictionary, at: Vector2) -> void:
	(p["node"] as Node3D).position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)


func _at2(p: Dictionary) -> Vector2:
	var q: Vector3 = p["node"].position
	return Vector2(q.x, q.z)


func _line_of(p: Dictionary, k: String):
	return JobBook.cast(places.planet())[p["id"]][k]


func _say(p: Dictionary, t: String) -> void:
	if p["st"] == "aboard":              # heard from what they ride in
		var who: Node3D = main.rover if main.rover != null and main.rover.aboard else main.get("ship")
		if who != null:
			play.people.log.append([p["name"], t])
			play.people.said.emit(who, p["name"], t)
		return
	play.people.say(p, t)


## the crew's one word when a job is taken: only when there is something worth knowing
func _crew_word() -> void:
	var d := _where().distance_to(places.at(job()["home"]))
	var r: String = job()["recipe"]
	if r == "clear":
		jobs._crew_say(["Rook", "Kaia"], ["Four of them. We go in quiet, from two sides.", "I'll find us a rise to look from. Lamps off."])
	elif r == "ask" or r == "find":
		jobs._crew_say(["Kaia", "Mira"], ["Somebody saw which way. Somebody always does.", "Let's ask before we drive."])
	elif d > 2200.0:
		jobs._crew_say(["Rook", "Kaia"], ["That's a long way on wheels. She'd fly it in a minute.", "Long way out. I'd take the ship."])


# ------------------------------------------------------------------ open ground
func _open(q: Vector2) -> bool:
	for id in main.scatter.caves:                    # not in the cut at a cave's mouth, whichever cave he is at now
		var o: Vector3 = main.scatter.caves[id]["o"]
		if q.distance_to(Vector2(o.x + 0.5, o.z - 4.5)) < 13.0:
			return false
	if not main.walker().open(Vector3(q.x, 0, q.y)) or main.ground.kinds_at(q.x, q.y).g > 0.06:
		return false
	if not main.scatter.cave_walkable(q.x, q.y) or (main._parked and main.in_ship(Vector3(q.x, 0, q.y)) != ""):
		return false
	var h: float = main.ground.height_at(q.x, q.y)
	return absf(main.ground.height_at(q.x + 1.0, q.y) - h) < 0.35 and absf(main.ground.height_at(q.x, q.y + 1.0) - h) < 0.35


## pictures big enough to hide somebody, near c: [ground point, left, right, below, above (m on screen), how deep it stands]
func _tall_near(c: Vector2, r: float) -> Array:
	var out := []
	for k in main.pieces.obs:
		if k is String and k == "job_spots":
			continue
		for o in main.pieces.obs[k]:
			var p: Vector3 = o[1]
			if Vector2(p.x, p.z).distance_to(c) > r + 90.0:
				continue
			var d: Dictionary = main.pieces.piece(o[0])
			var m: float = float(d["m_per_px"]) * float(o[2])
			var w := float(d["rect"][2]) * m
			var up := float(d["anchor"][1]) * m
			if w < 1.6 or up < 2.2:
				continue
			var side := maxf(float(d["anchor"][0]) * m, w - float(d["anchor"][0]) * m)       # (either way round: it may be mirrored)
			out.append([p, side, up])
	return out


## would a rock, a wall or a tree stand between him there and the camera? Things to find are never put behind one
func _hidden(q: Vector2, tall: Array) -> bool:
	var b: Basis = main.rig.camera.global_transform.basis
	var t := Vector3(q.x, main.ground.height_at(q.x, q.y) + 0.8, q.y)
	var to_cam := Vector2(b.z.x, b.z.z).normalized()
	for e in tall:
		var v: Vector3 = t - e[0]
		if Vector2(v.x, v.z).dot(to_cam) < 0.3 and absf(v.dot(b.x)) < e[1] and v.dot(b.y) > -0.5 and v.dot(b.y) < e[2]:
			return true
	for i in range(1, 40):                   # the land itself: a mesa's wall between here and the camera
		var r := t + b.z * (i * 1.6)
		if main.ground.height_at(r.x, r.z) > r.y + 0.3:
			return true
	return false


## n spots with room to stand and walk up to, r0..r1 from c, well apart. Always the same ones for the same seed
func _open_spots(c: Vector2, n: int, r0: float, r1: float, sd: int, room := 1.4) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var out: Array = []
	var tall := _tall_near(c, r1)
	for k in 320:
		if out.size() >= n:
			break
		var reach := lerpf(r0, r1, minf(1.0, 0.25 + k / 120.0))           # near the middle first
		var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(r0, reach)
		if not _open(q) or out.any(func(e): return e.distance_to(q) < 9.0) or _hidden(q, tall):
			continue
		var ok := true
		for i in 8:
			if not _open(q + Vector2.from_angle(TAU * i / 8.0) * room) or (i % 2 == 0 and room > 4.0 and not _open(q + Vector2.from_angle(TAU * i / 8.0) * room * 0.5)):
				ok = false
				break
		# and a way in from somewhere further out: not a pocket between rocks
		if ok and room < 4.0:        # (raiders' camps ask for a wide open round, that is way in enough)
			var ways := 0
			for i in 6:
				var far := q + Vector2.from_angle(TAU * i / 6.0) * 12.0
				if main.walker().open(Vector3(far.x, 0, far.y)) and main.walker().sight(q, far):
					ways += 1
			ok = ways >= 2
		if ok:
			out.append(q)
	return out


## the far side of a place comes up later than the near side. If a tree or a rock has since turned up in the way, and he is
## still too far off to have seen anything, everything is settled afresh
func _look_again() -> void:
	var j := job()
	if not j.has("spots") or not verb() in ["meet", "ask", "search", "haul"] or not (j.get("got", []) as Array).is_empty() or j.get("sure", false):
		return
	var here := _here()
	var near := 0
	for e in j["spots"]:
		var d := here.distance_to(_v(e))
		if d < 40.0:
			j["sure"] = true
			return
		near += 1 if d < 100.0 else 0
	if near == 0:
		return
	for e in j["spots"]:
		var q := _v(e)
		if here.distance_to(q) < 100.0 and (_hidden(q, _tall_near(q, 5.0)) or (verb() != "search" and not _open(q))):
			j.erase("spots")
			_drop_spots()
			return


## he comes near: settle who and what stands where
func _arrive() -> void:
	_look_again()
	var j := job()
	if j.has("spots") or not verb() in ["meet", "ask", "work", "search", "haul", "clear"]:
		return
	var d := _here().distance_to(_where())
	if d > (PITCH_R if verb() == "clear" else NEAR_R):
		_near_t = 0
		return
	_near_t += 1
	if _near_t < 4:                      # the land out there has just come up: let its rocks and walls be known first
		return
	var sd := int(j["seed"])
	var c := _where()
	var sp := []
	match verb():
		"meet", "ask", "work":
			sp = _open_spots(c, 1, 5.0, 60.0, sd)
		"haul":
			sp = _open_spots(c, 1, 6.0, 50.0, sd, 2.6)
		"search":
			sp = _open_spots(c, 3, 7.0, 55.0, sd, 2.2)
		"clear":
			sp = _open_spots(c, 1, 14.0, 110.0, sd, 8.5)
			if sp.is_empty():
				sp = _open_spots(c, 1, 14.0, 160.0, sd + 1, 6.0)
	if sp.size() < (3 if verb() == "search" else 1) and _near_t < 30:
		return                           # (still coming up: look again in a moment)
	if sp.is_empty():
		sp = [c]
		j["sure"] = true                 # (nowhere better out here: don't keep looking)
	j["spots"] = sp.map(func(q): return [q.x, q.y])
	match verb():
		"meet", "ask":
			_make(j["who"], sp[0], "wait")
		"haul":
			play.cargo.to["at"] = [sp[0].x, sp[0].y]
			_make(j["who"], sp[0] + Vector2(1.3, 0.9), "wait")
		"search":
			j["hides"] = sd % sp.size()
			j["got"] = []
		"clear":
			play.combat.pitch(sp[0])
	_draw_spots()


# ------------------------------------------------------------------ things to look through
func _props() -> Array:
	var j := job()
	if step()[1] == "clue":
		return JobBook.CAUSES[j["cause"]]["clues"].map(func(c): return c[0])
	return JobBook.THINGS[j["thing"]]["props"]


func _draw_spots() -> void:
	_drop_spots()
	var j := job()
	if not on() or not j.has("spots") or verb() != "search":
		return
	var pr := _props()
	main.pieces.begin_chunk("job_spots")
	for i in (j["spots"] as Array).size():
		var q := _v(j["spots"][i])
		main.pieces.add(pr[i % pr.size()], Vector3(q.x, main.ground.height_at(q.x, q.y), q.y), 1.0, i % 2 == 1)
	main.pieces.end_chunk()
	main._hf_added = true


func _drop_spots() -> void:
	main.pieces.drop_chunk("job_spots")            # (V3Props makes them solid and lets them go, like everything drawn)


func _look(i: int) -> String:
	var j := job()
	if verb() != "search" or i >= (j["spots"] as Array).size() or (j["got"] as Array).any(func(e): return int(e) == i):
		return ""
	if _cap2().distance_to(_v(j["spots"][i])) > LOOK_R + 1.5:
		return "Too far."
	(j["got"] as Array).append(i)
	if step()[1] == "clue":
		var t: String = JobBook.CAUSES[j["cause"]]["clues"][i][1]
		if (j["got"] as Array).size() >= (j["spots"] as Array).size():
			_next_step()
			play.note(_w("That's all there is to see. {giver} will want to know what you make of it."))
		return t
	if i != int(j["hides"]):
		return JobBook.NOTHING[(int(j["seed"]) + i) % JobBook.NOTHING.size()]
	if j["twist"] == "claimed":
		var sp := _open_spots(_cap2(), 1, 4.0, 14.0, int(j["seed"]) + 7)
		_make(j["who"], sp[0] if not sp.is_empty() else _cap2() + Vector2(2, 1), "wait")
		j["claim"] = true
		said_at["claim"] = 1.6
	_next_step()
	return JobBook.THINGS[j["thing"]]["got"]


# ------------------------------------------------------------------ who knows where they went
func _knowers() -> Array:
	var all: Array = places.people(job()["home"]).map(func(g): return g[0]).filter(func(g): return g != job()["giver"])
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(job()["seed"])
	while out.size() < KNOWERS and not all.is_empty():
		out.append(all.pop_at(rng.randi() % all.size()))
	return out


func _hear() -> void:
	if verb() == "ask":
		_next_step()
		_mark()
		play.note(_w("{who} went to {where}. It's on your map."))


func _ask(pr: Dictionary) -> String:
	var j := job()
	var k := (j["asked"] as Array).size()
	j["asked"].append(pr["id"])
	if (j["knows"] as Array).has(pr["id"]) or k >= 4:        # five people is enough asking for anyone
		_hear()
		return JobBook.KNOWS[(int(j["seed"]) + k) % JobBook.KNOWS.size()]
	var other := ""
	var bd := INF
	for id in j["knows"]:
		var o: Dictionary = play.people.by_id.get(id, {})
		if o.is_empty() or not play.people.shown(o):
			continue
		var d: float = play.people.pos_of(o).distance_to(main.captain.global_position)
		if d < bd:
			bd = d
			other = o["name"]
	if other == "":                                    # everyone who knows has gone home for the night
		_hear()
		return JobBook.KNOWS[int(j["seed"]) % JobBook.KNOWS.size()]
	return JobBook.DUNNO[(int(j["seed"]) + k) % JobBook.DUNNO.size()].replace("{other}", other)


# ------------------------------------------------------------------ what can be said: rows for the conversation window
## [words, press id, words, tag, crew, [lead, verdict, tone]] for this person now, [] = nothing about the job
func rows(pr: Dictionary) -> Array:
	if not on():
		return [] if not pr.has("job") else [_bye(pr)]
	var id: String = pr["id"]
	var j := job()
	var out := []
	if pr.has("job"):
		match pr["st"]:
			"wait":
				if j.get("claim", false):
					out.append(_row("It's yours, then. Here.", "give", id, ["Decision", "no pay in town, a little from %s" % pr["name"], "some"]))
					if jobs.credits >= BUY:
						out.append(_row("%d credits, and I take it with me." % BUY, "buy", id, ["Decision", "costs %d, full pay in town" % BUY, "good"]))
					out.append(_row("I was sent for it. Sorry.", "keep", id, ["Decision", "full pay in town, %s won't forget it" % pr["name"], "bad"]))
				elif verb() == "work":
					out.append(_row("Ready when you are.", "come", id, ["Decision", "%s comes with you" % pr["name"], "good"]))
				elif verb() in ["meet", "ask", "bring"]:
					if j.get("twist", "") == "stays" and not j.get("told", false):
						out.append(_row("I've come to take you home.", "ask", id, ["Comment", "", ""]))
					elif j.get("twist", "") == "stays":
						if not j.get("tried", false):
							var v := int(play.story.best("heart")["v"]) if play.story != null else 3
							out.append(["Somebody back there is counting the days." if v >= 3 else "Come on. Please?", "job_run:urge:" + id, "",
								"%s\n%d of 3" % [play.story.label_of("heart") if play.story != null else "Heart", mini(v, 3)], false,
								["Change %s mind" % j["say"]["their"], "will work" if v >= 3 else "won't work", "good" if v >= 3 else "flat"]])
						out.append(_row("Then stay. I'll tell %s you're well." % j["say"]["giver"], "word", id, ["Decision", "%s will like it, a bit over half pay" % pr["name"], "some"]))
					else:
						out.append(_row("Let's get you home.", "come", id, ["Decision", "%s comes with you" % pr["name"], "good"]))
			"with":
				if j.get("twist", "") == "stays" and j["recipe"] == "escort" and verb() == "bring" and not j.get("told", false) and not j.get("tried", false):
					out.append(_row("You like it here.", "ask", id, ["Comment", "", ""]))
				elif j.get("twist", "") == "stays" and j["recipe"] == "escort" and j.get("told", false) and not j.get("tried", false):
					out.append(_row("Then stay. I'll tell %s you're well." % j["say"]["giver"], "word", id, ["Decision", "%s will like it, a bit over half pay" % pr["name"], "some"]))
					out.append(_row("I promised to bring you back.", "promise", id, ["Decision", "%s comes home with you" % pr["name"], "good"]))
		out.append(_bye(pr))
		return out
	if id == j["giver"]:
		match verb():
			"tell":
				for c in _choices():
					out.append(_row(JobBook.CAUSES[c]["say"], "cause_" + c, id, ["Answer", "finishes the job", ""]))
				out.append(["Let me think about it.", "bye:" + id, "Let me think about it.", "", false, []])
			"hand":
				out.append(_hand_row(id))
			"bring":
				if _with_giver(pr):
					out.append(_hand_row(id))
	elif verb() == "ask" and not (j["asked"] as Array).has(id) and not j.has("spots"):
		out.append(_row(_w("I'm looking for {who}. Seen {them}?"), "seen", id, ["Question", "about your job", ""]))
	return out


func _hand_row(id: String) -> Array:
	var j := job()
	var t := "{who} is here."
	if j.has("word"):
		t = "I found {who}. {They}'s well, and {they}'s staying."
	elif j.has("thing"):
		t = "Here it is: {thing}."
	elif j["recipe"] == "clear":
		t = "The Scour are gone from {where}."
	return _row(_w(t), "hand", id, ["Decision", "finishes the job", "good"])


func _row(t: String, act: String, id: String, hint: Array) -> Array:
	return [t, "job_run:%s:%s" % [act, id], t, "", false, hint]


func _bye(pr: Dictionary) -> Array:
	return ["See you around.", "bye:" + pr["id"], "See you around.", "", false, []]


## the true cause and two others, in an order that says nothing
func _choices() -> Array:
	var j := job()
	var all := JobBook.CAUSES.keys()
	all.erase(j["cause"])
	var sd := int(j["seed"])
	all.remove_at(sd % all.size())
	all.insert(sd % 3, j["cause"])
	return all


func _with_giver(pr: Dictionary) -> bool:
	var p: Dictionary = folk.get(job().get("who", ""), {})
	return not p.is_empty() and p["st"] == "with" and _at2(p).distance_to(_flat(play.people.pos_of(pr))) < HAND_R


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## walking up to somebody made for the job, or tapping them
func talk(id: String) -> void:
	var p: Dictionary = folk[id]
	var j := job()
	p["met"] = true
	(p["cs"] as CaptainSprite).facing = (_cap2() - _at2(p)).normalized()
	if not on():
		_say(p, _line_of(p, "home"))
	elif p["st"] == "with":
		_say(p, JobBook.pick(_line_of(p, "ride"), jobs._rng))
	elif j.get("claim", false):
		_say(p, _line_of(p, "claim"))
	elif verb() == "work":
		_say(p, "You're taking me to %s? %s. It won't take long." % [j["say"]["where"], JobBook._cap(_line_of(p, "why"))])
	elif verb() in ["meet", "ask", "bring"]:
		if verb() == "ask":
			_next_step()                 # he found them without asking anyone
		_say(p, _line_of(p, "stay") if j.get("told", false) else _line_of(p, "hurt" if j["twist"] == "hurt" else "met"))
	elif verb() == "haul":
		_say(p, "You've got my crates? Put them down right here, by me.")
	else:
		_say(p, _line_of(p, "home"))


func press(id: String) -> String:
	var a := id.split(":")
	var act: String = a[1]
	var who: String = a[2] if a.size() > 2 else ""
	if not on():
		return ""
	var j := job()
	if act == "look":
		return _look(int(who))
	if act == "leave":                   # the giver has gone home: the office takes it
		return _hand({})
	var p: Dictionary = folk.get(who, {})
	match act:
		"seen":
			var pr: Dictionary = play.people.by_id.get(who, {})
			if verb() == "ask" and not pr.is_empty():
				play.people.say(pr, _w(_ask(pr)))
		"come":
			if p.get("st", "") == "wait":
				if verb() in ["meet", "ask"]:
					j["step"] = 2
				p["st"] = "with"
				_say(p, JobBook.COME[int(j["seed"]) % JobBook.COME.size()])
		"ask":
			j["told"] = true
			_say(p, _line_of(p, "stay"))
		"urge":
			j["tried"] = true
			if play.story != null and int(play.story.best("heart")["v"]) >= 3:
				play.story._learn("heart")
				j["step"] = 2
				p["st"] = "with"
				_say(p, JobBook.WILL)
			else:
				_say(p, JobBook.WONT)
		"promise":
			j["tried"] = true
			_say(p, "So you did. All right. A promise is a promise.")
		"word":
			j["word"] = true
			p["st"] = "home"
			_say(p, "Would you? Tell %s I'm eating properly. That's all %s ever asks." % [j["say"]["giver"], j["say"]["giver"]])
		"give":
			_say(p, JobBook.SORRY_TO_GIVE)
			var cr := int(float(j["pay"]) * 0.4 / 10.0) * 10
			jobs.credits += cr
			play.note(_w("{who} gives you %d cr. You still owe {giver} an answer." % cr))
			j["claim"] = false
			j["gave"] = true
		"buy":
			if jobs.credits >= BUY:
				jobs.credits -= BUY
				j["claim"] = false
				_say(p, JobBook.SOLD)
		"keep":
			j["claim"] = false
			# whoever lives nearest hears whose it was
			play.factions.did(play.factions.near_town(places.at(j["where"]), j["home"]), "kept", "bad", j["say"])
			_say(p, JobBook.TAKEN)
		"about":
			var g: Dictionary = play.people.by_id.get(who, {})
			if verb() == "tell" and who == j["giver"]:
				play.story._telling = true
				play.people.say(g, JobBook.WELL[int(j["seed"]) % JobBook.WELL.size()])
		"hand":
			if who == j["giver"]:
				return _hand(play.people.by_id.get(who, {}))
		_:
			if act.begins_with("cause_") and who == j["giver"] and verb() == "tell":
				if act.substr(6) == j["cause"]:
					return _finish("good", JobBook.CAUSES[j["cause"]]["right"])
				return _finish("half", JobBook.WRONG[int(j["seed"]) % JobBook.WRONG.size()])
	return ""


## the job is done and he says so. pr {} = left at the office, the giver was not about
func _hand(pr: Dictionary) -> String:
	var j := job()
	var how := "word" if j.has("word") else "gave" if j.get("gave", false) else "good"
	if verb() == "bring":
		var p: Dictionary = folk[j["who"]]
		if p["st"] != "with":
			return ""
		_say(p, _line_of(p, "home"))
	elif verb() != "hand":
		return ""
	var th: Array = JobBook.THANKS[how]
	return _finish(how, th[int(j["seed"]) % th.size()] if not pr.is_empty() else "", "" if not pr.is_empty() else _w(" Left at the office for {giver}."))


# ------------------------------------------------------------------ icons, only close by
func markers() -> Array:
	var out := []
	if not main.captain.visible:
		return out
	var c := _cap2()
	for id in folk:
		var p: Dictionary = folk[id]
		if p["st"] != "aboard" and _at2(p).distance_to(c) < 6.0:
			out.append({"key": "jobfolk_" + id, "pos": p["node"].global_position + Vector3(0, 2.0, 0), "icon": "talk", "r": V3People.TALK_R,
				"items": [["TALK", "talk:" + id, true]], "node": p["node"], "name": p["name"], "role": p["role"]})
	if not on():
		return out
	var j := job()
	if verb() == "search" and j.has("spots"):
		for i in (j["spots"] as Array).size():
			var q := _v(j["spots"][i])
			if c.distance_to(q) < 9.0 and not (j["got"] as Array).any(func(e): return int(e) == i):
				out.append({"key": "job_look_%d" % i, "title": "Look through it", "pos": Vector3(q.x, main.ground.height_at(q.x, q.y) + 1.0, q.y), "icon": "search", "r": LOOK_R,
					"items": [["SEARCH", "job_run:look:%d" % i, true]]})
	return out


## at the board: what he can leave there when the one who asked has gone home for the night
func board_items() -> Array:
	if not on() or not (verb() == "hand" or verb() == "bring"):
		return []
	var g: Dictionary = play.people.by_id.get(job()["giver"], {})
	if not g.is_empty() and play.people.shown(g):
		return []
	if verb() == "bring":
		var p: Dictionary = folk.get(job()["who"], {})
		if p.is_empty() or p["st"] != "with" or _at2(p).distance_to(places.spot(job()["home"], "board")) > 14.0:
			return []
	return [[_w("LEAVE WORD FOR {giver}").to_upper(), "job_run:leave", true]]


## who would be left standing if he lifted off now
func outside() -> Array:
	var out := []
	for id in folk:
		if folk[id]["st"] == "with" and _at2(folk[id]).distance_to(_flat(main._ship_at)) < 120.0:
			out.append(folk[id]["name"])
	return out


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if main == null or play.get("world") == null:
		return
	_slow -= delta
	if on():
		if _slow <= 0.0:
			_slow = 0.4
			_arrive()
			_watch()
		_work(delta)
	if _go_home and not play.combat.near_camp(420.0):
		_go_home = false
		if V3Combat.CAMP != V3Combat.HOME and not play.combat.cleared:
			play.combat.pitch(V3Combat.HOME)
	if said_at.has("claim"):
		said_at["claim"] -= delta
		if said_at["claim"] <= 0.0:
			said_at.erase("claim")
			if on() and folk.has(job()["who"]):
				_say(folk[job()["who"]], _line_of(folk[job()["who"]], "claim"))
	for id in folk.keys():
		_person(folk[id], delta)


func _watch() -> void:
	match verb():
		"haul":
			if play.cargo.all_done():
				var p: Dictionary = folk.get(job()["who"], {})
				if not p.is_empty():
					_say(p, _line_of(p, "sign"))
				_finish("good", "", _w(" {who} signed for all of it."))
		"scan":
			if _scanned():
				play.world.find(job()["where"], "scan")
				_finish("good", "", " Scan filed by radio.")
		"clear":
			if job().has("spots") and play.combat.cleared:
				_next_step()
				play.note(_w("{where} is quiet again. {giver} will want to hear it."))


## has any scan reached the place since he took the job: the rover's, his own or the ship's, a beacon's
func _scanned() -> bool:
	var c := _where()
	var w = play.world
	var rv = main.get("rover")
	if rv != null and float(rv.get("_ping_t")) >= 0.0 and rv._ping_kind != "weather" and Vector2(rv.position.x, rv.position.z).distance_to(c) < float(rv._ping_r):
		return true
	var s: Dictionary = w.last_scan
	if s.has("t") and float(s["t"]) >= float(job()["accepted_at"]) and (s["at"] as Vector2).distance_to(c) < maxf(float(s["r"]), 40.0):
		return true                          # (his own reaches 20 m, and the middle of a place can be solid rock)
	return w.scans.any(func(e): return (e["pos"] as Vector2).distance_to(c) < float(e["r"]))


## an escort's own business, done while he stands by
func _work(delta: float) -> void:
	if verb() != "work" or not job().has("spots"):
		return
	var p: Dictionary = folk.get(job()["who"], {})
	if p.is_empty() or not p["st"] in ["with", "work"] or not main.captain.visible:
		return
	var at := _v(job()["spots"][0])
	if p["st"] == "with":
		if _at2(p).distance_to(at) < 30.0:
			p["st"] = "work"
			_work_t = 0.0
			_say(p, _line_of(p, "there"))
	elif _at2(p).distance_to(at) < 1.2:
		if _cap2().distance_to(at) < WORK_R:
			_work_t += delta
			p.erase("alone")
		elif not p.get("alone", false):
			p["alone"] = true
			play.note(_w("{who} looks up. {They}'d rather you stayed close."))
		if _work_t >= WORK_S:
			p["st"] = "with"
			job()["step"] = 1
			_say(p, _line_of(p, "did"))


func _person(p: Dictionary, delta: float) -> void:
	var n: Node3D = p["node"]
	var cs: CaptainSprite = p["cs"]
	var here := _at2(p)
	var foc := _here()
	var off := here.distance_to(foc)
	var hurt: bool = cs.health == &"leg"
	var spd := 0.0
	var kneel := 0
	match p["st"]:
		"aboard":
			_ride(p, delta)
			if main.captain.visible:
				p["st"] = "with"
				_put(p, jobs._spot_by_him())
				n.visible = true
			return
		"home":
			if off > 90.0 and not (on() and job().get("who", "") == p["id"]):
				n.queue_free()
				folk.erase(p["id"])
				return
		"work":
			var at := _v(job()["spots"][0])
			if here.distance_to(at) > 1.0:
				spd = 1.6
				jobs._limp(at, spd, delta, p)
			else:
				kneel = 1
		"with":
			if not main.captain.visible:
				var t: Vector2 = jobs._ride_at()
				if t != Vector2.INF:
					if here.distance_to(t) < V3Jobs.BOARD_R:
						p["st"] = "aboard"
						p.erase("left")
						n.visible = false
						_ride_t = 0.0
						p["rode"] = 0
						play.note("%s is aboard." % p["name"])
						return
					if here.distance_to(t) < LEFT_R:
						spd = 4.0 if hurt else 5.5
						jobs._limp(t, spd, delta, p)
					else:
						_left(p)
			elif off > LEFT_R or play.cave.inside:
				if off > LEFT_R:
					_left(p)
			else:
				p.erase("left")
				var goal := _cap2() - Vector2(main.captain.facing.x, main.captain.facing.y) * 2.4 + Vector2(0.7, 0.5)
				var dl := here.distance_to(goal)
				if dl > 0.7:
					spd = (4.0 if dl > 7.0 else 1.6) if hurt else (5.8 if dl > 8.0 else 3.4 if dl > 3.5 else 1.7)
					if play.on("surface"):
						spd = play.surface.slowed(n.position, spd)
					if dl > LAG_R and float(said_at.get("lag", 0.0)) < Time.get_ticks_msec() / 1000.0:
						said_at["lag"] = Time.get_ticks_msec() / 1000.0 + 20.0
						_say(p, _line_of(p, "lag"))
					jobs._limp(goal, spd, delta, p)
	if off > 260.0:
		return                              # nobody sees them: no work
	if play.on("surface"):
		n.position = play.surface.swept(n.position, spd > 0.05, delta)
	n.position.y = main.ground.height_at(n.position.x, n.position.z)
	if spd == 0.0 and kneel == 0 and off < 7.0 and main.captain.visible:
		cs.facing = (foc - here).normalized()
	cs.drive(delta, spd * (0.8 if hurt else 1.0), 1 if kneel == 1 or p.has("left") or (hurt and p["st"] == "wait") else 0)


func _left(p: Dictionary) -> void:
	if not p.get("left", false):
		p["left"] = true
		play.note(_w("{who} can't keep up. {They} sits down to wait for you."))


func _ride(p: Dictionary, delta: float) -> void:
	if main.get("rover") != null and not main.rover.aboard and main._parked:
		return                              # still on the ground: nothing to look at yet
	_ride_t += delta
	var k := int(p.get("rode", 0))
	if k < 2 and _ride_t > [8.0, 26.0][k]:
		p["rode"] = k + 1
		_say(p, _line_of(p, "ride")[k])


# ------------------------------------------------------------------ the save (the job itself is in V3Jobs.active)
func save_state() -> Dictionary:
	var f := {}
	if on():
		for id in folk:
			if job().get("who", "") == id:
				var q := _at2(folk[id])
				f[id] = [folk[id]["st"], q.x, q.y, _work_t]
	return {"folk": f, "later": later}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	later = Array(d.get("later", []))
	for id in folk.keys():
		folk[id]["node"].queue_free()
	folk = {}
	if on():
		call_deferred("_restore", d.get("folk", {}))


func _restore(f: Dictionary) -> void:
	if not on():
		return
	for id in f:
		if not JobBook.cast(places.planet()).has(id):
			continue
		var st: String = f[id][0]
		var at := Vector2(float(f[id][1]), float(f[id][2]))
		_work_t = float(f[id][3])
		if st == "aboard" and main.captain.visible:
			st = "with"
			at = jobs._spot_by_him()
		_make(id, at, st)
		folk[id]["met"] = true
		(folk[id]["node"] as Node3D).visible = st != "aboard"
	_draw_spots()
	if verb() == "haul" and play.cargo.crates.is_empty():
		play.cargo.start(int(job()["n"]), play.cargo.to)
