extends RefCounted
## Everyone who walks finds their way with this one helper (Grigor 12-25 20:18Z: "Path finding for npc and needs to
## be better"): the squad, the raiders and the town's people. One answer to "can someone stand here" (open), shared
## with the plan map, so what the map shows shut is what they walk round.
##   open(p)            the ground at p takes a person: nothing solid there, not deep water
##   clear(a, b)        a straight walk from a to b crosses nothing (every half metre)
##   route(a, b)        a way round on a 1 m grid (A*, binary heap): the corners where the line turns, [] if none close by
##   steer(id, p, goal) where to head now: the goal when the way is clear, else the next corner of a route planned
##                      ahead (before they walk into the rock, not after), re-planned when the goal moves or they stray
## Phone cost (12-30, his "running on slower fps": one way round the town cost up to 400 ms in ONE frame, again and again
## while he led the squad past walls): the ways are now found a little each frame (tick, SPEND_US), one walker after the
## other. Until theirs is ready they keep to the old way, or head for the goal; pending(id) = still being looked for.

var main: Node3D
const ROUTE_R := 22.0            ## a route looks this far out at most (metres)
const ROUTE_SEEN := 2500         ## cells looked at before giving up
const SPEND_US := 1500           ## time a frame may go to finding ways (and at least CELLS_MIN cells, so it always ends)
const CELLS_MIN := 12
const HOLD_MAX := 4.0            ## s: a walker whose way keeps getting shut asks again less and less often, up to this
const CLEAR_M := 0.55            ## a route keeps this far off walls where it can (people have shoulders)
const RECHECK := 0.25            ## s between straight-line checks per walker
const REPLAN_GOAL := 1.5         ## m the goal may move before the route is planned again
const TRUST := 3.0               ## s a new way is taken at its word
const STRAY := 3.0               ## m off the next corner's line before the route is planned again

var _st := {}                    ## id -> {goal, path, chk, clear, tried, moved, want, hold, n}
var _queue: Array = []           ## ids waiting for a way
var _job: Way = null             ## the one being looked for
var _job_id = null
var _job_s: Dictionary


func _init(m: Node3D) -> void:
	main = m


var swim := false                 ## set round a swimmer's own steps (V3Crew): deep water is open to them


func open(p: Vector3) -> bool:
	return (swim or main.ground.kinds_at(p.x, p.z).g < V3Surface.DEEP_G) and not main._solid(p)


func clear(a: Vector3, b: Vector3) -> bool:
	var v := Vector2(b.x - a.x, b.z - a.z)
	var steps := maxi(1, int(v.length() / 0.5))
	for i in range(1, steps + 1):
		var t := float(i) / steps
		if not open(Vector3(a.x + v.x * t, a.y, a.z + v.y * t)):
			return false
	return true


func forget(id) -> void:
	_st.erase(id)


## still working out this walker's way (townsfolk wait for it instead of walking into a stall)
func pending(id) -> bool:
	return _st.has(id) and bool(_st[id]["want"])


## where to head now on the way from p to goal (see the top)
func steer(id, p: Vector3, goal: Vector3, delta: float) -> Vector3:
	var s: Dictionary = _st.get(id, {})
	if s.is_empty():
		s = {"goal": goal, "path": [], "chk": 0.0, "clear": true, "tried": false, "moved": false, "want": false, "hold": 0.0, "n": 0, "leg": p, "trust": 0.0}
		_st[id] = s
	elif (s["goal"] as Vector3).distance_to(goal) > REPLAN_GOAL:
		s["goal"] = goal                         # (the old way still leads there or close by, until the new one is found)
		s["chk"] = 0.0
		s["moved"] = true
	var path: Array = s["path"]
	# on a route: next corner when close; drop it when they have strayed off its line
	while not path.is_empty() and Vector2(path[0].x - p.x, path[0].z - p.z).length() < 1.0 and path.size() > 1 or not path.is_empty() and Vector2(path[0].x - p.x, path[0].z - p.z).length() < 0.4:
		s["leg"] = path.pop_front()
	s["chk"] = float(s["chk"]) - delta
	s["hold"] = maxf(0.0, float(s["hold"]) - delta)
	s["trust"] = maxf(0.0, float(s["trust"]) - delta)
	s["p"] = p
	s["swim"] = swim
	if float(s["chk"]) <= 0.0:
		s["chk"] = RECHECK
		s["clear"] = clear(p, goal)
		if s["clear"]:
			path.clear()                         # the goal itself is in plain sight
			s["tried"] = false
			s["moved"] = false
			s["want"] = false
			s["n"] = 0
		else:
			# a leg just found that brushes a corner is walked, not looked for again and again (while they keep to its line)
			# (12-30: a first leg over 25 m long used to be thrown away at once, four times a second)
			var off := _off_leg(p, s["leg"], path[0]) if not path.is_empty() else 0.0
			if not path.is_empty() and (off > STRAY or not clear(p, path[0]) and (off > 0.7 or float(s["trust"]) <= 0.0)):
				path.clear()
				s["tried"] = false
			if not bool(s["want"]) and (bool(s["moved"]) or path.is_empty() and not bool(s["tried"])) and float(s["hold"]) <= 0.0:
				s["want"] = true                 # one try per goal / per stray: no planning into a wall over and over
				s["tried"] = true
				s["moved"] = false
				s["hold"] = minf(RECHECK * pow(2.0, float(s["n"])), HOLD_MAX)
				s["n"] = int(s["n"]) + 1
				if not _queue.has(id):
					_queue.append(id)
	return path[0] if not path.is_empty() else goal


