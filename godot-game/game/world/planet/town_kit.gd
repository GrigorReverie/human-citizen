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


## which building types stand at the two town slots / outpost slots: [[type, offset from centre], ...]
static func slots(size: String, n: int) -> Array:
	match size:
		"town":
			return [[TYPES[n % 4], Vector2(-17, -8)], [TYPES[(n + 1 + (n / 4) % 3) % 4], Vector2(17, -8)]]
		"camp":
			return [[TYPES[n % 4] if n % 4 != 3 else "habitat", Vector2(-17, -8)]]
		"outpost":
			return [[TYPES[n % 4], Vector2(-17, -8)], [TYPES[(n + 2) % 4], Vector2(17, -8)]]
	return [[TYPES[n % 4], Vector2(-21, -6)], [TYPES[(n + 1) % 4], Vector2(21, -6)], [TYPES[(n + 3) % 4], Vector2(0, -10)]]


static func build(s: PlanetStream, q: Vector2, idx: int) -> void:
	_pad(s, q + Vector2(0, 20))
	_building(s, TYPES[idx % 4], q + Vector2(-17, -8))
	_building(s, TYPES[(idx + 1 + (idx / 4) % 3) % 4], q + Vector2(17, -8))
	# road lamps, tanks and a comms mast between them
	for lx in [-26.0, -8.0, 8.0, 26.0]:
		_cyl(s, q + Vector2(lx, 6.0), 0.09, 6.0, STEEL, false)
	_cyl(s, q + Vector2(0, -14), 0.16, 18.0, STEEL, false)
	for tx in [-3.0, 3.0]:
		_cyl(s, q + Vector2(tx, -6), 2.0, 5.0, STEEL, true)


## a camp (pad + one hut + crates), an outpost (pad + two buildings + lamps) or a hamlet (three buildings + mast);
## kinds of building picked from the place's number so no two read the same
static func build_outpost(s: PlanetStream, q: Vector2, p: Dictionary) -> void:
	var n: int = p["n"]
	_pad(s, q + Vector2(0, 20))
	match p["size"]:
		"camp":
			_building(s, TYPES[n % 4] if n % 4 != 3 else "habitat", q + Vector2(-17, -8))
			for i in 3:
				_box(s, q + Vector2(6 + i * 1.5, -6), _h(s, q + Vector2(6 + i * 1.5, -6)), Vector3(1.25, 1.25, 1.25), Color("8d8c7b"))
			_cyl(s, q + Vector2(8, 6), 0.09, 6.0, STEEL, false)
			if p.get("hostile", false):
				_raider_extras(s, q + Vector2(0, 20), n)
		"outpost":
			_building(s, TYPES[n % 4], q + Vector2(-17, -8))
			_building(s, TYPES[(n + 2) % 4], q + Vector2(17, -8))
			for lx in [-8.0, 8.0]:
				_cyl(s, q + Vector2(lx, 6.0), 0.09, 6.0, STEEL, false)
		_:
			_building(s, TYPES[n % 4], q + Vector2(-21, -6))
			_building(s, TYPES[(n + 1) % 4], q + Vector2(21, -6))
			_building(s, TYPES[(n + 3) % 4], q + Vector2(0, -10))
			_cyl(s, q + Vector2(24, 6), 0.16, 18.0, STEEL, false)
			for tx in [-3.0, 3.0]:
				_cyl(s, q + Vector2(26 + tx, 10), 2.0, 5.0, STEEL, true)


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
	for sx in [-0.5, 0.0, 0.5]:
		for sz in [-0.5, 0.0, 0.5]:
			b = maxf(b, _h(s, c + Vector2(sx * w, sz * d)))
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
static func _pad(s: PlanetStream, c: Vector2) -> void:
	var y := _base(s, c, 22.0, 22.0)
	_box(s, c, y - 0.4, Vector3(22, 0.4, 22), PAD, false)
	for i in 4:
		var sg := Vector2(1 if i % 2 == 0 else -1, 1 if i < 2 else -1)
		_cyl(s, c + sg * 11.0, 0.12, 1.0, ORANGE, false)
	for e in 2:
		_box(s, c + Vector2(0, 11.2 * (1 if e == 0 else -1)), y, Vector3(22, 0.05, 0.4), Color("e0b020"), false)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.6
	tm.outer_radius = 5.0
	ring.mesh = tm
	ring.material_override = s.main.toon(Color("6d6a62"))
	ring.position = Vector3(c.x, y + 0.04, c.y)
	s._cur.add_child(ring)
	s._clear.append(Vector3(c.x, c.y, 17.0))


