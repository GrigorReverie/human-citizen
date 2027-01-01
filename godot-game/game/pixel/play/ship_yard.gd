class_name ShipYard
extends RefCounted
## The crew he has not called, round his ships (Grigor 12-31: "The squad, when it's not assigned on start, should be around
## the spaceship, which is the small one, or inside the brass, just doing whatever they're doing." "When I let them go ...
## they should go back to the rest or to the spaceship ... to be around the spaceship." "If it's only the mule that we're
## using, everybody should be visible. Nobody should be just spawning out of nothing.")
##
## One rule says where somebody belongs (base): a ship with rooms has her crew inside (ShipPosts moves them there); round
## one without (the Mule) they are all outside, at work on her, taking readings, sitting on her ramp, talking. Do the two
## stand together, some are at each. He sits down to fly: everybody goes aboard; he gets out: they come down after him.
## Whoever changes places walks there, by the ramps. Only what he can't see is moved by hand (seen()).
## Same people as everywhere: V3Crew owns them (home), here is only where they are and what they are at.
## What there is to do round a ship is data: ShipKind.yard (role -> things to do; "any" = everybody).

const STROLL := 1.45
const WALK := 1.75
const JOG := 3.6
const TOGETHER := 140.0             # m between ships: they stand together
var outside := ["Rook", "Kaia", "Odile"]      # both ships here: these are round the small one, the others in the big one
const BODY := 0.6                 # m nobody walks nearer to another
const FAR := 120.0                  # m from him the yard rests (nothing drawn, nothing walks)
const TRAVEL := 8.0                 # m/s of a long way nobody sees
const FILE := 1.7                   # m between two on a ramp
const SEAT_Y := 0.34                # a seated picture hangs from its hips
const NEAR := 1.0                   # m: nobody stands closer to another
const HOLD_UP := 9.0                # s he waits for them at most before she lifts

const WORDS := {
	"Pilot": ["I walk round her before every flight. Every one.", "Light ship, light hands. She's a joy.", "Quiet sky. I like those."],
	"Engineer": ["Panel's shut, bolts are counted. She's fine.", "She talks if you listen. Mostly she says oil.", "Give me an hour and a spare coil and I'm happy."],
	"Medic": ["Sleep, water, food. In that order, Captain.", "Sun, air, nobody bleeding. Good day so far.", "I'm watching their backs. Somebody lifts wrong every time."],
	"Loadmaster": ["Tight little hold. Everything has its place, or it walks.", "Mind the ramp, it's steeper than it looks.", "Room for more, if it pays."],
	"Field specialist": ["Something out here is still growing. I want to see it.", "This ground's older than it looks.", "One more sample, then I'm yours."],
	"Driver-mechanic": ["The legs took that last landing well.", "The rover pulls left. I'll find out why.", "She'll hold. I checked twice."],
	"Surveyor": ["The map has holes in it. I don't like holes.", "I'm getting an echo from the east. Could be rock.", "Give me a height and a horizon and I'm happy."],
}

var main: Node3D
var crew                             # V3Crew
var st := {}                         # name -> {at (ship id, "" = outside), legs, id, act, i, t, v, go, stuck, trav, late}
var _fresh := true
var _let_in := false                 # the ramp came down for them this time he sat down
var _gate := {}                      # ship id -> s till the next one may step out
var _crate: Node3D = null
var _said := {}
var _clock := 0.0
var _slept := false


func setup(m: Node3D, c) -> void:
	main = m
	crew = c


func on() -> bool:
	return main != null and crew.picks


func _role(n: String) -> String:
	return V3Crew.ROLE.get(n, "")


## a ship of his that stands here: {at, kind, use, e} or {}
func ship(id: String) -> Dictionary:
	if main._parked and main.sk.id == id:
		return {"at": main._ship_at, "kind": main.sk, "use": true, "open": main.ramp_open}
	for e in main.fleet.others:
		if e["kind"].id == id and e["up"]:
			return {"at": e["at"], "kind": e["kind"], "use": false, "open": e["open"], "e": e}
	return {}


## [ship id, aboard her?]: where n belongs now
func base(n: String) -> Array:
	var use: String = main.sk.id
	if not main._parked or main.aboard_parked or main.aloft.on or main.aloft.boarding():
		return [use, true]
	var big := ""
	var small := ""
	for s in [[main._ship_at, main.sk]] + main.fleet.standing():
		if (s[0] as Vector3).distance_to(main._ship_at) < TOGETHER:
			if s[1].decks != null and not (s[1].posts as Dictionary).is_empty():
				big = s[1].id
			elif small == "" or s[1].id == use:
				small = s[1].id
	if small == "":
		return [big if big != "" else use, true]
	if big != "" and not n in outside:
		return [big, true]
	return [small, _shelter()]


## a storm or shooting near the ships: inside with everybody
func _shelter() -> bool:
	var s = crew.play.get("storm")
	if s != null and crew.play.on("storm") and s.busy() and s.here() > 0.3:
		return true
	var cb = crew.play.get("combat")
	return cb != null and cb.in_fight() and main.captain.global_position.distance_to(main._ship_at) < 90.0


func at(n: String) -> String:
	return st.get(n, {}).get("at", main.sk.id)


## ShipPosts asks: is n one of those inside the ship in use?
func inside(n: String) -> bool:
	return not on() or at(n) == main.sk.id and (st.get(n, {}).get("legs", []) as Array).is_empty()


## she lifts: whoever belongs to him counts as aboard from now on
func all_in() -> void:
	for n in crew.home:
		if inside(n) and st.has(n):
			continue
		_tidy(n)
		(crew.home[n]["node"] as Node3D).visible = false
		_new(n, main.sk.id)


func _new(n: String, where: String) -> Dictionary:
	st[n] = {"at": where, "legs": [], "id": "", "act": {}, "i": 0, "t": 0.0, "v": 0.0, "there": false, "stuck": 0.0, "trav": 0.0, "last": "", "poke": 0.0, "up": 0.0}
	return st[n]


