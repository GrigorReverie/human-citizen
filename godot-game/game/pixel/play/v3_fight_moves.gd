extends RefCounted
## How people move and shoot in a fight, on both sides (Grigor 2026-12-24: "my squad mates, it was hard to tell whether
## they were engaging somebody or not. Also, they didn't try to move, flank, or do anything, they just stood still").
## V3Combat owns the rules (sight, range, hits, orders); this decides who runs where, who covers them and who shoots now.
##
## THE SQUAD works in two pairs (the military two first). One pair RUNS to its next spot while the other SHOOTS, then
## they swap: the first pair works its way round the side, the second shifts from cover to cover in front, beside the
## captain. Sefu (medic) ALWAYS stays back (Grigor 12-24: "it stays back and does not go into combat to save anybody or
## kill anybody unless I tell them so"): low, in cover behind the captain, further back when the Scour come close, shooting
## only in self-defence. A squad-wide order doesn't change that; an order to Sefu alone, or a place in the plan, does. A spot is behind low cover or at
## the corner of high cover, with a clear line to the enemy, at least SPACE from everyone else and never in the captain's
## own line of fire. In cover they are down on a knee and rise for each burst, so it shows who is shooting.
## Orders: ON ME (default) as above; ATTACK both pairs bound closer; FLANK one pair to each side; SUPPRESS nobody runs,
## everyone keeps firing. HOLD / a place he sent them to: they stay there, in the nearest cover within a few steps.
## THE SCOUR do the same one at a time: shift every few seconds, push up when nobody shoots at them, fall back when hit,
## look for new cover when someone gets round their side.

const SPACE := 3.0               ## m between two people's spots
const LEASH := 15.0              ## m from the captain (nobody fights a fight of their own)
const RUN_S := 7.0               ## a bound that takes longer than this counts as done
const FIRE_S := Vector2(2.2, 3.6)  ## s both pairs shoot between two bounds
const BURST_GAP := 0.34          ## s between the shots of a burst
const TALK_GAP := 3.6            ## s between two call-outs of the whole squad
const NUM := ["None", "One", "Two", "Three", "Four"]
const TALK := {
	"contact": ["%s by the %s!", "Contact! %s by the %s!", "%s of them, by the %s!"],
	"flank_l": ["Going round the left. Cover me!", "Moving left!"],
	"flank_r": ["Going round the right. Cover me!", "Moving right!"],
	"move": ["Moving!", "Shifting. Keep them busy!", "New cover, go!"],
	"cover": ["Covering!", "Go, go!", "I've got you. Move!"],
	"side": ["I'm on their side!", "They've no cover from here!"],
	"push": ["Closing in!", "Moving up!"],
	"hit": ["Got one!", "That's a hit!"],
	"shift": ["%s's moving! By the %s!", "Watch %s, by the %s!"],
	"r_move": ["Moving!", "Get round them!", "Cover me!"],
	"r_side": ["They're on the side!", "Side! Watch the side!"],
	"r_back": ["Back! Get back!", "Too close!"],
}

var cb                             ## V3Combat
var men := {}                      ## name -> {at, hard, cov, role, run, t, foe, cd, left, gap, up, face, look_t}
var turn := 0
var phase := "fire"
var phase_t := 0.0
var side := 1.0                    ## the way round the first pair takes (+1 / -1 seen from the enemy)
var focus := ""                    ## the raider the squad works on
var bounds := 0                    ## how many bounds they have made (tests)
var _on := false
var _pairs := [[], []]
var _talk_t := -99.0
var _said := {}                    ## kind -> clock
var _last := {}                    ## kind -> index of the line used last
var _focus_t := 0.0
var _r_talk_t := -99.0


func _init(c) -> void:
	cb = c


# ------------------------------------------------------------------ small helpers
func _p2(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)


func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, cb._y(p.x, p.y), p.y)


func _node(nm: String) -> Node3D:
	return cb.play.crew.node_of(nm)


func reach() -> float:
	return cb.fire_range()


func _man(nm: String) -> Dictionary:
	if not men.has(nm):
		men[nm] = {"at": null, "hard": false, "cov": Vector2.INF, "role": "", "run": false, "t": cb._clock, "foe": "", "cd": cb._rng.randf_range(0.2, 0.9),
			"left": 0, "gap": 0.0, "up": 0.0, "look_t": 0.0}
	return men[nm]


func medic(nm: String) -> bool:
	var rl = cb.play.get("roles")
	return rl != null and bool(rl.ROSTER.get(nm, {}).get("combat_medic", false))


