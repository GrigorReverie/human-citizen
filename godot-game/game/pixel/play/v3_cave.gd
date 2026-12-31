class_name V3Cave
extends Node
## G5 cave rules for Lowhollow, the walk-in cave under the desert floor (the world thread's place: the shape list,
## the cut and the dark live in main.scatter.cave; this file only adds what he does there). Version 2's cave rules,
## kept to what this cave has:
##   no signal   under the rock the device scan, life scan, focused scan, radar and waypoints have nothing (no cave
##               map, Grigor's rule): chalk arrows and a lamp set down are how he finds his way back
##   cave air    a steady 14 C and still air (no sun heat, no night cold); drips and the cave-air bed in the sound
##   the crawl   the dead-end crawl off the main chamber is a crouch (slow, no running); the expedition frame will
##               not go through it; something waits at its end
##   the pit     in the crystal chamber, 3.5 m sheer: RIG ROPE at its lip (a rope from the pack), CLIMB DOWN to what
##               lies at the bottom and back up, TAKE ROPE; a hurt leg or a heavy pack can make him slip (bruised arm)
##   a lamp      SET DOWN LAMP anywhere on foot (his hand lamp from the pack: a warm light on the ground, 6 m),
##               TAKE LAMP to pick it up again
##   crystals    a seam of blue crystal in the back chamber: a cutter takes a sample (Ivo buys samples)
## Local cave metres: x east, y north from the layout origin CaveSite.at (world z = at.y - y).
## 12-31: the same rules hold in every cave. CaveSite says which one he is at; watch_sites() turns the rules over to it as
## he nears and keeps what he did in the others (_sites). Lowhollow's own story (the marks, the plate, the camp) stays
## there: home(). A generated cave's finds come from its plan and CaveWords.

const NO_SIGNAL := "No signal under the rock."
const AIR_C := 14.0
const CRAWL_SPEED := 0.42
const PIT_DEPTH := 3.5
const RIG_S := 3.0
const CLIMB_S := 7.0                 # down, look round, back up
const SLIP_KG := 18.0
const LAMP_R := 6.0
const LAMP_COL := Color(1.0, 0.74, 0.42)
const PIT_REACH := 2.6

var main: Node3D
var play: Node
var inside := false                  # in the cave proper (past the dark mouth)
var in_crawl := false
var entered_h := -1.0                # first time in, game hours
var rigged := false                  # a rope hangs into the pit
var climbed := false                 # he has been to the bottom
var lamps_down: Array = []           # [Vector2 world x z] hand lamps set on the ground
var rig_s := RIG_S                    # how long this rope takes to tie (half with Odile)
var doing := ""                      # "rig" / "climb" while a timed action runs
var _do_t := 0.0
var _do_at := Vector2.ZERO
var _half_said := false
var _nodes: Array = []
var _rope_node: MeshInstance3D
var _block_said := 0.0
var _t := 0.0
var deep: V3CaveDeep                 # cave round 8: falls, the ledge rope, scree, squeeze, bad air, torch cells
var dark: V3CaveDark                 # cave round 9: only what he can see is shown
var marks: V3CaveMarks               # cave round 9: the old marks that glow in the dark, the ring of stones
var life: V3CaveLife                 # cave round 9: crickets, eyes, drips, daylight at the mouth


## a cave point (local metres) in the world (x, z), and back
static func pt(lx: float, ly: float) -> Vector2:
	return Vector2(CaveSite.at.x + lx, CaveSite.at.y - ly)


static func local(w: Vector2) -> Vector2:
	return Vector2(w.x - CaveSite.at.x, CaveSite.at.y - w.y)


func spec() -> Dictionary:
	var sc = main.get("scatter")
	if sc == null or not (sc.get("cave") is Dictionary) or (sc.cave as Dictionary).is_empty():
		return {}
	return sc.cave["spec"]


## is he at Lowhollow, the one cave with a story of its own?
func home() -> bool:
	return CaveSite.id == CaveSite.HOME


func title() -> String:
	return String(spec().get("name", "Lowhollow"))


## what he did in the caves he is not at now: name -> [rigged, climbed, entered, deep's rope]
var _sites := {}


