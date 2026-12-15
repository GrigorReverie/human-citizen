class_name Traverse
extends RefCounted
## Mechanics library: moving through rough ground on foot (cave generator round 2, 2026-12-14).
## Grigor's rule (2026-12-13): mechanics live in libraries the engine combines per world. This one knows nothing
## about caves: it works on any WALK MAP that answers
##   cell(x, y) -> {} or {h, ok, head, wl, clr, zone, room, rock}   (h floor height, head = room above it,
##                 wl = wall room across a narrow passage, clr = clearance to the nearest wall, all metres)
##   floor_h(x, y, zref) -> float (NAN if there is no floor there near zref)
##   feats -> Array of ladders {type "ladder", foot, top, n} and rope pitches {type "pitch", lip, foot, anchor, n, tube}
## and moves a body over it in map space (x, y ground plane, z up). Same rules the cave test and its playtest used:
##   posture from the room around you: squeeze (wall room < 0.36 m), crawl (roof < 1.02), stoop (roof < 1.62);
##   pushing against an edge: step (<= 0.45 m), climb on (<= 1.05), haul up (<= 1.85), hop down (<= 1.05),
##   drop (<= 2.25; deeper needs a rope, no falling); JUMP button across a gap (>= 0.5 m) to ground at about
##   your height within 3.4 m; ladders and rigged ropes mount when you walk into them, stick up / down climbs,
##   he steps off by himself; RIG ROPE at a pitch (2 ropes carried), TAKE ROPE BACK at the top.

const SPEED := {"stand": 1.45, "stoop": 0.8, "crawl": 0.42, "squeeze": 0.5}
const ROPES := 2

var map                         # the walk map (see above)
var p := Vector2.ZERO
var z := 0.0
var face := PI * 0.5            # ground direction, radians in map space
var face_s := PI * 0.5          # smoothed
var v := 0.0
var mode := "walk"              # walk | act | ladder
var posture := "stand"          # stand | stoop | crawl | squeeze
var act := {}                   # kind, t, T, from {x y z}, to {x y h}
var lad := {}                   # f, t, dirn
var push := 0.0
var pdir := Vector2.ZERO
var wdir := Vector2.ZERO
var jdir := Vector2.ZERO
var jpos := Vector2.ZERO
var ropes := ROPES
var rig := {}                   # tube -> true
var act_label := ""             # the button the body offers now ("" = none)
var act_id := ""
var say := ""                   # a line for the player (cleared by the reader)
var log: Array = []
var auto := false
var way: Array = []             # auto-walk waypoints (map space)
var ai := 0
var moved := false
var _act_target := {}
# water (set by the body each step from the shared WaterMover, mechanics/water): 0 dry, 1 wading, 2 swimming, and
# the top speed the water allows. The walk map already holds a swimmer's floating height over deep water.
var wet := 0
var top := 99.0


func place(at: Vector2, face_dir := PI * 0.5) -> void:
	p = at
	var h: float = map.floor_h(at.x, at.y, NAN)
	z = 0.0 if is_nan(h) else h
	face = face_dir
	face_s = face_dir
	v = 0.0
	mode = "walk"
	act = {}
	lad = {}
	push = 0.0


func reset_gear() -> void:
	ropes = ROPES
	rig = {}


