class_name TownKit
extends RefCounted
## Greybox towns of the generated planet (round 3b): a landing pad with Halden's pad props plus buildings you can
## walk into, built only from plain shapes at real sizes (doors 2.2 m, storeys 3 m). Four types (CANTINA, DEPOT,
## HABITAT, HANGAR); each town gets two of them, chosen by its number. Roofs fade away while the captain is inside.
## Everything goes into the chunk node the stream is building (`s._cur`).

const TYPES := ["cantina", "depot", "habitat", "hangar"]
const WALL := Color("bdb8ac")
const WALL2 := Color("a9a08e")
const DARK := Color("3b3f44")
const STEEL := Color("8e9296")
const GLASS := Color("7d9fae")
const ORANGE := Color("d9642c")
const WOOD := Color("8a6a46")
const FLOOR := Color("7c7568")
const PAD := Color("a9a79f")
const LIFT := 0.06        # floors and pads sit this far above the level ground, so the two surfaces never share a plane (that flickered)


## the plan of a settlement (town_plan.gd), kept per settlement so the people and the map read the same one
static func plan_for(s: PlanetStream, q: Vector2, size: String, n: int) -> Dictionary:
	return TownPlan.make(size, n, TownPlan.loc_of(s.biome_at(q.x, q.y)))


## a town (plan size "village")
static func build(s: PlanetStream, q: Vector2, idx: int) -> Dictionary:
	var plan := plan_for(s, q, "village", idx)
	build_plan(s, q, plan)
	return plan


## a camp, hamlet or outpost, built from its plan: kinds of building picked from the place's number so no two read the same
static func build_outpost(s: PlanetStream, q: Vector2, p: Dictionary) -> Dictionary:
	var plan := plan_for(s, q, p["size"], p["n"])
	build_plan(s, q, plan)
	if p.get("hostile", false) and p["size"] == "camp":
		# raider camp: the extras stand around the plan's own pad
		var pc := q
		for part in plan["parts"]:
			if part["k"] == "pad":
				pc = q + TownPlan.centre_m(plan, part)
		_raider_extras(s, pc, int(p["n"]))
	return plan


## draw a settlement from its plan: every part where the plan says, doors to the south, the pad at the south edge.
## q = the settlement centre (the plan's site centre), metres local to the stream.
static func build_plan(s: PlanetStream, q: Vector2, plan: Dictionary) -> void:
	var big: bool = plan["size"] == "village"
	for p in plan["parts"]:
		var k: String = p["k"]
		var c: Vector2 = q + TownPlan.centre_m(plan, p)
		var sz := Vector2(p["w"], p["h"]) * TownPlan.CELL
		var r: float = maxf(sz.x, sz.y) * 0.5 + 3.0
		if k == "pad":
			_pad(s, c, sz.x)
			s._clear.append(Vector3(c.x, c.y, sz.x * 0.75))
			continue
		s._clear.append(Vector3(c.x, c.y, r))
		if TownPlan.enterable(k):
			_building(s, TownPlan.room_type(k), c, sz.x, sz.y, k)
		else:
			_part(s, k, c, sz, p)
	for l in plan["lamps"]:
		var lp: Vector2 = q + Vector2((l.x + 0.5 - plan["cx"]) * TownPlan.CELL, (l.y + 0.5 - plan["cy"]) * TownPlan.CELL)
		_cyl(s, lp, 0.09, 6.0, STEEL, false)
	if plan["fence"]:
		_fence(s, q, plan)
	s._clear.append(Vector3(q.x, q.y, TownPlan.CELL * maxf(plan["W"], plan["H"]) * 0.55))