## the rules follow him: near another cave they are about that one from now on (caves lie far apart)
func watch_sites() -> void:
	var c := _cap()
	for id: String in main.scatter.caves:
		if id != CaveSite.id and (main.scatter.caves[id]["rect"] as Rect2).get_center().distance_to(c) < CaveSite.REACH:
			go_site(id)
			return


func go_site(id: String) -> void:
	if id == CaveSite.id or not main.scatter.caves.has(id) or doing != "":
		return
	_sites[CaveSite.id] = {"rigged": rigged, "climbed": climbed, "entered_h": entered_h, "rope_drop": deep.rope_drop}
	main.scatter.at_cave(id)
	main.ground.sink_rect = CaveSite.rect.grow(4.0)
	var s: Dictionary = _sites.get(id, {})
	rigged = bool(s.get("rigged", false))
	climbed = bool(s.get("climbed", false))
	entered_h = float(s.get("entered_h", -1.0))
	inside = false
	in_crawl = false
	_draw_rope()
	deep.new_site(bool(s.get("rope_drop", false)))
	dark.new_site()
	life.new_site()


func has_pit() -> bool:
	return spec().has("pit")


## the find at the bottom of this cave's pit
func pit_find() -> String:
	return "cave_pit" if home() else CaveSite.id + "_pit"


## the pit [x, y, r, depth] in local metres, and the spot on its lip toward the chamber where the rope is tied
func pit() -> Array:
	return spec().get("pit", [-999.0, -999.0, 1.5, PIT_DEPTH])


func pit_lip() -> Vector2:
	var p := pit()
	var c := Vector2(p[0], p[1])
	var room := Vector2(-11.0, 29.0)
	for sh in spec().get("shapes", []):
		if str(sh[0]) == "c" and Vector2(sh[1], sh[2]).distance_to(c) < float(sh[3]):
			room = Vector2(sh[1], sh[2])
	var d := (room - c).normalized() if room.distance_to(c) > 0.1 else Vector2(0, -1)
	return pt(c.x + d.x * (float(p[2]) + 0.75), c.y + d.y * (float(p[2]) + 0.75))


## the dead-end crawl: the one thin passage ("s" shape, r <= 1.0) that is not the entrance tunnel or the side passage
func crawl() -> Array:
	if spec().has("crawl"):
		return spec()["crawl"]
	if not home():
		return []
	for sh in spec().get("shapes", []):
		if str(sh[0]) == "s" and float(sh[5]) <= 1.05:
			return sh
	return []


func crawl_end() -> Vector2:
	var c := crawl()
	if c.is_empty():
		return pt(9.5, 9.0)
	var a := Vector2(c[1], c[2])
	var b := Vector2(c[3], c[4])
	return pt(b.x - (b - a).normalized().x * 0.9, b.y - (b - a).normalized().y * 0.9)


## the crystal seam: on the back chamber's wall away from the pit
func seam() -> Vector2:
	return pt(-7.6, 31.2 - 0.9)


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Cave"
	var k = play.kit
	k.FINDS["cave_crawl"] = {"pos": crawl_end(), "needs": "", "items": {"o2can": 1, "chalk": 1},
		"title": "End of the crawl", "again": 0.0,
		"text": "At the end of the crawl, a hollow just big enough to turn round in. Someone left an air can and a stub of chalk, and scratched a date over them: 2209. Older than Halden."}
	k.FINDS["cave_seam"] = {"pos": seam(), "needs": "cut", "items": {"sample": 1}, "title": "Crystal seam", "again": 48.0,
		"text": "You cut a finger of blue crystal from the seam and case it. Ivo will pay for this."}
	k.FINDS["cave_pit"] = {"pos": pt(pit()[0], pit()[1]), "needs": "", "items": {"sample": 2, "medkit": 1, "lamp": 1},
		"title": "Bottom of the pit", "again": 0.0, "hidden": true,
		"text": "At the bottom: a climber's drop bag, rotted at the seams. Two bagged rock samples, a sealed med kit and a hand lamp that still lights."}
	for id: String in main.scatter.caves:
		if id != CaveSite.HOME:
			_finds(id, main.scatter.caves[id])
	deep = V3CaveDeep.new()
	add_child(deep)
	deep.setup(m, p, self)
	dark = V3CaveDark.new()
	add_child(dark)
	dark.setup(m, self)
	marks = V3CaveMarks.new()
	add_child(marks)
	marks.setup(m, p, self)
	life = V3CaveLife.new()
	add_child(life)
	life.setup(m, self)