## told to stay somewhere (and no fight order given since)
func held(nm: String) -> bool:
	return cb.tactic == "" and cb.play.crew.orders.get(nm, "") in ["hold", "station"]


func _busy(nm: String) -> bool:
	var rl = cb.play.get("roles")
	return cb.crew_down.has(nm) or rl != null and rl.task.has(nm) or cb.plan_has(nm) or cb.play.crew.orders.get(nm, "") in ["ship", "come", "goto"]


# ------------------------------------------------------------------ a place to fight from
## the best spot round `want` to fight `foe` from. taken = where others are or are going; keep = [centre, radius] they may
## not leave; off = the spot they are leaving (a bound goes somewhere else); wide = at least so far round (rad) from the captain's line. {at, hard, cov}
func spot(me: Vector2, foe: Vector2, foe_st: int, want: Vector2, taken: Array, keep: Array, off: Variant = null, lane: Variant = null, back := false, wide := 0.0) -> Dictionary:
	var c := []
	for e in cb._cov(want, 9.0):
		var h := float(e["h"])
		if h < 0.8:
			continue
		var cp: Vector2 = e["pos"]
		var r := float(e["r"])
		if cp.distance_to(foe) < r + 2.0:
			continue
		var away := (cp - foe).normalized()
		if h <= 1.25:
			c.append([cp + away * (r + 0.55), true, cp])
		else:
			var s := away.orthogonal() * (r * 0.85 + 0.35)       # high cover: out at its corner, or there is no shot
			c.append([cp + away * (r * 0.5 + 0.45) + s, true, cp])
			c.append([cp + away * (r * 0.5 + 0.45) - s, true, cp])
	c.append([want, false, Vector2.INF])
	for i in 8:
		c.append([want + Vector2.from_angle(TAU * i / 8.0) * 2.8, false, Vector2.INF])
	var far := reach() * 0.95
	for e in c:
		var at: Vector2 = e[0]
		var s: float = at.distance_to(want) + at.distance_to(me) * 0.12 + (0.0 if e[1] else 7.0)
		var df := at.distance_to(foe)
		if back:                                      # the medic: well away from all of them, whether there is a shot or not
			s += maxf(0.0, 13.0 - _near_foe(at)) * 3.0
		else:
			s += maxf(0.0, df - far) * 2.0 + maxf(0.0, 5.5 - df) * 3.0
		s += maxf(0.0, at.distance_to(keep[0]) - float(keep[1])) * 3.0
		for q in taken:
			var d := at.distance_to(q)
			if d < SPACE:
				s += 30.0 + (SPACE - d) * 10.0
		if off != null and at.distance_to(off) < 3.0:
			s += 6.0
		if wide > 0.0 and lane != null:               # going round means round: good cover nearly in front of them won't do
			s += maxf(0.0, wide - absf(((lane as Vector2) - foe).angle_to(at - foe))) * 24.0
		if lane != null:                              # not between the captain and what he shoots at
			var ab: Vector2 = foe - (lane as Vector2)
			var t: float = (at - lane).dot(ab) / maxf(ab.length_squared(), 0.01)
			if t > 0.0 and t < 1.0 and (at - lane).distance_to(ab * t) < 1.3:
				s += 9.0
		e.append(s)
	c.sort_custom(func(a, b): return a[3] < b[3])
	# the costly checks (can they stand there, is the line clear) only on the best few
	var best := {}
	var bs := 1e9
	var tried := 0
	for e in c:
		if float(e[3]) >= bs or tried >= 9:
			break
		var at: Vector2 = e[0]
		if not _open(at):
			continue
		tried += 1
		var clear: bool = not cb.blocked(_v3(at) + Vector3(0, 1.5, 0), _v3(foe), cb.STANCE_H[foe_st])
		var s := float(e[3]) + (9.0 if clear == back else 0.0)      # the medic is better off out of their sight
		if s < bs:
			bs = s
			best = {"at": at, "hard": e[1], "cov": e[2]}
	return best if not best.is_empty() else {"at": me, "hard": false, "cov": Vector2.INF}


func _open(p: Vector2) -> bool:
	return not cb.main._solid(Vector3(p.x, 0, p.y)) and cb.main.ground.kinds_at(p.x, p.y).g < 0.45


## is `cov` between me and them (cover only helps against fire from its own side)
static func shields(me: Vector2, cov: Vector2, from: Vector2) -> bool:
	return cov != Vector2.INF and me.distance_to(from) > 0.5 and absf(rad_to_deg((cov - me).angle_to(from - me))) < 75.0