## a part that is not a walk-in room: flat ground (plaza, field, yard), poles and towers, tanks, sheds, small things
static func _part(s: PlanetStream, k: String, c: Vector2, sz: Vector2, p: Dictionary) -> void:
	var K: Array = TownPlan.KIT[k]
	var col := Color(K[4]).lerp(Color("5c5a54"), 0.15)
	var ht: float = K[3]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p["i"]) * 131 + int(absf(c.x))
	col = col.lightened(rng.randf_range(-0.05, 0.05))
	if TownPlan.FLAT.has(k):
		var y := _base(s, c, sz.x, sz.y)
		_box(s, c, y - 0.4, Vector3(sz.x, 0.45, sz.y), col, false)
		if k == "plaza":
			_box(s, c, y - 0.3, Vector3(sz.x * 0.5, 0.5, sz.y * 0.5), col.lightened(0.08), false)
		return
	match k:
		"tank", "drum", "well", "cond", "wtower", "wind", "mast", "tower", "lamp", "flag", "beacon", "fire", "latrine":
			var r := 0.5
			match k:
				"tank": r = 1.4
				"drum": r = 0.35
				"wtower": r = 1.6
				"mast", "lamp", "wind": r = 0.14
				"flag": r = 0.06
				"tower": r = 0.9
				"fire": r = 0.5
				"well": r = 0.5
			_cyl(s, c, r, ht, col, k != "flag" and k != "lamp" and k != "mast" and k != "wind" and k != "fire")
			if k == "tower":
				_box(s, c, _h(s, c) + ht - 0.1, Vector3(3.0, 1.6, 3.0), col.darkened(0.15), false)
			if k == "flag":
				_box(s, c + Vector2(0.6, 0), _h(s, c) + ht - 1.6, Vector3(1.2, 0.9, 0.05), Color("c4544a"), false)
		"solar", "battery", "solarbox", "crates", "rack", "stove", "chairs", "stall", "barr", "rover", "awning", "bedroll", "tent", "hut":
			var w := minf(sz.x, 5.0) if k != "solar" else sz.x
			var d := minf(sz.y, 3.0) if k != "solar" else sz.y * 0.5
			if k == "crates" or k == "rack" or k == "stove" or k == "chairs":
				w = minf(sz.x, 2.0)
				d = minf(sz.y, 1.2)
			_box(s, c, _h(s, c), Vector3(w, ht, d), col, not (k == "bedroll" or k == "awning" or k == "chairs"))
			if k == "solar":
				_box(s, c + Vector2(0, -0.2), _h(s, c) + ht, Vector3(w, 0.1, d + 0.5), Color("27324c"), false)
		_:
			# a closed shed or hall (greenhouse, mine head, chapel, vault, plant rooms): a plain box at its real height
			var w2 := sz.x - 0.6
			var d2 := sz.y - 0.6
			var y := _base(s, c, w2, d2)
			_box(s, c, y - 0.4 + LIFT, Vector3(sz.x, 0.4, sz.y), FLOOR, false)
			var m := _box(s, c, y, Vector3(w2, ht, d2), col)
			if k == "glass" or k == "fungus":
				m.material_override = s.main.toon(Color(K[4]))
			_box(s, c + Vector2(0, d2 * 0.5 + 0.05), y, Vector3(1.4, 2.2, 0.12), DARK, false)        # a door facing south


## the fence round the main site with a gate on the south side
static func _fence(s: PlanetStream, q: Vector2, plan: Dictionary) -> void:
	var w: float = plan["W"] * TownPlan.CELL - 6.0
	var d: float = plan["H"] * TownPlan.CELL - 6.0
	var col := Color("6c727c")
	for sx in [-1.0, 1.0]:
		var c := q + Vector2(sx * w * 0.5, 0)
		var y := _base(s, c, 0.2, d)
		_box(s, c, y, Vector3(0.12, 1.2, d), col, false)
	var cb := q + Vector2(0, -d * 0.5)
	_box(s, cb, _base(s, cb, w, 0.2), Vector3(w, 1.2, 0.12), col, false)
	for sx in [-1.0, 1.0]:
		var cs := q + Vector2(sx * (w * 0.25 + 3.0), d * 0.5)
		_box(s, cs, _base(s, cs, w * 0.5 - 6.0, 0.2), Vector3(w * 0.5 - 6.0, 1.2, 0.12), col, false)


## what makes a camp a raider camp: a ring of low barricades with a gap, a tall pole with a dark rag, scrap crates and a
## burn barrel. Plain colours, no stripes (the faction look stays minimal).
static func _raider_extras(s: PlanetStream, c: Vector2, n: int) -> void:
	var scrap := Color("6a5a4a")
	for i in 7:
		var a := TAU * float(i) / 8.0 + float(n % 7) * 0.3        # 8 slots, one left open
		var pos := c + Vector2(cos(a), sin(a)) * 13.0
		_box(s, pos, _h(s, pos), Vector3(3.2, 1.1, 0.7), scrap)
	_cyl(s, c + Vector2(-3, -3), 0.07, 7.0, DARK, false)
	_box(s, c + Vector2(-2.4, -3), _h(s, c + Vector2(-2.4, -3)) + 5.2, Vector3(1.1, 1.3, 0.05), Color("3a2a26"), false)
	_cyl(s, c + Vector2(3, 2), 0.45, 0.95, Color("5a4a3a"), true)
	for i in 2:
		_box(s, c + Vector2(-6 - i * 1.4, 5), _h(s, c + Vector2(-6 - i * 1.4, 5)), Vector3(1.2, 1.2, 1.2), Color("7a6a55"))


