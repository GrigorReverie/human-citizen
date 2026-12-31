class_name V3CaveDeep
extends Node
## Lowhollow, deeper (cave round 8 from the world thread, Grigor 12-20: "caves should be a lot more challenging and
## more mysterious"; his old cave rules: real holes you fall into, falls hurt or kill, ropes done carefully, easy to
## get lost, no cave map). V3Cave hands its hooks on to this node. Local metres as in the spec (x east, y north).
##   falls      walking off a drop or into the pit: under 1.5 m he jumps down; to 3 m it jars him (sometimes the
##              ankle); to 6 m he is badly hurt; past that it kills. Running makes it worse. The pit puts him out
##              of sight: a fade, a long climb out, and the drop bag if it was still there
##   the ledge  the 4 m drop off the top of the scree into the sunken hall: an old stake with a rotten rope end.
##              TIE ROPE to the stake (his own rope) and he climbs down and up it; the old rope snaps halfway
##   scree      the slope up to the ledge slides under him: slow; running or a heavy pack slips him back down;
##              crouched (careful) he never slips
##   squeeze    the low slot to the hidden chamber: a crawl, and not with a big pack on. PACK OFF leaves it at the
##              mouth (chalk, lamp, cells and a medkit go in his pockets), PACK ON takes it back
##   bad air    the sunken hall is the cave's low point and the air there is foul (CO2 pools low): his breath runs
##              down in about 75 s, his head pounds, he slows, then he passes out and dies. An O2 can (pack) gives
##              four clean minutes; the air fills back up anywhere else
##   cells      the torch runs on a cell (~25 minutes of light); low, it dims; flat, only an ember is left. Spare
##              cells (pack) go in with NEW CELL, or by themselves when it dies. Saba and Teodor sell them
##   the camp   the 2209 survey party's last camp in the hall: their survey case (Ivo pays well), and in the hidden
##              chamber a metal plate in the ring of stones

const FALL_EASY := 1.5
const FALL_BAD := 3.0
const FALL_DEAD := 6.0
const DROP_MIN := 1.0               # a step down more than this is a fall, not a step
const SCREE_SPEED := 0.6
const SQUEEZE_SPEED := 0.33
const ROPE_SPEED := 0.4
const BIG_PACKS := ["field", "frame"]
const POCKETS := ["chalk", "lamp", "cell", "medkit"]
const BAD_AIR_S := 75.0
const CAN_S := 240.0
const CELL_S := 1500.0
const CELL_LOW := 0.25
const HALL_FLOOR := -0.8            # floor this low (and in the deep hall shape) = the foul air

var main: Node3D
var play: Node
var cave: Node
var air := 1.0
var can_t := 0.0
var in_bad_air := false
var cell := 1.0
var rope_drop := false              # his rope tied to the stake at the ledge
var on_rope := false
var climbing := false             # hand over hand on the ledge's rope (rope_go)
var on_scree := false
var in_squeeze := false
var pack_left := {}                 # {pos: Vector2, pack: Pack} his pack at the squeeze
var plate_read := false
var falls := 0
var _said := {}
var _slip_cd := 0.0
var _fade: ColorRect
var _fade_t := -1.0
var _after_fade := Callable()
var _drop_cache := {}
var _rope_node: MeshInstance3D


func setup(m: Node3D, p: Node, c: Node) -> void:
	main = m
	play = p
	cave = c
	name = "Deep"
	if not cave.spec().is_empty():
		main.scatter.cave["falls"] = true        # the world's cave lets him walk off drops and into the pit now
	var k = play.kit
	var cp: Array = cave.spec().get("camp", [20.0, 42.4])
	k.FINDS["cave_survey"] = {"pos": V3Cave.pt(19.6, 43.2), "needs": "", "items": {"survey": 1, "cell": 2},
		"title": "Survey case", "again": 0.0,
		"text": "The survey party's case, sealed, stencilled SURVEY 3 · 2209. Two old cells taped to the lid, still holding charge. Ivo at the office will want this more than anything."}
	k.FINDS["cave_camp"] = {"pos": V3Cave.pt(float(cp[0]) + 0.6, float(cp[1]) - 1.2), "needs": "", "items": {"meal": 1, "rope": 1},
		"title": "Survey camp", "again": 0.0,
		"text": "Their tent has fallen in. A sealed ration, a coil of good rope. The last log page reads: 'Air bad. Went on through the water. Back by dark.'"}
	var c3 := CanvasLayer.new()
	c3.layer = 59
	add_child(c3)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	c3.add_child(_fade)


