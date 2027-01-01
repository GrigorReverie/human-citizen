class_name ShipPosts
extends RefCounted
## The crew aboard a ship you can walk through (Grigor 12-31 NOTE: "I see that ines speaks to me but she isn't inside the
## ship as a character. Develope and integrate those within too"). Whoever is not with him has a place of their own aboard,
## by what they do (ShipKind.posts: role -> places), and now and then gets up to see to something else on that deck. Those
## with him come up the ramp behind him, follow him through her decks and stairs, and wait in the hold while he flies.
## They are the same people as outside: V3Crew owns them and calls tick() and step(); in here is only where they stand.
## A ship without posts (the Mule) is not touched. All spots are ship-local like ShipDecks'.

const WALK := 1.7
const JOG := 3.4
const AWAY := 24.0                   # s at their second place before they go back to the first
const CRUMB := 0.5
const GAP := 1.15                    # m between two of them behind him
const SEAT_Y := 0.34                 # a seated picture hangs from its hips

## a word when he stops by (by role; the last one is for a ship that needs something)
const WORDS := {
	"Pilot": ["She's warm and trimmed. Say the word.", "I keep the seat next to yours, Captain.", "Quiet sky. I like those."],
	"Engineer": ["Hear that hum? That's her being happy.", "Don't lean on that panel, Captain.", "I'll have her purring by the time you sit down."],
	"Medic": ["Med bay's ready. I'd rather it stayed clean.", "Sleep, water, food. In that order, Captain.", "Nobody bleeding? Good day so far."],
	"Loadmaster": ["Everything's strapped. Try her in a roll if you doubt it.", "Watch your toes, the floor rollers bite.", "Room for more, if it pays."],
	"Field specialist": ["These sprouts came up overnight.", "I'm sorting yesterday's samples.", "Something out there is still growing. I want to see it."],
	"Driver-mechanic": ["Spare hub's nearly done.", "The rover pulls left. I'll find out why.", "Mind the filings."],
	"Surveyor": ["The drone's charged, whenever we find a use for it.", "I'm stitching the last survey together.", "The map has holes in it. I don't like holes."],
}

var main: Node3D
var crew                                        # V3Crew
var who := {}                                    # name -> {lv, p, y, legs, to, tolv, v, i, t, out, how, face, key}
var _at := Vector3.INF
var _crumbs: Array = []                          # [storey, spot], newest first
var _said := {}


func setup(m: Node3D, c) -> void:
	main = m
	crew = c


func on() -> bool:
	return main != null and main._parked and main.sk.decks != null and not (main.sk.posts as Dictionary).is_empty()


func has(n: String) -> bool:
	return who.has(n)


func _dk() -> ShipDecks:
	return main.sk.decks


func _role(n: String) -> String:
	return V3Crew.ROLE.get(n, "")


## their places aboard this ship
func places(n: String) -> Array:
	return (main.sk.posts as Dictionary).get(_role(n), [])


## he is in her (on his feet, or on her ramp with them behind him)
func _he_in() -> bool:
	return main.captain.visible and _dk().level != ""


func _local(p: Vector3) -> Vector2:
	return Vector2(p.x - main._ship_at.x, p.z - main._ship_at.z)


# ------------------------------------------------------------------ the frame
func tick(delta: float) -> void:
	if not on():
		if not who.is_empty():
			for n in who:
				_drop(n)
			who.clear()
		if not crew.yard.on():
			for n in crew.home:
				(crew.home[n]["node"] as Node3D).visible = false
		_at = Vector3.INF
		_crumbs.clear()
		return
	if _at != main._ship_at:                     # she has landed, or another ship is the one in use: everyone at their places
		for n in who:
			_drop(n)
		who.clear()
		_crumbs.clear()
		_at = main._ship_at
	_crumb_tick()
	for n in _leaving.keys():
		if not crew.home.has(n) or not who.has(n) or crew.yard.base(n)[0] == main.sk.id:
			_leaving.erase(n)
	for n in who.keys():
		if not crew.home.has(n) and not crew.orders.has(n):
			_drop(n)                                 # the rover took them
			who.erase(n)
	for n in crew.home:
		var pl := places(n)
		if pl.is_empty() or _leaving.has(n):
			continue
		if not crew.yard.inside(n):
			if who.has(n):
				_drop(n)
				who.erase(n)
			continue
		if not who.has(n):
			_enter(n, pl[0][0], Vector2(pl[0][1], pl[0][2]))
		_at_post(n, crew.home[n], pl, delta)