# ------------------------------------------------------------------ the squad
func stop() -> void:
	_on = false
	focus = ""
	men.clear()


## a new order: everyone finds their next spot now
func reset() -> void:
	for nm in men:
		men[nm]["at"] = null
	turn = 0
	phase = "move"
	phase_t = 0.0


func frame(delta: float) -> void:
	for nm in men:
		var m: Dictionary = men[nm]
		m["up"] = maxf(0.0, float(m["up"]) - delta)
	if not cb.in_fight():
		if _on:
			stop()
		return
	_focus_t -= delta
	if _focus_t <= 0.0 or cb._raider_by(focus).get("state", "") != "alert":
		_focus_t = 0.6
		_pick_focus()
	if focus == "":
		return
	if not _on:
		_on = true
		reset()
		side = _open_side()
	_split()
	if cb._clock - _talk_t > 0.8 and not _said.has("contact"):
		contact()
	phase_t += delta
	if cb.tactic == "suppress":
		return
	if phase == "move":
		var out := 0
		for nm in _pairs[turn]:
			if bool(_man(nm)["run"]):
				out += 1
		if out == 0 and phase_t > 0.5 or phase_t > RUN_S:
			phase = "fire"
			phase_t = -cb._rng.randf_range(FIRE_S.x, FIRE_S.y)
			if turn == 0 and out == 0 and cb.tactic in ["", "flank"]:
				_talk(_pairs[0], "side", 14.0)
	elif phase_t >= 0.0:
		var nxt := 1 - turn
		if (_pairs[nxt] as Array).is_empty():
			nxt = turn
		turn = nxt
		phase = "move"
		phase_t = 0.0
		bounds += 1
		for nm in _pairs[turn]:
			_man(nm)["leave"] = _man(nm)["at"]
			_man(nm)["at"] = null
		var kind := "push" if cb.tactic == "attack" else "move"
		if turn == 0 and cb.tactic != "attack":
			kind = "flank_l" if _left() else "flank_r"
		if not _talk(_pairs[turn], kind, 11.0):
			_talk(_pairs[1 - turn], "cover", 13.0)


## who works with whom: the military two are the first pair (they go round), the rest the second
func _split() -> void:
	var a := []
	var b := []
	var rl = cb.play.get("roles")
	for nm in cb._crew_out():
		if _busy(nm) or medic(nm) or held(nm):
			continue
		if rl != null and rl.military(nm):
			a.append(nm)
		else:
			b.append(nm)
	while a.size() > b.size() + 1:
		b.append(a.pop_back())
	while b.size() > a.size() + 1:
		a.append(b.pop_back())
	_pairs = [a, b]


func _pick_focus() -> void:
	var t: String = cb.target_id
	if t != "" and cb._raider_by(t).get("state", "") == "alert":
		focus = t
		return
	var bd := 1e9
	var cp: Vector2 = cb._cap2()
	var was := focus
	focus = ""
	for r in cb.alive():
		if r["state"] != "alert":
			continue
		var d := _p2(r["node"]).distance_to(cp) - (4.0 if r["id"] == was else 0.0)
		if d < bd:
			bd = d
			focus = r["id"]


## the side with fewer enemies and more to hide behind
func _open_side() -> float:
	var foe := _p2(cb._raider_by(focus)["node"])
	var axis: Vector2 = (cb._cap2() - foe).normalized()
	var best := 1.0
	var bs := -1e9
	for s in [1.0, -1.0]:
		var at := foe + axis.rotated(s * 1.3) * 10.5
		var k := minf(4.0, cb._cov(at, 6.0).size())
		for r in cb.alive():
			if r["id"] != focus and _p2(r["node"]).distance_to(at) < 9.0:
				k -= 3.0
		if k > bs:
			bs = k
			best = s
	return best


## is the first pair going round to the left, as the captain looks at the enemy?
func _left() -> bool:
	return side > 0.0


func _taken(nm: String) -> Array:
	var out: Array = [cb._cap2()]
	for o in men:
		if o != nm and men[o]["at"] != null:
			out.append(men[o]["at"])
	for o in cb._crew_out():
		if o != nm and not men.has(o):
			out.append(_p2(_node(o)))
	for r in cb.alive():
		out.append(_p2(r["node"]))
	return out


