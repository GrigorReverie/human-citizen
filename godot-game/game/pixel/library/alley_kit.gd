class_name AlleyKit
## Back alleys for any city (Grigor 12-31: "I want the alley to look like an alley, like a path between the buildings. So there
## should be added to the library back alleys, types of stuff"). Says what lies and stands where; whoever builds the city adds it.
##   lane()   a paved path with a wet gutter from a to b, things along the wall the camera sees, arches at its mouths, washing over it
##   cut()    the floor and the knee-high walls of a building that gave way (SeePast), so the gap beside it still reads as a gap
## Street metres: x east, y north. Every answer is [piece, x, y, lift in m]. Pictures: blender/pixel_city/city_alley.py

const LEN := 3.7                       # a length of paving (4 m drawn, the ends run into each other)
const WIDE := 3.3
const THINGS := {"bins": [3.0, 1.0], "crates": [2.6, 1.1], "grow": [2.5, 1.0], "nook": [3.2, 1.15], "units": [2.9, 0.85], "gas": [2.6, 0.85]}      # along the wall, out from it
const OUT := 0.45
const WALK := 1.2                      # this much stays free to walk beside a thing


## a, b = its ends on the middle line (north-south or east-west). o: wide (wall to wall), seed, arch ("a", "b", "ab"), lines (how
## many washing lines), wall (how far the wall with things stands from the middle; wide / 2), clear ([[from, to], ...] metres from a
## with nothing in them: a door, a shop), things (names in order; without it the dice choose)
static func lane(a: Vector2, b: Vector2, o := {}) -> Array:
	var out: Array = []
	var east := absf(b.x - a.x) > absf(b.y - a.y)
	var long := a.distance_to(b)
	var dir := (b - a) / maxf(long, 0.01)
	var side := Vector2(0, 1) if east else Vector2(1, 0)      # the wall this view shows: north of a lane east, east of a lane north
	var way := "e" if east else "n"
	var wide: float = o.get("wide", WIDE)
	var dice := RandomNumberGenerator.new()
	dice.seed = int(o.get("seed", 1)) * 7919 + 13
	var n := maxi(1, ceili((long - 0.3) / LEN))
	for i in n:
		var q := a + dir * (long * (i + 0.5) / n)
		out.append(["city_lane_%s%d" % [way, 1 + (i + int(o.get("seed", 1))) % 2], q.x, q.y, 0.03 + 0.002 * (i % 2)])
	for m in str(o.get("arch", "")):
		var q2 := a + dir * 0.35 if m == "a" else b - dir * 0.35
		out.append(["city_al_arch_" + way, q2.x, q2.y, 0.0])
	var lines: int = o.get("lines", 0)
	for i in lines:
		var q3 := a + dir * (long * (i + 0.7) / (lines + 0.4))
		out.append(["city_al_line_" + way, q3.x, q3.y, 0.0])
	var wall: float = o.get("wall", wide * 0.5)
	var deck: Array = o.get("things", []).duplicate()
	var free := deck.is_empty()
	if free:
		deck = THINGS.keys()
		for i in range(deck.size() - 1, 0, -1):
			var j := dice.randi_range(0, i)
			var h = deck[i]
			deck[i] = deck[j]
			deck[j] = h
	var t := 0.9
	var k := 0
	while k < deck.size() * (3 if free else 1):
		var id: String = deck[k % deck.size()]
		var w: float = THINGS[id][0]
		if t + w > long - 0.4:
			break
		var hit := -1.0
		for c in o.get("clear", []):
			if t < float(c[1]) and t + w > float(c[0]):
				hit = float(c[1])
		if hit >= 0.0:
			t = hit + 0.05
			continue
		k += 1
		if wide - float(THINGS[id][1]) < WALK:
			continue
		var at := a + dir * (t + w * 0.5) + side * (wall - OUT)
		out.append(["city_al_%s_%s" % [id, "s" if east else "w"], at.x, at.y, 0.0])
		t += w + dice.randf_range(0.5, 2.2)
	return out


## the lanterns under its arches: [x, y, height]
static func lanterns(list: Array) -> Array:
	return list.filter(func(e): return str(e[0]).begins_with("city_al_arch")).map(func(e): return [e[1], e[2], 2.4])


## x, y = its middle, w, d = its size, sd = the dice. A shop or two in front (south), rooms behind, walls with a gap for the doors
static func cut(x: float, y: float, w: float, d: float, sd := 0) -> Array:
	var out: Array = []
	var f := 3.6
	var nx := ceili((w - 0.1) / f)
	var ny := ceili((d - 0.1) / f)
	var full := {Vector2i(sd % nx, 0): "city_cut_shop", Vector2i((sd + 1) % nx, ny - 1): "city_cut_room"}
	for i in nx:
		for j in ny:
			out.append([full.get(Vector2i(i, j), "city_cut_tile" if j == 0 else "city_cut_wood"),
				x + _step(i, nx, w - f), y + _step(j, ny, d - f), 0.05 + 0.004 * j + 0.002 * (i % 2)])
	_wall(out, true, x, y - d * 0.5 + 0.17, w)
	_wall(out, true, x, y + d * 0.5 - 0.17, w)
	_wall(out, false, x - w * 0.5 + 0.17, y, d)
	_wall(out, false, x + w * 0.5 - 0.17, y, d)
	# inside: one wall along the house and one across, each with a way through
	var my := y - d * 0.5 + minf(3.6, d * 0.5)
	var mx := x + (0.12 if sd % 2 else -0.14) * w
	_wall(out, true, x - w * 0.25 - 0.55, my, w * 0.5 - 1.1)
	_wall(out, true, x + w * 0.25 + 0.55, my, w * 0.5 - 1.1)
	var back := y + d * 0.5 - my
	if back > 5.0:
		_wall(out, false, mx, my + 0.5 * (back - 1.2), back - 1.2)
	return out


static func _step(i: int, n: int, span: float) -> float:
	return 0.0 if n < 2 else (float(i) / (n - 1) - 0.5) * span


static func _wall(out: Array, east: bool, x: float, y: float, long: float) -> void:
	var l := 3.2
	var n := ceili((long - 0.05) / l)
	for i in n:
		var u := _step(i, n, long - l)
		out.append(["city_cut_e" if east else "city_cut_n", x + (u if east else 0.0), y + (0.0 if east else u), (0.09 if east else 0.095) + 0.002 * (i % 2)])