## her inside was moved by d, them with it (ShipAloft)
func carry(d: Vector3) -> void:
	if _at != Vector3.INF:
		_at = main._ship_at              # (not + d: rounded differently, she would count as newly landed)
	for n in who:
		var c: Dictionary = crew.home.get(n, crew.members().get(n, {}))
		if not c.is_empty():
			(c["node"] as Node3D).global_position += d


func _drop(n: String) -> void:
	var c: Dictionary = crew.home.get(n, crew.members().get(n, {}))
	if not c.is_empty():
		if c["cs"].has_meta("camp_act"):
			c["cs"].remove_meta("camp_act")
		if who.get(n, {}).has("ride") or who.get(n, {}).has("sit"):
			LadderRide.done_on(c["cs"])
		c["cs"].push = 0.7


func _enter(n: String, lv: String, p: Vector2) -> void:
	var q := _dk().nearest(lv, p.x, p.y, 2.5) if p.x > main.sk.ramp_x.y else p
	who[n] = {"lv": lv, "p": p if q == Vector2.INF else q, "legs": [], "to": Vector2.INF, "tolv": "", "v": 0.0, "i": 0, "t": randf_range(50.0, 110.0), "there": false, "poke": 0.0}


## someone who belongs round the other ship: through her rooms and down the ramp. true = at its foot
var _leaving := {}
func go_out(n: String, c: Dictionary, delta: float) -> bool:
	_leaving[n] = true
	who[n]["there"] = false
	if not _walk_to(n, c, "main", _foot(n), WALK + 0.2, delta, 0.5):
		return false
	_drop(n)
	who.erase(n)
	_leaving.erase(n)
	(c["node"] as Node3D).visible = true
	return true


## someone V3Crew walked into the hold: in here from where they stand
func take(n: String, nd: Node3D) -> void:
	if not on() or who.has(n):
		return
	var q := _local(nd.global_position)
	_enter(n, "main", q)
	_show(n, {"node": nd})


## his way through her, for those behind him
func _crumb_tick() -> void:
	var cap: Node3D = main.captain
	if not cap.visible or main.in_ship(cap.global_position) == "" and _dk().level == "":
		_crumbs.clear()
		return
	var lv := _dk().level if _dk().level != "" else "main"
	var p := _local(cap.global_position)
	if _dk().riding():
		return
	if _crumbs.is_empty() or _crumbs[0][0] != lv or p.distance_to(_crumbs[0][1]) >= CRUMB:
		_crumbs.push_front([lv, p])
		if _crumbs.size() > 40:
			_crumbs.pop_back()


# ------------------------------------------------------------------ those who live aboard
func _at_post(n: String, c: Dictionary, pl: Array, delta: float) -> void:
	var b: Dictionary = who[n]
	if _errand(n, c, delta):
		return
	if bool(b["there"]) or (b["legs"] as Array).is_empty():
		b["t"] = float(b["t"]) - delta             # (the time is for being there: the galley can be a long walk)
	if float(b["t"]) <= 0.0:
		_next(n, b, pl)
	var e := _entry(n, pl)
	if not _walk_to(n, c, e[0], Vector2(e[1], e[2]), WALK, delta):
		b["there"] = false
		return
	b["there"] = true
	_pose(n, c, e, delta)