# ------------------------------------------------------------------ what he can see
## would he see somebody standing here now? (a little more than the screen)
func seen(p: Vector3, more := 0.06) -> bool:
	var cam: Camera3D = main.rig.camera
	var q := cam.unproject_position(p + Vector3(0, 1, 0))
	var r: Rect2 = cam.get_viewport().get_visible_rect()
	return r.grow(r.size.y * more).has_point(q)


func _hour_far() -> bool:
	return main.captain.global_position.distance_to(main._ship_at) > FAR


# ------------------------------------------------------------------ the frame
func tick(delta: float) -> void:
	if not on():
		return
	_clock += delta
	for k in _gate:
		_gate[k] = float(_gate[k]) - delta
	for n in st.keys():
		if not crew.home.has(n) and not _coming.has(n):
			_tidy(n)
			st.erase(n)
	_crate_tick()
	if not main.aboard_parked:
		_let_in = false
	if not main._parked:
		_in_the_air(delta)
		return
	var sleep := _hour_far()
	for n in crew.home:
		var c: Dictionary = crew.home[n]
		var s: Dictionary = st.get(n, {})
		var b := base(n)
		if s.is_empty():
			s = _new(n, b[0] if b[1] else "")
			if not b[1]:
				_place(n, c, b[0])
		s.erase("late")
		if sleep:
			(c["node"] as Node3D).visible = (c["node"] as Node3D).visible and s["at"] == "" and seen((c["node"] as Node3D).global_position, 0.1) if s["trav"] <= 0.0 else false
			if not (c["node"] as Node3D).visible:
				s["legs"] = []
				s["trav"] = 0.0
				s["at"] = b[0] if b[1] else ""
				s["act"] = {}
				_tidy(n)
				continue
		elif _slept and s["at"] == "" and not b[1] and not (c["node"] as Node3D).visible and s["trav"] <= 0.0:
			_place(n, c, b[0])
		_one(n, c, s, b, delta)
	_slept = sleep


func _one(n: String, c: Dictionary, s: Dictionary, b: Array, delta: float) -> void:
	var nd: Node3D = c["node"]
	if float(s["trav"]) > 0.0:
		_travel(n, c, s, b, delta)
		return
	if not (s["legs"] as Array).is_empty():
		_walk_legs(n, c, s, delta)
		return
	if s["at"] != "":
		if b[1] and b[0] == s["at"] or not _may_leave(s["at"]):
			_aboard(n, c, s, delta)
			return
		_step_out(n, c, s, delta)
		return
	var sh := ship(b[0])
	if sh.is_empty():
		return
	var far: float = Vector2(nd.global_position.x - sh["at"].x, nd.global_position.z - sh["at"].z).length()
	if far > 70.0 and not seen(nd.global_position, 0.1):      # a long way home that nobody sees
		_tidy(n)
		nd.visible = false
		s["trav"] = (far - 30.0) / TRAVEL
		return
	nd.visible = true
	if b[1]:
		_go_aboard(n, c, s, sh, delta)
	elif far > 40.0:
		_tidy(n)
		var g := _foot(sh, n)
		_go(n, c, s, sh["at"] + Vector3(g.x - 4.0, 0, g.y + 5.0), JOG if far > 55.0 else WALK, delta, 2.0)
	else:
		_live(n, c, s, sh, delta)


## on the ground they are there; she lifts, and whoever didn't make it stands clear of the blast till he can't see them any
## more. Then they count as aboard like the rest: he never flies off without his crew
func _in_the_air(delta: float) -> void:
	for n in crew.home:
		var c: Dictionary = crew.home[n]
		var nd: Node3D = c["node"]
		var s: Dictionary = st.get(n, {})
		if s.is_empty():
			s = _new(n, main.sk.id)
		if s["at"] == "" and nd.visible and seen(nd.global_position, 0.1) and float(s["trav"]) <= 0.0:
			s["legs"] = []
			_tidy(n)
			var o: Vector3 = main.ship.global_position if main.ship != null else main._ship_at
			var away := Vector2(nd.global_position.x - o.x, nd.global_position.z - o.z)
			if away.length() < main.sk.half.size.x * 0.5 + 12.0 and not s.get("late", false):
				var g: Vector3 = o + Vector3(away.normalized().x, 0, away.normalized().y) * (main.sk.half.size.x * 0.5 + 14.0)
				_go(n, c, s, g, V3Crew.RUN, delta, 1.0)
			else:
				s["late"] = true
				c["cs"].facing = V3Crew._turn(c["cs"].facing, -away.normalized(), delta)
				c["cs"].drive(delta, 0.0, 1)
			continue
		_tidy(n)
		s["at"] = main.sk.id
		s["legs"] = []
		s["act"] = {}
		s["trav"] = 0.0
		nd.visible = false


## is somebody still on their way in? (she waits for them a moment before the ramp comes up)
func boarding() -> bool:
	if not on() or not main._parked:
		return false
	for n in crew.home:
		var s: Dictionary = st.get(n, {})
		if s.is_empty() or float(s["trav"]) > 0.0 or at(n) != "" and at(n) != main.sk.id:
			continue
		if s["at"] == "" or not (s["legs"] as Array).is_empty():
			return true
	return false


# ------------------------------------------------------------------ in and out by the ramps
func _seat(kd: ShipKind, n: String) -> Vector2:
	var i := maxi(V3Crew.SLOT.keys().find(n), 0)
	var p: Vector3 = kd.crew_at[i % kd.crew_at.size()] if not kd.crew_at.is_empty() else Vector3(kd.ramp_x.y + 4.0, 0, 0)
	return Vector2(p.x, p.z)


func _foot(sh: Dictionary, n: String) -> Vector2:
	var kd: ShipKind = sh["kind"]
	return Vector2(kd.crew_foot.x, kd.crew_foot.z + (float(V3Crew.SLOT.get(n, 0.0)) * kd.crew_gap if kd.big else 0.0))