## one step. wish = where the stick points in map space (length 0..1); climb = stick up/down while on a ladder
func step(dt: float, wish: Vector2, climb := 0.0) -> void:
	if auto and not way.is_empty():
		while ai < way.size() - 1 and Vector2(way[ai][0], way[ai][1]).distance_to(p) < 0.8:
			ai += 1
		var q := Vector2(way[ai][0], way[ai][1])
		if ai >= way.size() - 1 and q.distance_to(p) < 1.6:
			auto = false
			wish = Vector2.ZERO
		else:
			wish = (q - p).normalized()
	var mag := minf(1.0, wish.length())
	var wn := wish.normalized() if mag > 0.05 else Vector2(cos(face), sin(face))
	var c0: Dictionary = map.cell(p.x, p.y)
	if c0.is_empty():
		c0 = {"head": 9.0, "wl": 1.0, "clr": 1.0, "zone": false, "h": z, "ok": true}
	var label := ""
	var id := ""
	moved = false
	if mode == "walk":
		var squeeze: bool = c0["zone"] and c0["wl"] < 0.36
		var head: float = c0["head"]
		posture = "squeeze" if squeeze else ("crawl" if head < 1.02 else ("stoop" if head < 1.62 else "stand"))
		if wet > 0:
			posture = "stand"                  # no kneeling or crawling in water (WaterMover.NO_LOW)
		v += (minf(SPEED[posture], top) * mag - v) * minf(1.0, dt * 6.0)
		if mag > 0.05:
			face = atan2(wish.y, wish.x)
		face_s += wrapf(face - face_s, -PI, PI) * minf(1.0, dt * 9.0)
		var ln := ladder_near(wn) if mag > 0.3 and wet < 2 else {}
		if not ln.is_empty():
			_ladder_in(ln)                    # (Grigor 07:29Z 12-14: no snap onto the ladder) a real step on
			log.append("ladder" if ln["f"]["type"] == "ladder" else "rope")
		elif v > 0.02:
			var dir := Vector2(cos(face_s), sin(face_s))
			moved = _try_move(dir, dt) or (absf(dir.x) > 0.2 and _try_move(Vector2(signf(dir.x), 0), dt)) or (absf(dir.y) > 0.2 and _try_move(Vector2(0, signf(dir.y)), dt))
		var h: float = map.floor_h(p.x, p.y, z)
		if not is_nan(h):
			z += (h - z) * minf(1.0, dt * 14.0)
		if mode == "walk":
			# a gap ahead: JUMP. Standing at the edge keeps the jump you lined up
			if mag > 0.3 or auto:
				wdir = wn
			var jd0 := wdir if wdir != Vector2.ZERO else Vector2(cos(face_s), sin(face_s))
			var jp := jump_scan(jd0)
			if not jp.is_empty():
				jdir = jd0
				jpos = p
			elif mag < 0.3 and jdir != Vector2.ZERO and jpos.distance_to(p) < 0.4:
				jp = jump_scan(jdir)
			if wet == 2:
				jp = {}                        # no jumping off the water
			if not jp.is_empty() and posture == "stand":
				label = "JUMP"
				id = "jump"
				_act_target = jp
			var pf := pitch_near()
			if not pf.is_empty() and not rig.has(pf["tube"]):
				if ropes > 0:
					label = "RIG ROPE"
					id = "rig"
					_act_target = pf
				elif mag > 0.3 and not moved:
					say = "No rope left. Take one back from another pitch."
			elif not pf.is_empty() and rig.has(pf["tube"]) and jp.is_empty() and mag < 0.3:
				label = "TAKE ROPE"
				id = "unrig"
				_act_target = pf
			if mag > 0.3 and not moved:
				if pdir != Vector2.ZERO and pdir.dot(wn) < 0.85:
					push = 0.0                 # a new direction starts a new push
				pdir = wn
				push += dt
				var pr := probe(wn, 1.25)
				if not pr.is_empty() and pr["head"] >= 0.55:
					var dh: float = pr["dh"]
					var kind := ""
					var hold := 0.28
					var tm := 0.4
					if absf(dh) <= 0.45:
						kind = "step"; hold = 0.2; tm = 0.3
					elif dh > 0.0 and dh <= 1.05:
						kind = "climb"; hold = 0.3; tm = 0.8
					elif dh > 1.05 and dh <= 1.85:
						kind = "haul"; hold = 0.5; tm = 1.7
					elif wet == 2 and dh < 0.0:
						kind = ""                  # swimming: the bed under you is not a ledge
					elif dh < 0.0 and dh >= -1.05:
						kind = "hop"; hold = 0.3; tm = 0.45
					elif dh < -1.05 and dh >= -2.25:
						kind = "drop"; hold = 1.3 if not jp.is_empty() else 0.55; tm = 0.8
					if kind != "" and push > hold:
						var dm := CaveMoves.drop_move(-dh) if kind in ["hop", "drop"] else ""
						start_act(kind, pr, CaveMoves.T[dm] if dm != "" else tm)
						if dm != "":
							# (Grigor 07:29Z: a real descent, not a snappy jump) body on CaveMoves.curve
							var dd := (Vector2(pr["x"], pr["y"]) - p).normalized()
							act.merge({"mv": dm, "p0": p, "z0": z, "fwd": dd, "back": false, "then": {}, "f": {}}, true)
							face = atan2(dd.y, dd.x)
							face_s = face
					elif kind == "" and push > 0.6 and pf.is_empty() and not (wet == 2 and dh < 0.0):
						say = "Too high to climb." if dh > 0.0 else "Too deep to drop. That needs a rope."
						push = 0.0
				if auto and not jp.is_empty() and push > 0.25:
					start_act("jump", jp, 0.5 + jp["d"] * 0.06)
				if auto and not pf.is_empty() and not rig.has(pf["tube"]) and ropes > 0 and push > 0.3:
					start_rig("rig", pf)
			else:
				push = maxf(0.0, push - dt * 2.0)
	elif mode == "act" and act["kind"] in ["rig", "unrig"]:
		# kneel at the anchor, tie off (or untie), throw the coil over the lip (or haul it up), stand (RIG_T s)
		var a := act
		a["t"] += dt / a["T"]
		var u := minf(1.0, a["t"])
		var fr: Dictionary = a["from"]
		var kp: Vector2 = a["kneel"]
		var e := smoothstep(0.0, 0.18, u)
		p = Vector2(fr["x"], fr["y"]).lerp(kp, e)
		var h: float = map.floor_h(p.x, p.y, z)
		if not is_nan(h):
			z = h
		face = a["face"]
		face_s += wrapf(face - face_s, -PI, PI) * minf(1.0, dt * 10.0)
		v = 0.0
		if u >= 1.0:
			var f: Dictionary = a["to"]
			if a["kind"] == "rig":
				rig[f["tube"]] = true
				ropes -= 1
				say = "Rope rigged. Walk over the edge to go down."
			else:
				rig.erase(f["tube"])
				ropes += 1
				say = "Rope coiled back. %d carried." % ropes
			mode = "walk"
			act = {}
	elif mode == "act" and act.has("mv"):
		_cave_move_act(dt)
	elif mode == "act":
		var a := act
		a["t"] += dt / a["T"]
		var u := minf(1.0, a["t"])
		var e := u * u * (3.0 - 2.0 * u)
		var fr: Dictionary = a["from"]
		var to: Dictionary = a["to"]
		var dz: float = to["h"] - fr["z"]
		var zz := 0.0
		var kind: String = a["kind"]
		if kind == "jump":
			zz = fr["z"] + dz * e + sin(u * PI) * 0.55
		elif kind == "climb" or kind == "haul":
			zz = fr["z"] + dz * smoothstep(0.0, 0.75, u)          # up first, then over
		elif kind == "step":
			zz = fr["z"] + dz * e + sin(u * PI) * 0.12
		else:
			zz = fr["z"] + dz * smoothstep(0.25, 1.0, u) + sin(minf(1.0, u * 2.0) * PI) * 0.08   # out first, then down
		var ph := smoothstep(0.45, 1.0, u) if (kind == "climb" or kind == "haul") else (smoothstep(0.0, 0.6, u) if (kind == "hop" or kind == "drop") else e)
		p = Vector2(lerpf(fr["x"], to["x"], ph), lerpf(fr["y"], to["y"], ph))
		z = zz
		face = atan2(to["y"] - fr["y"], to["x"] - fr["x"])
		face_s += wrapf(face - face_s, -PI, PI) * minf(1.0, dt * 12.0)
		v = 0.6
		if u >= 1.0:
			mode = "walk"
			act = {}
			z = to["h"]
			v = 0.0
	elif mode == "ladder":
		var f: Dictionary = lad["f"]
		var lad_ladder: bool = f["type"] == "ladder"
		var foot := _v3(f["foot"])
		var top := _v3(f["top"]) if lad_ladder else _v3(f["lip"])
		var n := Vector2(f["n"][0], f["n"][1])
		var inp := climb
		if auto:
			inp = lad["dirn"]
		elif absf(climb) < 0.2:
			inp = -wish.dot(n) * (1.0 if mag > 0.3 else 0.0)
		var sp := (0.9 if lad_ladder else 0.7) / maxf(1.0, f.get("h", foot.distance_to(top)))
		lad["t"] += clampf(inp, -1.0, 1.0) * sp * dt
		v = absf(inp) * 0.7
		var t := clampf(lad["t"], 0.0, 1.0)
		if lad_ladder:
			p = Vector2(lerpf(foot.x, top.x, t), lerpf(foot.y, top.y, t)) + n * LAD_OUT
		else:
			p = Vector2(f["lip"][0], f["lip"][1]) + n * 0.3
		z = lerpf(foot.z, top.z, t)
		face = atan2(-n.y, -n.x)
		face_s = face
		# getting off: over the lip with ladder_top once the feet are LT_UP under it; at the foot, ladder_on backwards
		var t_top := clampf(1.0 - CaveMoves.LT_UP / maxf(top.z - foot.z, 0.01), 0.05, 0.99)
		if lad_ladder:
			if (lad["t"] >= t_top and inp > 0.0) or lad["t"] >= 1.0:
				_move_act("ladder_top", false, p, z, Vector2(-n.x, -n.y), {})
			elif lad["t"] <= 0.0:
				_move_act("ladder_on", true, p, z, Vector2(-n.x, -n.y), {})
		elif lad["t"] >= 1.0:
			var q := Vector2(top.x, top.y) - n * 0.55
			p = q
			var hq: float = map.floor_h(q.x, q.y, NAN)
			z = top.z if is_nan(hq) else hq
			mode = "walk"
			lad = {}
		elif lad["t"] <= 0.0:
			var q := Vector2(foot.x, foot.y) + n * 0.25
			p = q
			var hq: float = map.floor_h(q.x, q.y, NAN)
			z = foot.z if is_nan(hq) else hq
			mode = "walk"
			lad = {}
	act_label = label if mode == "walk" else ""
	act_id = id if mode == "walk" else ""