# ------------------------------------------------------------------ pieces
static func _h(s: PlanetStream, p: Vector2) -> float:
	return s.height_at(p.x, p.y)


static func _base(s: PlanetStream, c: Vector2, w: float, d: float) -> float:
	var b := -1.0e9
	var n := 3 if maxf(w, d) < 30.0 else 7          # a big pad or yard samples more points, so no corner of the ground rises above it
	for i in n:
		for j in n:
			b = maxf(b, _h(s, c + Vector2((i / float(n - 1) - 0.5) * w, (j / float(n - 1) - 0.5) * d)))
	return b


static func _box(s: PlanetStream, c: Vector2, y: float, size: Vector3, col: Color, solid := true) -> MeshInstance3D:
	return s._blk(Vector3(c.x, y, c.y), size, col, solid)


static func _cyl(s: PlanetStream, c: Vector2, r: float, h: float, col: Color, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	mi.material_override = s.main.toon(col)
	var y := _h(s, c)
	mi.position = Vector3(c.x, y + h * 0.5 - 0.1, c.y)
	s._cur.add_child(mi)
	s.main.hf.add_caster(mi)
	if solid:
		s._solid_cyl(Vector3(c.x, 0, c.y), r, h)


## a flat pad (22 m) with a hazard edge, corner lights and a centre ring, like Halden's
static func _pad(s: PlanetStream, c: Vector2, size := 22.0) -> void:
	var y := _base(s, c, size, size)
	_box(s, c, y - 0.4 + LIFT, Vector3(size, 0.4, size), PAD, false)
	for i in 4:
		var sg := Vector2(1 if i % 2 == 0 else -1, 1 if i < 2 else -1)
		_cyl(s, c + sg * (size * 0.5), 0.12, 1.0, ORANGE, false)
	for e in 2:
		_box(s, c + Vector2(0, (size * 0.5 + 0.2) * (1 if e == 0 else -1)), y + LIFT, Vector3(size, 0.05, 0.4), Color("e0b020"), false)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = size * 0.2
	tm.outer_radius = size * 0.2 + 0.4
	ring.mesh = tm
	ring.material_override = s.main.toon(Color("6d6a62"))
	ring.position = Vector3(c.x, y + LIFT + 0.04, c.y)
	s._cur.add_child(ring)


## a room: four walls (door gap `door` m wide on the +z wall, centred at `dx`), floor, roof (returned, registered to fade)
static func _room(s: PlanetStream, c: Vector2, w: float, d: float, h: float, col: Color, door := 2.2, open_front := false) -> float:
	var y := _base(s, c, w, d)
	_box(s, c, y - 0.4 + LIFT, Vector3(w, 0.4, d), FLOOR, false)
	var t := 0.3
	_box(s, c + Vector2(0, -d * 0.5), y, Vector3(w, h, t), col)                       # back
	_box(s, c + Vector2(-w * 0.5, 0), y, Vector3(t, h, d), col)                       # left
	_box(s, c + Vector2(w * 0.5, 0), y, Vector3(t, h, d), col)                        # right
	if not open_front:
		var seg := (w - door) * 0.5
		_box(s, c + Vector2(-(door + seg) * 0.5, d * 0.5), y, Vector3(seg, h, t), col)
		_box(s, c + Vector2((door + seg) * 0.5, d * 0.5), y, Vector3(seg, h, t), col)
		_box(s, c + Vector2(0, d * 0.5), y + 2.2, Vector3(door, h - 2.2, t), col, false)   # over the door
		_box(s, c + Vector2(-door * 0.5 - 0.6, d * 0.5 + 0.18), y + 1.0, Vector3(1.2, 1.0, 0.06), GLASS, false)
	var roof := _box(s, c, y + h, Vector3(w + 0.6, 0.3, d + 0.6), DARK, false)
	s._roofs.append({"mi": roof, "rect": Rect2(c - Vector2(w, d) * 0.5, Vector2(w, d))})
	return y


static func _table(s: PlanetStream, c: Vector2, y: float) -> void:
	_box(s, c, y, Vector3(1.6, 0.8, 1.0), WOOD)
	for sg in [-1.0, 1.0]:
		_cyl(s, c + Vector2(sg * 1.2, 0), 0.25, 0.5, DARK, false)


## the point furniture hangs from: the room's centre moved to its back wall for a room deeper than the furniture's own plan
static func furniture_origin(kind: String, c: Vector2, d: float) -> Vector2:
	var dd: float = {"cantina": 10.0, "depot": 9.0, "habitat": 8.0, "hangar": 12.0}[kind]
	return c + Vector2(0, (dd - maxf(d, dd)) * 0.5)


## a walk-in building of one of the four room types, at the plan's size (never smaller than its furniture needs)
static func _building(s: PlanetStream, kind: String, c: Vector2, pw := 0.0, pd := 0.0, plan_kind := "") -> void:
	var dims := {"cantina": Vector2(14, 10), "depot": Vector2(14, 9), "habitat": Vector2(12, 8), "hangar": Vector2(16, 12)}
	var bw: float = maxf(pw, (dims[kind] as Vector2).x)
	var bd: float = maxf(pd, (dims[kind] as Vector2).y)
	var f := furniture_origin(kind, c, bd)       # furniture hangs on the back wall, whatever the room's depth
	match kind:
		"cantina":
			var y := _room(s, c, bw, bd, 3.2, WALL)
			_box(s, f + Vector2(0, -3.2), y, Vector3(7, 1.1, 0.9), WOOD)                  # bar
			for i in 4:
				_cyl(s, f + Vector2(-2.4 + i * 1.6, -2.3), 0.25, 0.7, DARK, false)
			for t in [Vector2(-4, 1), Vector2(0, 2), Vector2(4, 1)]:
				_table(s, f + t, y)
			_box(s, f + Vector2(6.8, -2.0), y + 1.0, Vector3(0.1, 1.4, 2.4), ORANGE, false)     # job board on the wall
			_box(s, f + Vector2(-6.4, -3.5), y, Vector3(0.8, 2.0, 2.0), STEEL)               # cold store
		"depot":
			var y := _room(s, c, bw, bd, 3.4, WALL2)
			_box(s, f + Vector2(-3.5, -2.5), y, Vector3(3.0, 0.9, 1.2), WOOD)                # desk
			_box(s, f + Vector2(-3.5, -2.0), y + 0.9, Vector3(0.9, 0.5, 0.05), GLASS, false)
			for i in 3:
				_box(s, f + Vector2(3.0 + i * 1.6, -3.6), y, Vector3(1.25, 1.25, 1.25), Color("8d8c7b"))   # stacked crates
			_box(s, f + Vector2(3.8, -3.6), y + 1.25, Vector3(1.25, 1.25, 1.25), Color("6d7161"))
			_box(s, f + Vector2(-6.4, 1.0), y, Vector3(0.6, 2.2, 5.0), STEEL)                 # shelving
		"habitat":
			var y := _room(s, c, bw, bd, 3.0, WALL)
			_box(s, f + Vector2(0, 0.5), y, Vector3(0.3, 3.0, 5.0), WALL2)                    # a partition between airlock and bunks
			for i in 3:
				_box(s, f + Vector2(-5.0, -2.6 + i * 2.2), y, Vector3(2.0, 0.5, 0.9), Color("5f6f7a"))   # bunks
			_box(s, f + Vector2(4.0, -2.0), y, Vector3(1.6, 0.9, 1.6), WOOD)
			var dome := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 3.0
			sm.height = 3.0
			sm.is_hemisphere = true
			dome.mesh = sm
			dome.material_override = s.main.toon(WALL2)
			dome.position = Vector3(f.x, y + 3.3, f.y - 1.0)
			s._cur.add_child(dome)
		"hangar":
			var y := _room(s, c, bw, bd, 5.0, WALL, 2.2, true)
			_box(s, f + Vector2(-6.5, -4.5), y, Vector3(2.5, 1.0, 1.0), STEEL)               # workbench
			for i in 4:
				_box(s, f + Vector2(5.0 + (i % 2) * 1.35, -4.8 + (i / 2) * 1.35), y, Vector3(1.25, 1.25, 1.25), Color("8d8c7b") if i % 2 == 0 else Color("6d7161"))
			_cyl(s, f + Vector2(0, 0), 0.08, 4.4, STEEL, false)                               # a hanging lamp pole
