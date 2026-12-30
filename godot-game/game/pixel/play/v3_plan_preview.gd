class_name V3PlanPreview
extends RefCounted
## THE PREVIEW of a plan (Grigor 12-24 06:00Z: "make it a preview of what they think is going to happen. We can just kind
## of game it out"). A small fight on paper, played on the plan map (pixel/ui/v3_plan.gd). Nothing in the real game
## moves for it.
##  - It is the crew's best guess: only raiders somebody has seen are in it, so the real fight can still surprise him.
##  - No dice: each shot takes its average off, so the same plan always plays the same and a change shows what it did.
##  - It uses the real fight's numbers (V3Combat: range, chances, health) and its real cover and sight lines.
##  - Sneaking works by V3PlanSight: they crouch where they could be seen, the sentry walks his round meanwhile.
##  - It stops after each phase and waits for next(), like the real thing.
##  - The medic stays back unless he drew a way (Grigor 12-24 06:03Z).

const RUN := 4.6                     # m/s (V3Crew.RUN)
const SNEAK := 2.1
const NOTICE := 0.9                  # s in view till a raider is sure
const SENTRY := 1.5                  # m/s on his round, and s he stands at each post
const SENTRY_WAIT := 6.5
const RAIDER_RUN := 4.0
const PIN_REACH := 1.15              # x range: firing into their cover from further off
# shooting goes in bursts as in the live fight (v3_fight_moves.gd): rounds, s between them, s between two bursts
const ROUNDS := {"pin": 4, "": 2}
const IDLE := 2.5                    # s a rusher has nobody to shoot at before going on
const GAP := 0.34
const REST := {"pin": 1.6, "": 2.3}
const SHIFT := 6.5                   # s till a raider changes place
const DUCK := 1.2                    # s a raider with rounds coming in waits longer
const BEHIND := 0.45                 # x chance to hit a raider in cover, a crew member in cover or on the run
const CREW_BEHIND := 0.55
const ANGLE := 9.0
const ASIDE := 1.4                   # x chance from the side of his cover
const STEP := 0.05
const LOOKS := 0.3                   # s between looks who sees whom
const TOO_LONG := 70.0               # s after the last signal: it won't be settled like this

var run: V3PlanRun
var cb
var crew := {}                       # name -> {pos, face, hp (0..1), legs, act, tgt, cd, moved}
var foes := {}                       # id -> {pos, face, hp, state, cd, supp, cover, name}
var shots: Array = []                # [{a, b, t, hostile, hit}]
var phase := 0
var last := 0
var caught := {}                     # {id, who, pos}: who gave the plan away, and where
var over := 0                        # 1 = they give up, -1 = the squad is down
var ended := false
var _t := 0.0
var _left := 0.0
var _since := 0.0
var _rest := 0.0
var _look := 0.0
var _sees := {}                      # "name|id" -> a clear line between them
var _reach := 12.0


func _init(r: V3PlanRun) -> void:
	run = r
	cb = r.combat()
	_reach = cb.fire_range()
	last = r.used() - 1
	var steps := r.steps()
	for n in r.people():
		crew[n] = {"pos": r.from(n, 0), "face": Vector2(0, -1), "hp": 1.0 - float(cb.crew_hits.get(n, 0)) / cb.CREW_HP,
			"legs": steps.get(n, []), "act": "cover", "tgt": "", "cd": 0.3 + 0.17 * crew.size(), "moved": false, "low": false, "left": 0, "idle": 0.0}
	for id in r.foes():
		var f: Dictionary = r.spotted[id]
		foes[id] = {"pos": f["pos"], "face": f["face"], "hp": float(f["hp"]) / cb.RAIDER_HP, "state": f["state"], "cd": 0.8 + 0.3 * foes.size(),
			"supp": 0.0, "cover": null, "name": f["name"], "eye": 0.0, "round": f["round"], "beat": f["beat"], "wait": SENTRY_WAIT, "left": 0, "ducked": false,
			"go": null, "next": INF, "turn": 1.0}