## work aboard that came up (V3ShipCare: a repair, the med bay): off to it, and at it. true = this moved them
func _errand(n: String, c: Dictionary, delta: float) -> bool:
	var cr = crew.play.get("care")
	var e: Array = cr.errand(n) if cr != null else []
	if e.is_empty():
		return false
	var b: Dictionary = who[n]
	b.erase("ex")
	b.erase("with")
	b["t"] = maxf(float(b["t"]), 12.0)
	b["there"] = _walk_to(n, c, e[0], Vector2(e[1], e[2]), float(e[6]) if e.size() > 6 else WALK, delta)
	if b["there"]:
		b["poke"] = 0.0
		_pose(n, c, e, delta)
	cr.seen_at(n, b["there"])
	return true


## what they are at now
func _entry(n: String, pl: Array) -> Array:
	var b: Dictionary = who[n]
	var cr = crew.play.get("care")
	var er: Array = cr.errand(n) if cr != null else []
	if not er.is_empty():
		return er
	return b["ex"] if b.has("ex") else pl[mini(int(b["i"]), pl.size() - 1)]


## something else: back to their own work, over to somebody for a word, or one of their other places where nobody is
func _next(n: String, b: Dictionary, pl: Array) -> void:
	var was: int = -1 if b.has("ex") else int(b["i"])
	b.erase("ex")
	b.erase("with")
	b["there"] = false
	b["t"] = randf_range(30.0, 60.0)
	if was != 0 and randf() < 0.55:
		b["i"] = 0
		b["t"] = randf_range(45.0, 100.0)
		return
	if was >= 0 and randf() < 0.3:
		for m in crew.home:
			var o: Dictionary = who.get(m, {})
			if m == n or o.is_empty() or not bool(o["there"]) or o["lv"] != b["lv"] or o.has("with") or float(o["t"]) < 8.0 or String(_entry(m, places(m))[4]).begins_with("sit"):
				continue
			var q: Vector2 = o["p"]
			for k in 8:
				var w := q + Vector2.from_angle(PI * 0.5 + TAU * k / 8.0) * 1.25
				if _dk().room(o["lv"], w.x, w.y) > 0 and _dk().room(o["lv"], w.x, w.y) == _dk().room(o["lv"], q.x, q.y):
					b["ex"] = [o["lv"], w.x, w.y, (q - w).normalized(), "talk", "talking with %s" % m]
					b["with"] = m
					b["t"] = randf_range(16.0, 30.0)
					return
	var l := range(pl.size())
	l.shuffle()
	for i in l:
		if i == was or crew.home.keys().any(func(m): return m != n and who.has(m) and _entry(m, places(m))[0] == pl[i][0] and Vector2(_entry(m, places(m))[1], _entry(m, places(m))[2]).distance_to(Vector2(pl[i][1], pl[i][2])) < 1.0):
			continue
		b["i"] = i
		return
	b["i"] = 0