## the straight steps between the foot of her ramp and their place in her
func _legs(sh: Dictionary, n: String) -> Array:
	var kd: ShipKind = sh["kind"]
	var f := _foot(sh, n)
	if kd.big:
		return [f, Vector2(kd.ramp_x.y + 1.0, f.y), Vector2(kd.ramp_x.y + 8.0, f.y)]      # well under her roof
	var q := _seat(kd, n)
	return [f, Vector2(kd.ramp_x.y + 0.4, f.y), Vector2(q.x, 0.0), q]


## may they come out of her now? Her ramp has to be down (it is lowered for them), and he out of the way
func _may_leave(id: String) -> bool:
	var sh := ship(id)
	if sh.is_empty():
		return false
	if sh["use"]:
		if not main.captain.visible or sh["kind"].decks == null and main.in_ship(main.captain.global_position) != "":
			return false
		if not main.ramp_open:
			if main._ramp_move <= 0.0 and not main.auto_busy():
				main.ramp_toggle(true)
			return false
		return true
	if not sh["open"]:
		_lower(sh["e"])
		return false
	return true


## the ramp of a ship that is not in use comes down for them (ShipFleet draws her)
func _lower(e: Dictionary) -> void:
	e["shut"] = move_toward(float(e["shut"]), 0.0, main.get_process_delta_time() / main.RAMP_TIME)
	if e["kind"].pose(e["shut"], e["pods"]) != e["pose"]:
		main.fleet._draw(e)
	if float(e["shut"]) <= 0.0:
		e["open"] = true


func _step_out(n: String, c: Dictionary, s: Dictionary, delta: float) -> void:
	var sh := ship(s["at"])
	if sh["use"] and crew.posts.on() and crew.posts.has(n):
		if crew.posts.go_out(n, c, delta):          # through her rooms and down the ramp on their own way
			s["at"] = ""
			s["act"] = {}
		return
	if float(_gate.get(s["at"], 0.0)) > 0.0:
		_aboard(n, c, s, delta)
		return
	_gate[s["at"]] = 1.3 if not sh["kind"].big else 0.6
	var l := _legs(sh, n)
	l.reverse()
	_put(c, sh, l[0])
	s["id"] = s["at"]
	s["legs"] = l.slice(1)
	s["out"] = true


func _go_aboard(n: String, c: Dictionary, s: Dictionary, sh: Dictionary, delta: float) -> void:
	_tidy(n)
	s["act"] = {}
	var nd: Node3D = c["node"]
	var f := _foot(sh, n)
	var g: Vector3 = sh["at"] + Vector3(f.x, 0, f.y)
	var d := Vector2(g.x - nd.global_position.x, g.z - nd.global_position.z).length()
	if not sh["open"]:
		if sh["use"]:
			if not _let_in and main._ramp_move <= 0.0 and not main.auto_busy():
				_let_in = true
				main.ramp_toggle(true)
		else:
			_lower(sh["e"])
	# a narrow ramp takes one after the other: the rest wait in a loose half ring behind its foot
	if sh["kind"].zone(nd.global_position.x - sh["at"].x, nd.global_position.z - sh["at"].z, "") == "ramp" and sh["open"] and not (sh["use"] and crew.posts.on()):
		s["id"] = sh["kind"].id                      # was sitting on it
		s["legs"] = _legs(sh, n).slice(1)
		s["out"] = false
		return
	var room := true
	var wait := Vector2(-1.6, 0.0)
	var k := 0
	for m in crew.home:
		if m == n or not st.has(m):
			continue
		var o: Dictionary = st[m]
		var on: Vector3 = crew.home[m]["node"].global_position
		if o["id"] == sh["kind"].id and not (o["legs"] as Array).is_empty() and on.distance_to(nd.global_position) < FILE:
			room = false
		if o["at"] == "" and (o["legs"] as Array).is_empty() and _dist(on, g) < d - 0.01:
			k += 1
	if k > 0 or not sh["open"] or not room:
		wait = Vector2.from_angle(PI + 0.55 * (((k + 1) >> 1) * (1 if k % 2 == 0 else -1))) * (1.5 + 0.35 * k)
		if d < 7.0 or not sh["open"]:
			g += Vector3(wait.x, 0, wait.y)
	elif d < 1.2:
		if sh["use"] and crew.posts.on():
			s["at"] = sh["kind"].id
			crew.posts.take(n, nd)
			return
		s["id"] = sh["kind"].id
		s["legs"] = _legs(sh, n)
		s["out"] = false
		return
	if _go(n, c, s, g, JOG if main.aboard_parked or _dist(nd.global_position, g) > 25.0 or _shelter() else WALK, delta, 0.5):
		_face(c, sh["at"] - nd.global_position, delta)
		c["cs"].drive(delta, 0.0, 0)


static func _dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _put(c: Dictionary, sh: Dictionary, l: Vector2) -> void:
	var nd: Node3D = c["node"]
	var kd: ShipKind = sh["kind"]
	var h: float = sh["at"].y + kd.floor_at(l.x, l.y, main.ship_ground.low(kd))
	var g: float = main.ground.land_at(sh["at"].x + l.x, sh["at"].z + l.y)
	nd.global_position = Vector3(sh["at"].x + l.x, g if is_nan(h) else maxf(h, g), sh["at"].z + l.y)
	# under her roof he sees nobody, but with the roof off everybody
	nd.visible = l.x < kd.ramp_x.y + 0.6 or sh["use"] and main.walk_in != null and main.walk_in.is_inside("ship")