## where they go now (null: nothing of ours, their own order counts)
func goal(nm: String) -> Variant:
	if not _on or focus == "" or cb.play.crew.orders.get(nm, "") in ["come", "ship", "goto"]:
		return null
	var nd := _node(nm)
	var m := _man(nm)
	var me := _p2(nd)
	var cap: Vector2 = cb._cap2()
	if m["at"] != null:
		var at: Vector2 = m["at"]
		# he has moved on: they keep up with him
		var lost: bool = not held(nm) and at.distance_to(cap) > LEASH + (3.0 if m["role"] != "back" else -6.0)
		if m["role"] == "back" and cb._clock - float(m["t"]) > 1.5 and (_near_foe(at) < 11.0 or cb._clock - float(m["t"]) > 9.0):
			lost = true
		if m["role"] != "back" and cb._clock - float(m["t"]) > 1.5 and _near_foe(at) < 4.5:
			lost = true                                  # one of them has come right up: not beside each other at one crate
			m["leave"] = at
		if not lost or cb._clock - float(m["t"]) < 1.0:
			var run := me.distance_to(at) > 0.75
			if run and cb._clock - float(m["t"]) > RUN_S + 2.0:
				m["at"] = me                             # can't get there: fight from here
				run = false
			m["run"] = run
			return _v3(m["at"])
	var foe_r: Dictionary = cb._raider_by(focus)
	var foe := _p2(foe_r["node"])
	var fst: int = cb._stance_of(foe_r)
	var axis: Vector2 = cap - foe
	axis = axis.normalized() if axis.length() > 1.0 else (me - foe).normalized()
	var R := clampf(reach() * 0.74, 6.5, 12.0)
	var want := me
	var keep := [cap, LEASH]
	var role := "base"
	var j: float = cb._rng.randf_range(-0.16, 0.16)
	if held(nm):
		role = "hold"
		want = _p2(nd) if not m.has("post") else m["post"]
		m["post"] = want
		keep = [want, 4.0]
	elif medic(nm):
		role = "back"
		want = cap + axis.rotated(-side * 0.5) * (7.0 if _near_foe(cap) > 12.0 else 11.0)
		keep = [cap, 14.0]
	else:
		var k: int = 0 if (_pairs[0] as Array).has(nm) else 1
		var i: int = maxi(0, (_pairs[k] as Array).find(nm))
		m.erase("post")
		match cb.tactic:
			"attack":
				role = "push"
				want = foe + axis.rotated((side if k == 0 else -side) * (0.45 + 0.45 * i) + j) * R * 0.8
			"flank":
				role = "flank"
				want = foe + axis.rotated((side if k == 0 else -side) * (1.35 + 0.3 * i) + j) * R * 0.92
				keep = [cap, LEASH + 6.0]
			"suppress":
				want = foe + (me - foe).limit_length(R * 1.1)
			_:
				if k == 0:
					role = "flank"
					# further round each time, then back out a little: never the same place twice
					want = foe + axis.rotated(side * ([1.05, 1.5, 1.25][bounds / 2 % 3] + 0.28 * i) + j) * R * 0.92
				else:
					want = foe + axis.rotated(-side * ([0.35, 0.75, 0.15][bounds / 2 % 3] + 0.35 * i) + j) * R
		if want.distance_to(cap) > LEASH and cb.tactic != "flank":
			want = cap + (want - cap).limit_length(LEASH - 1.0)
	var wide := 0.0 if role != "flank" else 1.05 if cb.tactic == "flank" else 0.75
	var s := spot(me, foe, fst, want, _taken(nm), keep, m.get("leave", null), cap if role != "back" else null, role == "back", wide)
	m["at"] = s["at"]
	m["hard"] = s["hard"]
	m["cov"] = s["cov"]
	m["role"] = role
	m["t"] = cb._clock
	m["run"] = me.distance_to(s["at"]) > 0.75
	return _v3(s["at"])