## at the place: seated, hands on the work, or standing at it; a look up when he comes by
func _pose(n: String, c: Dictionary, e: Array, delta: float) -> void:
	var b: Dictionary = who[n]
	var cs: CaptainSprite = c["cs"]
	var nd: Node3D = c["node"]
	var face: Vector2 = e[3]
	var how: String = e[4]
	var near := INF
	if main.captain.visible and _dk().level == b["lv"]:
		near = Vector2(main.captain.global_position.x - nd.global_position.x, main.captain.global_position.z - nd.global_position.z).length()
	if near < 2.4:
		b["poke"] = minf(float(b["poke"]) + delta, 6.0)
	elif near > 4.0:
		b["poke"] = 0.0
	if how.begins_with("sit") and cs.draws("seated") and cs.draws("sit_down"):
		_seat(b, c, e, delta)
		return
	if _seat_up(b, c, delta):
		return
	if how.begins_with("sit") and cs.has_held("sit"):
		if cs.has_meta("camp_act"):
			cs.remove_meta("camp_act")
		# from beside it onto the seat, not in one frame
		var seat: Vector3 = main._ship_at + Vector3(e[1], float(how.get_slice(":", 1)) - SEAT_Y, e[2])
		var by: Vector3 = nd.global_position
		b["off"] = (b.get("off", Vector3.ZERO) as Vector3).move_toward(seat - by, 1.6 * delta)
		nd.global_position = by + b["off"]
		cs.push = 1.2
		cs.facing = V3Crew._turn(cs.facing, face, delta)
		cs.play("sit")
		cs.advance(delta, 0.0)
		return
	cs.push = 0.7
	# two of them talking: turn about
	var pal: String = b.get("with", "")
	if pal == "":
		for m in crew.home:
			if who.get(m, {}).get("with", "") == n and bool(who[m]["there"]):
				pal = m
				b["t"] = maxf(float(b["t"]), 3.0)
	elif not who.has(pal) or not bool(who[pal]["there"]):
		b["t"] = 0.0
		pal = ""
	if pal != "" and who.has(pal):
		var pd := (who[pal]["p"] as Vector2) - (b["p"] as Vector2)
		face = pd.normalized() if pd.length() > 0.1 else face
		how = "talk" if (int(Time.get_ticks_msec() / 3400.0) % 2 == 0) == b.has("with") else "stand"
	var look: bool = float(b["poke"]) > 0.3 and float(b["poke"]) < 5.0
	if look:                                         # he has come up to them: they turn to him for a moment
		var d := _local(main.captain.global_position) - _local(nd.global_position)
		face = d.normalized() if d.length() > 0.2 else face
	if how == "stand" or look:
		if cs.has_meta("camp_act"):
			cs.remove_meta("camp_act")
	else:
		cs.set_meta("camp_act", how)
	cs.facing = V3Crew._turn(cs.facing, face, delta)
	cs.drive(delta, 0.0, 0)


## into the chair the way the captain sits down in his (LadderRide), and then seated in it
func _seat(b: Dictionary, c: Dictionary, e: Array, delta: float) -> void:
	var cs: CaptainSprite = c["cs"]
	if cs.has_meta("camp_act"):
		cs.remove_meta("camp_act")
	var face: Vector2 = (e[3] as Vector2).normalized()
	b["sit"] = minf(float(b.get("sit", 0.0)) + delta / LadderRide.SIT_T, 1.0)
	var mark := LadderRide.seat_mark(Vector3(e[1], float(String(e[4]).get_slice(":", 1)) - LadderRide.HIP, e[2]), face)
	b["seat"] = [mark, face]
	_seat_show(b, c, delta)


func _seat_show(b: Dictionary, c: Dictionary, delta: float) -> void:
	var cs: CaptainSprite = c["cs"]
	var nd: Node3D = c["node"]
	var u: float = b["sit"]
	var p: Vector2 = b["p"]
	var y := _dk().y_at(b["lv"], p.x, p.y)
	var on_floor := Vector3(p.x, b.get("y", main.sk.floor_y) if is_nan(y) else y, p.y)
	nd.global_position = main._ship_at + on_floor.lerp(b["seat"][0], LadderRide.seat_step(u))
	nd.visible = seen(b)
	cs.facing = V3Crew._turn(cs.facing, b["seat"][1], delta * 1.5) if u < 1.0 else b["seat"][1]
	LadderRide.sit_on(cs, u, delta)
	cs.drive(delta, 0.0, 0)


## up again before anything else: true while they are getting up
func _seat_up(b: Dictionary, c: Dictionary, delta: float) -> bool:
	if float(b.get("sit", 0.0)) <= 0.0:
		return false
	b["sit"] = maxf(float(b["sit"]) - delta / LadderRide.SIT_T, 0.0)
	_seat_show(b, c, delta)
	if b["sit"] <= 0.0:
		b.erase("sit")
		b.erase("seat")
		LadderRide.done_on(c["cs"])
		return false
	return true


# ------------------------------------------------------------------ the ladders
## one at a time on each: who is on it, or in its opening
var _on_ladder := {}


func _ladder_free(id: String, n: String) -> bool:
	return not crew_on(id, n) and not (_dk().riding() and _dk().ride_id == id)