const LAD_OUT := 0.18      # he climbs a body's depth out from the rungs, not inside them


## ---- captain cave moves (captain thread, CaveMoves, 66a2617): one-shot sprites whose body path is CaveMoves.curve
## a move act: mv sprite, back = played backwards, from p/z facing fwd (the facing the sprite was posed with)
func _move_act(mv: String, back: bool, p0: Vector2, z0: float, fwd: Vector2, then: Dictionary) -> void:
	var lf: Dictionary = lad.get("f", {})
	mode = "act"
	act = {"kind": mv, "mv": mv, "back": back, "t": 0.0, "T": CaveMoves.T[mv], "p0": p0, "z0": z0, "fwd": fwd.normalized(),
		"then": then, "f": lf, "from": {"x": p0.x, "y": p0.y, "z": z0}, "to": {"x": p0.x, "y": p0.y, "h": z0}}
	lad = {}
	face = atan2(fwd.y, fwd.x)
	face_s = face
	push = 0.0
	log.append(mv)


## onto a ladder: from the foot, ladder_on (walking in from where he stands); from the top, ladder_top backwards
func _ladder_in(ln: Dictionary) -> void:
	var f: Dictionary = ln["f"]
	var n := Vector2(f["n"][0], f["n"][1])
	var foot := _v3(f["foot"])
	var top := _v3(f["top"]) if f["type"] == "ladder" else _v3(f["lip"])
	if f["type"] != "ladder":
		# a rigged rope keeps its plain mount (the rope moves are their own)
		mode = "ladder"
		lad = ln
		log.append("rope")
		return
	lad = ln
	log.append("ladder")
	var fwd := Vector2(-n.x, -n.y)
	if ln["dirn"] > 0.0:
		_move_act("ladder_on", false, p, z, fwd, ln)
	else:
		var t0 := clampf(1.0 - CaveMoves.LT_UP / maxf(top.z - foot.z, 0.01), 0.05, 0.99)
		var ln2 := ln.duplicate()
		ln2["t"] = t0
		_move_act("ladder_top", true, p, z, fwd, ln2)