## what lies in a generated cave: its plan says where, its land's set of words says what
func _finds(id: String, c: Dictionary) -> void:
	var sp: Dictionary = c["spec"]
	var w := CaveWords.set_for(sp["land"])
	if w.is_empty():
		return
	var o := Vector2(c["o"].x, c["o"].z)
	var list := []
	var n := 0
	for q in sp["props"]:
		if q[0] == "end":
			if n < w["ends"].size():
				list.append([id + "_end%d" % n, w["ends"][n], q[1], q[2], false])
			n += 1
		else:
			list.append([id + "_" + String(q[0]), w[q[0]], q[1], q[2], false])
	if sp.has("pit"):
		list.append([id + "_pit", w["pit"], sp["pit"][0], sp["pit"][1], true])
	for e in list:
		play.kit.FINDS[e[0]] = {"pos": Vector2(o.x + e[2], o.y - e[3]), "needs": "", "items": e[1][1], "title": e[1][0], "again": 0.0, "text": e[1][2],
			"hidden": e[4], "under": id}


func _cap() -> Vector2:
	var c: Vector3 = main.captain.global_position
	return Vector2(c.x, c.z)


func _y(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x, _floor(p.x, p.y) + h, p.y)


## the cave floor (the cave has raised and sunken parts: scatter.cave_floor_dy, world thread 12-20)
func _floor(x: float, z: float) -> float:
	var sc = main.get("scatter")
	if sc == null:
		return main.ground.height_at(x, z)
	var was: bool = sc.below
	sc.below = was or sc.over_cave(x, z)          # (built or drawn while he is still outside: the floor down there)
	var y: float = main.ground.height_at(x, z) + sc.cave_floor_dy(x, z)
	sc.below = was
	return y


func on_foot() -> bool:
	return main.captain.visible and not play.kit.flying() and not play.kit._on_rover()


## is a world point in the crawl (and not in the room it opens off)?
func crawl_at(w: Vector2) -> bool:
	var c := crawl()
	if c.is_empty():
		return false
	var l := local(w)
	if ValleyScatter._shape_d(c, l.x, l.y) > 0.0:
		return false
	for sh in spec().get("shapes", []):
		if sh != c and float(sh[5] if str(sh[0]) == "s" else 9.0) > 1.05 and ValleyScatter._shape_d(sh, l.x, l.y) < -0.35:
			return false
	return true


# ------------------------------------------------------------------ hooks the play node asks
func signal_ok() -> bool:
	return not inside


func air_temp() -> float:
	return AIR_C


func speed_factor() -> float:
	return (CRAWL_SPEED if in_crawl else 1.0) * deep.speed_factor()


func can_run() -> bool:
	return not in_crawl and doing == "" and deep.can_run()


func stance() -> int:
	return maxi(1 if in_crawl or doing != "" else 0, deep.stance())


## on the rope at the ledge: the valley lets the climb up the drop's face through
func rope_step() -> bool:
	return deep.rope_step()


## the torch's cell (1 full .. 0 flat); the valley scales the torch by this
func torch_k() -> float:
	return deep.torch_k()


## a step on foot: the frame pack will not go into the crawl
func step(from: Vector3, to: Vector3) -> Vector3:
	if spec().is_empty():
		return to
	var t2 := Vector2(to.x, to.z)
	if doing != "" and t2.distance_to(_do_at) > 0.6:
		return from                     # on the rope: he stays where he tied it
	if play.kit.pack.kind == "frame" and crawl_at(t2) and not crawl_at(Vector2(from.x, from.z)):
		if _block_said <= 0.0:
			play.note("The expedition frame will not go through the crawl. Leave it with the ship.")
			_block_said = 4.0
		return from
	return deep.step(from, to)