## one of them (not n) is on that ladder now
func crew_on(id: String, n := "") -> bool:
	var m: String = _on_ladder.get(id, "")
	return m != "" and m != n and who.has(m) and who[m].has("ride") and who[m]["ride_id"] == id


## on the rungs: the same way and the same pictures as the captain. true while they are on it
func _ride(n: String, b: Dictionary, c: Dictionary, delta: float) -> bool:
	var r: LadderRide = b["ride"]
	var cs: CaptainSprite = c["cs"]
	b["ride_t"] = float(b["ride_t"]) + delta
	var a := r.at(b["ride_t"])
	var at: Vector3 = a["p"]
	b["p"] = Vector2(at.x, at.z)
	b["lv"] = "up" if at.y > ShipDecks.SPLIT + 0.4 else "main"
	b["y"] = at.y
	(c["node"] as Node3D).global_position = main._ship_at + at
	(c["node"] as Node3D).visible = seen(b)
	if cs.has_meta("camp_act"):
		cs.remove_meta("camp_act")
	r.show_on(cs, a)
	cs.drive(delta, 0.0, 0)
	if float(b["ride_t"]) < r.time:
		return true
	LadderRide.done_on(cs)
	b["lv"] = "up" if r.up else "main"
	b["v"] = 0.0
	b.erase("ride")
	_on_ladder.erase(b["ride_id"])
	return false


# ------------------------------------------------------------------ those with him: true = they are in her, this moved them
func step(n: String, c: Dictionary, delta: float) -> bool:
	if not on():
		return false
	var ord: String = crew.orders.get(n, "")
	var with_him := ord in ["follow", "come", "keep", "ring"]
	if not who.has(n):
		if crew.flown.has(n):
			var h: Vector3 = crew._hold_spot(n)
			_enter(n, "main", Vector2(h.x, h.z))      # they came with her
		elif with_him and _he_in() and (main.ramp_open or main.aloft.on):
			var q := _local(c["node"].global_position)
			if main.sk.zone(q.x, q.y, "") == "" and q.distance_to(_foot(n)) > 1.6:
				return false                              # still on the way to her ramp (V3Crew walks them: ramp_goal)
			_enter(n, "main", q)
		else:
			return false
	var b: Dictionary = who[n]
	b["there"] = false
	b.erase("ex")
	b.erase("with")
	if b.has("ride"):                                # on a ladder: off it first, whatever he wants
		_ride(n, b, c, delta)
		return true
	var cs: CaptainSprite = c["cs"]
	if cs.has_meta("camp_act"):
		cs.remove_meta("camp_act")
	cs.push = 0.7
	var nd: Node3D = c["node"]
	var cb = crew.play.get("combat")
	if cb != null and cb.crew_down.has(n):
		_show(n, c)
		cs.drive(delta, 0.0, 0 if cs.draws("down") and crew.play.on("moves") else 1)
		return true
	var rl = crew.play.get("roles")
	var rg: Variant = rl.goal(n) if rl != null and crew.play.on("roles") and _he_in() and not crew.flown.has(n) and not crew.errand.has(n) else null
	if rg != null:                                   # seeing to him, in here too
		var done := _walk_to(n, c, _dk().level, _local(rg), JOG, delta, float(rl.task.get(n, {}).get("stop", 1.0)))
		if done:
			var d := _local(main.captain.global_position) - (b["p"] as Vector2)
			cs.facing = V3Crew._turn(cs.facing, d.normalized() if d.length() > 0.1 else cs.facing, delta)
			cs.drive(delta, 0.0, 1 if rl.kneeling(n) else 0)
		return true
	if _errand(n, c, delta):
		return true
	if crew.flown.has(n) or ord == "ship":
		var h: Vector3 = crew._hold_spot(n)
		if _walk_to(n, c, "main", Vector2(h.x, h.z), WALK if main.aboard_parked else JOG, delta):
			if not crew.flown.has(n):
				crew.flown[n] = true
				crew.act[n] = "aboard the ship"
			cs.facing = V3Crew._turn(cs.facing, Vector2(0, -1), delta)
			cs.drive(delta, 0.0, 0)
		return true
	if with_him and not _crumbs.is_empty() and main.captain.visible:
		var names: Array = crew.orders.keys().filter(func(x): return who.has(x) and not crew.flown.has(x) and crew.orders[x] in ["follow", "come", "keep", "ring"])
		var k := names.find(n)
		var at := roundi((1.5 + GAP * k) / CRUMB)
		var far: bool = at < _crumbs.size()
		var g: Array = _crumbs[at] if far else ["main", Vector2(crew._hold_spot(n).x, crew._hold_spot(n).z)]
		if not far and _crumbs.back()[0] == "main" and not _he_in():
			g = ["main", b["p"]]                          # he is on the ramp: wait till he has gone down
		var pace := maxf(crew.cap_spd + 0.5, WALK)
		var left := _left(b)
		pace = minf(maxf(pace, left * 0.8), V3Crew.RUN_MAX - 0.6)
		if _walk_to(n, c, g[0], g[1], pace, delta, 0.15, 0.7):
			var d2 := _local(main.captain.global_position) - (b["p"] as Vector2)
			if d2.length() > 0.3 and b["lv"] == (_dk().level if _dk().level != "" else "main"):
				cs.facing = V3Crew._turn(cs.facing, d2.normalized(), delta)
			cs.drive(delta, 0.0, 0)
		return true
	if ord == "hold" or ord in ["goto", "station"] and _he_in() or with_him and not main.captain.visible:
		var hp: Vector2 = b["p"]
		if ord in ["goto", "station"]:
			var w := _local(crew._hold_at.get(n, nd.global_position))
			hp = w if _dk().room(_dk().level, w.x, w.y) > 0 else hp
		if _walk_to(n, c, _dk().level if ord != "hold" and _he_in() and hp != b["p"] else b["lv"], hp, WALK, delta, 0.4):
			cs.drive(delta, 0.0, 0)
		return true
	# out: down the stairs, through the hold, down the ramp, and there V3Crew has them again
	if not main.ramp_open:
		var h2: Vector3 = crew._hold_spot(n)
		if _walk_to(n, c, "main", Vector2(h2.x, h2.z), WALK, delta):
			cs.drive(delta, 0.0, 0)
		return true
	var gone := nd.global_position.distance_to(main.captain.global_position)
	if _walk_to(n, c, "main", _foot(n), JOG if gone > 7.0 else WALK + 0.4, delta, 0.5):
		_drop(n)
		who.erase(n)
		nd.visible = true
		return false
	return true