## a place from the plan map: they hold the spot the plan gave them, whatever goes on (Grigor 12-25: "holding their spot at
## the assigned spot for the phase and wait there"). Only RUSH in the last phase goes on, and only when there has been
## nobody to shoot at from there for a while.
func plan_goal(nm: String, act: String, target: String) -> Variant:
	var nd := _node(nm)
	var me := _p2(nd)
	var m := _man(nm)
	var r: Dictionary = _plan_foe(me, target)
	var post: Variant = cb.plan.post(nm) if cb.plan.has_method("post") else null
	if m.get("act", "") != act or m.get("post") != post:      # another phase, another spot: never back to the last one
		m["act"] = act
		m["post"] = post
		m["at"] = post if post != null else me
		m["hard"] = false
		m["cov"] = Vector2.INF                    # what they stand behind there, if anything: it takes some of the fire
		var near := 1.2
		for e in cb._cov(m["at"], 5.0):
			var gap: float = (e["pos"] as Vector2).distance_to(m["at"]) - float(e["r"])
			if float(e["h"]) >= 0.8 and gap < near:
				near = gap
				m["hard"] = true
				m["cov"] = e["pos"]
		m["role"] = "plan"
		m["t"] = cb._clock
		m["idle"] = cb._clock
	if m["at"] == null:
		m["at"] = post if post != null else me
	if r.is_empty():
		m["run"] = me.distance_to(m["at"]) > 0.75
		return _v3(m["at"])
	var foe := _p2(r["node"])
	if m["run"] or bool(m.get("clear", false)) and m["foe"] != "":
		m["idle"] = cb._clock                     # on the way, or with someone to shoot at
	if cb.plan.has_method("presses_on") and cb.plan.presses_on(nm) and cb._clock - float(m["idle"]) > 2.5:
		m["idle"] = cb._clock
		var want := foe + (me - foe).normalized() * clampf(maxf(me.distance_to(foe) - 6.0, reach() * 0.5), 6.0, 40.0)
		var s := spot(me, foe, cb._stance_of(r), want, _taken(nm), [want, 7.0])
		m["at"] = s["at"]
		m["hard"] = s["hard"]
		m["cov"] = s["cov"]
		m["t"] = cb._clock
	m["run"] = me.distance_to(m["at"]) > 0.75
	return _v3(m["at"])


func _plan_foe(me: Vector2, target: String) -> Dictionary:
	var r: Dictionary = cb._raider_by(target)
	if not r.is_empty() and r["state"] in ["calm", "warn", "alert"]:
		return r
	var best := {}
	var bd := 60.0
	for q in cb.alive():
		var d := _p2(q["node"]).distance_to(me)
		if d < bd:
			bd = d
			best = q
	return best


## the raider they fight: the one he works on if they can see them, else the nearest they can hit; spread out a little
func _look(nm: String, m: Dictionary) -> void:
	var nd := _node(nm)
	var me := _p2(nd)
	var act: String = cb.plan_act(nm)
	var best := ""
	var bs := 1e9
	var clear := false
	for r in cb.alive():
		if r["state"] != "alert" and not act in ["pin", "rush"]:
			continue
		var rn: Node3D = r["node"]
		var d := _p2(rn).distance_to(me)
		var bl: bool = d > reach() or cb.blocked(nd.global_position + Vector3(0, 1.5, 0), rn.global_position, cb.STANCE_H[cb._stance_of(r)])
		var s := d + (14.0 if bl else 0.0) - (2.5 if r["id"] == focus else 0.0) - (2.0 if r["id"] == m["foe"] else 0.0)
		if r["id"] == cb.plan_target(nm):
			s -= 12.0
		for o in men:
			if o != nm and men[o]["foe"] == r["id"]:
				s += 1.2
		if s < bs:
			bs = s
			best = r["id"]
			clear = not bl
	m["foe"] = best
	m["clear"] = clear


func _near_foe(p: Vector2) -> float:
	var bd := 99.0
	for r in cb.alive():
		if r["state"] == "alert":
			bd = minf(bd, _p2(r["node"]).distance_to(p))
	return bd


## the way they face: at the enemy they are fighting, always, except flat out running (then where they run)
func face(nm: String) -> Vector2:
	var m: Dictionary = men.get(nm, {})
	if m.is_empty() or m["foe"] == "":
		return Vector2.ZERO
	var r: Dictionary = cb._raider_by(m["foe"])
	if r.is_empty():
		return Vector2.ZERO
	var d := _p2(r["node"]) - _p2(_node(nm))
	return d.normalized() if d.length() > 0.3 else Vector2.ZERO


func foe_of(nm: String) -> String:
	return men.get(nm, {}).get("foe", "")


func low(nm: String) -> bool:
	var m: Dictionary = men.get(nm, {})
	return m.is_empty() or float(m["up"]) <= 0.0


