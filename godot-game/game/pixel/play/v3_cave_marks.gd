class_name V3CaveMarks
extends Node
## The old marks (cave round 9, 12-29): what Lowhollow keeps. The first wave painted marks on the cave floor with a
## stuff that drinks light and gives it back: under his torch they are only pale scratches, but with the TORCH OFF
## they glow violet for half a minute, as long as his light has been on them. (No magic, no icons over them: he sees
## them or he doesn't.) Each is a ring of short cuts with one LONG cut, and dots for its number.
##   the way    the four marks lead from the first hall to the squeeze, each long cut pointing on
##   the stones in the hidden chamber eight stones stand in a ring round a black disc. TOUCH the stones the long cuts
##              pointed to, in the marks' order (one to four dots), and the disc turns: the shaft under it holds what
##              the survey party never found. A wrong stone and the ring goes dark: start again
##   the pages  the survey party's log, one page at the end of each blind passage, tells how it works
## Local cave metres as everywhere: x east, y north.

const MARKS := [                     # x, y, the long cut's way (degrees, 0 = east, 90 = north), dots
	[-3.3, 18.7, 152.2, 1],            # first hall, by the column: up the side passage
	[-7.0, 21.3, 107.2, 2],            # junction A: on up, not into the blind west passage
	[-7.9, 30.5, 17.2, 3],             # back chamber: the way east to the gallery
	[3.7, 36.5, 197.2, 4],             # gallery: along the wall to the squeeze
]
const CODE := [3, 2, 0, 4]           # the stones those ways point to
const RING := Vector2(-8.5, 43.6)    # the disc
const STONES := 8
const STONE_R := 1.9
const COL := Color(0.62, 0.50, 1.0)
const GOLD := Color(1.0, 0.80, 0.50)
const CHARGE_S := 1.2                # s of torchlight to fill a mark
const GLOW_S := 40.0                 # s it gives it back
const EYES_S := 1.4                  # s until his eyes are used to the dark
const NEAR := 4.5                    # m: he takes a glowing mark in

var main: Node3D
var play: Node
var cave: Node
var charge := [0.0, 0.0, 0.0, 0.0]
var seep := [0.0, 0.0, 0.0, 0.0]     # how far the light has crept out of each ring along its cracks
var lamp := [0.0, 0.0, 0.0, 0.0]     # his torch on each, eased
var known := {}                      # mark number -> true, he has seen it glow
var pressed: Array = []              # stones touched so far
var opened := false
var dark_t := 0.0
var turn := 0.0                      # the disc sliding away, 0..1
var _flash := 0.0                    # the ring's answer (right: up, wrong: red and out)
var _bad := 0.0
var _n: MeshInstance3D
var _mesh: ImmediateMesh
var _t := 0.0
var _tread := 0.0                    # his feet moving, eased: a step presses light out of a mark
var _was := Vector2.ZERO
# 12-30 (Grigor: "not sure what the glowing stuff is"): said once each, by whoever is with him (Kaia first: she
# surveys), or a thought of his own when he is alone. No marker, and nobody gives the lock away
const WITH := ["Kaia", "Odile", "Mira", "Rook", "Sefu"]
const HINT := ["Scratches in the floor here, filled with something. They drink your torch light. Switch it off a moment, Captain?",
	"Pale scratches in the floor, filled with something that drinks the torch light. What do they do in the dark?"]
const WHY := ["So that's it. They soak up light and give it back in the dark. And that long cut points somewhere on purpose.",
	"They soak up light and give it back in the dark. The long cut points somewhere, on purpose."]
var hinted := false
var _why := -1.0                     # s until the second line


func setup(m: Node3D, p: Node, c: Node) -> void:
	main = m
	play = p
	cave = c
	name = "Marks"
	var k = play.kit
	k.FINDS["cave_page1"] = {"pos": V3Cave.pt(-15.3, 19.1), "needs": "", "items": {"cell": 1}, "title": "Blind alcove", "again": 0.0,
		"text": "A spare cell, wrapped in a page of the survey party's log: 'Arrel dropped the lamp and swore, and then stopped swearing. There are marks on the floor in here. They only show with the light out.'"}
	k.FINDS["cave_page2"] = {"pos": V3Cave.pt(19.3, 19.3), "needs": "", "items": {"chalk": 1}, "title": "End of the crawl", "again": 0.0,
		"text": "Chalk, and another page, folded small: 'Four marks so far, one dot to four. The long cut always points somewhere. Arrel thinks it is a road. I think it is a lock.'"}
	k.FINDS["cave_shaft"] = {"pos": V3Cave.pt(RING.x, RING.y), "needs": "", "items": {"tablet": 1}, "title": "Under the disc", "again": 0.0,
		"hidden": true,
		"text": "In a cradle an arm's length down lies a plate of dull metal, warm to the touch. Ring on ring of the same marks, thousands of them, and one long cut across them all. The survey party slept one crawl away from it."}