func _walk_legs(n: String, c: Dictionary, s: Dictionary, delta: float) -> void:
	var sh := ship(s["id"])
	var nd: Node3D = c["node"]
	if sh.is_empty():
		s["legs"] = []
		return
	var legs: Array = s["legs"]
	var p := Vector2(nd.global_position.x - sh["at"].x, nd.global_position.z - sh["at"].z)
	var want := (WALK + 0.35) if s.get("out", false) else (JOG - 0.6 if main.aboard_parked else WALK)
	var d: Vector2 = (legs[0] as Vector2) - p
	# somebody close ahead on the ramp: wait
	for m in crew.home:
		var o: Dictionary = st.get(m, {})
		if m == n or o.is_empty() or o["id"] != s["id"] or (o["legs"] as Array).is_empty():
			continue
		var v: Vector3 = crew.home[m]["node"].global_position - nd.global_position
		var q := Vector2(v.x, v.z)
		if q.length() < 1.15 and q.dot(d) > 0.0 and (o["legs"] as Array).size() <= legs.size():
			want = 0.0
	s["v"] = move_toward(float(s["v"]), want, (V3Crew.ACCEL if want > s["v"] else V3Crew.DECEL) * delta)
	var go: float = s["v"] * delta
	var cs: CaptainSprite = c["cs"]
	if d.length() > 0.02:
		cs.facing = V3Crew._turn(cs.facing, d.normalized(), delta)
	if d.length() <= maxf(go, 0.04):
		p = legs.pop_front()
	else:
		p += d.normalized() * go
	_put(c, sh, p)
	cs.push = 0.7
	cs.steady_gait = true
	cs.drive(delta, s["v"], 0)
	if legs.is_empty():
		s["at"] = "" if s.get("out", false) else s["id"]
		s["act"] = {}
		s["id"] = ""
		s["i"] = 0


## aboard: in the big one ShipPosts has them; on the small one's seats he sees them with her roof off
func _aboard(n: String, c: Dictionary, s: Dictionary, delta: float) -> void:
	var nd: Node3D = c["node"]
	var sh := ship(s["at"])
	if sh.is_empty() or not sh["use"]:
		nd.visible = false
	elif crew.posts.on():
		return
	else:
		crew._ride(n, c, delta)


# ------------------------------------------------------------------ long ways nobody sees
func _travel(n: String, c: Dictionary, s: Dictionary, b: Array, delta: float) -> void:
	var nd: Node3D = c["node"]
	nd.visible = false
	s["trav"] = float(s["trav"]) - delta
	if float(s["trav"]) > 0.0:
		return
	s["trav"] = 0.0
	var sh := ship(b[0])
	if sh.is_empty():
		s["at"] = main.sk.id
		return
	var here := nd.global_position
	var p := _unseen_spot(sh["at"], here)
	if p == Vector3.INF:
		if b[1]:
			s["at"] = b[0]
		else:
			_place(n, c, b[0])
		return
	nd.global_position = p
	nd.visible = true


## open ground out of his sight, on the way from `from` to `to`, as near to `to` as it can be (INF: `to` itself is unseen)
func _unseen_spot(to: Vector3, from: Vector3) -> Vector3:
	if not seen(to) and _dist(to, main.captain.global_position) > 60.0:
		return Vector3.INF
	var a := Vector2(from.x - to.x, from.z - to.z).angle()
	for r in range(26, 170, 6):
		for t in [0.0, 0.35, -0.35, 0.8, -0.8]:
			var q := to + Vector3(cos(a + t) * r, 0, sin(a + t) * r)
			q.y = main.ground.height_at(q.x, q.z)
			if not seen(q) and crew._open(q) and crew._open(q + Vector3(0.8, 0, 0)) and crew._open(q + Vector3(-0.8, 0, 0)):
				return q
	return to + Vector3(cos(a), 0, sin(a)) * 60.0


# ------------------------------------------------------------------ those he calls and lets go (V3Crew.join, release)
var _coming := {}                    # name -> true: with him by now, still on the way out of a ship or a long way off


## he calls n: from where they are, on their own feet. Seconds till they are in sight (0 = they are)
func called(n: String, c: Dictionary) -> float:
	var s: Dictionary = st.get(n, {})
	if s.is_empty():
		s = _new(n, base(n)[0] if base(n)[1] else "")
	_tidy(n)
	s["act"] = {}
	var nd: Node3D = c["node"]
	var cp: Vector3 = main.captain.global_position
	var from: Vector3 = nd.global_position
	if s["at"] != "" and not ship(s["at"]).is_empty():
		from = ship(s["at"])["at"]
	var d := _dist(from, cp)
	if d > 90.0 and not seen(from) and not seen(nd.global_position):
		nd.global_position = Vector3(from.x, nd.global_position.y, from.z)
		s["at"] = ""
		s["legs"] = []
		s["trav"] = clampf((d - 40.0) / TRAVEL, 2.0, 40.0)
		_coming[n] = true
		return float(s["trav"])
	if crew.posts.on() and crew.posts.has(n):
		st.erase(n)                          # ShipPosts walks them out with him
		return 0.0
	if s["at"] == "" and (s["legs"] as Array).is_empty():
		var sh := _on_ramp_of(nd.global_position)
		if sh.is_empty():
			st.erase(n)
			return 0.0
		var x: float = nd.global_position.x - sh["at"].x       # up from her ramp's edge, down the middle of it
		s["id"] = sh["kind"].id
		s["legs"] = [Vector2(x - 0.5, 0.0), _foot(sh, n)]
		s["out"] = true
	_coming[n] = true
	return 0.0


## true = still on the way out to him; this moved them (V3Crew leaves them alone till they are out)
func bring(n: String, c: Dictionary, delta: float) -> bool:
	if not _coming.has(n):
		return false
	var s: Dictionary = st.get(n, {})
	if s.is_empty() or not main._parked:
		_coming.erase(n)
		return false
	if float(s["trav"]) > 0.0:
		s["trav"] = float(s["trav"]) - delta
		c["node"].visible = false
		if float(s["trav"]) > 0.0:
			return true
		var cp: Vector3 = main.captain.global_position
		var p := _unseen_spot(cp, c["node"].global_position)
		if p != Vector3.INF:
			c["node"].global_position = p
		c["node"].visible = true
	elif not (s["legs"] as Array).is_empty():
		if not s.get("out", false):              # half way in: turn round
			s["out"] = true
			s["legs"] = [_foot(ship(s["id"]), n)]
		_walk_legs(n, c, s, delta)
		return true
	elif s["at"] != "":
		if _may_leave(s["at"]):
			_step_out(n, c, s, delta)
		return true
	_coming.erase(n)
	st.erase(n)
	return false


