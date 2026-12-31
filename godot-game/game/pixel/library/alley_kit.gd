class_name AlleyKit
## Back alleys for any city (Grigor 12-31: "I want the alley to look like an alley, like a path between the buildings. So there
## should be added to the library back alleys, types of stuff"). Says what lies and stands where; whoever builds the city adds it.
##   lane()   a paved path from a to b, things along the wall the camera sees, an arch or a gate at its mouths, washing over it
##   lights(), air()   what glows in it and what steams, for whoever draws light and smoke (AlleyAir)
##   cut()    the floor and the knee-high walls of a building that gave way (SeePast), so the gap beside it still reads as a gap
## Street metres: x east, y north. Every answer is [piece, x, y, lift in m]. Pictures: blender/pixel_city/city_alley.py, city_alley_more.py

const LEN := 3.7                       # a length of paving (4 m drawn, the ends run into each other)
const WIDE := 3.3
## what leans on a wall: along the wall, out from it
const THINGS := {"bins": [3.0, 1.0], "crates": [2.6, 1.1], "grow": [2.5, 1.0], "nook": [3.2, 1.15], "units": [2.9, 0.85], "gas": [2.6, 0.85],
	"stair": [3.4, 1.05], "shrine": [1.8, 0.9], "cards": [2.8, 1.3], "mend": [3.2, 1.2], "wash": [3.0, 1.15], "door": [2.7, 1.0], "den": [2.4, 0.75], "paint": [3.0, 0.5],
	"pipes": [3.3, 0.65], "scrap": [3.0, 1.15], "coop": [2.6, 1.1], "dye": [3.2, 1.1], "meters": [2.1, 0.55], "cellar": [2.9, 1.1], "rain": [1.8, 0.85], "stash": [3.0, 1.05]}
const PROUD := {"paint": 0.26}         # a flat thing stands this much off the wall: heights come in 9 cm steps, closer they flicker into it
const OVER := ["line", "lamps", "bridge", "props"]         # from wall to wall over it, where the walls are 2.4 to 3.6 m apart
const MOUTH := ["arch", "gate", "veil"]                    # what you walk through at its end (the same)
const PAVES := ["sett", "mud", "brick", "slab"]
const OUT := 0.45
const WALK := 1.2                      # this much stays free to walk beside a thing
## light: piece -> [[along the wall, out from it, height, colour, reach], ...]; over a lane: across it, along it
const WARM := Color(1.5, 1.0, 0.52)
const RED := Color(1.5, 0.30, 0.20)
const LIGHTS := {"arch": [[0.0, 0.0, 2.4, WARM, 8.0]], "veil": [[0.0, -0.3, 2.1, Color(1.5, 0.62, 0.34), 6.5]], "lamps": [[0.0, 0.0, 3.2, Color(1.4, 0.82, 0.44), 8.0]], "bridge": [[0.3, -0.4, 3.0, WARM, 6.0]],
	"shrine": [[0.0, 0.6, 1.2, Color(1.4, 0.85, 0.42), 5.0]], "cards": [[0.0, 0.75, 1.7, WARM, 6.0]], "mend": [[-0.7, 0.5, 1.9, WARM, 6.0]], "door": [[0.1, 0.6, 2.0, WARM, 6.5]], "den": [[0.0, 0.5, 2.4, RED, 6.0]],
	"cellar": [[-0.4, 0.55, 0.4, Color(1.3, 0.8, 0.4), 4.0]], "fire": [[0.0, 0.0, 1.0, Color(1.6, 0.72, 0.28), 8.0]]}
## what rises from it: piece -> [kind, along, out, height]
const AIR := {"door": ["steam", 0.95, 0.4, 2.9], "pipes": ["steam", -0.7, 0.35, 0.7], "wash": ["mist", -0.35, 0.5, 0.9], "dye": ["mist", -0.1, 0.5, 0.95], "fire": ["fire", 0.0, 0.0, 0.85]}