func stone(i: int) -> Vector2:
	var a := i * 0.7854 + 0.3
	return RING + Vector2(cos(a), sin(a)) * STONE_R


func mark_at(i: int) -> Vector2:
	return V3Cave.pt(MARKS[i][0], MARKS[i][1])


func _torch() -> Lamp:
	var l = main.get("lights")
	return l.torch if l != null else null


func torch_lit() -> bool:
	var t := _torch()
	return t != null and t.on and not main.torch_off and cave.torch_k() > 0.1


## how much the marks show: nothing under the light, all of it once his eyes are used to the dark
func dark_k() -> float:
	return clampf(dark_t / EYES_S, 0.0, 1.0)


func _lights(w: Vector2) -> bool:
	var c: Vector2 = cave._cap()
	var d := w - c
	if d.length() < 2.6:
		return true
	return d.length() < 11.0 and d.normalized().dot((main.captain.facing as Vector2).normalized()) > 0.78 and cave.dark.sees(c, w)


func _process(delta: float) -> void:
	if main == null or cave.spec().is_empty():
		return
	if not cave.inside or not cave.home():
		if _n != null and _n.visible:
			_n.visible = false
		dark_t = 0.0
		return
	if _n == null:
		_make()
	_n.visible = true
	var on := torch_lit()
	dark_t = 0.0 if on else dark_t + delta
	for i in MARKS.size():
		var w := mark_at(i)
		if on and _lights(w):
			charge[i] = minf(1.0, charge[i] + delta / CHARGE_S)
		else:
			charge[i] = maxf(0.0, charge[i] - delta / GLOW_S)
		lamp[i] = move_toward(lamp[i], 1.0 if on and _lights(w) else 0.0, delta / 0.25)
		# under the torch the light sits in the ring; let go in the dark it creeps out along the cracks
		seep[i] = move_toward(seep[i], (0.25 if on else 1.0) * sqrt(charge[i]), delta * (1.2 if on else 0.32))
		if not on and dark_k() >= 1.0 and charge[i] > 0.12 and not known.has(i) and (cave._cap() as Vector2).distance_to(w) < NEAR \
				and cave.dark.sees(cave._cap(), w):
			known[i] = true
			_seen(i)
		if on and not hinted and known.is_empty() and charge[i] >= 1.0 and (cave._cap() as Vector2).distance_to(w) < 6.0:
			hinted = true
			_tell(HINT)
	if _why > 0.0:
		_why -= delta
		if _why <= 0.0:
			_tell(WHY)
	_flash = maxf(0.0, _flash - delta / 1.2)
	_bad = maxf(0.0, _bad - delta / 0.9)
	if opened and turn < 1.0:
		turn = minf(1.0, turn + delta / 3.0)
	var cp: Vector2 = cave._cap()
	_tread = move_toward(_tread, clampf(cp.distance_to(_was) / maxf(delta, 0.001) / 1.6, 0.0, 1.0), delta * 2.5)
	_was = cp
	(_n.material_override as ShaderMaterial).set_shader_parameter("step_at", Vector3(cp.x, cp.y, _tread))
	_t += delta
	if _t > 0.05:
		_t = 0.0
		_draw()


## [what somebody with him says, what he thinks when nobody is]
func _tell(lines: Array) -> void:
	var c: Vector3 = main.captain.global_position
	for n in WITH:
		var nd: Node3D = play.crew.node_of(n)
		if nd != null and nd.is_visible_in_tree() and nd.global_position.distance_to(c) < 14.0:
			play.crew._say(n, lines[0])
			return
	play.note(lines[1])


func _seen(i: int) -> void:
	var d := deg_to_rad(float(MARKS[i][2]))
	var way := ValleyMap.dir_word(Vector2(cos(d), -sin(d)))
	var long: String = {"N": "up", "NE": "up and right", "E": "right", "SE": "down and right", "S": "down", "SW": "down and left",
		"W": "left", "NW": "up and left"}.get(way, way)
	if known.size() == 1:
		hinted = true
		_why = 4.0
		play.note("With the light out, the floor glows. A ring of cuts, one of them long, pointing %s, and %s." % [long, _dots(i)])
	else:
		play.note("Another ring, %s. The long cut points %s." % [_dots(i), long])