func next_phase() -> int:
	return phase + 2 if phase < last and over == 0 else 0


func next() -> void:
	if next_phase() > 0:
		phase += 1
		_since = 0.0


func up(n: String) -> bool:
	return float(crew[n]["hp"]) > 0.001


func on_way(n: String) -> bool:
	var l: Array = crew[n]["legs"]
	return not l.is_empty() and int(l[0]["k"]) <= phase


func phase_done() -> bool:
	return not crew.keys().any(func(n): return up(n) and on_way(n))


func standing() -> Array:
	return foes.keys().filter(func(id): return foes[id]["state"] != "yield")


func hot() -> bool:
	return foes.values().any(func(f): return f["state"] == "alert")


## how it went, in a few words
func verdict() -> String:
	var down := crew.keys().filter(func(n): return not up(n)).size()
	var hurt := crew.keys().filter(func(n): return up(n) and float(crew[n]["hp"]) < 0.65).size()
	var left := standing().size()
	var t := "CAMP TAKEN" if left == 0 else ("%d LEFT" % left if down + hurt > 0 else "%d RAIDER%s LEFT" % [left, "S" if left > 1 else ""])
	if down > 0:
		return t + " · %d DOWN" % down
	return t + " · %d HURT" % hurt if hurt > 0 else t


func step(delta: float) -> void:
	for s in shots:
		s["t"] += delta
	shots = shots.filter(func(s): return s["t"] < 0.4)
	if ended:
		return
	_left += delta
	while _left >= STEP and not ended:       # always the same steps, whatever the phone's frame rate
		_left -= STEP
		_step(STEP)


func _step(d: float) -> void:
	_t += d
	_since += d
	_look -= d
	if _look <= 0.0:
		_look = LOOKS
		_who_sees()
	for n in crew:
		if up(n):
			_member(n, crew[n], d)
	for id in foes:
		_raider(id, foes[id], d)
	var left := standing()
	if (foes.size() - left.size()) * 2 > foes.size():      # more than half are out: the rest give up
		for f in foes.values():
			f["state"] = "yield"
		over = 1
	elif not crew.keys().any(func(n): return up(n)):
		over = -1
	_rest = _rest + d if phase == last and phase_done() and not hot() else 0.0
	if over != 0 or _rest > 2.0 or phase == last and _since > TOO_LONG:
		ended = true


func _who_sees() -> void:
	_sees = {}
	for n in crew:
		for id in foes:
			var a: Vector2 = crew[n]["pos"]
			var b: Vector2 = foes[id]["pos"]
			_sees[n + "|" + id] = a.distance_to(b) < V3PlanRun.SEE and not cb.blocked(run._v3(a) + Vector3(0, 1.4, 0), run._v3(b), 1.8)


func _go(u: Dictionary, to: Vector2, v: float) -> bool:
	var d: Vector2 = to - u["pos"]
	if d.length() > 0.05:
		u["face"] = d.normalized()
	if d.length() <= v:
		u["pos"] = to
		return true
	u["pos"] += d.normalized() * v
	return false


func _covered(p: Vector2, shooter: Vector2) -> bool:
	for c in cb._cov(p, 3.0):
		var cp: Vector2 = c["pos"]
		if p.distance_to(cp) < float(c["r"]) + 1.5 and (cp - p).dot(shooter - p) > 0.0:
			return true
	return false