## a, b = its ends on the middle line (north-south or east-west). o:
##   wide, seed   wall to wall; the dice
##   pave         one of PAVES
##   a, b         what stands across its two ends (MOUTH)
##   over         [OVER, ...] spread along it
##   things       what leans on the wall this view shows, in order; without it the dice choose
##   walls        where that wall is not one straight line: [[from, to, metres from the middle to the wall, wide there, things], ...],
##                metres along from a; nothing stands outside them
##   clear        [[from, to], ...] with nothing in them: a door, a shop
##   mid          [[piece, along, across], ...] standing free
static func lane(a: Vector2, b: Vector2, o := {}) -> Array:
	var out: Array = []
	var east := absf(b.x - a.x) > absf(b.y - a.y)
	var long := a.distance_to(b)
	var dir := (b - a) / maxf(long, 0.01)
	var side := Vector2(0, 1) if east else Vector2(1, 0)      # the wall this view shows: north of a lane east, east of a lane north
	var way := "e" if east else "n"
	var wide: float = o.get("wide", WIDE)
	var pave: String = o.get("pave", "sett")
	var dice := RandomNumberGenerator.new()
	dice.seed = int(o.get("seed", 1)) * 7919 + 13
	var n := maxi(1, ceili((long - 0.3) / LEN))
	for i in n:
		var q := a + dir * (long * (i + 0.5) / n)
		var id := "city_lane_%s%d" % [way, 1 + (i + int(o.get("seed", 1))) % 2] if pave == "sett" else "city_lane_%s_%s" % [pave, way]
		out.append([id, q.x, q.y, 0.03 + 0.002 * (i % 2)])
	for m in ["a", "b"]:
		if o.has(m):
			var q2 := a + dir * 0.35 if m == "a" else b - dir * 0.35
			out.append(["city_al_%s_%s" % [o[m], way], q2.x, q2.y, 0.0])
	var over: Array = o.get("over", [])
	for i in over.size():
		var q3 := a + dir * (long * (i + 0.7) / (over.size() + 0.4))
		out.append(["city_al_%s_%s" % [over[i], way], q3.x, q3.y, 0.0])
	for m in o.get("mid", []):
		var q4: Vector2 = a + dir * float(m[1]) + side * float(m[2])
		out.append(["city_al_" + str(m[0]), q4.x, q4.y, 0.0])
	for w in o.get("walls", [[0.5, long, wide * 0.5, wide, o.get("things", [])]]):
		_lean(out, a, dir, side, "s" if east else "w", w, o.get("clear", []), dice)
	return out


static func _lean(out: Array, a: Vector2, dir: Vector2, side: Vector2, face: String, w: Array, clear: Array, dice: RandomNumberGenerator) -> void:
	var deck: Array = w[4].duplicate()
	var free := deck.is_empty()
	if free:
		deck = THINGS.keys()
		for i in range(deck.size() - 1, 0, -1):
			var j := dice.randi_range(0, i)
			var h = deck[i]
			deck[i] = deck[j]
			deck[j] = h
	# (things named: what room they leave is shared out between them, so a lane is not all at its one end)
	var room: float = float(w[1]) - 0.4 - float(w[0]) - 0.4
	for id in deck:
		room -= float(THINGS[id][0])
	for c in clear:
		room -= maxf(0.0, minf(c[1], w[1]) - maxf(c[0], w[0]))
	var gap := clampf(room / maxi(deck.size(), 1), 0.35, 5.0)
	var t: float = float(w[0]) + 0.4
	var k := 0
	while k < deck.size():
		var id: String = deck[k]
		var l: float = THINGS[id][0]
		if t + l > float(w[1]) - 0.3:
			break
		var hit := -1.0
		for c in clear:
			if t < float(c[1]) and t + l > float(c[0]):
				hit = float(c[1])
		if hit >= 0.0:
			t = hit + 0.05
			continue
		k += 1
		if float(w[3]) - float(THINGS[id][1]) < WALK:
			continue
		var at := a + dir * (t + l * 0.5) + side * (float(w[2]) - OUT - float(PROUD.get(id, 0.0)))
		out.append(["city_al_%s_%s" % [id, face], at.x, at.y, 0.0])
		t += l + (dice.randf_range(0.5, 2.2) if free else gap * dice.randf_range(0.6, 1.3))


## where a spot of a laid thing is on the ground: its along and out (or across and along, for what hangs over a lane)
static func _of(e: Array, u: float, v: float) -> Vector2:
	match str(e[0]).get_slice("_", 3):
		"s": return Vector2(e[1] + u, e[2] + OUT - v)
		"w": return Vector2(e[1] + OUT - v, e[2] + u)
		"e": return Vector2(e[1] + v, e[2] + u)
	return Vector2(e[1] + u, e[2] + v)


## the lights of what lane() laid: [x, y, height, colour, reach]
static func lights(list: Array) -> Array:
	var out: Array = []
	for e in list:
		for l in LIGHTS.get(str(e[0]).get_slice("_", 2), []) if str(e[0]).begins_with("city_al_") else []:
			var q := _of(e, l[0], l[1])
			out.append([q.x, q.y, l[2], l[3], l[4]])
	return out


## steam, mist and fire: [kind, x, y, height]
static func air(list: Array) -> Array:
	var out: Array = []
	for e in list:
		var k := str(e[0]).get_slice("_", 2)
		if str(e[0]).begins_with("city_al_") and AIR.has(k):
			var q := _of(e, AIR[k][1], AIR[k][2])
			out.append([AIR[k][0], q.x, q.y, AIR[k][3]])
	return out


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