func spec() -> Dictionary:
	return cave.spec()


## another cave (V3Cave.go_site): its ledge, and whether his rope still hangs there
func new_site(rope: bool) -> void:
	_drop_cache = {}
	rope_drop = rope
	on_rope = false
	climbing = false
	on_scree = false
	in_squeeze = false
	in_bad_air = false
	_draw_rope()


func _fdy(w: Vector2) -> float:
	return main.scatter.cave_floor_dy(w.x, w.y)


func _in(key: String, w: Vector2, grow := 0.0) -> bool:
	return main.scatter.cave_in(key, w.x, w.y, grow)


func _say_once(key: String, t: String, every := 8.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_said.get(key, -1e9)) > every:
		_said[key] = now
		play.note(t)


# ------------------------------------------------------------------ the ledge
## the drop's lip (world), and the way toward its high side
func drop_info() -> Dictionary:
	if not _drop_cache.is_empty():
		return _drop_cache
	var d: Array = spec().get("drops", [])
	if d.is_empty():
		return {}
	var e: Array = d[0]
	var a := V3Cave.pt(e[0], e[1])
	var b := V3Cave.pt(e[2], e[3])
	var mid := (a + b) * 0.5
	var n := (b - a).orthogonal().normalized()
	if cave._floor(mid.x + n.x, mid.y + n.y) < cave._floor(mid.x - n.x, mid.y - n.y):
		n = -n
	_drop_cache = {"a": a, "b": b, "mid": mid, "up": n, "h": float(e[4])}
	return _drop_cache


func top_spot() -> Vector2:
	var d := drop_info()
	return d["mid"] + d["up"] * 0.9


func bottom_spot() -> Vector2:
	var d := drop_info()
	return d["mid"] - d["up"] * 1.6


## by the lip, where a rope hangs
func at_rope(w: Vector2) -> bool:
	var d := drop_info()
	return not d.is_empty() and w.distance_to(d["mid"]) < 2.2


# ------------------------------------------------------------------ hooks (through V3Cave)
func speed_factor() -> float:
	var k := 1.0
	if on_rope:
		k *= ROPE_SPEED
	if on_scree:
		k *= SCREE_SPEED
	if in_squeeze:
		k *= SQUEEZE_SPEED
	if air < 0.3:
		k *= 0.7
	return k


func can_run() -> bool:
	return not on_rope and not in_squeeze and air >= 0.3


func stance() -> int:
	return 1 if in_squeeze or on_rope else 0


## climbing the rope: the valley lets the step up the ledge through
func rope_step() -> bool:
	return on_rope


func step(from: Vector3, to: Vector3) -> Vector3:
	if spec().is_empty() or _fade_t >= 0.0:
		return from if _fade_t >= 0.0 else to
	var f2 := Vector2(from.x, from.z)
	var t2 := Vector2(to.x, to.z)
	# the squeeze: not with a big pack on
	if _in("squeeze", t2, -0.1) and not _in("squeeze", f2, -0.1) and BIG_PACKS.has(play.kit.pack.kind):
		_say_once("squeeze", "Too tight with the pack on. Take it off and push it aside (PACK OFF).", 5.0)
		return from
	# over the lip or up the face where his rope hangs: he goes to the rope and climbs it
	if rope_drop and at_rope(t2) and at_rope(f2) and absf(_fdy(t2) - _fdy(f2)) > maxf(0.12, t2.distance_to(f2) * 1.2):
		if not climbing and not main.auto_busy():
			rope_go()
		return from
	# the pit
	var pit: Array = spec().get("pit", [])
	if not pit.is_empty():
		var pc := V3Cave.pt(pit[0], pit[1])
		var pr := float(pit[2])
		if t2.distance_to(pc) < pr * 0.8 and f2.distance_to(pc) >= pr * 0.8:
			if not _running():
				_say_once("edge", "The floor ends at the pit's lip. Not at a walk: rig a rope, or run at it if you must.", 6.0)
				return from
			fall(float(pit[3]), "pit", to)
			return from
	# a drop: a step onto a face steeper than ~58 deg (the ledge, a shelf's edge) is a fall: he goes over and lands
	# where the floor flattens again
	var run := t2.distance_to(f2)
	var rise := _fdy(t2) - _fdy(f2)
	if run > 0.0001 and rise < -run * 1.6:
		var dir := (t2 - f2) / run
		var land := t2
		for i in 20:
			var q := land + dir * 0.1
			if _fdy(q) - _fdy(land) > -0.16:
				break
			land = q
		land += dir * 0.25
		var h := _fdy(f2) - _fdy(land)
		if h >= FALL_EASY and not _running():
			# slice polish 12-21: a phone thumb a little long walked him off the 4 m ledge while he went for the rope's
			# ring. At a walk he stops at a sheer edge; running at it still takes him over
			_say_once("edge", "A sheer drop, %.0f m. Not at a walk: tie a rope, or run at it if you must." % h, 6.0)
			return from
		if h >= DROP_MIN:
			fall(h, "drop", Vector3(land.x, to.y, land.y))
			return Vector3(land.x, to.y, land.y)
	return to


