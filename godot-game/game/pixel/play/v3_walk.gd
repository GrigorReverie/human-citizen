extends RefCounted
## Everyone who walks finds their way with this one helper (Grigor 12-25 20:18Z: "Path finding for npc and needs to
## be better"): the squad, the raiders and the town's people. One answer to "can someone stand here" (open), shared
## with the plan map, so what the map shows shut is what they walk round.
##   open(p)            the ground at p takes a person: nothing solid there, not deep water
##   clear(a, b)        a straight walk from a to b crosses nothing (every half metre)
##   route(a, b)        a way round on a 1 m grid (A*, binary heap): the corners where the line turns, [] if none close by
##   steer(id, p, goal) where to head now: the goal when the way is clear, else the next corner of a route planned
##                      ahead (before they walk into the rock, not after), re-planned when the goal moves or they stray
## Phone cost: steer re-checks the straight line at most 4 times a second per walker and plans at most ROUTES_PER_FRAME
## routes a frame; the rest keep heading for the goal until their turn.

var main: Node3D
const ROUTE_R := 22.0            ## a route looks this far out at most (metres)
const ROUTE_SEEN := 2500         ## cells looked at before giving up
const ROUTES_PER_FRAME := 1          ## a route can cost ~20 ms with the outline props: one a frame keeps spikes small
const RECHECK := 0.25            ## s between straight-line checks per walker
const REPLAN_GOAL := 1.5         ## m the goal may move before the route is planned again
const STRAY := 3.0               ## m off the next corner's line before the route is planned again

var _st := {}                    ## id -> {goal, path, chk, clear}
var _frame := -1
var _routes_this_frame := 0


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


## where to head now on the way from p to goal (see the top)
func steer(id, p: Vector3, goal: Vector3, delta: float) -> Vector3:
	var s: Dictionary = _st.get(id, {})
	if s.is_empty() or (s["goal"] as Vector3).distance_to(goal) > REPLAN_GOAL:
		s = {"goal": goal, "path": [], "chk": 0.0, "clear": true, "tried": false}
		_st[id] = s
	var path: Array = s["path"]
	# on a route: next corner when close; drop it when they have strayed off its line
	while not path.is_empty() and Vector2(path[0].x - p.x, path[0].z - p.z).length() < 1.0 and path.size() > 1 or not path.is_empty() and Vector2(path[0].x - p.x, path[0].z - p.z).length() < 0.4:
		path.pop_front()
	s["chk"] = float(s["chk"]) - delta
	if float(s["chk"]) <= 0.0:
		s["chk"] = RECHECK
		var aim: Vector3 = path[0] if not path.is_empty() else goal
		if path.is_empty():
			s["clear"] = clear(p, goal)
		elif clear(p, goal):
			path.clear()                         # the goal itself is in plain sight now
			s["clear"] = true
		elif not clear(p, aim) or Vector2(aim.x - p.x, aim.z - p.z).length() > ROUTE_R + STRAY:
			path.clear()
			s["tried"] = false
			s["clear"] = false
	if path.is_empty() and not bool(s["clear"]) and not bool(s["tried"]) and _budget():
		s["tried"] = true                        # one try per goal / per stray: no planning every frame into a wall
		var r := route(p, goal)
		s["path"] = r
		path = r
	return path[0] if not path.is_empty() else goal


func _budget() -> bool:
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_routes_this_frame = 0
	if _routes_this_frame >= ROUTES_PER_FRAME:
		return false
	_routes_this_frame += 1
	return true


## a way round on a 1 m grid (A*, at most ROUTE_R m out): the corners where the line turns, or [] when no way close by
func route(a: Vector3, b: Vector3) -> Array:
	var r := _route(a, b, CLEAR_M)
	if r.is_empty():
		r = _route(a, b, 0.0)                    # a narrow gap (a door, two rocks): squeeze through
	return r