func _dots(i: int) -> String:
	return ["one dot", "two dots", "three dots", "four dots"][i]


# ------------------------------------------------------------------ the stones
func _near_stone() -> int:
	var c := V3Cave.local(cave._cap())
	var best := -1
	var bd := 1.25
	for i in STONES:
		var d := c.distance_to(stone(i))
		if d < bd:
			bd = d
			best = i
	return best


func touch(i: int) -> String:
	if opened or i < 0 or i >= STONES or pressed.has(i):
		return ""
	if CODE[pressed.size()] != i:
		var had := pressed.size()
		pressed.clear()
		_bad = 1.0
		play.sound.play("pebbles", 0.8, 0.6)
		return "The light runs out of the stones, all at once." if had > 0 else "The mark flares under your hand and dies."
	pressed.append(i)
	_flash = 1.0
	play.sound.play("impact_rock", 0.5, 0.5 + 0.12 * pressed.size())
	if pressed.size() < CODE.size():
		return ["The stone hums and stays lit.", "A second stone holds its light.", "Three. The black disc ticks, like metal cooling."][pressed.size() - 1]
	opened = true
	play.sound.play("impact_metal", 0.8, 0.45)
	return "Four stones burn steady. The black disc turns a finger's width, then slides back under the floor."


func markers() -> Array:
	var out := []
	var cp: Vector2 = cave._cap()
	var l := V3Cave.local(cp)
	if not opened:
		var s := _near_stone()
		if s >= 0 and not pressed.has(s):
			out.append({"title": "Standing stone", "key": "cave_stone", "pos": cave._y(V3Cave.pt(stone(s).x, stone(s).y), 1.5), "icon": "search", "r": 1.25,
				"items": [["TOUCH", "cave_stone:%d" % s, true], ["LOOK", "cave_stone_look", false]]})
	elif turn >= 1.0 and not play.kit.taken.has("cave_shaft") and l.distance_to(RING) < 2.4:
		out.append({"title": "Under the disc", "key": "cave_shaft", "pos": cave._y(V3Cave.pt(RING.x, RING.y), 1.0), "icon": "search", "r": 2.4,
			"items": [["REACH IN", "cave_shaft", true]]})
	# the ring on the back chamber's wall: a plain look, and the first word about light
	var wall := V3Cave.pt(-8.6, 31.4)
	if cp.distance_to(wall) < 2.2:
		out.append({"title": "Carved ring", "key": "cave_ring", "pos": cave._y(wall, 1.6), "icon": "eye", "r": 2.2,
			"items": [["LOOK", "cave_ring_look", true]]})
	return out


func press(id: String) -> String:
	var a := id.split(":")
	match a[0]:
		"cave_stone": return touch(int(a[1]) if a.size() > 1 else -1)
		"cave_stone_look":
			return "Eight stones round a black disc, each with a mark at chest height. %s" % (
				"Four of them stand where the long cuts pointed." if known.size() == MARKS.size() else "Worn smooth where hands have been.")
		"cave_shaft":
			if not opened or turn < 1.0 or play.kit.taken.has("cave_shaft"):
				return ""
			return play.kit._take_find("cave_shaft")
		"cave_ring_look":
			return "Cuts in the rock, filled with something that glows. Where your torch has been they burn brighter, then sink back. It drinks the light."
	return ""


# ------------------------------------------------------------------ drawing: one small mesh, redrawn 20 times a second
func _make() -> void:
	_mesh = ImmediateMesh.new()
	_n = MeshInstance3D.new()
	_n.name = "CaveMarks"
	_n.mesh = _mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://pixel/fx/cave_marks.gdshader")
	m.render_priority = 104
	_n.material_override = m
	_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_n.extra_cull_margin = 200.0
	main.add_child(_n)


## a soft bar of light on the floor from a to b (local metres), w wide
func _bar(a: Vector2, b: Vector2, w: float, y: float, c: Color) -> void:
	var s := (b - a).normalized().orthogonal() * w * 0.5
	var p := []
	for q: Vector2 in [a - s, a + s, b + s, b - s]:
		var g := V3Cave.pt(q.x, q.y)
		p.append(Vector3(g.x, y, g.y))
	var uv := [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]
	for i in [0, 1, 2, 0, 2, 3]:
		_mesh.surface_set_color(Color(c.r, c.g, c.b, 0.0))
		_mesh.surface_set_uv(uv[i])
		_mesh.surface_set_uv2(Vector2(c.a, 0.0))
		_mesh.surface_add_vertex(p[i])