## the way from p to `to` crosses a ramp: first to beside its foot
func _round_ramp(p: Vector3, to: Vector3) -> Vector3:
	for e in [[main._ship_at, main.sk]] + main.fleet.standing():
		var kd: ShipKind = e[1]
		var a := Vector2(p.x - e[0].x, p.z - e[0].z)
		var foot := Vector2(kd.crew_foot.x, 0.0)
		if a.distance_to(foot) > 14.0:
			continue
		var b := Vector2(to.x - e[0].x, to.z - e[0].z)
		for i in 16:
			var q := a.lerp(b, float(i + 1) / 16.0)
			if kd.zone(q.x, q.y, "") == "ramp":
				if a.x < kd.ramp_x.x - 0.4:          # behind it: past the corner on the side where they're going
					return e[0] + Vector3(kd.ramp_x.x - 1.2, p.y, kd.ramp_z.y + 1.0 if b.y > 0.0 else kd.ramp_z.x - 1.0)
				return e[0] + Vector3(kd.ramp_x.x - 1.2, p.y, clampf(a.y, kd.ramp_z.x - 1.0, kd.ramp_z.y + 1.0))
	return to


## the ship on whose ramp that is, or {}
func _on_ramp_of(p: Vector3) -> Dictionary:
	for s in [[main._ship_at, main.sk]] + main.fleet.standing():
		if s[1].zone(p.x - s[0].x, p.z - s[0].z, "") == "ramp":
			return ship(s[1].id)
	return {}


## he lets n go: from where they stand (aboard = they are in the ship in use)
func let_go(n: String, aboard: bool) -> void:
	_coming.erase(n)
	_new(n, main.sk.id if aboard else "")


# ------------------------------------------------------------------ round a ship without rooms
## things to do for n there: {k: what kind, w: in words, go: [[x, z, facing, how, seconds], ...]}
func _choices(n: String, sh: Dictionary) -> Array:
	var y: Dictionary = sh["kind"].yard
	var out: Array = []
	for a in y.get(_role(n), []) + y.get("any", []):
		out.append(a)
	var o: Vector3 = sh["at"]
	# the rover stands near: Rook looks after her
	var rv = crew.rover()
	if n == "Rook" and rv != null and not rv.aboard and rv.visible and _dist(rv.position, o) < 45.0 and main.in_ship(rv.position) == "":
		var r: Vector3 = rv.to_global(Vector3(1.1, 0, 2.5))
		var f: Vector3 = rv.position - r
		out.append({"k": "rover", "w": "looking over the rover", "go": [[r.x - o.x, r.z - o.z, Vector2(f.x, f.z), "work", 26.0]]})
	# the other ship stands beside her: things go from one to the other
	if n == "Odile":
		for e in [[main._ship_at, main.sk]] + main.fleet.standing():
			if e[1].decks != null and _dist(e[0], o) < 80.0:
				var t: Vector3 = e[0] + e[1].crew_foot
				var kd: ShipKind = sh["kind"]
				out.append({"k": "carry", "w": "carrying a crate over to the %s" % e[1].title, "go": [[kd.crew_foot.x - 0.6, 0.9, Vector2(1, 0), "lift", 1.6],
					[t.x - o.x - 1.0, t.z - o.z + 1.5, Vector2(1, 0), "carry", 1.0], [t.x - o.x - 3.0, t.z - o.z + 3.0, Vector2(1, -0.4), "stand", 6.0]]})
	# free ground a little way out: readings and samples
	if n in ["Kaia", "Mira"]:
		for k in 8:
			var a := randf_range(0.5, 2.9) + (0.0 if k < 6 else 2.0)
			var r2 := randf_range(11.0, 17.0) if n == "Kaia" else randf_range(9.0, 14.0)
			var q := Vector2(cos(a), sin(a)) * r2
			if not crew._open(o + Vector3(q.x, 0, q.y)):
				continue
			if n == "Kaia":
				out.append({"k": "read", "w": "taking readings", "go": [[q.x, q.y, q.normalized(), "read", 22.0], [q.x + 2.6, q.y + 1.4, q.normalized().rotated(0.7), "read", 14.0]]})
			else:
				out.append({"k": "sample", "w": "taking ground samples", "go": [[q.x, q.y, q.normalized(), "sample", 24.0], [q.x - 1.8, q.y + 1.2, q.normalized().rotated(-0.8), "sample", 16.0]]})
			break
	# somebody who stands about: a talk
	for m in crew.home:
		var os: Dictionary = st.get(m, {})
		if m == n or os.is_empty() or os["at"] != "" or not bool(os["there"]) or os.has("chat") or float(os["t"]) < 5.0 or os["act"].get("k", "") == "talk":
			continue
		var how: String = _leg(os)[3] if not _leg(os).is_empty() else ""
		if how in ["lift", "carry"] or how.begins_with("sit"):
			continue
		var p: Vector3 = crew.home[m]["node"].global_position
		var best := Vector2.INF
		for k in 8:
			var q2 := Vector2.from_angle(TAU * k / 8.0) * 1.35
			var w := p + Vector3(q2.x, 0, q2.y)
			if crew._open(w) and (best == Vector2.INF or _dist(w, crew.home[n]["node"].global_position) < best.distance_to(Vector2(crew.home[n]["node"].global_position.x, crew.home[n]["node"].global_position.z))):
				best = Vector2(w.x, w.z)
		if best != Vector2.INF:
			out.append({"k": "talk", "w": "talking with %s" % m, "with": m, "go": [[best.x - o.x, best.y - o.z, Vector2(p.x - best.x, p.z - best.y), "chat", randf_range(16.0, 30.0)]]})
	return out


