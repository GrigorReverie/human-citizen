class_name Glyphs
## Line icons for the hold menu's round buttons (Grigor 2026-12-15: "find icons wherever appropriate instead of text").
## Drawn as polylines in a 20 x 20 box round (0, 0): no new art. for_label() picks one from the option's words, and
## group_of() says which branch an option belongs to (the menu groups crowded rings: tap a group, its options fan out).

const GROUPS := {"FIRE": "group_fire", "MOVE": "group_move", "ORDERS": "group_orders"}


static func _circle(r: float, c := Vector2.ZERO, n := 16) -> Array:
	var out := []
	for i in n + 1:
		out.append(c + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r)
	return out


static func _arc(r: float, a0: float, a1: float, c := Vector2.ZERO, n := 10) -> Array:
	var out := []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


static func _cross(r: float) -> Array:
	return [[Vector2(-r, 0), Vector2(r, 0)], [Vector2(0, -r), Vector2(0, r)]]


static func shape(g: String) -> Array:
	match g:
		"talk":
			return [[Vector2(-8, -6), Vector2(8, -6), Vector2(8, 3), Vector2(1, 3), Vector2(-3, 8), Vector2(-3, 3), Vector2(-8, 3), Vector2(-8, -6)]]
		"report":
			return [[Vector2(-6, -9), Vector2(6, -9), Vector2(6, 9), Vector2(-6, 9), Vector2(-6, -9)], [Vector2(-3, -4), Vector2(3, -4)], [Vector2(-3, 0), Vector2(3, 0)], [Vector2(-3, 4), Vector2(1, 4)]]
		"look":
			return [[Vector2(-9, 0), Vector2(-4, -5), Vector2(4, -5), Vector2(9, 0), Vector2(4, 5), Vector2(-4, 5), Vector2(-9, 0)], _circle(2.6)]
		"walk":
			return [[Vector2(-8, 5), Vector2(8, 5)], [Vector2(2, -2), Vector2(8, 5), Vector2(2, 8)], [Vector2(-7, -6), Vector2(-3, -6)], [Vector2(-7, -1), Vector2(0, -1)]]
		"run":
			return [[Vector2(-8, -7), Vector2(-2, 0), Vector2(-8, 7)], [Vector2(0, -7), Vector2(6, 0), Vector2(0, 7)]]
		"sneak":
			return [[Vector2(-8, 3), Vector2(-2, 3), Vector2(-2, -3), Vector2(4, -3), Vector2(4, 3), Vector2(8, 3)], [Vector2(-8, 8), Vector2(8, 8)]]
		"hold":
			return [[Vector2(-5, -7), Vector2(-5, 7)], [Vector2(5, -7), Vector2(5, 7)]]
		"follow":
			return [[Vector2(-8, 0), Vector2(7, 0)], [Vector2(2, -5), Vector2(7, 0), Vector2(2, 5)], [Vector2(-8, 6), Vector2(-6, 6)], [Vector2(-3, 6), Vector2(-1, 6)]]
		"come":
			return [[Vector2(-8, -6), Vector2(-1, 0), Vector2(-8, 6)], _circle(2.6, Vector2(6, 0), 10)]
		"cover":
			return [[Vector2(0, -9), Vector2(8, -6), Vector2(7, 3), Vector2(0, 9), Vector2(-7, 3), Vector2(-8, -6), Vector2(0, -9)]]
		"watch":
			return [_circle(3.6, Vector2(-5, 0)), _circle(3.6, Vector2(5, 0)), [Vector2(-1.4, 0), Vector2(1.4, 0)], [Vector2(-5, -5), Vector2(-5, -8)], [Vector2(5, -5), Vector2(5, -8)]]
		"hold_fire":
			return [_circle(7.0), [Vector2(-9, 9), Vector2(9, -9)], [Vector2(-3, 0), Vector2(3, 0)]]
		"return_fire":
			return [_circle(6.0, Vector2(2, 0)), [Vector2(-9, 0), Vector2(-4, 0)], [Vector2(-7, -3), Vector2(-9, 0), Vector2(-7, 3)], [Vector2(2, -9), Vector2(2, 9)]]
		"fire":
			return [_circle(7.0)] + _cross(9.5) + [[Vector2(-3, -3), Vector2(3, 3)], [Vector2(-3, 3), Vector2(3, -3)]]
		"board":
			return [[Vector2(-3, -9), Vector2(8, -9), Vector2(8, 9), Vector2(-3, 9)], [Vector2(-9, 0), Vector2(3, 0)], [Vector2(-1, -4), Vector2(3, 0), Vector2(-1, 4)]]
		"seat":
			return [[Vector2(-5, -9), Vector2(-5, 2), Vector2(6, 2)], [Vector2(-7, 2), Vector2(7, 2), Vector2(7, 6), Vector2(-7, 6), Vector2(-7, 2)], [Vector2(-5, 6), Vector2(-5, 10)], [Vector2(5, 6), Vector2(5, 10)]]
		"exit":
			return [[Vector2(3, -9), Vector2(-8, -9), Vector2(-8, 9), Vector2(3, 9)], [Vector2(-2, 0), Vector2(9, 0)], [Vector2(5, -4), Vector2(9, 0), Vector2(5, 4)]]
		"clear":
			return [[Vector2(-7, -7), Vector2(7, 7)], [Vector2(-7, 7), Vector2(7, -7)]]
		"target":
			return [_circle(8.0), _circle(3.0)] + _cross(10.0)
		"back":
			return [[Vector2(8, 0), Vector2(-8, 0)], [Vector2(-3, -6), Vector2(-8, 0), Vector2(-3, 6)]]
		"more":
			return [_circle(1.4, Vector2(-6, 0), 6), _circle(1.4, Vector2(0, 0), 6), _circle(1.4, Vector2(6, 0), 6)]
		"go":
			return [[Vector2(-8, 0), Vector2(8, 0)], [Vector2(2, -6), Vector2(8, 0), Vector2(2, 6)]]
		"scan":
			return [_arc(4.0, -0.9, 0.9, Vector2(-4, 0)), _arc(8.0, -0.9, 0.9, Vector2(-4, 0)), [Vector2(-4, 0), Vector2(-4, 0.2)]]
		"face":
			return [[Vector2(-3, 9), Vector2(-3, 1)], [Vector2(-3, 1), Vector2(-9, -6)], [Vector2(-3, 1), Vector2(3, -6)], _arc(9.0, -2.0, -1.1, Vector2(-3, 1))]
		"guard":
			return [[Vector2(0, -9), Vector2(8, -6), Vector2(7, 3), Vector2(0, 9), Vector2(-7, 3), Vector2(-8, -6), Vector2(0, -9)], [Vector2(0, -4), Vector2(0, 4)], [Vector2(-3, 0), Vector2(3, 0)]]
		"post":
			return [[Vector2(-8, 0), Vector2(0, -8), Vector2(8, 0)], [Vector2(-5, -2), Vector2(-5, 8), Vector2(5, 8), Vector2(5, -2)]]
		"fix":
			return [[Vector2(-8, 8), Vector2(2, -2)], _arc(5.0, -2.6, 2.2, Vector2(4, -4)), [Vector2(-9, 5), Vector2(-5, 9)]]
		"ramp":
			return [[Vector2(-10, 7), Vector2(10, -5)], [Vector2(-10, 7), Vector2(10, 7), Vector2(10, -5)], [Vector2(-3, 7), Vector2(-3, 3)], [Vector2(3, 7), Vector2(3, 0)]]
		"door":
			return [[Vector2(-6, 10), Vector2(-6, -10), Vector2(6, -10), Vector2(6, 10), Vector2(-6, 10)], [Vector2(2.5, 0.5), Vector2(3.5, 0.5)]]
		"cup":
			return [[Vector2(-6, -6), Vector2(-5, 7), Vector2(3, 7), Vector2(4, -6), Vector2(-6, -6)], [Vector2(4, -3), Vector2(8, -3), Vector2(8, 2), Vector2(4, 2)], [Vector2(-3, -10), Vector2(-3, -8)], [Vector2(1, -10), Vector2(1, -8)]]
		"bed":
			return [[Vector2(-9, 7), Vector2(-9, -3)], [Vector2(-9, 3), Vector2(9, 3), Vector2(9, 7)], [Vector2(-9, 3), Vector2(-9, 3.2)], _circle(2.4, Vector2(-5, -1), 8), [Vector2(-2, 3), Vector2(-2, -2), Vector2(8, -2), Vector2(8, 3)]]
		"locker":
			return [[Vector2(-6, -9), Vector2(6, -9), Vector2(6, 9), Vector2(-6, 9), Vector2(-6, -9)], [Vector2(0, -9), Vector2(0, 9)], [Vector2(-2.5, 0), Vector2(-2.5, 1.5)], [Vector2(2.5, 0), Vector2(2.5, 1.5)]]
		"light":
			return [_arc(6.0, -2.6, -0.54, Vector2(0, -2), 12), [Vector2(-3.7, 2.2), Vector2(-3, 6), Vector2(3, 6), Vector2(3.7, 2.2)], [Vector2(-2, 9), Vector2(2, 9)]]
		"screen":
			return [[Vector2(-9, -6), Vector2(9, -6), Vector2(9, 4), Vector2(-9, 4), Vector2(-9, -6)], [Vector2(-3, 8), Vector2(3, 8)], [Vector2(0, 4), Vector2(0, 8)], [Vector2(-5, 0), Vector2(-2, -2), Vector2(1, 1), Vector2(5, -3)]]
		"crate":
			return [[Vector2(-8, -3), Vector2(0, -8), Vector2(8, -3), Vector2(8, 6), Vector2(0, 9), Vector2(-8, 6), Vector2(-8, -3)], [Vector2(-8, -3), Vector2(0, 2), Vector2(8, -3)], [Vector2(0, 2), Vector2(0, 9)]]
		"suit":
			return [[Vector2(-4, -9), Vector2(-9, -4), Vector2(-7, 0), Vector2(-5, -2), Vector2(-5, 9), Vector2(-1, 9), Vector2(0, 3), Vector2(1, 9), Vector2(5, 9), Vector2(5, -2), Vector2(7, 0), Vector2(9, -4), Vector2(4, -9), Vector2(0, -6), Vector2(-4, -9)]]
		"wrench":
			return [[Vector2(-8, 8), Vector2(2, -2)], _arc(5.0, -2.6, 2.2, Vector2(4, -4)), [Vector2(-9, 5), Vector2(-5, 9)]]
		"flame":
			return [[Vector2(0, -9), Vector2(5, -2), Vector2(6, 4), Vector2(3, 8), Vector2(-3, 8), Vector2(-6, 4), Vector2(-4, -1), Vector2(-1, 1), Vector2(0, -9)]]
		"stand":
			return [[Vector2(0, -9), Vector2(0, 9)], [Vector2(-5, -4), Vector2(0, -9), Vector2(5, -4)]]
		"group_fire":
			return [_circle(7.0)] + _cross(9.5) + [[Vector2(7, 7), Vector2(10, 10)]]
		"group_move":
			return [[Vector2(-9, 5), Vector2(9, 5)], [Vector2(3, -2), Vector2(9, 5), Vector2(3, 8)], [Vector2(-8, -6), Vector2(-4, -6)], [Vector2(-8, -1), Vector2(0, -1)]]
		"group_orders":
			return [[Vector2(-6, -9), Vector2(-6, 9)], [Vector2(-6, -9), Vector2(7, -5), Vector2(-6, 0)]]
		"talk_group":
			return [[Vector2(-8, -6), Vector2(8, -6), Vector2(8, 3), Vector2(1, 3), Vector2(-3, 8), Vector2(-3, 3), Vector2(-8, 3), Vector2(-8, -6)]]
		# item icons for the inventory (items only, no art needed)
		"drop":
			return [[Vector2(0, -9), Vector2(6, 1), Vector2(6, 4), Vector2(3, 8), Vector2(-3, 8), Vector2(-6, 4), Vector2(-6, 1), Vector2(0, -9)]]
		"medkit":
			return [[Vector2(-8, -5), Vector2(8, -5), Vector2(8, 8), Vector2(-8, 8), Vector2(-8, -5)], [Vector2(-3, -5), Vector2(-3, -8), Vector2(3, -8), Vector2(3, -5)], [Vector2(0, -1), Vector2(0, 5)], [Vector2(-3, 2), Vector2(3, 2)]]
		"can":
			return [[Vector2(-4, -8), Vector2(4, -8), Vector2(4, 9), Vector2(-4, 9), Vector2(-4, -8)], [Vector2(-4, -4), Vector2(4, -4)], [Vector2(-4, 5), Vector2(4, 5)]]
		"rope":
			return [_circle(7.0), _circle(3.5), [Vector2(7, 0), Vector2(9, 6)]]
		"gun":
			return [[Vector2(-9, -3), Vector2(6, -3), Vector2(6, 1), Vector2(1, 1), Vector2(0, 8), Vector2(-4, 8), Vector2(-4, 1), Vector2(-9, 1), Vector2(-9, -3)]]
		"mag":
			return [[Vector2(-4, -8), Vector2(4, -8), Vector2(4, 8), Vector2(-4, 8), Vector2(-4, -8)], [Vector2(-4, -4), Vector2(4, -4)], [Vector2(-4, 0), Vector2(4, 0)]]
		"part":
			var out: Array = [_circle(4.0)]
			for i in 8:
				var a := TAU * i / 8.0
				out.append([Vector2(cos(a), sin(a)) * 6.0, Vector2(cos(a), sin(a)) * 8.5])
			return out
		"beacon":
			return [[Vector2(0, 9), Vector2(0, -3)], _circle(2.5, Vector2(0, -5), 10), _arc(6.5, -2.4, -0.74, Vector2(0, -5)), _arc(9.0, -2.4, -0.74, Vector2(0, -5))]
		"pry":
			return [[Vector2(-8, 8), Vector2(5, -5), Vector2(8, -2), Vector2(6, 0)], [Vector2(-9, 5), Vector2(-5, 9)]]
		"cutter":
			return [[Vector2(-3, 2), Vector2(7, -8)], [Vector2(3, 2), Vector2(-7, -8)], _circle(2.6, Vector2(-5, 6), 8), _circle(2.6, Vector2(5, 6), 8)]
		"driver":
			return [[Vector2(-3, -9), Vector2(3, -9), Vector2(3, -2), Vector2(-3, -2), Vector2(-3, -9)], [Vector2(0, -2), Vector2(0, 9)], [Vector2(-1.5, 9), Vector2(1.5, 9)]]
		"chalk":
			return [[Vector2(-7, 6), Vector2(5, -6), Vector2(8, -3), Vector2(-4, 9), Vector2(-7, 6)]]
		"line":
			return [_circle(2.2, Vector2(-7, 0), 8), _circle(2.2, Vector2(0, 0), 8), _circle(2.2, Vector2(7, 0), 8)]
		"column":
			return [_circle(2.2, Vector2(0, -7), 8), _circle(2.2, Vector2(0, 0), 8), _circle(2.2, Vector2(0, 7), 8)]
		"wedge":
			return [_circle(2.2, Vector2(0, -7), 8), _circle(2.2, Vector2(-5, 0), 8), _circle(2.2, Vector2(5, 0), 8), _circle(2.2, Vector2(-9, 7), 8), _circle(2.2, Vector2(9, 7), 8)]
		"spread":
			return [_circle(2.2, Vector2(-7, -5), 8), _circle(2.2, Vector2(6, -7), 8), _circle(2.2, Vector2(0, 1), 8), _circle(2.2, Vector2(-6, 7), 8), _circle(2.2, Vector2(8, 6), 8)]
		"careful":
			return [[Vector2(0, -9), Vector2(8, -6), Vector2(7, 2), Vector2(0, 9), Vector2(-7, 2), Vector2(-8, -6), Vector2(0, -9)], [Vector2(0, -4), Vector2(0, 3)]]
		"x":
			return [[Vector2(-7, -7), Vector2(7, 7)], [Vector2(7, -7), Vector2(-7, 7)]]
		"pack":
			return [[Vector2(-6, -6), Vector2(6, -6), Vector2(7, 9), Vector2(-7, 9), Vector2(-6, -6)], [Vector2(-3, -6), Vector2(-3, -9), Vector2(3, -9), Vector2(3, -6)], [Vector2(-4, 2), Vector2(4, 2)]]
	return []


