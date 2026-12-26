class_name V3PlanRun
extends Node
## THE PLAN (Grigor 12-24: "I set up phase 1, and then I tap for phase 2 ... in preview, once it gets to the end of
## phase 1, it waits for my signal for phase 2 ... and then we go execute. It's gonna be the same thing"). This is the
## plan itself, no drawing: who goes which way in which phase, what they do at the end, and which raiders the squad has
## seen. The map that draws it is pixel/ui/v3_plan.gd, its preview pixel/play/v3_plan_preview.gd.
##  - PHASES: everyone starts a phase where the last one left them. Each phase after the first waits for next().
##  - ACTS at the end of a way: cover (return fire), pin (keep their heads down), rush (close in), watch (stay low).
##    Without a way in a phase they keep the job they had.
##  - THE MEDIC stays back (Grigor 12-24 06:03Z: Sefu "can be part of the plan, but only if I said so. Otherwise it
##    stays back"): no way drawn for Sefu = the plan never touches Sefu.
##  - V3Combat asks play.combat.plan (this node, only while a plan runs): goal(n), act(n), target(n), may_fire(n).
##    It does the walking pace, the shooting and the cover; this only says where, what and when.
##  - The live view's phase button (V3Hud): next_phase() (0 = none left), phase_done(), next(), signal changed.
##  - He can still order the squad the usual way (shouts, Command): whoever gets such an order leaves the plan.
## Points are Vector2(x, z) in metres.

signal changed

const ACTS := ["cover", "pin", "rush", "watch"]
const MEDIC := "Sefu"
const PHASES := 4                    # as many as the phone's row holds
const STEP := 1.4                    # m between the points of a way
const APART := 3.2                   # m between people sent together
const SEE := V3Combat.SEE_CREW      # m he and the squad see by day
const SEE_SCOUT := V3Combat.SEE_SCOUT             # Kaia, the scout
const TUCK := 2.2                    # m: a way that ends this near to cover ends behind it
const PIN_AT := 11.0                 # m: where the ready plans put those who keep heads down (inside V3Combat.RANGE)
const NEAR := 1.2                    # m: a point of the way counts as reached

var main: Node3D
var play: Node
# the drawing
var ways := {}                       # name -> [leg or null per phase], leg = {raw, pts, act, tgt} (raw = as drawn)
var phases := 1
var home := {}                       # name -> Vector2 where they stand as the plan starts
# the run
var sight: V3PlanSight               # what the raiders see, and what hides from them
var running := false
var phase := 0
var _count := 0                      # phases in the plan that runs
var _legs := {}                      # name -> [{k, pts, i, act, tgt}] still to walk
var _acts := {}                      # name -> what they do where they stand now
var _tgts := {}                      # name -> raider id he picked for them
var _stuck := false                  # tidy() found no way to the end of the line
var _posts := {}                     # name -> Vector2 the spot they hold now
var _in := {}                        # name -> the hold spot this plan gave them (another one = he ordered them himself)
var _aim := {}                       # name -> Vector3 the point to walk to now
var _low := {}                       # name -> true: a raider would see them upright
var _quiet := 0.0                    # s since the last phase was done and nobody shot
var spotted := {}                    # raider id -> {pos: Vector2, face: Vector2, seen: bool, name, state, hp, round, beat}
var hold_still := false              # the map is open: he plans on the raiders as they were then, till a fight starts
var _undo: Array = []
var _t := 0.0


func setup(m: Node3D) -> void:
	main = m
	play = m.play
	sight = V3PlanSight.new(self)
	name = "PlanRun"


# ------------------------------------------------------------------ who and where
func crew():
	return play.get("crew")


func combat():
	return play.get("combat")


## everyone out on the ground and on their feet
func people() -> Array:
	var out := []
	if crew() == null:
		return out
	for e in crew().squad():
		var nd: Node3D = e.get("node")
		if nd != null and nd.visible and not bool(e.get("in_rover", false)) and not bool(e.get("down", false)):
			out.append(String(e["name"]))
	return out


func at(n: String) -> Vector2:
	var nd: Node3D = crew().node_of(n)
	return Vector2(nd.global_position.x, nd.global_position.z) if nd != null else Vector2.ZERO


func you() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)


