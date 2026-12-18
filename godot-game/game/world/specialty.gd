class_name Specialty
extends Node
## Specialist jobs: ONE order flow for everything a crew member is trained for (Grigor 2026-12-18: "make sure the logic of
## the healing order will be the same as making others do their specialization later"). A job is a table entry:
##   roles   who can do it (Person.role)         reach  how close they work (m)        time  seconds per work step
##   ok(t)   is this a valid target?             pos(t) where the target stands        work(p, t) one step of the effect -> true when finished
## Order = tap a squad member, then tap the target: Specialty.order(person, target) picks the first job that person's
## role can do on that target (or says it is not their job). They walk up, work, and go back to what they were doing.
## Idle specialists look for their own kind of work (auto = true on the job). Heal is the first job; repair / scan / fix
## plug in by adding a table entry (see JOBS) and nothing else in the order flow.
## Also here: down people bleed out (DOWN_LIMIT s) unless healed; healing a down person gets them up (hp 0.3).

const DOWN_LIMIT := 120.0
const STEP_HP := 0.25               # one heal step
var main: Node3D
var active := {}                    # Person -> {job, target, t, prev}
var JOBS := {}
var _auto_t := 0.0


func _init() -> void:
	JOBS["heal"] = {
		"label": "Heal", "roles": ["Medic"], "reach": 1.6, "time": 4.0, "auto": true, "verb": "healing",
		"ok": func(t): return _hurt(t),
		"work": func(p, t): return _heal_step(p, t),
	}
	# later, same shape: JOBS["repair"] = {roles: ["Engineer", "Driver-mechanic"], ok: a damaged thing, work: ...}


func _is_cap(t) -> bool:
	return t == main.captain


func _hurt(t) -> bool:
	if _is_cap(t):
		return main.vitals.wound > 0.02
	if t is Person:
		return t.hp < 1.0 and not t.get_meta("dead", false) and t.kind == "crew"
	return false


func _pos(t) -> Vector3:
	return main.captain.global_position if _is_cap(t) else (t as Person).world_pos()


func _name(t) -> String:
	return "you" if _is_cap(t) else (t as Person).first


func _heal_step(p: Person, t) -> bool:
	if _is_cap(t):
		main.vitals.wound = maxf(0.0, main.vitals.wound - STEP_HP * 0.8)
		return main.vitals.wound <= 0.02
	var q: Person = t
	if q.hp <= 0.0:
		q.hp = 0.3                                    # got them up
		q.act = ""
		q.set_meta("down_t", 0.0)
		if q.body:
			q.body.rotation.x = 0.0
			q.body.position.y -= 0.15
		main.people.say(q, "Thanks. I'm up.")
		main.hud.refresh_squad()
	else:
		q.hp = minf(1.0, q.hp + STEP_HP)
	return q.hp >= 1.0


func jobs_for(p: Person) -> Array:
	var out := []
	for id in JOBS:
		if p.role in JOBS[id]["roles"]:
			out.append(id)
	return out


## the job this person could do on this target, or ""
func job_for(p: Person, target) -> String:
	if p.hp <= 0.0 or p.mode != "world":
		return ""
	for id in jobs_for(p):
		if JOBS[id]["ok"].call(target):
			return id
	return ""


## give the order. Returns false (and they say it is not their job) when they cannot do it.
func order(p: Person, target, job := "", auto := false) -> bool:
	if job == "":
		job = job_for(p, target)
	if job == "" or not JOBS.has(job) or not (p.role in JOBS[job]["roles"]):
		main.people.say(p, "That's not my job.")
		return false
	if target == p:
		return false
	var prev: String = p.order
	if active.has(p):
		prev = active[p]["prev"]
	active[p] = {"job": job, "target": target, "t": 0.0, "prev": prev, "walk": 0.0, "auto": auto}
	p.order = "hold"
	p.act = "going to %s" % _name(target)
	main.people.say(p, "On my way to %s." % ("you" if _is_cap(target) else _name(target)))
	return true