## step() without its notes and falls: false wherever step() would stop him or make him fall (pixel_play.slide_ok)
func slide_ok(from: Vector3, to: Vector3) -> bool:
	if spec().is_empty():
		return true
	var t2 := Vector2(to.x, to.z)
	if doing != "":
		return false
	if play.kit.pack.kind == "frame" and crawl_at(t2) and not crawl_at(Vector2(from.x, from.z)):
		return false
	return deep.slide_ok(from, to)


func lamps() -> Array:
	var out := []
	for p in lamps_down:
		# in the cave it is never dimmed by daylight outside (the same flag as the cave's own glow)
		out.append([_y(p, 0.35), LAMP_COL * 1.3 * (play.camp.lamp_k() if play.get("camp") != null else 1.0), LAMP_R, 0.0, main.scatter.over_cave(p.x, p.y) or main.scatter.in_cave(p.x, p.y, 1.0)])
	if marks != null and not spec().is_empty():
		if home():
			out.append_array(marks.lamps())
		out.append_array(life.lamps())
	return out


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if main == null or spec().is_empty():
		return
	watch_sites()
	_block_said = maxf(0.0, _block_said - delta)
	var cp := _cap()
	var was := inside
	inside = on_foot() and main.scatter.in_cave(cp.x, cp.y)
	in_crawl = inside and crawl_at(cp)
	# well inside, the land above lets its pictures go (video memory); they are back before he can see out
	if main.pieces != null:
		main.pieces.deep = inside and cp.distance_to(CaveSite.mouth()) > (12.0 if main.pieces.deep else 16.0)
	if inside and not was:
		if entered_h < 0.0:
			entered_h = play.kit.hours()
			play.world.find(CaveSite.id, "walked in")
			play.note(String(CaveWords.set_for(spec().get("land", "")).get("in", "%s. The air is cold and still and smells of wet stone. No signal under the rock.")) % title())
		else:
			play.note("Into %s. No signal." % title())
	elif was and not inside and on_foot():
		play.note("Out under the sky. Signal back.")
	if doing != "":
		_do_t += delta
		if doing == "rig" and _do_t >= rig_s:
			doing = ""
			rigged = true
			if play.get("roles") == null or play.roles.rope_by.get("pit", "") == "":
				play.kit.pack.take("rope", 1)
			_draw_rope()
			play.note("The rope is tied off round a knob of rock and hangs into the pit.")
		elif doing == "climb":
			if not _half_said and _do_t >= CLIMB_S * 0.5:
				_half_said = true
				_bottom()
			if _do_t >= CLIMB_S:
				doing = ""
				play.note("You climb back up the rope.")
	_t += delta
	if _t > 0.5:
		_t = 0.0
		if inside and play.world.waypoint != null:
			pass                        # the waypoint stays set; it just has nothing to point with in here


func _bottom() -> void:
	# a hurt leg or a heavy load on the rope: he slips the last metre (Grigor: the descent should be dangerous too)
	var heavy: bool = play.kit.carried_kg() > SLIP_KG
	if play.body.injury == &"leg" or heavy:
		play.body.damage(0.12, "slipped on the rope", &"arm")
		play.note("Your grip goes near the bottom and you drop the last metre hard." + (" Too much on your back." if heavy else ""))
	if not climbed:
		climbed = true
		play.note(play.kit._take_find(pit_find()))
	else:
		play.note("Nothing more down here but the cold and the crystals overhead.")


# ------------------------------------------------------------------ the pit + rope
## "He should walk to where the action is to be taken" (Grigor 12-30, game note at the pit): what he does with his hands
## in here happens at the thing. Where he stands for it, what he looks at, and how far off is right (m)
const NEAR_HAND := 0.4
var _there := false                     # he is at the spot now: do it