## where they stand when phase k starts
func from(n: String, k: int) -> Vector2:
	var l: Array = ways.get(n, [])
	for i in range(mini(k, l.size()) - 1, -1, -1):
		if l[i] != null:
			return (l[i]["pts"] as Array)[-1]
	return home.get(n, at(n))


func leg_of(n: String, k: int) -> Variant:
	var l: Array = ways.get(n, [])
	return l[k] if k < l.size() else null


func drawn(k: int) -> bool:
	return ways.keys().any(func(n): return leg_of(n, k) != null)


## phases with something in them (an empty one at the end doesn't count)
func used() -> int:
	var n := 0
	for k in phases:
		if drawn(k):
			n = k + 1
	return n


## where everyone is now. While he draws they may still walk (following him): the ways move along with their start.
func gather() -> void:
	var moved := false
	for n in people():
		if not home.has(n) or (home[n] as Vector2).distance_to(at(n)) > 1.5:
			home[n] = at(n)
			moved = true
	if moved and not ways.is_empty():
		rebuild()


# ------------------------------------------------------------------ drawing a way
## a drawn line as a walk: points about STEP apart, none inside a rock or wall, a way round where the line crossed one
## can someone stand here? The one answer the map and the walking share (main.walk_open, v3_walk.gd)
func open_at(p: Vector2) -> bool:
	return crew()._open(_v3(p))


func tidy(raw: Array) -> Array:
	var cr = crew()
	if raw.is_empty():
		return []
	var out: Array = [raw[0]]
	var pts: Array = []
	for k in range(1, raw.size()):
		var a: Vector2 = raw[k - 1]
		var b: Vector2 = raw[k]
		var n := maxi(1, ceili(a.distance_to(b) / STEP))
		for j in range(1, n + 1):
			pts.append(a.lerp(b, float(j) / n))
	if pts.is_empty():
		return out
	var e3: Vector3 = cr._open_near(_v3(pts[-1]))
	pts[-1] = Vector2(e3.x, e3.z)
	for k in pts.size():
		var p: Vector2 = pts[k]
		var last: Vector2 = out[-1]
		var fin := k == pts.size() - 1
		if not fin and (p.distance_to(last) < STEP * 0.9 or not cr._open(_v3(p))):
			continue
		if cr._clear_walk(_v3(last), _v3(p)):
			out.append(p)
			continue
		if not fin and p.distance_to(last) < 4.0:
			continue                             # just behind a rock's edge: a later point may be in plain sight
		var way: Array = cr._route(_v3(last), _v3(p))
		for w in way:
			out.append(Vector2(w.x, w.z))
		if way.is_empty() and fin:
			_stuck = true                        # no way there: it ends where they can still get to
	return out


## people sent along one drawn line walk side by side
func _beside(raw: Array, i: int, n: int) -> Array:
	if n < 2:
		return raw
	var off := (i - (n - 1) * 0.5) * APART
	var out := []
	for k in raw.size():
		var d: Vector2 = (raw[mini(raw.size() - 1, k + 2)] - raw[maxi(0, k - 2)]).normalized()
		out.append(raw[k] + Vector2(-d.y, d.x) * off * minf(1.0, k / 3.0))
	return out.slice(3) if out.size() > 5 else out


## a way for these people in phase k (an empty line = a job where they stand). Returns the new legs.
## tuck: a line that ends beside something to crouch behind ends behind it.
func order(names: Array, k: int, line: Array, act_id := "cover", tgt := "", keep_undo := true, tuck := false) -> Array:
	var up := people()
	var who := names.filter(func(n): return n in up)
	if who.is_empty():
		return []
	if keep_undo:
		remember()
	var made := []
	var taken := []
	for i in who.size():
		var n: String = who[i]
		if not ways.has(n):
			ways[n] = []
		while ways[n].size() <= k:
			ways[n].append(null)
		var leg := {"raw": _beside(line, i, who.size()), "pts": [], "act": act_id, "tgt": tgt}
		if tuck and not (leg["raw"] as Array).is_empty() and not foes().is_empty():      # no raiders known: no side is "behind"
			var b = sight.cover_at(leg["raw"][-1], TUCK, taken)
			if b != null:
				taken.append(b)
				leg["raw"][-1] = sight.behind(b)
		ways[n][k] = leg
		made.append(leg)
		_rebuild_one(n)
	changed.emit()
	return made


## every way starts where the one before it ends
func rebuild() -> void:
	for n in ways:
		_rebuild_one(n)