## the squad's shooting: bursts of two to four, up for the burst, down after it. The pair that isn't running keeps it up.
func shoot(delta: float) -> void:
	for nm in cb._crew_out():
		var m := _man(nm)
		m["look_t"] = float(m["look_t"]) - delta
		if float(m["look_t"]) <= 0.0 and int(m["left"]) == 0:
			m["look_t"] = 0.5
			_look(nm, m)
		if m["foe"] == "":
			continue
		m["cd"] = float(m["cd"]) - delta
		var running: bool = float(cb.play.crew._mv.get(nm, 0.0)) > 2.2
		if running:
			m["left"] = 0
			continue
		# nothing to shoot at from here for a while: a few steps to where there is
		m["blind"] = 0.0 if bool(m.get("clear", false)) else float(m.get("blind", 0.0)) + delta
		if float(m["blind"]) > 3.0 and m["at"] != null and m["role"] in ["base", "flank", "push"]:
			m["blind"] = 0.0
			m["leave"] = m["at"]
			m["at"] = null
		var pin: bool = cb.tactic == "suppress" or cb.plan_act(nm) == "pin"
		if int(m["left"]) > 0:
			m["gap"] = float(m["gap"]) - delta
			if float(m["gap"]) <= 0.0:
				m["gap"] = BURST_GAP * cb._rng.randf_range(0.85, 1.25)
				m["left"] = int(m["left"]) - 1
				m["up"] = 0.45
				var r: Dictionary = cb._raider_by(m["foe"])
				if not r.is_empty() and r["state"] in ["calm", "warn", "alert"]:
					cb.crew_shot(nm, r, pin, not bool(m.get("clear", true)))
			continue
		if float(m["cd"]) > 0.0 or not cb.crew_may_fire(nm) or not (bool(m.get("clear", false)) or pin):
			continue
		var foe: Dictionary = cb._raider_by(m["foe"])
		if foe.is_empty() or _p2(foe["node"]).distance_to(_p2(_node(nm))) > reach() * (1.15 if pin else 1.0) or _in_my_way(nm, _p2(foe["node"])):
			continue
		var gcs = cb.play.crew.members()[nm].get("cs")
		if gcs is CaptainSprite and gcs.gun_busy():
			continue
		var rl = cb.play.get("roles")
		var k: float = rl.fire_k(nm) if rl != null else 1.0
		var covering: bool = phase == "move" and not (_pairs[turn] as Array).has(nm)
		m["left"] = 1 if medic(nm) else 4 if pin else 3 if covering else 2
		m["gap"] = 0.22                                   # up first, then the shot
		m["up"] = 0.6
		m["cd"] = cb._rng.randf_range(1.5, 2.3) * k * (0.75 if covering or pin else 1.0)


## the captain or a squad mate stands in the line of fire, close to it and nearer than the enemy
func _in_my_way(nm: String, foe: Vector2) -> bool:
	var a := _p2(_node(nm))
	var ab := foe - a
	var L := ab.length()
	var who: Array = [cb._cap2()] if cb.main.captain.visible else []
	for o in cb._crew_out():
		if o != nm:
			who.append(_p2(_node(o)))
	for q in who:
		var t: float = (q - a).dot(ab) / maxf(L * L, 0.01)
		if t > 0.04 and t < 0.9 and q.distance_to(a + ab * t) < 0.45:
			return true
	return false


# ------------------------------------------------------------------ call-outs
func _talk(who: Array, kind: String, again: float, args := []) -> bool:
	if who.is_empty() or cb._clock - _talk_t < TALK_GAP or cb._clock - float(_said.get(kind, -99.0)) < again:
		return false
	var ls: Array = TALK[kind]
	var i: int = cb._rng.randi() % ls.size()
	if ls.size() > 1 and i == int(_last.get(kind, -1)):
		i = (i + 1) % ls.size()
	_last[kind] = i
	_said[kind] = cb._clock
	_talk_t = cb._clock
	var nm: String = who[cb._rng.randi() % who.size()]
	cb.play.crew._say(nm, ls[i] % args if not args.is_empty() else ls[i])
	return true


## "Two by the rocks!": how many, and what they are behind
func contact() -> bool:
	var r: Dictionary = cb._raider_by(focus)
	if r.is_empty():
		return false
	var at := _p2(r["node"])
	var n := 0
	for o in cb.alive():
		if o["state"] == "alert" and _p2(o["node"]).distance_to(at) < 6.0:
			n += 1
	var who: Array = _pairs[0] + _pairs[1]
	var ls := [NUM[mini(n, 4)], place_word(at)]
	return _talk(who, "contact", 20.0, ls)


func hit_call(nm: String) -> void:
	_talk([nm], "hit", 9.0)


## what stands nearest to a point, in one plain word
func place_word(p: Vector2) -> String:
	var best := "ridge"
	var bd := 7.0
	for e in cb._cov(p, 7.0):
		var d: float = p.distance_to(e["pos"]) - float(e["r"])
		if d < bd and float(e["h"]) >= 0.8:
			bd = d
			best = _word(String(e.get("fkey", e.get("id", ""))))
	return best