func _spot(id: String) -> Array:
	var a := id.split(":")
	var line: bool = play.kit.pack.count("rope") > 0 or play.get("roles") != null and play.roles.odile_near()
	var pc := pt(pit()[0], pit()[1])
	match a[0]:
		"cave_rig": return [pit_lip(), pc, 0.0] if not rigged and line else []
		"cave_climb", "cave_rope_take": return [pit_lip(), pc, 0.0] if rigged and doing == "" else []
		"lamp_take":
			var i := int(a[1]) if a.size() > 1 else -1
			return [lamps_down[i], lamps_down[i], 0.5] if i >= 0 and i < lamps_down.size() else []
		"cave_shaft": return [pt(V3CaveMarks.RING.x, V3CaveMarks.RING.y), pt(V3CaveMarks.RING.x, V3CaveMarks.RING.y), 1.3]
		"find", "tool":
			if inside and a.size() > 1 and play.kit.FINDS.has(a[1]):
				var p: Vector2 = play.kit.FINDS[a[1]]["pos"]
				return [p, p, 0.7]
	return deep.spot(a[0], line)


## Walks him to it first when he is not there yet, and then does it. true = he is on his way
func walk_first(id: String) -> bool:
	if _there or spec().is_empty() or not on_foot() or not main.scatter.below:
		return false
	var s := _spot(id)
	if s.is_empty():
		return false
	if main.auto_busy() and main._auto_what == "On the rope":
		return true
	var cp := _cap()
	var to: Vector2 = s[0]
	var gap: float = s[2]
	var d := cp.distance_to(to)
	if d <= gap + NEAR_HAND:
		_face(s[1])
		return false
	var way := _way(cp, to, gap)
	if way.is_empty():
		_face(s[1])
		return false
	var steps: Array = []
	for p: Vector2 in way:
		steps.append({"k": "walk", "to": _y(p), "spd": 1.9, "max": 8.0})
	steps.append({"k": "call", "fn": func():
		main._auto.clear()
		_face(s[1])
		_there = true
		var t: String = play.press(id)
		_there = false
		if t != "":
			play.note(t)})
	if main.ctl != null:
		main.ctl.clear_goto()
	main._auto = steps
	main._auto_pos = null
	main._auto_what = "Walking over"
	return true


func _face(p: Vector2) -> void:
	var d := p - _cap()
	if d.length() > 0.05:
		main.captain.facing = d.normalized()
		main.cs.facing = d.normalized()


## a few straight steps to within gap of it, round the pit or a rock in between ([] = no short way: he does it from here)
func _way(from: Vector2, to: Vector2, gap: float) -> Array:
	for k in 9:
		var off := ceilf(k / 2.0) * 0.8 * (1.0 if k % 2 == 1 else -1.0)
		var mid := (from + to) * 0.5 + (to - from).normalized().orthogonal() * off
		var last := from if k == 0 else mid
		var end := to - (to - last).normalized() * minf(gap, last.distance_to(to))
		if k == 0:
			if _clear(from, end):
				return [end]
		elif _clear(from, mid) and _clear(mid, end):
			return [mid, end]
	return []


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.15))
	var pc := pt(pit()[0], pit()[1])
	var y0 := _floor(a.x, a.y)
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		var y := _floor(p.x, p.y)
		if p.distance_to(pc) < float(pit()[2]) + 0.3 or absf(y - y0) > 0.3 or main._solid(Vector3(p.x, y, p.y)):
			return false
		y0 = y
	return true


func rig() -> String:
	if rigged:
		return "The rope is already rigged."
	var odile: bool = play.get("roles") != null and play.roles.odile_near()
	if play.kit.pack.count("rope") <= 0 and not odile:
		return "A pit, %.1f m sheer. Not without a rope." % PIT_DEPTH
	doing = "rig"
	if odile:
		# Odile rigs it with him: half the time, and her own line when he has none (12-21 crew roles)
		play.roles.rope_by["pit"] = "Odile" if play.kit.pack.count("rope") <= 0 else ""
		play.crew._say("Odile", "Here, let me. I'll tie it off." if play.roles.rope_by["pit"] == "" else "Use my line. I'll tie it off.")
		var beside := pit_lip() + (pit_lip() - pt(pit()[0], pit()[1])).normalized().orthogonal() * 0.8
		play.roles.help_rope(_y(beside))
	rig_s = RIG_S * (0.5 if odile else 1.0)
	_do_t = 0.0
	_do_at = _cap()
	return "You tie the rope off at the lip..."