func _rebuild_one(n: String) -> void:
	for k in (ways[n] as Array).size():
		var l = ways[n][k]
		if l == null:
			continue
		var a := from(n, k)
		if l.get("a", Vector2.INF) == a:
			continue                             # nothing before it moved
		l["a"] = a
		_stuck = false
		l["pts"] = tidy([a] + l["raw"]) if not (l["raw"] as Array).is_empty() else [a]
		l["stuck"] = _stuck and not (l["raw"] as Array).is_empty()


## a tap on a raider: they close to 12 m on their own side of them and go for that one
func attack(names: Array, k: int, id: String) -> void:
	if not spotted.has(id):
		return
	remember()
	var foe: Vector2 = spotted[id]["pos"]
	for i in names.size():
		var d: Vector2 = from(names[i], k) - foe
		var side := (i - (names.size() - 1) * 0.5) * 0.3
		order([names[i]], k, [foe + d.normalized().rotated(side) * minf(12.0, d.length())], "rush", id, false)


func set_act(made: Array, act_id: String) -> void:
	for l in made:
		l["act"] = act_id
	changed.emit()


# ------------------------------------------------------------------ changing it (Grigor 12-24 06:17Z: "an easy way to
# edit and delete things or to reset ... or to remove a phase entirely"). UNDO brings any of it back.
## one person's way in this phase, gone
func erase(n: String, k: int) -> void:
	if leg_of(n, k) == null:
		return
	remember()
	ways[n][k] = null
	_trim()


## a whole phase, gone: the later ones move up and start from the new ends
func drop_phase(k: int) -> void:
	remember()
	for n in ways:
		if k < (ways[n] as Array).size():
			(ways[n] as Array).remove_at(k)
	phases = maxi(1, phases - 1)
	_trim()


func start_over() -> void:
	remember()
	ways = {}
	phases = 1
	changed.emit()


func _trim() -> void:
	for n in ways.keys():
		if (ways[n] as Array).all(func(l): return l == null):
			ways.erase(n)
	rebuild()
	changed.emit()


## pull a way to another shape: `was` = its points as the finger took hold, g = which of them it holds, by = metres it
## went. The end stays unless the end itself is held; the start is wherever they stand.
func bend(n: String, k: int, was: Array, g: int, by: Vector2) -> void:
	var leg = leg_of(n, k)
	if leg == null:
		return
	var last := was.size() - 1
	var raw := []
	for i in range(1, was.size()):
		var w := smoothstep(0.0, 1.0, float(i) / g) if i <= g else smoothstep(0.0, 1.0, float(last - i) / (last - g))
		raw.append(was[i] + by * w)
	leg["raw"] = raw
	leg.erase("a")
	rebuild()
	changed.emit()


func add_phase() -> bool:
	if phases >= PHASES or not drawn(phases - 1):
		return false
	remember()
	phases += 1
	changed.emit()
	return true


func remember() -> void:
	_undo.append([ways.duplicate(true), phases])
	if _undo.size() > 20:
		_undo.pop_front()


func can_undo() -> bool:
	return not _undo.is_empty()


func undo() -> void:
	if can_undo():
		var u: Array = _undo.pop_back()
		ways = u[0]
		phases = u[1]
		rebuild()
		changed.emit()


## a clean sheet
func wipe() -> void:
	ways = {}
	phases = 1
	home = {}
	_undo.clear()
	changed.emit()


## the first phase with shooting in it: till then the raiders know nothing and look where they look
func quiet_to() -> int:
	for k in phases:
		for n in ways:
			var l = leg_of(n, k)
			if l != null and l["act"] in ["pin", "rush"]:
				return k
	return PHASES


# ------------------------------------------------------------------ running it
## the steps of the whole plan, for the run and the preview: name -> [{k, pts, i, act, tgt}]
func steps() -> Dictionary:
	var out := {}
	for n in ways:
		var l := []
		for k in (ways[n] as Array).size():
			var g = ways[n][k]
			if g != null:
				l.append({"k": k, "pts": (g["pts"] as Array).duplicate(), "i": 0, "act": g["act"], "tgt": g["tgt"]})
		if not l.is_empty():
			out[n] = l
	return out