const CLEAR_M := 0.55            ## a route keeps this far off walls where it can (people have shoulders)
func _route(a: Vector3, b: Vector3, room: float) -> Array:
	var o := Vector2(minf(a.x, b.x), minf(a.z, b.z)) - Vector2(8, 8)
	var size := (Vector2(maxf(a.x, b.x), maxf(a.z, b.z)) + Vector2(8, 8) - o).ceil()
	if size.x > ROUTE_R * 2 or size.y > ROUTE_R * 2:
		# a long walk: a square window round them, pushed toward the goal (they stay 8 m inside it)
		var d := Vector2(b.x - a.x, b.z - a.z)
		var cw := Vector2(a.x, a.z) + d.normalized() * minf(d.length(), ROUTE_R - 8.0)
		o = (cw - Vector2(ROUTE_R, ROUTE_R)).floor()
		size = Vector2(ROUTE_R * 2, ROUTE_R * 2)
	var w := int(size.x)
	var h := int(size.y)
	var y := a.y
	var s0 := Vector2i(clampi(int(a.x - o.x), 0, w - 1), clampi(int(a.z - o.y), 0, h - 1))
	var s1 := Vector2i(clampi(int(b.x - o.x), 0, w - 1), clampi(int(b.z - o.y), 0, h - 1))
	var ok := {}                                 # cell / half-cell -> open (each asked once per route)
	var is_open := func(q: Vector2) -> bool:
		var k := Vector2i(roundi(q.x * 4.0), roundi(q.y * 4.0))
		if not ok.has(k):
			ok[k] = open(Vector3(o.x + q.x, y, o.y + q.y))
		return ok[k]
	var shut := {}
	var g := {s0: 0.0}
	var from := {}
	var heap: Array = []                         # [f, cell] min-heap on f
	_push(heap, [Vector2(s0).distance_to(Vector2(s1)), s0])
	var seen := 0
	var nb := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var end := Vector2i(-1, -1)
	var best := s0
	var best_d := Vector2(s0).distance_to(Vector2(s1))
	var b_open := open(b)
	while not heap.is_empty() and seen < ROUTE_SEEN:
		var cur: Vector2i = _pop(heap)[1]
		if shut.has(cur):
			continue
		shut[cur] = true
		seen += 1
		var cd := Vector2(cur).distance_to(Vector2(s1))
		if cd < best_d:
			best_d = cd
			best = cur
		# (12-30: near is only near when nothing stands between: a goal just outside a tent's wall ended the way inside it)
		if cur == s1 or cd < 1.5 and (not b_open or clear(Vector3(o.x + cur.x + 0.5, y, o.y + cur.y + 0.5), b)):
			end = cur
			break
		var cc := Vector2(cur) + Vector2(0.5, 0.5)
		for dv in nb:
			var nx: Vector2i = cur + dv
			if nx.x < 0 or nx.y < 0 or nx.x >= w or nx.y >= h or shut.has(nx):
				continue
			var cn := Vector2(nx) + Vector2(0.5, 0.5)
			if not is_open.call(cn) or room > 0.0 and nx != s1 and (not is_open.call(cn + Vector2(room, 0)) or not is_open.call(cn - Vector2(room, 0)) \
					or not is_open.call(cn + Vector2(0, room)) or not is_open.call(cn - Vector2(0, room))):
				shut[nx] = true
				continue
			if not is_open.call(cc.lerp(cn, 0.5)) or not is_open.call(cc.lerp(cn, 0.25)) or not is_open.call(cc.lerp(cn, 0.75)):
				continue                         # a thin wall between two open cells
			if dv.x != 0 and dv.y != 0 and (not is_open.call(cc + Vector2(dv.x, 0)) or not is_open.call(cc + Vector2(0, dv.y))):
				continue                         # no cutting a wall corner
			var ng: float = float(g[cur]) + (1.414 if dv.x != 0 and dv.y != 0 else 1.0)
			if ng < float(g.get(nx, INF)):
				g[nx] = ng
				from[nx] = cur
				_push(heap, [ng + Vector2(nx).distance_to(Vector2(s1)) * 1.05, nx])
	var cell := func(c: Vector2i) -> Vector3: return Vector3(o.x + c.x + 0.5, y, o.y + c.y + 0.5)
	var last := b
	if end.x < 0:
		# the goal is outside the window (a long walk) or shut in: go as far toward it as the window allows
		if best == s0 or (Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) < ROUTE_R * 0.8):
			return []
		end = best
		last = cell.call(best)
	var pts := []
	var c := end
	while c != s0:
		pts.push_front(cell.call(c))
		c = from[c]
	pts.append(last)
	# keep only the corners: from each point, skip ahead to the furthest one in plain sight
	var out := []
	var at := a
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not clear(at, pts[j]):
			j -= 1
		out.append(pts[j])
		at = pts[j]
		i = j + 1
	return out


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