## which glyph an option's words call for ("" = none: the round button shows its text)
static func for_label(label: String) -> String:
	var l := label.to_upper()
	var table := [
		["HOLD FIRE", "hold_fire"], ["RETURN FIRE", "return_fire"], ["AT WILL", "fire"], ["FIRE", "fire"],
		["PLACE HOSTILE", "target"], ["CLEAR", "clear"], ["BACK TO POST", "post"], ["BACK", "back"], ["FIX", "fix"], ["MORE", "more"],
		["TAKE COVER", "cover"], ["COVER", "cover"], ["OVERWATCH", "watch"], ["TAKE WATCH", "watch"], ["WATCH", "watch"],
		["GUARD", "guard"], ["SCAN", "scan"], ["FACE", "face"],
		["REPORT", "report"], ["TALK", "talk"], ["LOOK", "look"],
		["COMBAT", "gun"], ["WALK", "walk"], ["RUN", "run"], ["SNEAK", "sneak"], ["GO", "go"],
		["COME", "come"], ["FOLLOW", "follow"], ["WITH ME", "follow"], ["HOLD", "hold"],
		["BOARD", "board"], ["TO THE CHAIR", "seat"], ["TO CHAIR", "seat"], ["SIT", "seat"], ["LEAVE", "exit"],
		["STAND", "stand"], ["BAG", "pack"], ["PACK", "pack"], ["LOCKER", "locker"], ["BOXES", "crate"], ["SUPPLIES", "crate"],
	]
	for t in table:
		if l.contains(String(t[0])):
			return String(t[1])
	return ""