## EXECUTE: phase 1 starts now, in the live game
func execute() -> bool:
	if used() == 0:
		return false
	if running:
		_drop()
	gather()
	var up := people()
	_legs = steps()
	for n in _legs.keys():
		if not (n in up):
			_legs.erase(n)
	if _legs.is_empty():
		return false
	running = true
	phase = 0
	_count = used()
	_acts = {}
	_tgts = {}
	_posts = {}
	_quiet = 0.0
	for n in up:
		if n == MEDIC and not _legs.has(n):
			continue                             # stays back
		if not _legs.has(n):
			_legs[n] = []
		_acts[n] = "cover"
		_posts[n] = at(n)
		_enlist(n)
	combat().set("plan", self)
	wipe()                                       # the map is a clean sheet for the next plan
	_say_one("Moving.")
	changed.emit()
	return true


## theirs is the plan's now: V3Crew holds them where they stand, the plan moves them
func _enlist(n: String) -> void:
	var cr = crew()
	var q: bool = cr.quiet
	cr.quiet = true
	cr.order(n, "hold")
	cr.quiet = q
	_in[n] = cr._hold_at.get(n, Vector3.ZERO)
	_aim.erase(n)


## the number of the phase his signal starts next (2, 3, 4), 0 = none left
func next_phase() -> int:
	return phase + 2 if running and phase + 1 < _count else 0


## everyone is where this phase sent them
func phase_done() -> bool:
	return running and not moving()


## his signal. Pressed early, whoever is still on their way finishes that first.
func next() -> void:
	if next_phase() == 0:
		return
	phase += 1
	_quiet = 0.0
	_say_one("Go, go!")
	changed.emit()


func moving() -> bool:
	return running and _legs.keys().any(func(n): return _on_way(n))


func _on_way(n: String) -> bool:
	var l: Array = _legs.get(n, [])
	return not l.is_empty() and int(l[0]["k"]) <= phase


func fighting() -> bool:
	var cb = combat()
	return cb != null and cb.alive().any(func(r): return r["state"] == "alert")


## the plan is over: with the camp taken they come back to him, else they hold where he sent them
func finish() -> void:
	if not running:
		return
	var cb = combat()
	var won: bool = cb != null and cb.fought and cb.alive().is_empty()
	var cr = crew()
	var q: bool = cr.quiet
	cr.quiet = true
	for n in _in:
		if n in people():
			cr.order(n, "follow" if won else "hold")
	cr.quiet = q
	_drop()
	changed.emit()


func _drop() -> void:
	running = false
	if combat() != null and combat().get("plan") == self:
		combat().plan = null
	_legs = {}
	_acts = {}
	_tgts = {}
	_posts = {}
	_in = {}
	_aim = {}
	phase = 0


func _say_one(t: String) -> void:
	for n in _legs:
		if _on_way(n):
			crew()._say(n, t)
			return


# ------------------------------------------------------------------ what V3Combat asks, every frame, while it runs
func goal(n: String) -> Variant:
	return _aim.get(n) if running else null


## the spot this phase gave them: they stay on it till his next signal (Grigor 12-25: "holding their spot at the
## assigned spot for the phase and wait there for next phase")
func post(n: String) -> Variant:
	return _posts.get(n) if running else null


## RUSH in the last phase is there to end it: with nobody left to shoot at from their spot, they go on after them
func presses_on(n: String) -> bool:
	return act(n) == "rush" and next_phase() == 0 and fighting()


func act(n: String) -> String:
	if not running or not _in.has(n):
		return ""
	return String(_legs[n][0]["act"]) if _on_way(n) else String(_acts.get(n, ""))


func target(n: String) -> String:
	if not running or not _in.has(n):
		return ""
	return String(_legs[n][0]["tgt"]) if _on_way(n) else String(_tgts.get(n, ""))


## how they go: crouched where a calm raider would see an upright man, else at a jog. RUSH never crouches.
func pace(n: String) -> String:
	if fighting() or act(n) == "rush":
		return "run"
	return "sneak" if _low.get(n, false) else "walk"


## nobody gives the trap away on the way in: the first shots come from whoever is in place to pin or rush
func may_fire(n: String) -> bool:
	return fighting() or not _on_way(n) and act(n) in ["pin", "rush"]


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if play == null or crew() == null:
		return
	delta /= maxf(Engine.time_scale, 0.01)
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		_look()
		if running:
			_check()
			for n in _in:
				_low[n] = sight.seen(spotted, at(n), false)
	if not running:
		return
	for n in _legs.keys():
		_walk(n)
	_quiet = _quiet + delta if next_phase() == 0 and phase_done() and not fighting() else 0.0
	if _quiet > 5.0:
		finish()