static func _off_leg(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	return p2.distance_to(Geometry2D.get_closest_point_to_segment(p2, Vector2(a.x, a.z), Vector2(b.x, b.z)))


## once a frame (valley_main): a little more of the way being looked for
func tick() -> void:
	var t0 := Time.get_ticks_usec()
	while _job != null or not _queue.is_empty():
		if _job == null:
			_job_id = _queue.pop_front()
			_job_s = _st.get(_job_id, {})
			if _job_s.is_empty() or not bool(_job_s["want"]):
				continue
			_job = Way.new(self, _job_s["p"], _job_s["goal"], bool(_job_s["swim"]))
		if not _st.has(_job_id) or not is_same(_st[_job_id], _job_s) or not bool(_job_s["want"]):
			_job = null                          # gone, or there already
			continue
		var was := swim
		swim = _job.swim
		var done := _job.go(t0 + SPEND_US)
		if done:
			var path: Array = _job.out
			var p: Vector3 = _job_s["p"]         # they walked on meanwhile: skip the corners already behind them
			while path.size() > 1 and clear(p, path[1]):
				path.pop_front()
			_job_s["leg"] = p
			_job_s["trust"] = TRUST
			_job_s["path"] = path
			_job_s["want"] = false
			if path.is_empty() == false:
				_job_s["n"] = mini(int(_job_s["n"]), 2)
			_job = null
		swim = was
		if not done or Time.get_ticks_usec() - t0 >= SPEND_US:
			return


## a way round on a 1 m grid (A*, at most ROUTE_R m out): the corners where the line turns, or [] when no way close by.
## All at once: for the few who need the answer now
func route(a: Vector3, b: Vector3) -> Array:
	var w := Way.new(self, a, b, swim)
	while not w.go(0x7fffffffffffffff):
		pass
	return w.out


## one way being looked for, a few cells at a time
class Way:
	var w8
	var a: Vector3
	var b: Vector3
	var swim: bool
	var out: Array = []
	var room := CLEAR_M              # first clear of the walls; then, a narrow gap (a door, two rocks): squeeze through
	var ok := {}                     # quarter-metre spot -> open (each asked once per way)
	var o: Vector2
	var w: int
	var h: int
	var s0: Vector2i
	var s1: Vector2i
	var shut: Dictionary
	var g: Dictionary
	var from: Dictionary
	var heap: Array                  # [f, cell] min-heap on f
	var seen: int
	var end: Vector2i
	var best: Vector2i
	var best_d: float
	const NB: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

	func _init(walk, from_p: Vector3, to_p: Vector3, wet: bool) -> void:
		w8 = walk
		a = from_p
		b = to_p
		swim = wet
		o = Vector2(minf(a.x, b.x), minf(a.z, b.z)) - Vector2(8, 8)
		var size := (Vector2(maxf(a.x, b.x), maxf(a.z, b.z)) + Vector2(8, 8) - o).ceil()
		if size.x > ROUTE_R * 2 or size.y > ROUTE_R * 2:
			# a long walk: a square window round them, pushed toward the goal (they stay 8 m inside it)
			var d := Vector2(b.x - a.x, b.z - a.z)
			var cw := Vector2(a.x, a.z) + d.normalized() * minf(d.length(), ROUTE_R - 8.0)
			o = (cw - Vector2(ROUTE_R, ROUTE_R)).floor()
			size = Vector2(ROUTE_R * 2, ROUTE_R * 2)
		w = int(size.x)
		h = int(size.y)
		s0 = Vector2i(clampi(int(a.x - o.x), 0, w - 1), clampi(int(a.z - o.y), 0, h - 1))
		s1 = Vector2i(clampi(int(b.x - o.x), 0, w - 1), clampi(int(b.z - o.y), 0, h - 1))
		_fresh()

	func _fresh() -> void:
		shut = {}
		g = {s0: 0.0}
		from = {}
		heap = []
		seen = 0
		end = Vector2i(-1, -1)
		best = s0
		best_d = Vector2(s0).distance_to(Vector2(s1))
		w8._push(heap, [best_d, s0])

	func _open(q: Vector2) -> bool:
		var k := Vector2i(roundi(q.x * 4.0), roundi(q.y * 4.0))
		var v = ok.get(k)
		if v == null:
			v = w8.open(Vector3(o.x + q.x, a.y, o.y + q.y))
			ok[k] = v
		return v

	## look on until the clock says so (usec); true = done, the answer is in out
	func go(until: int) -> bool:
		var n := 0
		while true:
			while not heap.is_empty() and seen < ROUTE_SEEN:
				n += 1
				if n > CELLS_MIN and Time.get_ticks_usec() > until:
					return false
				if _cell(w8._pop(heap)[1]):
					break
			out = _corners()
			if not out.is_empty() or room == 0.0:
				return true
			room = 0.0
			_fresh()
		return true

	## one cell looked at; true = there
	func _cell(cur: Vector2i) -> bool:
		if shut.has(cur):
			return false
		shut[cur] = true
		seen += 1
		var cd := Vector2(cur).distance_to(Vector2(s1))
		if cd < best_d:
			best_d = cd
			best = cur
		if cur == s1 or cd < 1.5:
			end = cur
			return true
		var cc := Vector2(cur) + Vector2(0.5, 0.5)
		for dv in NB:
			var nx := cur + dv
			if nx.x < 0 or nx.y < 0 or nx.x >= w or nx.y >= h or shut.has(nx):
				continue
			var cn := Vector2(nx) + Vector2(0.5, 0.5)
			if not _open(cn) or room > 0.0 and nx != s1 and (not _open(cn + Vector2(room, 0)) or not _open(cn - Vector2(room, 0)) \
					or not _open(cn + Vector2(0, room)) or not _open(cn - Vector2(0, room))):
				shut[nx] = true
				continue
			if not _open(cc.lerp(cn, 0.5)) or not _open(cc.lerp(cn, 0.25)) or not _open(cc.lerp(cn, 0.75)):
				continue                         # a thin wall between two open cells
			if dv.x != 0 and dv.y != 0 and (not _open(cc + Vector2(dv.x, 0)) or not _open(cc + Vector2(0, dv.y))):
				continue                         # no cutting a wall corner
			var ng: float = float(g[cur]) + (1.414 if dv.x != 0 and dv.y != 0 else 1.0)
			if ng < float(g.get(nx, INF)):
				g[nx] = ng
				from[nx] = cur
				w8._push(heap, [ng + Vector2(nx).distance_to(Vector2(s1)) * 1.05, nx])
		return false

	func _at(c: Vector2i) -> Vector3:
		return Vector3(o.x + c.x + 0.5, a.y, o.y + c.y + 0.5)

	func _corners() -> Array:
		var last := b
		var e := end
		if e.x < 0:
			# the goal is outside the window (a long walk) or shut in: go as far toward it as the window allows
			if best == s0 or (Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) < ROUTE_R * 0.8):
				return []
			e = best
			last = _at(best)
		var pts := []
		var c := e
		while c != s0:
			pts.push_front(_at(c))
			c = from[c]
		pts.append(last)
		# keep only the corners: from each point, skip ahead to the furthest one in plain sight
		var res := []
		var at := a
		var i := 0
		while i < pts.size():
			var j := pts.size() - 1
			while j > i and not w8.clear(at, pts[j]):
				j -= 1
			res.append(pts[j])
			at = pts[j]
			i = j + 1
		return res


static func _push(hp: Array, e: Array) -> void:
	hp.append(e)
	var i := hp.size() - 1
	while i > 0:
		var pi := (i - 1) >> 1
		if float(hp[pi][0]) <= float(e[0]):
			break
		hp[i] = hp[pi]
		i = pi
	hp[i] = e


static func _pop(hp: Array) -> Array:
	var top: Array = hp[0]
	var e: Array = hp.pop_back()
	if hp.is_empty():
		return top
	var n := hp.size()
	var i := 0
	while true:
		var l := i * 2 + 1
		if l >= n:
			break
		var r := l + 1
		var m := r if r < n and float(hp[r][0]) < float(hp[l][0]) else l
		if float(hp[m][0]) >= float(e[0]):
			break
		hp[i] = hp[m]
		i = m
	hp[i] = e
	return top