func _member(n: String, u: Dictionary, d: float) -> void:
	u["cd"] -= d
	var walking := on_way(n)
	u["low"] = run.sight.seen(foes, u["pos"], false)
	if walking:
		u["moved"] = true
		var leg: Dictionary = u["legs"][0]
		u["act"] = leg["act"]
		u["tgt"] = leg["tgt"]
		if _go(u, leg["pts"][leg["i"]], (SNEAK if u["low"] and u["act"] != "rush" else RUN) * d):
			leg["i"] += 1
			if leg["i"] >= (leg["pts"] as Array).size():
				(u["legs"] as Array).pop_front()
	if n == V3PlanRun.MEDIC and not u["moved"]:
		return                                   # stays back
	# who to fire at: the one he picked, else the nearest in a clear line
	var best := ""
	var bd := INF
	for id in standing():
		if _sees.get(n + "|" + id, false):
			var q: float = (u["pos"] as Vector2).distance_to(foes[id]["pos"])
			if id == u["tgt"]:
				q = 0.0
			if q < bd:
				bd = q
				best = id
	# everyone holds the spot they were sent to. RUSH in the last phase is there to end it: with nobody to shoot at from
	# there for a while, on toward the nearest one (v3_plan_run.presses_on)
	var idle: bool = best == "" or bd > _reach
	u["idle"] = float(u["idle"]) + d if idle and not walking else 0.0
	if u["act"] == "rush" and phase == last and hot() and float(u["idle"]) > IDLE:
		var near := best
		if near == "":
			for id in standing():
				if near == "" or (foes[id]["pos"] as Vector2).distance_to(u["pos"]) < (foes[near]["pos"] as Vector2).distance_to(u["pos"]):
					near = id
		if near != "":
			_go(u, foes[near]["pos"], RUN * d)
	if best == "":
		return
	var f: Dictionary = foes[best]
	var far: float = (u["pos"] as Vector2).distance_to(f["pos"])
	var pin: bool = u["act"] == "pin"
	if u["cd"] > 0.0 or u["act"] == "watch" or far > _reach * (PIN_REACH if pin else 1.0):
		return
	if not hot() and (walking or not (u["act"] in ["pin", "rush"])):
		return                                   # nobody gives the trap away on the way in
	var rl = run.play.get("roles")
	var p: float = cb.HIT_RAIDER * (rl.aim_k(n) if rl != null else 1.0) * (0.5 if walking else 1.0) * (0.5 if pin else 1.0)
	# whoever rushed picks a corner with an angle on him (v3_fight_moves.plan_goal)
	p *= BEHIND if _covered(f["pos"], u["pos"]) and not (u["act"] == "rush" and far < ANGLE) else (ASIDE if f["cover"] != null else 1.0)
	f["supp"] = maxf(f["supp"], 3.0 if pin else 0.9)
	_burst(u, "pin" if pin else "", rl.fire_k(n) if rl != null else 1.0)
	_fire(u, f, p / cb.RAIDER_HP, false)
	if f["hp"] <= 0.001:
		f["state"] = "yield"
	for o in foes.values():
		_alarm(o)


func _alarm(f: Dictionary) -> void:
	if not (f["state"] in ["calm", "warn"]):
		return
	f["state"] = "alert"
	f["cd"] = 1.0
	var near := Vector2.INF
	for n in crew:
		if up(n) and (f["pos"] as Vector2).distance_to(crew[n]["pos"]) < (f["pos"] as Vector2).distance_to(near):
			near = crew[n]["pos"]
	var sp = cb._cover_spot(f["pos"], near)
	if sp != null and not foes.values().any(func(o): return o["cover"] != null and (o["cover"] as Vector2).distance_to(sp) < 1.5):
		f["cover"] = sp
		f["go"] = sp
	f["next"] = _t + SHIFT * (0.7 + 0.3 * foes.values().find(f))


## they don't sit still under fire: every few seconds one of them changes place, as in the live fight (v3_fight_moves.raider),
## to one side and then the other so that the same plan always plays the same
func _shift(f: Dictionary) -> void:
	f["next"] = _t + SHIFT
	f["turn"] = -f["turn"]
	var near := Vector2.INF
	var taken := []
	for n in crew:
		if up(n):
			taken.append(crew[n]["pos"])
			if (f["pos"] as Vector2).distance_to(crew[n]["pos"]) < (f["pos"] as Vector2).distance_to(near):
				near = crew[n]["pos"]
	if near == Vector2.INF:
		return
	for o in foes.values():
		if not is_same(o, f):
			taken.append(o["go"] if o["go"] != null else o["pos"])
	var want := near + ((f["pos"] as Vector2) - near).normalized().rotated(0.62 * f["turn"]) * clampf(_reach * 0.78, 6.5, 12.5)
	var s: Dictionary = cb.moves.spot(f["pos"], near, 1, want, taken, [cb.CAMP, 42.0], f["pos"])
	f["go"] = s["at"]
	f["cover"] = s["at"] if s["hard"] else null