func _leg(s: Dictionary) -> Array:
	var g: Array = s["act"].get("go", [])
	return g[s["i"]] if int(s["i"]) < g.size() else []


## something else than last time, where nobody is
func _pick(n: String, s: Dictionary, sh: Dictionary) -> void:
	var l := _choices(n, sh)
	l.shuffle()
	l.sort_custom(func(a, b): return _weight(a, s) > _weight(b, s))
	s["i"] = 0
	s["there"] = false
	for a in l:
		if a["k"] == s["last"]:
			continue
		if _free(n, a, sh):
			s["act"] = a
			s["last"] = a["k"]
			return
	s["act"] = {"k": "wait", "w": "by the %s" % sh["kind"].title, "go": [[sh["kind"].crew_foot.x - 3.0 - float(V3Crew.EVERYONE.find(n)) * 0.6, 3.0 + float(V3Crew.EVERYONE.find(n)) * 1.2, Vector2(1, -0.4), "stand", 8.0]]}
	s["last"] = "wait"


func _weight(a: Dictionary, s: Dictionary) -> float:
	if not a.has("_w") or a.get("_for", "") != str(s["last"]):
		a["_w"] = randf() + (0.35 if a["k"] in ["carry", "read", "sample", "rover"] else 0.0)
		a["_for"] = str(s["last"])
	return a["_w"]


func _free(n: String, a: Dictionary, sh: Dictionary) -> bool:
	for g in a["go"]:
		var p := Vector2(g[0], g[1])
		var w: Vector3 = sh["at"] + Vector3(p.x, 0, p.y)
		if not String(g[3]).begins_with("sit") and not crew._open(w):
			return false
		for m in crew.home:
			var o: Dictionary = st.get(m, {})
			if m == n or o.is_empty() or o["at"] != "" or m == a.get("with", ""):
				continue
			var lg := _leg(o)
			if not lg.is_empty() and p.distance_to(Vector2(lg[0], lg[1])) < 2.0:
				return false
			if a["k"] == "sit" and o["act"].get("k", "") == "sit" and lg.is_empty():
				return false
	return true


## on the spot at once (a new game, a load, he comes back from far off): nobody is looking
func _place(n: String, c: Dictionary, id: String) -> void:
	var s: Dictionary = st[n]
	var sh := ship(id)
	if sh.is_empty():
		s["at"] = main.sk.id
		return
	s["at"] = ""
	s["legs"] = []
	for k in 6:
		_pick(n, s, sh)
		if not s["act"]["k"] in ["carry", "talk"]:
			break
	var g := _leg(s)
	var nd: Node3D = c["node"]
	var w: Vector3 = sh["at"] + Vector3(g[0], 0, g[1])
	nd.global_position = Vector3(w.x, main.ground.height_at(w.x, w.z), w.z)
	nd.visible = true
	s["there"] = true
	s["t"] = float(g[4]) * randf_range(0.3, 1.0)
	c["cs"].facing = (g[2] as Vector2).normalized()


func _live(n: String, c: Dictionary, s: Dictionary, sh: Dictionary, delta: float) -> void:
	if s["act"].is_empty():
		_pick(n, s, sh)
	var g := _leg(s)
	if g.is_empty():
		_tidy(n)
		s["act"] = {}
		return
	var nd: Node3D = c["node"]
	var how: String = g[3]
	var o: Vector3 = sh["at"]
	if not bool(s["there"]):
		var sit := how.begins_with("sit")
		var to: Vector3 = o + Vector3(g[0], 0, g[1])
		if sit:
			# her ramp's edge: to beside its foot, then up it
			to = o + Vector3(sh["kind"].crew_foot.x, 0, 0) if float(s["up"]) == 0.0 else to
		var got := false
		if sit and float(s["up"]) > 0.0:
			got = _straight(n, c, s, to, STROLL, delta)
		else:
			got = _go(n, c, s, to, WALK * 0.8 if how == "carry" else STROLL if s["act"]["k"] in ["round", "read", "sample"] else WALK, delta, 0.35 if sit or how == "carry" else 0.3)
		if sit and got and float(s["up"]) == 0.0:
			s["up"] = 1.0
			return
		if not got:
			if float(s["stuck"]) > 5.0:             # can't get there: something else then
				_tidy(n)
				s["act"] = {}
				s["stuck"] = 0.0
				s["up"] = 0.0
			return
		s["there"] = true
		s["t"] = float(g[4]) * randf_range(0.8, 1.25)
		s["beat"] = randf_range(1.0, 3.0)
	s["t"] = float(s["t"]) - delta
	if float(s["t"]) > 0.0:
		_pose(n, c, s, sh, g, delta)
		return
	var cs: CaptainSprite = c["cs"]
	if how == "lift":
		cs.set_meta("carrying", "crate")
	elif how == "carry":
		if cs.has_meta("carrying"):
			cs.remove_meta("carrying")
	if how.begins_with("sit"):
		if not _straight(n, c, s, o + Vector3(sh["kind"].crew_foot.x, 0, 0), STROLL, delta):
			return
		s["up"] = 0.0
	if s["act"].has("with"):
		st.get(s["act"]["with"], {}).erase("chat")
	if cs.has_meta("camp_act"):
		cs.remove_meta("camp_act")
	cs.push = 0.7
	s["i"] = int(s["i"]) + 1
	s["there"] = false


func _face(c: Dictionary, d, delta: float) -> void:
	var v: Vector2 = d if d is Vector2 else Vector2(d.x, d.z)
	if v.length() > 0.01:
		c["cs"].facing = V3Crew._turn(c["cs"].facing, v.normalized(), delta)