## where someone on the way in or out crosses the foot of the ramp
func _foot(n: String) -> Vector2:
	var f: Vector3 = main.sk.crew_foot
	return Vector2(f.x, f.z + float(V3Crew.SLOT.get(n, 0.0)) * main.sk.crew_gap)


## V3Crew: he is in her and n is still outside: here is where they go
func ramp_goal(n: String) -> Variant:
	if not on() or not _he_in() or who.has(n):
		return null
	var f := _foot(n)
	return main._ship_at + Vector3(f.x, 0, f.y)


# ------------------------------------------------------------------ walking her decks
func _left(b: Dictionary) -> float:
	var l := 0.0
	var a: Vector2 = b["p"]
	for g in b["legs"]:
		l += a.distance_to(g[1])
		a = g[1]
	return l


## the way there: [[storey, spot], ...] by the stairs, and by the ramp for a spot outside
func _way(lv: String, a: Vector2, lb: String, b: Vector2) -> Array:
	var d := _dk()
	var edge: float = main.sk.ramp_x.y
	var out := []
	if a.x < edge:                                    # on the ramp: up it first
		if b.x < edge:
			return [["main", b]]
		var top := Vector2(edge + 0.4, clampf(a.y, -2.5, 2.5))
		out.append(["main", top])
		a = top
	var end := b
	if b.x < edge:
		end = Vector2(edge + 0.4, clampf(b.y, -2.5, 2.5))
	if lv == lb:
		for p in d.path(lv, a, end):
			out.append([lv, p])
	else:
		# by the stairs, or by a ladder where that is shorter (Grigor 12-29: what he does, they do)
		var mid := d._stairs_mid()
		var ways := [[a.distance_to(mid) + mid.distance_to(end), mid, mid, {}]]
		for l in d.js["ladders"]:
			var r := LadderRide.new(l, lb == "up")
			var p0 := Vector2(r.start.x, r.start.z)
			var p1 := Vector2(r.end.x, r.end.z)
			ways.append([a.distance_to(p0) + p1.distance_to(end) + 9.0, p0, p1, l])
		ways.sort_custom(func(v, w): return v[0] < w[0])
		var x := []
		var y := []
		var by := {}
		for w in ways:
			x = d.path(lv, a, w[1])
			y = d.path(lb, w[2], end)
			by = w[3]
			if not x.is_empty() and not y.is_empty():
				break
		if x.is_empty() or y.is_empty():
			return []
		for p in x:
			out.append([lv, p])
		if not by.is_empty():
			out.append([lb, y[0], by])
		for p in y:
			out.append([lb, p])
	if b.x < edge:
		out.append(["main", b])
	return out