func climb() -> String:
	if not rigged:
		return "Not without a rope."
	if doing != "":
		return ""
	doing = "climb"
	_do_t = 0.0
	_half_said = false
	_do_at = _cap()
	# backwards over the lip, down the hanging rope into the dark, and up again (it was played where he stood, 12-30)
	var lip := pit_lip()
	var pc := pt(pit()[0], pit()[1])
	var edge := pc + (lip - pc).normalized() * (float(pit()[2]) - 0.45)
	var top := _y(edge, -0.5)
	var low := _y(edge, 0.25 - PIT_DEPTH)
	var turn := func(): _face(lip)
	main._auto = [{"k": "move", "to": top, "dur": 0.7, "spd": 0.6}, {"k": "call", "fn": turn},
		{"k": "move", "to": low, "dur": 2.5, "spd": 0.6}, {"k": "wait", "dur": 0.6},
		{"k": "move", "to": top, "dur": 2.4, "spd": 0.6}, {"k": "move", "to": _y(lip), "dur": 0.6, "spd": 0.6}]
	main._auto_pos = null
	main._auto_what = "On the rope"
	return "You lower yourself over the lip, hand under hand..."


## his own rope always comes back with him (slice polish 12-21: with the pack filled by the pit's drop bag, TAKE ROPE
## said "Your pack is full" and the rope stayed in the pit, so the ledge further in could never be done): when the
## pack has no room it goes over his shoulder (in the pack's list, over its size). true = slung
static func coil_rope(pk: Pack) -> bool:
	if pk.add("rope", 1) > 0:
		return false
	pk.store.items["rope"] = pk.count("rope") + 1
	return true


func take_rope() -> String:
	if not rigged or doing != "":
		return ""
	if play.get("roles") != null and play.roles.rope_by.get("pit", "") != "":
		play.roles.rope_by.erase("pit")
		rigged = false
		if _rope_node:
			_rope_node.queue_free()
			_rope_node = null
		return "Odile coils her line and slings it back on her shoulder."
	var slung := V3Cave.coil_rope(play.kit.pack)
	rigged = false
	if _rope_node:
		_rope_node.queue_free()
		_rope_node = null
	return "The pack is full: you sling the coiled rope over your shoulder." if slung else "You coil the rope back into your pack."


func _draw_rope() -> void:
	if _rope_node:
		_rope_node.queue_free()
		_rope_node = null
	if not rigged or not has_pit():
		return
	var a := pit_lip()
	var p := pit()
	var c := pt(p[0], p[1])
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var y0: float = _floor(a.x, a.y) + 0.06
	var d := (c - a)
	# along the floor from the knob, over the lip, and straight down where he climbs (climb())
	var e := c - d.normalized() * (float(p[2]) - 0.3)
	var pts := [Vector3(a.x, y0, a.y), Vector3(e.x, y0, e.y), Vector3(e.x, y0 - PIT_DEPTH + 0.1, e.y)]
	for i in 2:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var s := (p1 - p0).normalized().cross(Vector3(-0.7071, 0.0, 0.7071)).normalized() * 0.045      # faces the camera
		for v in [p0 - s, p0 + s, p1 + s, p0 - s, p1 + s, p1 - s]:
			mesh.surface_add_vertex(v)
	mesh.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.62, 0.5, 0.3)
	_rope_node = MeshInstance3D.new()
	_rope_node.mesh = mesh
	_rope_node.material_override = mat
	_rope_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(_rope_node)


# ------------------------------------------------------------------ hand lamp on the ground
func set_lamp() -> String:
	if not on_foot():
		return ""
	if play.kit.pack.count("lamp") <= 0:
		return "No hand lamp in your pack."
	play.kit.pack.take("lamp", 1)
	var f: Vector2 = main.captain.facing
	var p := _cap() + (f.normalized() * 0.6 if f.length() > 0.1 else Vector2.ZERO)
	lamps_down.append(p)
	_show_lamp(p)
	return "You set the lamp down. It throws a warm circle on the ground."


func take_lamp(i: int) -> String:
	if i < 0 or i >= lamps_down.size():
		return ""
	if play.kit.pack.add("lamp", 1) <= 0:
		return "Your pack is full."
	lamps_down.remove_at(i)
	_rebuild_lamps()
	return "You pick the lamp up."