func _climb_spot(f: Dictionary, t: float) -> Vector3:
	var n := Vector2(f["n"][0], f["n"][1])
	var foot := _v3(f["foot"])
	var top := _v3(f["top"])
	var q := Vector2(lerpf(foot.x, top.x, t), lerpf(foot.y, top.y, t)) + n * LAD_OUT
	return Vector3(q.x, q.y, lerpf(foot.z, top.z, t))


func _cave_move_act(dt: float) -> void:
	var a := act
	a["t"] += dt / a["T"]
	var u := minf(1.0, a["t"])
	var mv: String = a["mv"]
	var p0: Vector2 = a["p0"]
	var z0: float = a["z0"]
	var fwd: Vector2 = a["fwd"]
	v = 0.0
	match mv:
		"hop_down", "ledge_down":
			# drop: the posed curve, its forward part stretched to where the ground really is
			var d := z0 - float(a["to"]["h"])
			var c := CaveMoves.curve(mv, u, d)
			var c1 := CaveMoves.curve(mv, 1.0, d)
			var tgt := Vector2(a["to"]["x"], a["to"]["y"])
			var dir := (tgt - p0)
			var L := dir.length()
			dir = dir / maxf(L, 0.001)
			p = p0 + dir * L * (c.x / maxf(c1.x, 0.001))
			z = z0 - c.y
			if u >= 1.0:
				z = a["to"]["h"]
		"ladder_on":
			var lf: Dictionary = a["f"] if not a["f"].is_empty() else a["then"].get("f", {})
			var cs := _climb_spot(lf, 0.0)
			var c1 := CaveMoves.curve(mv, 1.0).x
			if not a["back"]:
				# from where he stands to the climb spot along the posed curve
				# along the ladder normal on the posed curve; any sideways offset slides out over the step-in
				var k := CaveMoves.curve(mv, u).x / c1
				var nn := -fwd
				var rel := p0 - Vector2(cs.x, cs.y)
				var along := rel.dot(nn)
				var lat := rel - nn * along
				p = Vector2(cs.x, cs.y) + nn * along * (1.0 - k) + lat * (1.0 - smoothstep(0.0, 0.45, u))
				z = lerpf(z0, cs.z, k)
			else:
				# off at the bottom: back out from the climb spot (frames backwards)
				var k := 1.0 - CaveMoves.curve(mv, 1.0 - u).x / c1
				p = Vector2(cs.x, cs.y) - fwd * CaveMoves.LON_IN * k
				var hq: float = map.floor_h(p.x, p.y, NAN)
				z = cs.z if is_nan(hq) else lerpf(cs.z, hq, k)
		"ladder_top":
			var lf: Dictionary = a["f"] if not a["f"].is_empty() else a["then"].get("f", {})
			var foot := _v3(lf["foot"])
			var top := _v3(lf["top"])
			var t0 := clampf(1.0 - CaveMoves.LT_UP / maxf(top.z - foot.z, 0.01), 0.05, 0.99)
			var s0 := _climb_spot(lf, t0)                          # feet LT_UP under the lip, on the ladder
			var uu := u if not a["back"] else 1.0 - u
			var c := CaveMoves.curve(mv, uu)
			var end := Vector2(s0.x, s0.y) + fwd * CaveMoves.LT_IN
			if not a["back"]:
				p = Vector2(s0.x, s0.y) + fwd * c.x
				z = s0.z - c.y
			else:
				# onto the ladder from the top: he starts where he stands near the lip, ends on the ladder
				var k := c.x / CaveMoves.LT_IN                      # 1 at the start ... 0 at the end
				p = Vector2(s0.x, s0.y).lerp(p0, k)
				z = s0.z - c.y
				if u < 0.05:
					z = lerpf(z0, z, u / 0.05)
			if u >= 1.0 and not a["back"]:
				var hq: float = map.floor_h(end.x, end.y, NAN)
				p = end
				z = top.z if is_nan(hq) else hq
	face = atan2(fwd.y, fwd.x)
	face_s = face
	if u >= 1.0:
		var then: Dictionary = a["then"]
		act = {}
		if not then.is_empty():
			mode = "ladder"
			lad = then
			if not lad.has("t") or lad["t"] < 0.04:
				lad["t"] = 0.04 if lad.get("dirn", 1.0) > 0.0 else lad["t"]
			if a["mv"] == "ladder_on":
				lad["t"] = 0.02
		else:
			mode = "walk"