## one frame towards a spot; true = there. slack = near enough, loose = how far the goal may move before the way is new
func _walk_to(n: String, c: Dictionary, lv: String, to: Vector2, pace: float, delta: float, slack := 0.05, loose := 0.05) -> bool:
	var b: Dictionary = who[n]
	var cs: CaptainSprite = c["cs"]
	if b.has("ride"):
		_ride(n, b, c, delta)
		return false
	if b["tolv"] != lv or (b["to"] as Vector2).distance_to(to) > loose:
		b["to"] = to
		b["tolv"] = lv
		b["legs"] = _way(b["lv"], b["p"], lv, to) if b["lv"] != lv or (b["p"] as Vector2).distance_to(to) > slack else []
	var legs: Array = b["legs"]
	if legs.is_empty() or legs.size() == 1 and (b["p"] as Vector2).distance_to(legs[0][1]) <= slack:
		legs.clear()
		b["v"] = 0.0
		_show(n, c)
		return true
	if _seat_up(b, c, delta):
		return false
	if (legs[0] as Array).size() > 2:                # a ladder, when nobody else is on it
		var l: Dictionary = legs[0][2]
		if _ladder_free(l["id"], n):
			b["ride"] = LadderRide.new(l, legs[0][0] == "up")
			b["ride_t"] = 0.0
			b["ride_id"] = l["id"]
			_on_ladder[l["id"]] = n
			legs.pop_front()
			_ride(n, b, c, delta)
		else:
			b["v"] = 0.0
			_show(n, c)
			cs.drive(delta, 0.0, 0)
		return false
	if cs.has_meta("camp_act"):
		cs.remove_meta("camp_act")
	cs.push = 0.7
	var want := minf(pace, sqrt(2.0 * V3Crew.DECEL * 0.5 * maxf(_left(b), 0.02)))
	if crew.play.on("moves"):
		want = crew.play.moves.slowed(cs, want)
	b["v"] = move_toward(b["v"], want, (V3Crew.ACCEL if want > b["v"] else V3Crew.DECEL) * delta)
	var go: float = maxf(b["v"], 0.2) * delta
	var dir := Vector2.ZERO
	while go > 0.0 and not legs.is_empty() and (legs[0] as Array).size() == 2:
		var q: Vector2 = legs[0][1]
		var d: Vector2 = q - b["p"]
		if d.length() > 0.001:
			dir = d.normalized()
		b["lv"] = legs[0][0]
		if d.length() > go:
			b["p"] += dir * go
			go = 0.0
		else:
			b["p"] = q
			go -= d.length()
			legs.pop_front()
	if dir != Vector2.ZERO:
		cs.facing = V3Crew._turn(cs.facing, dir, delta)
	_show(n, c)
	cs.steady_gait = true
	cs.drive(delta, b["v"], 0)
	return false