func _walk(n: String) -> void:
	if not _on_way(n):
		_aim.erase(n)
		return
	var l: Array = _legs[n]
	var leg: Dictionary = l[0]
	var pts: Array = leg["pts"]
	var p := at(n)
	var i: int = leg["i"]
	for k in range(mini(i + 4, pts.size() - 1), i - 1, -1):
		if p.distance_to(pts[k]) < NEAR:
			i = k + 1
			break
	if i >= pts.size():
		l.pop_front()
		_acts[n] = leg["act"]
		_tgts[n] = leg["tgt"]
		_posts[n] = pts[-1]
		_enlist(n)                               # holds here from now on
		changed.emit()
		return
	if i != int(leg["i"]) or not _aim.has(n):
		leg["i"] = i
		# look a few metres ahead so they run the way instead of stepping from point to point
		var j := i
		while j + 1 < pts.size() and p.distance_to(pts[j + 1]) < 5.0 and crew()._clear_walk(_v3(p), _v3(pts[j + 1])):
			j += 1
		_aim[n] = _v3(pts[j])


## whoever went down, or got an order from him outside the plan, leaves it
func _check() -> void:
	var cr = crew()
	var up := people()
	for n in _in.keys():
		var own: bool = String(cr.orders.get(n, "")) != "hold" or (cr._hold_at.get(n, Vector3.ZERO) as Vector3) != (_in[n] as Vector3)
		if own or not (n in up):
			for d in [_in, _legs, _acts, _tgts, _aim, _posts]:
				d.erase(n)
			changed.emit()
	if _in.is_empty():
		_drop()
		changed.emit()


# ------------------------------------------------------------------ what the squad has seen
## everyone's eyes: [{who, pos, reach}] (him first)
## `where`: name -> Vector2 instead of where they stand (the map shows them further on in the plan)
func eyes(where := {}) -> Array:
	var k: float = combat().range_k() if combat() != null else 1.0
	var out := [{"who": "", "pos": you(), "reach": SEE * k}]
	for n in people():
		out.append({"who": n, "pos": where.get(n, at(n)), "reach": (SEE_SCOUT if n == "Kaia" else SEE) * k})
	return out


func _look() -> void:
	var cb = combat()
	if cb == null or hold_still and not fighting():
		return
	var es := eyes()
	var live := {}
	for h in cb.hostiles():
		var id: String = h["id"]
		var nd: Node3D = h["node"]
		if nd == null or not nd.visible:
			continue
		live[id] = true
		var p := Vector2(nd.position.x, nd.position.z)
		var seen := false
		for e in es:
			var ep: Vector2 = e["pos"]
			if ep.distance_to(p) < float(e["reach"]) and not cb.blocked(_v3(ep) + Vector3(0, 1.6, 0), nd.position, 1.8):
				seen = true
				break
		if seen:
			for r in cb.raiders:
				if r["id"] == id:
					spotted[id] = {"pos": p, "face": r["cs"].facing, "seen": true, "name": h["name"], "state": h["state"], "hp": h["hp"],
						"round": _round(int(r["beat_i"])) if r["job"] == "beat" else [], "beat": int(r["beat_i"])}
		elif spotted.has(id):
			spotted[id]["seen"] = false
	for id in spotted.keys():
		if not live.has(id):
			spotted.erase(id)


## the sentry's round (V3Combat._post) in short steps, with the way he looks at each, from post i on
func _round(i: int) -> Array:
	var out := []
	for k in 5:
		var a := _post(i + k)
		var b := _post(i + k + 1)
		var face := (b - a).normalized()
		for j in 4:
			out.append({"pos": a.lerp(b, j / 4.0), "face": face})
		out.append({"pos": b, "face": face})              # where he stands a while, still looking the way he came
	return out


func _post(i: int) -> Vector2:
	return combat().CAMP + Vector2.from_angle(i * TAU / 5.0 + 0.3) * 15.0


## the raiders to plan against (seen now or earlier, still up)
func foes() -> Array:
	return spotted.keys().filter(func(id): return spotted[id]["state"] in ["calm", "warn", "alert"])