## the button: JUMP, RIG ROPE, TAKE ROPE
func press(id: String) -> void:
	if id != act_id or _act_target.is_empty():
		return
	match id:
		"jump":
			start_act("jump", _act_target, 0.5 + _act_target["d"] * 0.06)
		"rig", "unrig":
			start_rig(id, _act_target)


## RIG ROPE / TAKE ROPE: a timed move at the anchor bolt (the rope shows uncoiling / coming up while it plays)
const RIG_T := 2.6
const UNRIG_T := 2.2
func start_rig(kind: String, f: Dictionary) -> void:
	var n := Vector2(f["n"][0], f["n"][1])
	var an := Vector2(f["anchor"][0], f["anchor"][1])
	var kp := an - n * 0.36                      # kneel just behind the bolt, the drop in front of him
	if is_nan(map.floor_h(kp.x, kp.y, z)):
		kp = p
	mode = "act"
	act = {"kind": kind, "t": 0.0, "T": RIG_T if kind == "rig" else UNRIG_T, "from": {"x": p.x, "y": p.y, "z": z}, "to": f,
		"kneel": kp, "face": atan2(n.y, n.x)}
	push = 0.0
	log.append(kind)


func start_act(kind: String, to: Dictionary, t: float) -> void:
	mode = "act"
	act = {"kind": kind, "t": 0.0, "T": t, "from": {"x": p.x, "y": p.y, "z": z}, "to": to}
	push = 0.0
	log.append(kind)