## at it: a held pose, and small things in between
func _pose(n: String, c: Dictionary, s: Dictionary, sh: Dictionary, g: Array, delta: float) -> void:
	var cs: CaptainSprite = c["cs"]
	var nd: Node3D = c["node"]
	var how: String = g[3]
	var face: Vector2 = g[2]
	var cap: Node3D = main.captain
	var near := _dist(cap.global_position, nd.global_position) if cap.visible else INF
	s["poke"] = minf(float(s["poke"]) + delta, 6.0) if near < 2.4 else 0.0 if near > 4.0 else float(s["poke"])
	var look: bool = float(s["poke"]) > 0.3 and float(s["poke"]) < 5.0
	var stance := 0
	var held := ""
	var small: Array = []
	if how.begins_with("sit") and cs.has_held("sit"):
		if cs.has_meta("camp_act"):
			cs.remove_meta("camp_act")
		var w: Vector3 = sh["at"] + Vector3(g[0], 0, g[1])
		nd.global_position = Vector3(w.x, main.ground.height_at(w.x, w.z) - SEAT_Y + 0.06, w.z)
		cs.push = 1.2
		_face(c, face, delta)
		cs.play("sit")
		cs.advance(delta, 0.0)
		return
	cs.push = 0.7
	if s.has("chat"):                                # somebody came over
		var o: Dictionary = st.get(s["chat"], {})
		if o.is_empty() or o["act"].get("with", "") != n or not bool(o["there"]):
			s.erase("chat")
		else:
			face = _to(nd, crew.home[s["chat"]]["node"])
			held = "talk" if int(_clock / 3.4) % 2 == 0 else ""
			s["t"] = maxf(float(s["t"]), 2.0)
			small = ["point"] if held == "" else []
	elif how == "chat":
		var m: String = s["act"]["with"]
		var o2: Dictionary = st.get(m, {})
		if o2.is_empty() or o2["at"] != "" or not crew.home.has(m) or not bool(o2["there"]):
			s["t"] = 0.0
			return
		o2["chat"] = n
		face = _to(nd, crew.home[m]["node"])
		held = "talk" if int(_clock / 3.4) % 2 == 1 else ""
	elif how == "kneel":
		stance = 1
	elif how in ["work", "rest", "talk"]:
		held = how
	elif how == "sample":
		held = "work" if fmod(_clock + hash(n) % 7, 9.0) < 6.5 else ""
		small = ["pickup"]
	elif how == "read":
		small = ["press", "press", "point"]
	elif how == "lift":
		small = ["pickup"]
	elif how == "drink":
		small = ["drink"]
	elif how == "look":
		small = ["point", "press"]
	if look and held != "talk":
		_face(c, _to(nd, cap), delta)
		held = ""
		stance = 0
		small = []
	else:
		_face(c, face, delta)
	if held != "":
		cs.set_meta("camp_act", held)
	elif cs.has_meta("camp_act"):
		cs.remove_meta("camp_act")
	s["beat"] = float(s.get("beat", 2.0)) - delta
	if float(s["beat"]) <= 0.0 and held == "" and not small.is_empty() and crew.play.on("moves"):
		crew.play.moves.once(cs, small.pick_random())
		s["beat"] = randf_range(3.5, 8.0) if how != "lift" else 9.0
	nd.global_position.y = main.ground.height_at(nd.global_position.x, nd.global_position.z)
	cs.drive(delta, 0.0, stance)


static func _to(a: Node3D, b: Node3D) -> Vector2:
	return Vector2(b.global_position.x - a.global_position.x, b.global_position.z - a.global_position.z)


## hands empty, on their feet
func _tidy(n: String) -> void:
	var c: Dictionary = crew.home.get(n, crew.members().get(n, {}))
	if c.is_empty():
		return
	var cs: CaptainSprite = c["cs"]
	for k in ["camp_act", "carrying"]:
		if cs.has_meta(k):
			cs.remove_meta(k)
	cs.push = 0.7
	var s: Dictionary = st.get(n, {})
	s["up"] = 0.0
	s.erase("chat")
	s["there"] = false


# ------------------------------------------------------------------ walking
## one frame straight to a point (on her ramp): true = there
func _straight(n: String, c: Dictionary, s: Dictionary, to: Vector3, pace: float, delta: float) -> bool:
	var nd: Node3D = c["node"]
	var cs: CaptainSprite = c["cs"]
	var d := Vector2(to.x - nd.global_position.x, to.z - nd.global_position.z)
	if d.length() < 0.06:
		s["v"] = 0.0
		return true
	cs.push = 0.7
	s["v"] = move_toward(float(s["v"]), minf(pace, sqrt(4.0 * d.length())), V3Crew.ACCEL * delta)
	var m := d.normalized() * minf(s["v"] * delta, d.length())
	var q := nd.global_position + Vector3(m.x, 0, m.y)
	for o in _others(n):                          # somebody in the way: a moment for them to walk on
		if _dist(q, o) < BODY and _dist(q, o) < _dist(nd.global_position, o) and float(s["stuck"]) < 4.0:
			s["v"] = 0.0
			s["stuck"] = float(s["stuck"]) + delta
			cs.drive(delta, 0.0, 0)
			return false
	s["stuck"] = maxf(float(s["stuck"]) - delta * 0.5, 0.0)
	nd.global_position = q
	nd.global_position.y = main.ground.height_at(nd.global_position.x, nd.global_position.z)
	_face(c, d, delta)
	cs.steady_gait = true
	cs.drive(delta, s["v"], 0)
	return false