## the selected squad orders a job on a target (tap on a person or on the captain): true when somebody took it
func order_selected(target) -> bool:
	var did := false
	for p in main.people.selected():
		if job_for(p, target) != "":
			did = order(p, target) or did
	return did


func cancel(p: Person, say_it := false) -> void:
	if not active.has(p):
		return
	var a: Dictionary = active[p]
	active.erase(p)
	p.crouch = false
	p.order = a["prev"] if a["prev"] != "hold" else "hold"
	if say_it:
		main.people.say(p, "Done.")


func _process(delta: float) -> void:
	_bleed_out(delta)
	var clock: float = main.combat._clock
	for key in active.keys():
		var p: Person = key
		if not is_instance_valid(p) or p.hp <= 0.0:
			active.erase(p)
			continue
		var a: Dictionary = active[p]
		var j: Dictionary = JOBS[a["job"]]
		var t = a["target"]
		if not j["ok"].call(t):
			cancel(p, true)
			continue
		var tp := _pos(t)
		var wp: Vector3 = p.world_pos()
		if a["auto"] and not _safe(p, t):
			cancel(p)                                  # it got dangerous: a self-started job stops, the medic keeps his head down
			continue
		var d := Vector2(tp.x - wp.x, tp.z - wp.z).length()
		if d > j["reach"]:
			a["t"] = 0.0
			a["walk"] -= delta
			p.crouch = false
			if a["walk"] <= 0.0:
				a["walk"] = 0.6
				p.go_to("world", Vector2(tp.x, tp.z) + Vector2(1.0, 0.4), true)
			continue
		p.path.clear()
		p.face(tp)
		p.crouch = true
		p.act = "%s %s" % [j["verb"], _name(t)]
		if clock - p.shot_t < 0.6:
			continue                                   # being shot at stops the work for a moment
		a["t"] += delta
		if a["t"] >= j["time"]:
			a["t"] = 0.0
			if j["work"].call(p, t):
				cancel(p, true)
	_auto(delta)


## idle specialists find work of their own kind (a medic goes to the worst-hurt person within 14 m)
func _auto(delta: float) -> void:
	_auto_t -= delta
	if _auto_t > 0.0:
		return
	_auto_t = 2.0
	for p in main.people.squad:
		if active.has(p) or p.hp <= 0.0 or p.mode != "world" or not p.get_meta("auto_job", true):
			continue
		if p.order == "goto":
			continue
		for id in jobs_for(p):
			if not JOBS[id].get("auto", false):
				continue
			var best = null
			var bw := 99.0
			var cands: Array = main.people.squad.duplicate()
			cands.append(main.captain)
			for c in cands:
				if c == p or not JOBS[id]["ok"].call(c):
					continue
				var d: float = _pos(c).distance_to(p.world_pos())
				var hp: float = (1.0 - main.vitals.wound) if _is_cap(c) else c.hp
				if d < 14.0 and hp < bw:
					bw = hp
					best = c
			if best != null and bw < 0.9 and _safe(p, best):
				order(p, best, id, true)
				break


## safe for a self-started job: the medic was not shot at lately, and no hostile that has noticed anyone can see the
## patient or the medic (a prop in the way counts as cover). An order from the captain skips this check.
func _safe(p: Person, target) -> bool:
	var c: Combat = main.combat
	if c._clock - p.shot_t < 6.0:
		return false
	var reach: float = Combat.RANGE * c.range_k() * 1.3
	for h in c.alive_hostiles():
		if h.state != "alert":
			continue
		for spot in [_pos(target), p.world_pos()]:
			var d: float = h.global_position.distance_to(spot)
			if d < reach and not CoverProps.blocked(h.global_position + Vector3(0, 1.3, 0), spot, 1, main.cover.foliage):
				return false
	return true


func _bleed_out(delta: float) -> void:
	for p in main.people.squad:
		if p.hp > 0.0 or p.get_meta("dead", false):
			continue
		var t: float = float(p.get_meta("down_t", 0.0)) + delta
		p.set_meta("down_t", t)
		if t >= DOWN_LIMIT:
			p.set_meta("dead", true)
			p.act = "dead"
			active.erase(p)