func _try_move(d: Vector2, dt: float) -> bool:
	var n := p + d * v * dt
	var c: Dictionary = map.cell(n.x, n.y)
	if c.is_empty() or not c["ok"] or c["clr"] < 0.08 or c["head"] < 0.5:
		return false
	# (Grigor 14:13Z 12-14) he only crawls or stoops where a passage really goes low (the plan's crawl / squeeze
	# zones, low tunnels). Where a room's roof just comes down to meet its wall he stops instead of dropping to a crawl.
	if not c["zone"]:
		var low := 1.62 if c.get("room", false) else 1.02
		var c0: Dictionary = map.cell(p.x, p.y)
		var here: float = c0["head"] if not c0.is_empty() else 9.0
		if c["head"] < low and c["head"] < here - 0.02:
			return false
	var h: float = map.floor_h(n.x, n.y, z)
	if is_nan(h) or absf(h - z) > 0.45:
		return false
	p = n
	return true


## what lies ahead past the edge you are pushing against: a ledge to climb, a drop, or nothing you can use
func probe(dir: Vector2, far: float) -> Dictionary:
	var blocked := 0.0
	var d := 0.1
	while d <= far:
		var x := p.x + dir.x * d
		var y := p.y + dir.y * d
		var c: Dictionary = map.cell(x, y)
		if c.is_empty() or not c["ok"] or c["clr"] < 0.08:
			blocked += 0.05
			if blocked > 0.75:
				return {}
			d += 0.05
			continue
		var dh: float = c["h"] - z
		if absf(dh) <= 0.45 and blocked < 0.04:
			d += 0.05
			continue                                   # still the ground you stand on
		var e := 0.0
		while e <= 0.35:                               # stand a little way in from the edge
			var c2: Dictionary = map.cell(x + dir.x * e, y + dir.y * e)
			if not c2.is_empty() and c2["ok"] and c2["clr"] >= 0.14 and absf(c2["h"] - c["h"]) < 0.3:
				return {"x": x + dir.x * e, "y": y + dir.y * e, "h": c2["h"], "dh": c2["h"] - z, "d": d + e, "head": c2["head"]}
			e += 0.05
		return {"x": x, "y": y, "h": c["h"], "dh": dh, "d": d, "head": c["head"]}
	return {}