func _draw() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var dk := dark_k()
	for i in MARKS.size():
		var m: Array = MARKS[i]
		var at := Vector2(m[0], m[1])
		var g := V3Cave.pt(at.x, at.y)
		if (cave._cap() as Vector2).distance_to(g) > 22.0:
			continue
		# the cuts are always there; how they are lit is the shader's (pixel/fx/cave_marks.gdshader)
		var y: float = cave._floor(g.x, g.y) + 0.08
		var c := Color(charge[i] * lerpf(0.35, 1.0, dk), lamp[i], float(m[3]) / 8.0, 1.0)
		var p := []
		for q: Vector2 in [Vector2(-2, -2), Vector2(-2, 2), Vector2(2, 2), Vector2(2, -2)]:
			p.append(q)
		for j in [0, 1, 2, 0, 2, 3]:
			_mesh.surface_set_color(c)
			_mesh.surface_set_uv(p[j])
			_mesh.surface_set_uv2(Vector2(deg_to_rad(float(m[2])), seep[i]))
			_mesh.surface_add_vertex(Vector3(g.x + p[j].x, y, g.y - p[j].y))
	# the stones that hold their light, and the ring's answer
	var gy: float = cave._floor(V3Cave.pt(RING.x, RING.y).x, V3Cave.pt(RING.x, RING.y).y)
	for i in STONES:
		var held := pressed.has(i) or opened
		if not held and _bad <= 0.0:
			continue
		var s := stone(i)
		var d := (RING - s).normalized()
		var c := Color(COL.r, COL.g, COL.b, 0.8 + 0.2 * _flash) if held else Color(1.0, 0.25, 0.2, _bad * 0.7)
		if opened:
			c = c.lerp(Color(GOLD.r, GOLD.g, GOLD.b, 1.0), turn * 0.7)
		_bar(s + d * 0.3, s + d * (0.3 + 0.75 * (1.0 if not held or i != (pressed.back() if not pressed.is_empty() else -1) else 1.0 - _flash)), 0.09, gy + 0.08, c)
	if opened:
		# the disc's rim as it slides, then a warm light out of the shaft
		for j in 24:
			var a := TAU * j / 24.0
			var b := TAU * (j + 1) / 24.0
			_bar(RING + Vector2(cos(a), sin(a)) * 0.88, RING + Vector2(cos(b), sin(b)) * 0.88, 0.07, gy + 0.07, Color(GOLD.r, GOLD.g, GOLD.b, 0.4 + 0.5 * turn))
		if not play.kit.taken.has("cave_shaft"):
			for r in 5:
				_bar(RING - Vector2(0.62 - r * 0.1, 0), RING + Vector2(0.62 - r * 0.1, 0), 1.0 - r * 0.18, gy + 0.06, Color(1.0, 0.72, 0.4, 0.13 * turn))
	else:
		_bar(Vector2.ZERO, Vector2(0.01, 0.0), 0.0, -50.0, Color(0, 0, 0, 0))
	_mesh.surface_end()


## the light out of the shaft and the stones, for the glow lamps
func lamps() -> Array:
	var out := []
	if not cave.inside:
		return out
	# a glowing mark lights the stone round it, and his boots (no halo: the light is on the rock, not in the air)
	for i in MARKS.size():
		var k: float = charge[i] * seep[i] * dark_k()
		if k > 0.05 and (cave._cap() as Vector2).distance_to(mark_at(i)) < 12.0:
			out.append([cave._y(mark_at(i), 0.45), COL * 0.75 * k, 3.2, -0.001, true])
	var g := V3Cave.pt(RING.x, RING.y)
	if (cave._cap() as Vector2).distance_to(g) > 14.0:
		return out
	if opened and not play.kit.taken.has("cave_shaft"):
		out.append([cave._y(g, 0.5), Color(1.0, 0.72, 0.4) * 1.5 * turn, 6.0, 0.0, true])
	elif opened or not pressed.is_empty():
		out.append([cave._y(g, 0.7), COL * (1.0 if opened else 0.25 * pressed.size()), 5.0, 0.0, true])
	return out


func journal() -> Dictionary:
	return {"marks": known.size(), "opened": opened}


func save_state() -> Dictionary:
	return {"known": known.keys(), "opened": opened, "hinted": hinted}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	known.clear()
	for k in d.get("known", []):
		known[int(k)] = true
	opened = bool(d.get("opened", false))
	hinted = bool(d.get("hinted", not known.is_empty()))
	turn = 1.0 if opened else 0.0