## the stick pushed to a run (the valley runs him past 0.85)
func _running() -> bool:
	var st = main.get("_stick")
	return st is Vector2 and (st as Vector2).length() > 0.85


## step() without its notes and falls (a slide along a wall never takes him into the squeeze, the pit or over a face)
func slide_ok(from: Vector3, to: Vector3) -> bool:
	if spec().is_empty():
		return true
	if _fade_t >= 0.0:
		return false
	var f2 := Vector2(from.x, from.z)
	var t2 := Vector2(to.x, to.z)
	if _in("squeeze", t2, -0.1) and not _in("squeeze", f2, -0.1) and BIG_PACKS.has(play.kit.pack.kind):
		return false
	# not onto the rope from above (a slide must never take him over the lip); along the floor at its foot is fine
	if rope_drop and at_rope(t2) and absf(_fdy(t2) - _fdy(f2)) > 0.2:
		return false
	var pit: Array = spec().get("pit", [])
	if not pit.is_empty() and t2.distance_to(V3Cave.pt(pit[0], pit[1])) < float(pit[2]) * 0.8:
		return false
	var run := t2.distance_to(f2)
	return not (run > 0.0001 and _fdy(t2) - _fdy(f2) < -run * 1.6)


func torch_k() -> float:
	if cell <= 0.0:
		return 0.06                   # a dying ember: a red glow at his feet
	return lerpf(0.2, 1.0, clampf(cell / CELL_LOW, 0.0, 1.0))


# ------------------------------------------------------------------ falls
func fall(h: float, where: String, land: Vector3) -> void:
	falls += 1
	var running: bool = main.get("_stick") is Vector2 and (main._stick as Vector2).length() > 0.85 and (not main.has_method("low_now") or not main.low_now() or main.low_up)
	var hh := h + (0.8 if running else 0.0)
	play.sound.play("impact_body", 1.0, 0.85)
	if hh >= FALL_DEAD:
		play.body.damage(1.0, "a %.0f m fall in %s" % [h, cave.title()])
		return
	if hh >= FALL_BAD:
		play.body.damage(0.4, "fell %.0f m" % h, &"leg")
		play.note("You fall %.1f m and land badly. Your ankle." % h)
	elif hh >= FALL_EASY:
		if randf() < 0.5:
			play.body.damage(0.15, "fell", &"leg")
			play.note("You drop %.1f m and turn your ankle on the landing." % h)
		else:
			play.body.damage(0.08, "fell")
			play.note("You drop %.1f m. It jars every bone." % h)
	else:
		play.note("You jump down.")
	if where == "pit":
		# down in the dark: he climbs out the hard way, unseen
		_fade_to(func():
			if not cave.climbed:
				cave.climbed = true
				play.note(play.kit._take_find(cave.pit_find()))
			var lip: Vector2 = cave.pit_lip()
			main.captain.position = Vector3(lip.x, cave._floor(lip.x, lip.y), lip.y)
			play.note("It takes you a long, painful while to climb out of the pit."))