## a gap in the floor ahead with ground at about your height on the far side
func jump_scan(dir: Vector2) -> Dictionary:
	var edge := -1.0
	var d := 0.1
	while d <= 3.4:
		var c: Dictionary = map.cell(p.x + dir.x * d, p.y + dir.y * d)
		var low: bool = c.is_empty() or not c["ok"] or c["h"] < z - 0.6
		if edge < 0.0:
			if low:
				if d > 0.9:
					return {}
				edge = d
			elif not c.is_empty() and absf(c["h"] - z) > 0.45:
				return {}
			d += 0.05
			continue
		if not c.is_empty() and c["ok"] and c["h"] > z + 0.6:
			return {}
		if not low and c["clr"] >= 0.1 and c["head"] >= 1.2:
			if d - edge < 0.5:
				edge = -1.0
				d += 0.05
				continue
			var e := 0.3
			var c2: Dictionary = map.cell(p.x + dir.x * (d + e), p.y + dir.y * (d + e))
			var dd := d + e if (not c2.is_empty() and c2["ok"] and absf(c2["h"] - c["h"]) < 0.3) else d + 0.05
			var cl: Dictionary = map.cell(p.x + dir.x * dd, p.y + dir.y * dd)
			if dd <= 3.4 and not cl.is_empty() and cl["ok"]:
				return {"x": p.x + dir.x * dd, "y": p.y + dir.y * dd, "h": cl["h"], "d": dd, "gap": d - edge}
			return {}
		d += 0.05
	return {}


## ladders and rigged ropes: walk into them and you are on
func ladder_near(wish: Vector2) -> Dictionary:
	for f in map.feats:
		var t: String = f["type"]
		if t != "ladder" and not (t == "pitch" and rig.has(f["tube"])):
			continue
		var foot := _v3(f["foot"])
		var top := _v3(f["top"]) if t == "ladder" else _v3(f["lip"])
		var n := Vector2(f["n"][0], f["n"][1])
		if p.distance_to(Vector2(foot.x, foot.y) + n * LAD_OUT) < 0.7 and absf(z - foot.z) < 0.7 and wish.dot(n) < -0.35:
			return {"f": f, "t": 0.04, "dirn": 1.0}
		if p.distance_to(Vector2(top.x, top.y)) < 1.25 and absf(z - top.z) < 0.7 and wish.dot(n) > 0.35:
			return {"f": f, "t": 0.98, "dirn": -1.0}
	return {}


func pitch_near() -> Dictionary:
	for f in map.feats:
		if f["type"] == "pitch":
			if p.distance_to(Vector2(f["lip"][0], f["lip"][1])) < 1.9 and absf(z - f["lip"][2]) < 0.8:
				return f
	return {}


## what he is doing, in words (readouts, tests)
func doing() -> String:
	if mode == "ladder":
		return "On the ladder" if lad["f"]["type"] == "ladder" else "On the rope"
	if mode == "act":
		return {"climb": "Climbing up", "haul": "Hauling up", "hop": "Hopping down", "drop": "Dropping down", "jump": "Jumping", "step": "Stepping over", "rig": "Rigging the rope", "unrig": "Taking the rope back",
			"ladder_on": "Onto the ladder", "ladder_top": "Over the top"}.get(act["kind"], "Climbing")
	if wet == 2:
		return "Swimming"
	if wet == 1:
		return "Wading"
	return {"stand": "Walking", "stoop": "Low roof", "crawl": "Crawling", "squeeze": "Squeezing through"}[posture]


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