## on the floor of their storey, and drawn when he can see that storey
func _show(n: String, c: Dictionary) -> void:
	var b: Dictionary = who[n]
	var p: Vector2 = b["p"]
	var nd: Node3D = c["node"]
	var y := _dk().y_at(b["lv"], p.x, p.y)
	var ramp: bool = p.x < main.sk.ramp_x.y
	if ramp:
		var w := Vector2(main._ship_at.x + p.x, main._ship_at.z + p.y)
		var he: String = _dk().level                     # (with him upstairs the floor asked for is the one he is on)
		_dk().level = "main" if he == "up" else he
		var f: float = main.sk.floor_at(p.x, 0.0, main.ship_ground.low(main.sk))
		nd.global_position = Vector3(w.x, main.ground.height_at(w.x, w.y) if is_nan(f) else maxf(main.ground.land_at(w.x, w.y), main._ship_at.y + f), w.y)
		_dk().level = he
	else:
		if is_nan(y):
			y = b.get("y", main.sk.floor_y)
		b["y"] = y
		nd.global_position = main._ship_at + Vector3(p.x, y, p.y)
	if b.has("off"):                                  # up from a seat: the same way back
		if not bool(b["there"]):
			b["off"] = (b["off"] as Vector3).move_toward(Vector3.ZERO, 1.6 * crew.get_process_delta_time())
			nd.global_position += b["off"]
			if b["off"] == Vector3.ZERO:
				b.erase("off")
	nd.visible = ramp or seen(b)


func seen(b: Dictionary) -> bool:
	if main.walk_in == null or not main.walk_in.is_inside("ship"):
		return false
	var lv: String = _dk().level if _dk().level != "" else "main"
	if b["lv"] == lv:
		return true
	return lv == "up" and _dk().zone(b["p"].x, b["p"].y, "main") == "hold"      # over the rail of the catwalk


## who a door has to open for (ShipDecks)
func walkers() -> Array:
	var out := []
	for n in who:
		var c: Dictionary = crew.home.get(n, crew.members().get(n, {}))
		if not c.is_empty() and (c["node"] as Node3D).visible and not (who[n]["legs"] as Array).is_empty():
			out.append((c["node"] as Node3D).global_position)
	return out


# ------------------------------------------------------------------ talking to them
## in words, for the crew page: where they are
func doing(n: String) -> String:
	if not who.has(n) or places(n).is_empty():
		return "aboard the ship"
	var e := _entry(n, places(n))
	return String(e[5]) if (who[n]["legs"] as Array).is_empty() else "on the way, " + String(e[5])


## their marks: tap one of them to talk, or to take them along
func markers() -> Array:
	var out := []
	if not on() or not _he_in():
		return out
	var cp: Vector3 = main.captain.global_position
	for n in crew.home:
		var nd: Node3D = crew.home[n]["node"]
		if not who.has(n) or not nd.visible or nd.global_position.distance_to(cp) > V3Crew.ORDER_R + 2.0:
			continue
		out.append({"key": "crew_" + n, "pos": nd.global_position + Vector3(0, 1.6 if String(_entry(n, places(n))[4]).begins_with("sit") else 2.0, 0), "icon": "person", "r": V3Crew.ORDER_R,
			"items": [["TALK", "crew_word:" + n, true]] + _pilot_items(n) + (crew.play.care.items(n) if crew.play.get("care") != null else []) + [["COME WITH ME", "crew:follow:" + n, false]], "node": nd, "name": n})
	return out


## Ines at her controls: what she can do with the ship while he stands there
func _pilot_items(n: String) -> Array:
	if n != "Ines":
		return []
	return main.ines_chips().map(func(c): return [c[0], c[1], false])


func word(n: String) -> String:
	var l: Array = WORDS.get(_role(n), [])
	if l.is_empty():
		return ""
	var k := int(_said.get(n, randi() % l.size()))
	_said[n] = (k + 1) % l.size()
	if who.has(n):
		who[n]["poke"] = 0.31
	crew._say(n, l[k])
	return l[k]