func _show_lamp(p: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.06
	bm.bottom_radius = 0.08
	bm.height = 0.22
	bm.radial_segments = 8
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.86, 0.6)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = _y(p, 0.11)
	main.add_child(mi)
	_nodes.append(mi)


func _rebuild_lamps() -> void:
	for n in _nodes:
		(n as Node).queue_free()
	_nodes.clear()
	for p in lamps_down:
		_show_lamp(p)


# ------------------------------------------------------------------ icons + ring
func markers() -> Array:
	var out := []
	if spec().is_empty() or not on_foot() or doing == "climb" or deep.climbing:
		return out                       # (his hands are full, and nothing covers him on the rope)
	var cp := _cap()
	var lip := pit_lip()
	if has_pit() and cp.distance_to(lip) < PIT_REACH:
		var items := []
		if doing != "":
			items = []
		elif not rigged:
			items = [["RIG ROPE", "cave_rig", true], ["LOOK", "cave_look_pit", false]]
		else:
			items = [["CLIMB DOWN", "cave_climb", true], ["TAKE ROPE", "cave_rope_take", false]]
		if not items.is_empty():
			out.append({"key": "cave_pit", "pos": _y(lip, 1.0), "icon": "rope", "r": PIT_REACH, "items": items,
				"title": "Pit", "ring": (_do_t / (rig_s if doing == "rig" else CLIMB_S)) if doing != "" else 0.0})
	for i in lamps_down.size():
		var p: Vector2 = lamps_down[i]
		if cp.distance_to(p) < 3.0:
			out.append({"title": "Hand lamp", "key": "lamp_%d" % i, "pos": _y(p, 0.9), "icon": "torch", "r": 3.0,
				"items": [["TAKE LAMP", "lamp_take:%d" % i, true]]})
	out.append_array(deep.markers())
	if inside and home():
		out.append_array(marks.markers())
	return out


func self_items() -> Array:
	var out := deep.self_items()
	if on_foot() and play.kit.pack.count("lamp") > 0:
		out.append(["SET DOWN LAMP", "lamp_set", false])
	return out


func press(id: String) -> String:
	var a := id.split(":")
	match a[0]:
		"cave_rig": return rig()
		"cave_climb": return climb()
		"cave_rope_take": return take_rope()
		"cave_look_pit": return "A pit, %.1f m sheer, its floor lost in the dark. A rope tied off at the lip would get you down and back." % PIT_DEPTH
		"lamp_set": return set_lamp()
		"lamp_take": return take_lamp(int(a[1]) if a.size() > 1 else -1)
		"cave_stone", "cave_stone_look", "cave_shaft", "cave_ring_look": return marks.press(id)
	return deep.press(id)


func journal() -> Dictionary:
	var j := {"entered": entered_h >= 0.0, "pit": climbed, "crawl": play.kit.taken.has("cave_crawl") or play.kit.opened.has("cave_crawl")}
	j.merge(deep.journal())
	j.merge(marks.journal())
	return j


func save_state() -> Dictionary:
	var lp := []
	for p in lamps_down:
		lp.append([p.x, p.y])
	return {"site": CaveSite.id, "sites": _sites, "below": main.scatter.below, "entered_h": entered_h, "rigged": rigged, "climbed": climbed, "lamps": lp, "deep": deep.save_state(), "marks": marks.save_state()}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	_sites = d.get("sites", {})
	if String(d.get("site", CaveSite.HOME)) != CaveSite.id:
		go_site(String(d["site"]) if d.has("site") else CaveSite.HOME)
		_sites = d.get("sites", {})
	entered_h = float(d.get("entered_h", -1.0))
	if d.has("below"):
		main.scatter.resume_below = 1 if d["below"] else 0      # (older saves: over a cave floor meant in it)
	deep.load_state(d.get("deep", {}))
	marks.load_state(d.get("marks", {}))
	climbed = bool(d.get("climbed", false))
	lamps_down.clear()
	for e in d.get("lamps", []):
		lamps_down.append(Vector2(e[0], e[1]))
	if is_inside_tree():
		_rebuild_lamps()
	else:
		call_deferred("_rebuild_lamps")
	var r := bool(d.get("rigged", false))
	if r and not rigged:
		rigged = true
		call_deferred("_draw_rope")