func _fade_to(mid: Callable) -> void:
	_fade_t = 0.0
	_after_fade = mid


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if main == null or spec().is_empty():
		return
	if _fade_t >= 0.0:
		_fade_t += delta
		var a := clampf(_fade_t / 0.4, 0.0, 1.0) if _fade_t < 1.6 else clampf(1.0 - (_fade_t - 1.6) / 0.6, 0.0, 1.0)
		_fade.color.a = a
		if _fade_t >= 1.0 and _after_fade.is_valid():
			var cb := _after_fade
			_after_fade = Callable()
			cb.call()
		if _fade_t > 2.2:
			_fade_t = -1.0
			_fade.color.a = 0.0
	var cp: Vector2 = cave._cap()
	var foot: bool = cave.on_foot()
	on_scree = foot and _in("scree", cp)
	in_squeeze = foot and _in("squeeze", cp, -0.1)
	climbing = climbing and rope_drop and main.auto_busy()      # (stopped, or put elsewhere)
	on_rope = climbing
	_slip_cd = maxf(0.0, _slip_cd - delta)
	if on_scree:
		_scree(delta, cp)
	_air(delta, cp, foot)
	_cell(delta)


func _scree(delta: float, cp: Vector2) -> void:
	var st = main.get("_stick")
	var v: float = (st as Vector2).length() if st is Vector2 else 0.0
	if v < 0.08 or play.stance() > 0 or _slip_cd > 0.0:
		return
	var risk := 0.0
	if v > 0.85:
		risk = 0.9                      # running on scree
	elif play.kit.carried_kg() > 18.0:
		risk = 0.25
	else:
		risk = 0.04
	if randf() < risk * delta:
		_slip_cd = 2.0
		var sc: Array = spec()["scree"][0]
		var low := V3Cave.pt(sc[1], sc[2])
		var dir := (low - cp).normalized()
		var np := cp + dir * 1.8
		main.captain.position = Vector3(np.x, cave._floor(np.x, np.y), np.y)
		play.sound.play("pebbles", 1.0, 0.9)
		play.note("The scree slides out from under you and carries you back down." + (" Slower, or crouch." if v > 0.85 else ""))
		if randf() < 0.3:
			play.body.damage(0.05, "slid on scree")


func _air(delta: float, cp: Vector2, foot: bool) -> void:
	in_bad_air = foot and cave.inside and _in("deep", cp) and _fdy(cp) <= HALL_FLOOR and is_nan(main.scatter.cave_water(cp.x, cp.y))
	if not in_bad_air:
		air = minf(1.0, air + delta / 20.0)
		return
	if can_t > 0.0:
		can_t -= delta
		if can_t <= 0.0:
			play.note("The air can hisses empty.")
		return
	air = maxf(0.0, air - delta / BAD_AIR_S)
	if air < 0.55 and play.kit.pack.count("o2can") > 0:
		play.kit.pack.take("o2can", 1)
		can_t = CAN_S
		air = 1.0
		play.note("Your head pounds. You crack an air can and breathe through the mask. Four minutes.")
		return
	if air < 0.55:
		_say_once("air1", "Your head pounds and your breath comes short. The air down here is bad.", 20.0)
	if air < 0.25:
		_say_once("air2", "Your legs are going. Get out of this hollow, up or through the water.", 15.0)
	if air <= 0.0:
		play.body.die("bad air in the sunken hall")
		air = 1.0


func _cell(delta: float) -> void:
	var t = main.lights.torch if main.get("lights") != null else null
	if t == null or not t.on or main.torch_off:
		return
	if cell > 0.0:
		var was := cell
		cell = maxf(0.0, cell - delta / CELL_S)
		if was >= CELL_LOW and cell < CELL_LOW:
			play.note("Your torch is dimming. The cell is nearly flat.")
		if cell <= 0.0:
			if play.kit.pack.count("cell") > 0:
				new_cell()
			else:
				play.note("Your torch dies to an ember. No spare cells.")


func new_cell() -> String:
	if play.kit.pack.count("cell") <= 0:
		return "No spare cells in your pack."
	play.kit.pack.take("cell", 1)
	play.kit.pack.add("cell_flat", 1)           # the spent one goes in his pocket: the rover's station fills it (V3Camp)
	cell = 1.0
	play.note("You click a fresh cell into the torch.")
	return ""


# ------------------------------------------------------------------ the pack at the squeeze
func pack_off() -> String:
	if not pack_left.is_empty():
		return ""
	var old: Pack = play.kit.pack
	var pockets := Pack.new("none")
	for id in POCKETS:
		var n := mini(old.count(id), 1)
		if n > 0 and pockets.add(id, n) > 0:
			old.take(id, n)
	play.kit.pack = pockets
	play.kit.tools.pack = pockets
	pack_left = {"pos": cave._cap(), "pack": old}
	return "You shrug the pack off and push it against the wall. Chalk, lamp, a cell and the med kit go in your pockets."