func _word(id: String) -> String:
	for w in [["crate", "crates"], ["rubble", "rubble"], ["sheet", "sheets"], ["barrel", "barrels"], ["drum", "barrels"], ["tank", "tank"],
			["log", "logs"], ["wood", "logs"], ["tree", "trees"], ["pine", "trees"], ["fir", "trees"], ["trunk", "trees"], ["wreck", "wreck"], ["bale", "bales"]]:
		if id.contains(w[0]):
			return w[1]
	return "rocks"


# ------------------------------------------------------------------ the Scour
## who this raider shoots at now: {who: "_cap" or a name, node, st, k (chance), d, clear}
func mark(r: Dictionary) -> Dictionary:
	var n: Node3D = r["node"]
	var me := _p2(n)
	var eye := n.position + Vector3(0, 1.5, 0)
	var best := {}
	var bs := 1e9
	var cap: Node3D = cb.main.captain
	var was: String = r.get("mark", "")
	if cap.visible and not cb.play.body.dead and float(r["unseen"]) < 6.0:
		var st: int = cb.captain_stance()
		var c: Dictionary = cb.evaluate(cap.global_position, st, cb._cap_v, n.position)
		var far: float = reach() * (0.4 + 0.6 * float(c["seen"]))
		if cb.torch_on():
			far = maxf(far, cb.RANGE * 0.9)
		var d := _p2(cap).distance_to(me)
		var clear: bool = d < far and not cb.blocked(eye, cap.global_position, cb.STANCE_H[st])
		bs = d + (0.0 if clear else 9.0) - (2.0 if was == "_cap" else 0.0)
		best = {"who": "_cap", "node": cap, "k": cb.HIT_CAPTAIN * clampf(float(c["seen"]), 0.15, 1.0), "d": d, "clear": clear}
	for nm in cb._crew_out():
		var cn := _node(nm)
		var d := _p2(cn).distance_to(me)
		if d > reach() * 1.6:
			continue
		var kneel: bool = cb.crew_kneel.has(nm)
		var clear: bool = d < reach() and not cb.blocked(eye, cn.global_position, cb.STANCE_H[1] if kneel else 1.8)
		var s := d + (0.0 if clear else 9.0) - (2.0 if was == nm else 0.0) - (4.0 if r.get("hurt_by", "") == nm else 0.0)
		if s < bs:
			bs = s
			var m: Dictionary = men.get(nm, {})
			var k: float = cb.HIT_CREW_BY
			if float(cb.play.crew._mv.get(nm, 0.0)) > 2.2:
				k *= 0.55                                    # running: hard to hit
			elif not m.is_empty() and shields(_p2(cn), m["cov"], me):
				k *= 0.55
			var rl = cb.play.get("roles")
			best = {"who": nm, "node": cn, "k": k * (rl.hit_k(nm) if rl != null else 1.0), "d": d, "clear": clear}
	return best