## one frame towards a place out in the open, round what is in the way: true = there
func _go(n: String, c: Dictionary, s: Dictionary, to: Vector3, pace: float, delta: float, stop: float) -> bool:
	var nd: Node3D = c["node"]
	var cs: CaptainSprite = c["cs"]
	if cs.has_meta("camp_act"):
		cs.remove_meta("camp_act")
	cs.push = 0.7
	to = crew._open_near(to)
	var p := nd.global_position
	var whole := _dist(p, to)
	if whole <= stop:
		s["v"] = 0.0
		s["stuck"] = 0.0
		nd.global_position.y = main.ground.height_at(p.x, p.z)
		return true
	var id := "home_" + n
	# nobody cuts across a ship's ramp (they'd get caught between it and her hull): off it by its foot, and round that
	var on := _on_ramp_of(p)
	if not on.is_empty():
		to = on["at"] + Vector3(on["kind"].crew_foot.x, 0, p.z - on["at"].z)
		whole = _dist(p, to)
	else:
		to = _round_ramp(p, to)
	var next: Vector3 = main.walker().steer(id, p, to, delta) if whole > 1.2 and on.is_empty() else to
	var d := Vector2(next.x - p.x, next.z - p.z)
	var left: float = d.length() + (main.walker().beyond(id) if next.distance_to(to) > 0.3 else 0.0)
	var want := minf(pace, sqrt(2.0 * V3Crew.DECEL * 0.4 * maxf(left - stop * 0.5, 0.03)))
	if crew.play.on("surface"):
		want = crew.play.surface.slowed(p, want)
	if crew.play.on("moves"):
		want = crew.play.moves.slowed(cs, want)
	s["v"] = move_toward(float(s["v"]), want, (V3Crew.ACCEL if want > s["v"] else V3Crew.DECEL) * delta)
	var round_them := _others(n)
	var sep := _apart(round_them, n, p)
	var moved := false
	if d.length() > 0.01:
		for turn in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var dd := d.normalized().rotated(turn)
			var q := p + Vector3(dd.x, 0, dd.y) * minf(s["v"] * delta, d.length()) + Vector3(sep.x, 0, sep.y) * delta
			for o in round_them:                  # never through anybody: round them, always the same way
				var v := Vector2(q.x - o.x, q.z - o.z)
				if v.length() < BODY and _dist(p, o) > 0.02:
					var w := Vector2(p.x - o.x, p.z - o.z).normalized()
					var slide := w.rotated(minf(s["v"] * delta / BODY, 0.2)) * maxf(minf(BODY, _dist(p, o) + delta), 0.05)
					q = Vector3(o.x + slide.x, q.y, o.z + slide.y)
					break
			if not on.is_empty() or crew._open(q) and _on_ramp_of(q).is_empty() or float(s["stuck"]) > 9.0:
				nd.global_position = q
				_face(c, dd, delta)
				moved = true
				break
	if not moved:
		s["v"] = 0.0
	var made := _dist(p, nd.global_position)
	s["stuck"] = maxf(float(s["stuck"]) - delta * 2.0, 0.0) if made > 0.3 * delta else float(s["stuck"]) + delta
	nd.global_position.y = main.ground.height_at(nd.global_position.x, nd.global_position.z)
	if main.get("trail") != null:
		main.trail.feet("crew_" + n, nd.global_position, nd.global_position.y, nd.visible and main.in_ship(nd.global_position) == "")
	cs.steady_gait = true
	cs.drive(delta, s["v"], 0)
	return false


## everybody n could walk into out there
func _others(n: String) -> Array:
	var l: Array = []
	for m in crew.home:
		if m != n and at(m) == "" and crew.home[m]["node"].visible:
			l.append(crew.home[m]["node"].global_position)
	for m in crew.members():
		if crew.members()[m]["node"].visible:
			l.append(crew.members()[m]["node"].global_position)
	if main.captain.visible:
		l.append(main.captain.global_position)
	return l


func _apart(l: Array, n: String, p: Vector3) -> Vector2:
	var push := Vector2.ZERO
	for o in l:
		var v := Vector2(p.x - o.x, p.z - o.z)
		if v.length() < NEAR:
			push += (v.normalized() if v.length() > 0.02 else Vector2.from_angle(float(hash(n) % 628) / 100.0)) * (NEAR - v.length()) * 2.4
	return push


# ------------------------------------------------------------------ the crate Odile carries (the same crate as the cargo runs)
func _crate_tick() -> void:
	var who := ""
	for n in crew.home:
		if crew.home[n]["cs"].has_meta("carrying") and crew.home[n]["node"].visible:
			who = n
	if who == "":
		if _crate != null:
			_crate.visible = false
		return
	if _crate == null:
		_crate = crew.play.cargo._one_crate("yard_crate")
	_crate.visible = true
	var cs: CaptainSprite = crew.home[who]["cs"]
	var f := cs.facing.normalized()
	var near: Vector3 = main.rig.camera.global_basis.z * (1.6 if f.dot(Vector2(-0.707, 0.707)) > -0.3 else -0.3)
	_crate.position = crew.home[who]["node"].global_position + Vector3(f.x, 0.0, f.y) * 0.42 + near + Vector3(0, 0.78, 0)


# ------------------------------------------------------------------ in words, and talking to them
func doing(n: String) -> String:
	var s: Dictionary = st.get(n, {})
	if s.is_empty() or not on():
		return "aboard the ship"
	if float(s["trav"]) > 0.0:
		return "on the way back to the ship"
	var id: String = s["at"]
	if id != "":
		var sh := ship(id)
		if not sh.is_empty() and sh["use"] and crew.posts.on():
			return crew.posts.doing(n)
		return "aboard the %s" % ShipKind.by_id(id).title
	var w: String = s["act"].get("w", "")
	return w if w != "" else "walking to the ship"


func markers() -> Array:
	var out := []
	if not on() or not main._parked or not main.captain.visible:
		return out
	var cp: Vector3 = main.captain.global_position
	for n in crew.home:
		var nd: Node3D = crew.home[n]["node"]
		if at(n) != "" or not nd.visible or nd.global_position.distance_to(cp) > V3Crew.ORDER_R + 2.0:
			continue
		out.append({"key": "crew_" + n, "pos": nd.global_position + Vector3(0, 2.0, 0), "icon": "person", "r": V3Crew.ORDER_R,
			"items": [["TALK", "crew_word:" + n, true], ["COME WITH ME", "crew:follow:" + n, false]], "node": nd, "name": n})
	return out


func word(n: String) -> String:
	var l: Array = WORDS.get(_role(n), [])
	if l.is_empty():
		return ""
	var k := int(_said.get(n, randi() % l.size()))
	_said[n] = (k + 1) % l.size()
	if st.has(n):
		st[n]["poke"] = 0.31
	crew._say(n, l[k])
	return l[k]