func pack_on() -> String:
	if pack_left.is_empty():
		return ""
	var p: Pack = pack_left["pack"]
	for e in play.kit.pack.store.list():
		p.add(e[0], e[1])
	play.kit.pack = p
	play.kit.tools.pack = p
	pack_left = {}
	return "You shoulder the pack again."


# ------------------------------------------------------------------ rope at the ledge
## which end of the ledge he is at
func up_there() -> bool:
	return _fdy(cave._cap()) > (_fdy(top_spot()) + _fdy(bottom_spot())) * 0.5


## where he stands for a thing down here (V3Cave._spot)
func spot(id: String, line: bool) -> Array:
	var top := top_spot()
	var stake: Vector2 = drop_info()["mid"]
	match id:
		"cave_tie": return [top, stake, 0.0] if not rope_drop and line and up_there() else []
		"cave_untie": return [top, stake, 0.0] if rope_drop and up_there() else []
		"cave_old_rope": return [top, stake, 0.0] if up_there() else []
		"cave_pack_on": return [pack_left["pos"], pack_left["pos"], 0.5] if not pack_left.is_empty() else []
		"cave_pack_off":
			var sq: Array = spec()["squeeze"][0]
			return [V3Cave.pt(sq[1], sq[2]), V3Cave.pt(sq[3], sq[4]), 0.9]
		"cave_plate": return [V3Cave.pt(-7.0, 42.3), V3Cave.pt(-7.0, 42.3), 0.7]
	return []


## no snapping (Grigor 12-20), and at the rope itself (12-30): to the stake, backwards over the lip, down the hanging
## rope hand under hand, and a step clear of its foot; or the same way up
func rope_go() -> void:
	if climbing or not rope_drop:
		return
	var d := drop_info()
	var down := up_there()
	var top := top_spot()
	var bot := bottom_spot()
	var hang: Vector2 = d["mid"] - d["up"] * 0.5           # just clear of the face, where the rope hangs (_draw_rope)
	var y_top: float = cave._floor(top.x, top.y)
	var y_bot: float = cave._floor(bot.x, bot.y)
	var over := Vector3(hang.x, y_top - 0.5, hang.y)
	var foot := Vector3(hang.x, y_bot + 0.1, hang.y)
	var dur := clampf((y_top - y_bot) / 0.75, 3.0, 8.0)
	var from := top if down else bot
	var way: Array = cave._way(cave._cap(), from, 0.0)
	if way.is_empty():
		way = [from]
	var st: Array = []
	for p: Vector2 in way:
		st.append({"k": "walk", "to": cave._y(p), "spd": 1.6, "max": 8.0, "cancel": false})
	st.append({"k": "call", "fn": func():
		climbing = true
		on_rope = true})
	var turn := {"k": "call", "fn": func(): cave._face(top)}
	if down:
		st.append_array([{"k": "move", "to": over, "dur": 1.1, "spd": 0.5}, turn, {"k": "move", "to": foot, "dur": dur, "spd": 0.5}])
	else:
		st.append_array([{"k": "move", "to": foot, "dur": 0.5, "spd": 0.5}, turn, {"k": "move", "to": over, "dur": dur, "spd": 0.5}])
	st.append({"k": "call", "fn": func():
		if not down:
			return
		climbing = false
		on_rope = false})
	st.append({"k": "move", "to": cave._y(bot if down else top), "dur": 0.7 if down else 1.1, "spd": 0.9})
	st.append({"k": "call", "fn": func():
		climbing = false
		on_rope = false})
	if main.ctl != null:
		main.ctl.clear_goto()
	main._auto = st
	main._auto_pos = null
	main._auto_what = "On the rope"


func tie_rope() -> String:
	if rope_drop:
		return ""
	if play.kit.pack.count("rope") <= 0:
		if play.get("roles") != null and play.roles.odile_near():
			# Odile's line (12-21 crew roles): she ties it to the stake for him
			play.roles.rope_by["ledge"] = "Odile"
			var side: Vector2 = top_spot() + (drop_info()["up"] as Vector2).orthogonal() * 0.8
			play.roles.help_rope(cave._y(side))
			rope_drop = true
			_draw_rope()
			play.crew._say("Odile", "That old end won't hold a cat. Use my line.")
			return "Odile ties her rope to the old stake and drops the coil over the edge. It hangs to the floor of the hall."
		return "Only the old rope end on the stake, and it crumbles when you touch it. You need a rope of your own."
	play.kit.pack.take("rope", 1)
	rope_drop = true
	_draw_rope()
	_rope_node.visible = false                     # it goes over the edge when he has tied it
	get_tree().create_timer(1.6).timeout.connect(func():
		if _rope_node:
			_rope_node.visible = true)
	return "You tie your rope to the old stake and drop the coil over the edge. It hangs to the floor of the hall."