const LOW_IN := 2.0                 ## m from their cover a raider drops from a run to the low one
func raider(r: Dictionary, delta: float) -> void:
	var n: Node3D = r["node"]
	var cs: CaptainSprite = r["cs"]
	var me := _p2(n)
	r["spd"] = 0.0
	# hit: rocked back a step, no shooting, then away from there
	var stag := float(r.get("stag", 0.0))
	if stag > 0.0:
		r["stag"] = stag - delta
		var v: Vector2 = r.get("stag_v", Vector2.ZERO)
		var np := n.position + Vector3(v.x, 0, v.y) * delta * maxf(0.0, stag - 0.3) * 6.0
		if _open(Vector2(np.x, np.z)):
			n.position = np
		return
	r["mark_t"] = float(r.get("mark_t", 0.0)) - delta
	if float(r["mark_t"]) <= 0.0:
		r["mark_t"] = 0.4
		r["_m"] = mark(r)
		r["mark"] = r["_m"].get("who", "")
	var m: Dictionary = r["_m"]
	var foe := Vector2((r["last"] as Vector3).x, (r["last"] as Vector3).z)
	if not m.is_empty() and is_instance_valid(m["node"]):
		foe = _p2(m["node"])
	# --- when to move
	var clear: bool = not m.is_empty() and bool(m["clear"])
	r["blind"] = 0.0 if clear else float(r.get("blind", 0.0)) + delta
	var first: bool = not r.has("spot")
	var back: bool = r.get("back", false) or me.distance_to(foe) < 4.5 and cb._clock - float(r.get("go_t", -9.0)) > 1.5
	var sided: bool = r.get("cover", null) != null and r.has("cov") and not shields(me, r["cov"], foe) and me.distance_to(foe) < reach()
	r["sided"] = float(r.get("sided", 0.0)) + delta if sided else 0.0
	var others := 0
	for o in cb.alive():
		if o != r and bool(o.get("running", false)):
			others += 1
	var due: bool = cb._clock > float(r.get("next", 0.0)) or float(r["blind"]) > 2.6 or float(r["sided"]) > 1.1
	if first or back or due and others == 0 and not bool(r.get("running", false)):
		var axis := (me - foe).normalized()
		var ang: float = cb._rng.randf_range(0.3, 0.95) * (1.0 if cb._rng.randf() < 0.5 else -1.0)
		var dist := clampf(reach() * 0.78, 6.5, 12.5)
		if back:
			dist = minf(me.distance_to(foe) + 4.0, 13.0)
			ang *= 0.6
		elif first:
			dist = clampf(me.distance_to(foe), 7.0, 11.0)
			ang = 0.0
		elif not cb.supp.has(r["id"]) and float(r["sided"]) <= 0.0:
			dist *= 0.86                                      # nobody keeps their head down: they push up
		var want := foe + axis.rotated(ang) * dist
		var taken := []
		for o in cb.alive():
			if o != r:
				taken.append(o.get("spot", _p2(o["node"])))
		taken.append(cb._cap2())
		for nm in cb._crew_out():
			taken.append(_p2(_node(nm)))
		var s := spot(me, foe, 1, want, taken, [cb.CAMP, 42.0] if me.distance_to(cb.CAMP) < 42.0 else [me, 14.0], null if first else me)
		r["spot"] = s["at"]
		r["cov"] = s["cov"]
		r["cover"] = s["at"] if s["hard"] else null
		r["next"] = cb._clock + cb._rng.randf_range(5.0, 8.5)
		r["go_t"] = cb._clock
		r["blind"] = 0.0
		if not first:
			_r_talk(r, "r_back" if back else "r_side" if float(r["sided"]) > 1.1 else "r_move")
			if not back and s["hard"] and cb._clock - _talk_t > TALK_GAP:
				_talk(_pairs[0] + _pairs[1], "shift", 12.0, [r["name"], place_word(s["at"])])
		r["sided"] = 0.0
		r["back"] = false
	var d: Vector2 = (r["spot"] as Vector2) - me
	var run: bool = d.length() > 0.5 and cb._clock - float(r["go_t"]) < 6.0
	if run:
		# up and running, and bent low again for the last steps in behind it (as everyone who crouches does, MoveBook.LOW_UP)
		var low: bool = r.get("cover", null) != null and d.length() < LOW_IN
		r["spd"] = 2.4 if low else 4.3
		run = cb._move(r, d.normalized(), r["spd"], delta, r["spot"])
	r["running"] = run
	if run:
		r["left"] = 0
		return
	r["spd"] = 0.0
	var to := foe - me
	if to.length() > 0.3:
		cs.facing = cb.play.crew._turn(cs.facing, to.normalized(), delta * 0.7)      # getting round them buys a moment
	if m.is_empty() or cs.gun_busy():
		return
	# --- bursts of two
	if int(r.get("left", 0)) > 0:
		r["gap"] = float(r["gap"]) - delta
		if float(r["gap"]) <= 0.0:
			r["gap"] = BURST_GAP * 1.15
			r["left"] = int(r["left"]) - 1
			r["up_t"] = 0.5
			cb.raider_shot(r, m)
		return
	if float(r["fire_cd"]) > 0.0 or not clear or not cb.in_view(n.position, cs.facing, _v3(foe), cb.RANGE * 1.1):
		return
	if float(cb.supp.get(r["id"], 0.0)) > 0.0 and cb._rng.randf() < 0.6:
		r["fire_cd"] = 0.8                                    # rounds coming in: heads down, most shots never come
		return
	r["left"] = 2
	r["gap"] = 0.24
	r["up_t"] = 0.7
	r["fire_cd"] = cb.COSTS * 2.0 + cb._rng.randf_range(-0.4, 0.5)


func _r_talk(r: Dictionary, kind: String) -> void:
	if cb._clock - _r_talk_t < 6.0:
		return
	_r_talk_t = cb._clock
	var ls: Array = TALK[kind]
	cb.r_line(r, ls[cb._rng.randi() % ls.size()])