## at his post or on his round till he is sure of somebody
func _calm(id: String, f: Dictionary, d: float) -> void:
	if not f["round"].is_empty():
		var to := run._post(f["beat"])
		if (f["pos"] as Vector2).distance_to(to) > 0.05:
			_go(f, to, SENTRY * d)
		else:
			f["wait"] -= d
			if f["wait"] <= 0.0:
				f["wait"] = SENTRY_WAIT
				f["beat"] += 1
	var who := ""
	for n in crew:
		var u: Dictionary = crew[n]
		if up(n) and run.sight.sees(id, f["pos"], f["face"], u["pos"], u["act"] != "rush" or not u["moved"]):
			who = n
			break
	f["eye"] = clampf(float(f["eye"]) + (d / NOTICE if who != "" else -d * 0.4), 0.0, 1.0)
	if f["eye"] >= 1.0:
		caught = {"id": id, "who": who, "pos": crew[who]["pos"]}
		for o in foes.values():
			_alarm(o)


func _raider(id: String, f: Dictionary, d: float) -> void:
	f["supp"] = maxf(0.0, float(f["supp"]) - d)
	if f["state"] == "yield":
		return
	if f["state"] != "alert":
		_calm(id, f, d)
		return
	if _t > float(f["next"]) and not foes.values().any(func(o): return o != f and o["go"] != null):
		_shift(f)
	if f["go"] != null:
		if not _go(f, f["go"], RAIDER_RUN * d):
			return
		f["go"] = null
	f["cd"] -= d
	if f["cd"] > 0.0:
		return
	var best := ""
	var bd := _reach
	for n in crew:
		var q: float = (crew[n]["pos"] as Vector2).distance_to(f["pos"])
		if up(n) and q < bd and _sees.get(n + "|" + id, false):
			bd = q
			best = n
	if best == "":
		return
	var rl = run.play.get("roles")
	var u: Dictionary = crew[best]
	if int(f["left"]) == 0 and f["supp"] > 0.0 and not f["ducked"]:
		f["ducked"] = true
		f["cd"] = DUCK
		return
	f["ducked"] = false
	var p: float = cb.HIT_CREW_BY * (rl.hit_k(best) if rl != null else 1.0)
	if on_way(best) or _covered(u["pos"], f["pos"]):
		p *= CREW_BEHIND
	_burst(f, "", cb.COSTS * 2.0 / REST[""])
	_fire(f, u, p / cb.CREW_HP, true)


## one round is off: the next one of this burst, or a rest
func _burst(u: Dictionary, kind: String, slow: float) -> void:
	if int(u["left"]) == 0:
		u["left"] = ROUNDS[kind]
	u["left"] -= 1
	u["cd"] = GAP if u["left"] > 0 else REST[kind] * slow


func _fire(a: Dictionary, b: Dictionary, dmg: float, hostile: bool) -> void:
	var hp: float = b["hp"]
	b["hp"] = maxf(0.0, hp - dmg)
	var hit := ceili(hp * 4.0 - 0.001) != ceili(b["hp"] * 4.0 - 0.001)
	var miss := Vector2.ZERO if hit else Vector2(sin(_t * 37.0), cos(_t * 53.0)) * 0.9
	a["face"] = ((b["pos"] as Vector2) - a["pos"]).normalized()
	shots.append({"a": a["pos"], "b": b["pos"] + miss, "t": 0.0, "hostile": hostile, "hit": hit})