func take_rope() -> String:
	if not rope_drop:
		return ""
	if play.get("roles") != null and play.roles.rope_by.get("ledge", "") != "":
		play.roles.rope_by.erase("ledge")
		rope_drop = false
		on_rope = false
		_draw_rope()
		return "Odile hauls her line up and coils it."
	var slung := V3Cave.coil_rope(play.kit.pack)
	rope_drop = false
	on_rope = false
	_draw_rope()
	return "You haul the rope up and sling it over your shoulder: the pack is full." if slung else "You haul the rope up and coil it."


func old_rope() -> String:
	# the old line holds half way, then parts: a 2 m drop into the hall
	var b := bottom_spot()
	var land := Vector3(b.x, cave._floor(b.x, b.y), b.y)
	var hang: Vector2 = drop_info()["mid"] - drop_info()["up"] * 0.5
	var y: float = cave._floor(top_spot().x, top_spot().y)
	climbing = true
	main._auto = [{"k": "move", "to": Vector3(hang.x, y - 0.5, hang.y), "dur": 1.1, "spd": 0.5},
		{"k": "call", "fn": func(): cave._face(top_spot())},
		{"k": "move", "to": Vector3(hang.x, maxf(land.y, y - 1.9), hang.y), "dur": 1.6, "spd": 0.5},
		{"k": "call", "fn": func():
			climbing = false
			play.note("The old rope holds for two hands, then parts with a sound like dry grass.")},
		{"k": "move", "to": land, "dur": 0.35, "spd": 0.0},
		{"k": "call", "fn": func(): fall(2.0, "drop", land)}]
	main._auto_pos = null
	main._auto_what = "On the rope"
	return ""


# ------------------------------------------------------------------ icons + ring
func markers() -> Array:
	var out := []
	if spec().is_empty() or not cave.on_foot():
		return out
	var cp: Vector2 = cave._cap()
	var d := drop_info()
	if not d.is_empty():
		var top := top_spot()
		var bot := bottom_spot()
		var at_top := up_there() and cp.distance_to(top) < 2.6
		var at_bot := not up_there() and cp.distance_to(bot) < 2.6
		if at_top or at_bot:
			var items := []
			if not rope_drop:
				if at_top:
					items = [["TIE ROPE", "cave_tie", true], ["LOOK", "cave_look_ledge", false], ["TRY THE OLD ROPE", "cave_old_rope", false]]
				else:
					items = [["LOOK", "cave_look_ledge", true]]
			else:
				items = [["CLIMB " + ("DOWN" if at_top else "UP"), "cave_rope_go", true], ["TAKE ROPE", "cave_untie", false]] if at_top else [["CLIMB UP", "cave_rope_go", true]]
			out.append({"title": "Ledge", "key": "cave_ledge", "pos": cave._y(top if at_top else bot, 1.2), "icon": "rope", "r": 2.6, "items": items})
	var sq: Array = spec().get("squeeze", [])
	if not sq.is_empty():
		var mouth := V3Cave.pt(sq[0][1], sq[0][2])
		if pack_left.is_empty() and cp.distance_to(mouth) < 3.0 and BIG_PACKS.has(play.kit.pack.kind):
			out.append({"title": "Squeeze", "key": "cave_squeeze", "pos": cave._y(mouth, 1.0), "icon": "cave", "r": 3.0,
				"items": [["PACK OFF", "cave_pack_off", true], ["LOOK", "cave_look_squeeze", false]]})
	if not pack_left.is_empty() and cp.distance_to(pack_left["pos"]) < 3.0:
		out.append({"title": "Your pack", "key": "cave_pack", "pos": cave._y(pack_left["pos"], 0.9), "icon": "crate", "r": 3.0,
			"items": [["PACK ON", "cave_pack_on", true]]})
	var plate := V3Cave.pt(-7.0, 42.3)
	if cave.home() and cp.distance_to(plate) < 2.6:
		out.append({"title": "Metal plate", "key": "cave_plate", "pos": cave._y(plate, 0.8), "icon": "search", "r": 2.6,
			"items": [["READ", "cave_plate", true]]})
	return out