# ------------------------------------------------------------------ ready plans (Grigor: "each pitches a plan from their skill")
## who has an idea now: [{who, id, label, line}]
func ideas() -> Array:
	var up := people()
	if foes().is_empty() or up.size() < 3:
		return []
	var out := []
	if "Kaia" in up:
		out.append({"who": "Kaia", "id": "round", "label": "GO ROUND", "line": "We come in from the side."})
	if "Rook" in up:
		out.append({"who": "Rook", "id": "push", "label": "PUSH IN", "line": "Heads down, then straight in."})
	return out


func pitch(id: String) -> void:
	var fs := foes()
	var up := people()
	if fs.is_empty() or up.size() < 3:
		return
	remember()
	ways = {}
	phases = 2
	var c := Vector2.ZERO
	for f in fs:
		c += spotted[f]["pos"] / fs.size()
	var mid := Vector2.ZERO
	for n in up:
		mid += from(n, 0) / up.size()
	var back := (mid - c).normalized()               # from them toward the squad
	var far := maxf(mid.distance_to(c), 24.0)
	var movers := ["Rook", "Kaia", "Odile", "Mira"].filter(func(n): return n in up)      # the medic stays back
	match id:
		"round":
			var side := 1.0
			if up.has("Kaia"):
				# the scout takes the side she is nearer to, Rook the opposite one, the others stay in front
				movers.erase("Kaia")
				side = -1.0 if back.angle_to(from("Kaia", 0) - c) > 0.0 else 1.0
				_go_to("Kaia", 0, [_arc(c, back, -side * 0.55, far * 0.9), _arc(c, back, -side * 1.3, 31.0)], c, true, "watch")
				_go_to("Kaia", 1, [_arc(c, back, -side * 1.3, PIN_AT)], c, true, "pin")
			for i in movers.size():
				var n: String = movers[i]
				if i == 0:
					_go_to(n, 0, [_arc(c, back, side * 0.6, far * 0.95), _arc(c, back, side * 1.15, 31.0), _arc(c, back, side * 1.5, 27.0)], c, true, "cover")
					_go_to(n, 1, [_arc(c, back, side * 1.6, 8.0)], c, true, "rush")
				else:
					var a := side * (0.45 - 0.9 * (i - 1))
					_go_to(n, 0, [_arc(c, back, a, 27.0)], c, true, "cover")
					_go_to(n, 1, [_arc(c, back, a, PIN_AT)], c, true, "pin")
		"push":
			for i in movers.size():
				var n: String = movers[i]
				var pins := i == 0 or i == 3
				var a := (0.6 if i == 0 else -0.6) if pins else (i - 1.5) * 0.4
				_go_to(n, 0, [_arc(c, back, a, 27.0)], c, true, "cover")
				_go_to(n, 1, [_arc(c, back, a, PIN_AT if pins else 8.0)], c, true, "pin" if pins else "rush")
	changed.emit()


func _arc(c: Vector2, back: Vector2, a: float, r: float) -> Vector2:
	return c + back.rotated(a) * r


## a way through these points; hide: it ends out of the raiders' sight, best behind something
func _go_to(n: String, k: int, pts: Array, foe: Vector2, hide: bool, act_id: String) -> void:
	if hide and k == 0:
		var round_ := []
		for f in foes():
			round_ += spotted[f]["round"]
		pts[-1] = sight.hide_near(pts[-1], (pts[-1] - foe).normalized(), round_, ways.keys().filter(func(q): return q != n).map(func(q): return from(q, k + 1)))
	elif hide:
		var sp = combat()._cover_spot(pts[-1], foe)
		if sp != null and (sp as Vector2).distance_to(pts[-1]) < 6.0 and (sp as Vector2).distance_to(foe) < 17.0 and not ways.keys().any(func(q): return q != n and from(q, k + 1).distance_to(sp) < 2.0):
			pts[-1] = sp
	order([n], k, _curve([from(n, k)] + pts), act_id, "", false)


## corners rounded off, so a pitched way looks drawn by hand
func _curve(pts: Array) -> Array:
	var out := pts
	for _k in 3:
		var q := [out[0]]
		for i in range(out.size() - 1):
			q.append((out[i] as Vector2).lerp(out[i + 1], 0.25))
			q.append((out[i] as Vector2).lerp(out[i + 1], 0.75))
		q.append(out[-1])
		out = q
	return out.slice(1)