## a room: four walls (door gap `door` m wide on the +z wall, centred at `dx`), floor, roof (returned, registered to fade)
static func _room(s: PlanetStream, c: Vector2, w: float, d: float, h: float, col: Color, door := 2.2, open_front := false) -> float:
	var y := _base(s, c, w, d)
	_box(s, c, y - 0.4, Vector3(w, 0.4, d), FLOOR, false)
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


static func _building(s: PlanetStream, kind: String, c: Vector2) -> void:
	match kind:
		"cantina":
			var y := _room(s, c, 14.0, 10.0, 3.2, WALL)
			_box(s, c + Vector2(0, -3.2), y, Vector3(7, 1.1, 0.9), WOOD)                  # bar
			for i in 4:
				_cyl(s, c + Vector2(-2.4 + i * 1.6, -2.3), 0.25, 0.7, DARK, false)
			for t in [Vector2(-4, 1), Vector2(0, 2), Vector2(4, 1)]:
				_table(s, c + t, y)
			_box(s, c + Vector2(6.8, -2.0), y + 1.0, Vector3(0.1, 1.4, 2.4), ORANGE, false)     # job board on the wall
			_box(s, c + Vector2(-6.4, -3.5), y, Vector3(0.8, 2.0, 2.0), STEEL)               # cold store
		"depot":
			var y := _room(s, c, 14.0, 9.0, 3.4, WALL2)
			_box(s, c + Vector2(-3.5, -2.5), y, Vector3(3.0, 0.9, 1.2), WOOD)                # desk
			_box(s, c + Vector2(-3.5, -2.0), y + 0.9, Vector3(0.9, 0.5, 0.05), GLASS, false)
			for i in 3:
				_box(s, c + Vector2(3.0 + i * 1.6, -3.6), y, Vector3(1.25, 1.25, 1.25), Color("8d8c7b"))   # stacked crates
			_box(s, c + Vector2(3.8, -3.6), y + 1.25, Vector3(1.25, 1.25, 1.25), Color("6d7161"))
			_box(s, c + Vector2(-6.4, 1.0), y, Vector3(0.6, 2.2, 5.0), STEEL)                 # shelving
		"habitat":
			var y := _room(s, c, 12.0, 8.0, 3.0, WALL)
			_box(s, c + Vector2(0, 0.5), y, Vector3(0.3, 3.0, 5.0), WALL2)                    # a partition between airlock and bunks
			for i in 3:
				_box(s, c + Vector2(-5.0, -2.6 + i * 2.2), y, Vector3(2.0, 0.5, 0.9), Color("5f6f7a"))   # bunks
			_box(s, c + Vector2(4.0, -2.0), y, Vector3(1.6, 0.9, 1.6), WOOD)
			var dome := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 3.0
			sm.height = 3.0
			sm.is_hemisphere = true
			dome.mesh = sm
			dome.material_override = s.main.toon(WALL2)
			dome.position = Vector3(c.x, y + 3.3, c.y - 1.0)
			s._cur.add_child(dome)
		"hangar":
			var y := _room(s, c, 16.0, 12.0, 5.0, WALL, 2.2, true)
			_box(s, c + Vector2(-6.5, -4.5), y, Vector3(2.5, 1.0, 1.0), STEEL)               # workbench
			for i in 4:
				_box(s, c + Vector2(5.0 + (i % 2) * 1.35, -4.8 + (i / 2) * 1.35), y, Vector3(1.25, 1.25, 1.25), Color("8d8c7b") if i % 2 == 0 else Color("6d7161"))
			_cyl(s, c + Vector2(0, 0), 0.08, 4.4, STEEL, false)                               # a hanging lamp pole
	s._clear.append(Vector3(c.x, c.y, 14.0))