func self_items() -> Array:
	var out := []
	if cell < 0.5 and play.kit.pack.count("cell") > 0:
		out.append(["NEW CELL", "cave_cell", false])
	return out


func press(id: String) -> String:
	match id:
		"cave_tie": return tie_rope()
		"cave_untie": return take_rope()
		"cave_old_rope": return old_rope()
		"cave_rope_go":
			rope_go()
			return "Hand over hand on the rope, feet on the rock."
		"cave_look_ledge": return "The scree tops out at a ledge. Below, %.0f m down, a dark hall. An iron stake in the rock with a rope end tied to it, grey and furred with age." % float(drop_info().get("h", 4.0))
		"cave_pack_off": return pack_off()
		"cave_pack_on": return pack_on()
		"cave_look_squeeze": return "A slot no higher than your knees. Air moves through it, cold, from somewhere beyond."
		"cave_cell": return new_cell()
		"cave_plate":
			var first := not plate_read
			plate_read = true
			if first:
				play.world.find("cave", "")
			return "Letters you can read, an old human alphabet: FIRST WAVE · SURVEY 3 · WE WENT ON. Under them, a ring of marks that are not letters at all, the same ring cut into the floor round the stones."
	return ""


func journal() -> Dictionary:
	return {"plate": plate_read, "falls": falls, "cell": cell, "air": air}


func save_state() -> Dictionary:
	var d := {"cell": cell, "rope_drop": rope_drop, "plate": plate_read, "falls": falls}
	if not pack_left.is_empty():
		var p: Pack = pack_left["pack"]
		d["pack_left"] = {"x": pack_left["pos"].x, "z": pack_left["pos"].y, "kind": p.kind, "items": p.store.list()}
	return d


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	cell = float(d.get("cell", 1.0))
	rope_drop = bool(d.get("rope_drop", false))
	plate_read = bool(d.get("plate", false))
	falls = int(d.get("falls", 0))
	call_deferred("_draw_rope")
	var pl = d.get("pack_left")
	if pl is Dictionary:
		var p := Pack.new(str(pl.get("kind", "field")))
		for e in pl.get("items", []):
			p.add(str(e[0]), int(e[1]))
		pack_left = {"pos": Vector2(float(pl["x"]), float(pl["z"])), "pack": p}


## his rope from the stake over the lip and down the face to the hall floor (a thin ribbon, like the pit's)
func _draw_rope() -> void:
	if _rope_node:
		_rope_node.queue_free()
		_rope_node = null
	if not rope_drop or drop_info().is_empty():
		return
	var d := drop_info()
	var stake: Vector2 = d["mid"] + d["up"] * 0.7
	var lip: Vector2 = d["mid"]
	var foot: Vector2 = d["mid"] - d["up"] * 0.5
	var y_top: float = cave._floor(stake.x, stake.y)
	var y_bot: float = cave._floor(foot.x, foot.y)
	# (world thread: the hanging part stands 0.35 m out from the lip, clear of the face's rock in the cut picture,
	# a little wider so it reads on the phone, and a loose coil at the foot)
	var hang: Vector2 = lip - d["up"] * 0.35
	var pts := [Vector3(stake.x, y_top + 0.25, stake.y), Vector3(lip.x, y_top + 0.08, lip.y), Vector3(hang.x, y_top - 0.1, hang.y),
		Vector3(hang.x, y_bot + 0.3, hang.y), Vector3(foot.x, y_bot + 0.04, foot.y)]
	for k in 7:
		var a := k / 6.0 * TAU
		pts.append(Vector3(foot.x + cos(a) * 0.28, y_bot + 0.05, foot.y + sin(a) * 0.18))
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var along := (p1 - p0).normalized()
		var side := along.cross(Vector3(-0.7071, 0.0, 0.7071)).normalized() * 0.05      # faces the camera
		if side.length() < 0.01:
			side = Vector3(0.025, 0, 0.025)
		for v in [p0 - side, p0 + side, p1 + side, p0 - side, p1 + side, p1 - side]:
			mesh.surface_add_vertex(v)
	mesh.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.80, 0.64, 0.36)
	_rope_node = MeshInstance3D.new()
	_rope_node.mesh = mesh
	_rope_node.material_override = mat
	_rope_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(_rope_node)