## the branch an option belongs to when a ring is crowded: "" = stays on the first ring
static func group_of(label: String) -> String:
	var l := label.to_upper()
	if l.contains("FIRE"):
		return "FIRE"
	for k in ["WALK", "RUN", "SNEAK", "GO ", "COME", "FOLLOW", "WITH ME"]:
		if l.contains(k):
			return "MOVE"
	for k in ["COVER", "OVERWATCH", "WATCH", "GUARD", "SCAN", "FACE", "HOLD", "BACK TO POST", "FIX", "CLEAR", "PLACE"]:
		if l.contains(k):
			return "ORDERS"
	return ""


## the label drawn under a round button: short, so it fits
static func caption(label: String) -> String:
	var s := label.to_upper()
	for pair in [["TAKE ", ""], [" THE SHIP", ""], [" HERE", ""], ["BACK TO ", ""]]:
		s = s.replace(String(pair[0]), String(pair[1]))
	return s.strip_edges()


static func draw_on(ci: CanvasItem, g: String, centre: Vector2, col: Color, scale := 1.0) -> void:
	var dark := Color(0.04, 0.04, 0.05, 0.5)
	for pass_i in 2:
		for pl in shape(g):
			var pts := PackedVector2Array()
			for q in pl:
				pts.append(centre + (q as Vector2) * scale)
			ci.draw_polyline(pts, dark if pass_i == 0 else col, 3.0 if pass_i == 0 else 1.5, true)


## the glyph scaled so its longest side is `fit` pixels: every floating icon reads the same size (a ramp is no bigger
## than a door)
static func fit_scale(g: String, fit: float) -> float:
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for pl in shape(g):
		for q in pl:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var e := maxf(hi.x - lo.x, hi.y - lo.y)
	return fit / maxf(e, 1.0)
