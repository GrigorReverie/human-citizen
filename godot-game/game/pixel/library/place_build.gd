class_name PlaceBuild
extends RefCounted
## Lays any place from its recipe (12-30, "it should be modular so they can be procedurally generated"). A recipe's lines are
## [item, x, z, {flip, k, solid}] (a flip and a size may also stand bare: [item, x, z, true, 1.4]); everything else comes
## from the item itself (PlaceParts, and its own "inside" when it can be walked into). Halden is laid by this, so are the
## places outside the valley and the ones the town generator makes.
##   facts()  what stands in the way, which rooms and doors there are, which lamps burn: cheap, no pictures
##   put()    the pictures, into the chunk being filled


static func _opt(e: Array) -> Dictionary:
	if e.size() < 4:
		return {}
	if e[3] is Dictionary:
		return e[3]
	return {"flip": bool(e[3]), "k": float(e[4]) if e.size() > 4 else 1.0}


static func put(p: PixelPieces, g: PixelGround, at: Vector2, parts: Array) -> void:
	for e in parts:
		var o := _opt(e)
		var x: float = at.x + float(e[1])
		var z: float = at.y + float(e[2])
		p.add(e[0], Vector3(x, g.height_at(x, z), z), float(o.get("k", 1.0)), bool(o.get("flip", false)), 1.0, o)


## {solids: [Rect2], doors: [Vector3], inside: [rooms as ValleyScatter.inside keeps them], lamps}. tag names whose rooms they
## are ("" = Halden, whose rooms go by the item's own name)
static func facts(p: PixelPieces, g: PixelGround, at: Vector2, parts: Array, tag := "") -> Dictionary:
	var f := {"solids": [] as Array[Rect2], "doors": [] as Array[Vector3], "inside": [], "lamps": []}
	for e in parts:
		var id: String = e[0]
		if not p.has(id):
			continue
		var o := _opt(e)
		var k: float = o.get("k", 1.0)
		var x: float = at.x + float(e[1])
		var z: float = at.y + float(e[2])
		var y: float = g.height_at(x, z)
		var d: Dictionary = p.piece(id)
		var ins: Dictionary = d.get("inside", {})
		if not ins.is_empty() and is_equal_approx(k, 1.0) and p.has(str(ins["cut"])):
			walk_in(f, id if tag == "" else tag + "/" + id, Vector3(x, y, z), ins)
		else:
			for w in PlaceParts.WALLS.get(id.get_slice("+", 0), []):
				f["solids"].append(Rect2(x + w[0], z + w[1], w[2], w[3]))
			var s: Array = o.get("solid", PlaceParts.SOLID.get(id.get_slice("+", 0) if d.get("kind", "") != "layer" else id, []))
			if s.is_empty() and d.get("kind", "") == "building" and not id in PlaceParts.OPEN and not PlaceParts.WALLS.has(id.get_slice("+", 0)) and not o.has("solid"):
				s = d.get("footprint_m", [])
			if s.size() == 2:
				f["solids"].append(Rect2(x - float(s[0]) * 0.5 * k, z - float(s[1]) * 0.5 * k, float(s[0]) * k, float(s[1]) * k))
			elif s.size() == 4:
				f["solids"].append(Rect2(x + float(s[0]) * k, z + float(s[1]) * k, float(s[2]) * k, float(s[3]) * k))
		for q in PlaceParts.DOORS.get(id.get_slice("+", 0) if d.get("kind", "") == "building" else id, []):
			f["lamps"].append([Vector3(x + q[0], y + 2.4, z + q[1] + 0.6), PlaceParts.WARM * float(q[2]), 7.0, 0.0, false, true])
			f["doors"].append(Vector3(x + q[0], y, z + q[1] + 1.4))
		for l in PlaceParts.LAMPS.get(id.get_slice("+", 0) if d.get("kind", "") != "layer" else id, []):
			f["lamps"].append([Vector3(x + l[0] * k, y + l[1] * k, z + l[2] * k)] + l.slice(3))
	return f


## a walk-in building: its walls (a doorway gap on the south wall for each door) and its furniture stop the captain;
## the cutaway picture takes over when he steps inside (pixel/walk_in.gd). Local x east, local y north (= world -z).
static func walk_in(f: Dictionary, id: String, at: Vector3, ins: Dictionary) -> void:
	var solids: Array = f["solids"]
	var L := func(a: float, b: float, c: float, e: float, pad: float) -> Rect2:
		return Rect2(at.x + a - pad, at.z - e - pad, c - a + pad * 2.0, e - b + pad * 2.0)
	var w: Array = ins["walls"]
	var t := 0.25
	var pad := 0.22                   # the captain's half width
	var room := {"id": id, "cut": str(ins["cut"]), "p": at, "spec": ins, "rect": Rect2(at.x + w[0], at.z - w[3], w[2] - w[0], w[3] - w[1])}
	for r in ins.get("solid", []):    # extra walls (the dome's porch sides)
		solids.append(L.call(r[0], r[1], r[2], r[3], pad))
	if ins.has("round"):
		_round_walls(solids, at, float(ins["round"]) + 0.2, ins["doors"], pad)
		room["round"] = float(ins["round"])
	else:
		solids.append(L.call(w[0], w[3] - t, w[2], w[3], pad))      # north
		solids.append(L.call(w[2] - t, w[1], w[2], w[3], pad))      # east
		solids.append(L.call(w[0], w[1], w[0] + t, w[3], pad))      # west
		var xs: Array = ins["doors"].duplicate()
		xs.sort_custom(func(a, b): return a[0] < b[0])
		var cur: float = w[0]
		for dr in xs:
			solids.append(L.call(cur, w[1], float(dr[0]) - float(dr[1]) * 0.5, w[1] + t, pad))
			cur = float(dr[0]) + float(dr[1]) * 0.5
		solids.append(L.call(cur, w[1], w[2], w[1] + t, pad))
	for b in ins.get("blocks", []):
		solids.append(L.call(b[0], b[1], b[2], b[3], 0.15))
	f["inside"].append(room)


## a round wall (the dome) as a ring of small squares around (at, r), open where a south door is
static func _round_walls(solids: Array, at: Vector3, r: float, doors: Array, pad: float) -> void:
	var n := 40
	var hs := PI * r / n + 0.05
	for i in n:
		var a := TAU * (float(i) + 0.5) / n
		var lx := cos(a) * r
		var ly := sin(a) * r
		var open := false
		for dr in doors:
			if ly < 0.0 and absf(lx - float(dr[0])) < float(dr[1]) * 0.5 + hs:
				open = true
		if open:
			continue
		solids.append(Rect2(at.x + lx - hs - pad, at.z - ly - hs - pad, (hs + pad) * 2.0, (hs + pad) * 2.0))
