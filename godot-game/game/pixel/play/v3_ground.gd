class_name V3Ground
extends Node
## G5 of the gameplay port: rough ground in the open valley (Version 2's slope rules, traverse.gd / slope_grip.gd,
## in plain numbers). The height map is real: the cliff band rises ~35 m at near 70 degrees, the mesa stands proud.
##   up to 30 deg      walk and run as usual
##   30-42 deg uphill  a slow scramble, no running
##   over 42 deg up    he stops at the foot ("too steep; a rope would do it")
##   over 55 deg down  he stops at the edge ("a long drop")
##   45-55 deg down    he can pick his way down, but may slip and turn an ankle
## A rope he rigs (RIG ROPE facing a cliff, one rope from his pack) makes a line from where he stands to the top
## (or the bottom): on it the slope rules are off and he climbs slowly. TAKE ROPE at either end coils it again.

const SCRAMBLE := 30.0
const UP_MAX := 42.0
const DOWN_MAX := 55.0
const SLIP_FROM := 45.0
const ROPE_R := 1.1              # m from the rope line that counts as "on it"
const ROPE_MAX := 48.0           # longest rope line (two coils of climbing rope tied together would be more)
const PROBE := 1.0

var main: Node3D
var play: Node
var ropes: Array = []            # {a: Vector3, b: Vector3, pts: PackedVector3Array, node}
var slope_ahead := 0.0           # signed degrees along his facing (+ up)
var on_rope := false
var _say_t := 0.0
var _slip_t := 0.0
var _mat: StandardMaterial3D


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p


func _h(x: float, z: float) -> float:
	return main.ground.height_at(x, z)


## signed slope in degrees from p along dir (unit, xz)
func slope_at(p: Vector3, dir: Vector2) -> float:
	if dir.length() < 0.01:
		return 0.0
	var d := dir.normalized() * PROBE
	if main.in_ship(p) != "" and main.in_ship(p + Vector3(d.x, 0.0, d.y)) == "":
		return 0.0                    # aboard: her walls stop him, not the drop outside them
	var dh := _h(p.x + d.x, p.z + d.y) - _h(p.x, p.z)
	return rad_to_deg(atan(dh / PROBE))


func rope_near(p: Vector3) -> Dictionary:
	for r in ropes:
		var pts: PackedVector3Array = r["pts"]
		for i in pts.size() - 1:
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			var q := Vector2(p.x, p.z)
			var t := clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), 0.0001), 0.0, 1.0)
			if q.distance_to(a.lerp(b, t)) < ROPE_R:
				return r
	return {}


## the valley asks this for every step he takes on foot: where he may go
func step(from: Vector3, to: Vector3) -> Vector3:
	var mv := Vector2(to.x - from.x, to.z - from.z)
	if mv.length() < 0.0001:
		return to
	on_rope = not rope_near(to).is_empty() or not rope_near(from).is_empty()
	if on_rope:
		return to
	var s := slope_at(from, mv)
	# out of the water he can always scramble up a steep creek bank (world thread 12-20: never trapped in the creek)
	if main.ground.kinds_at(from.x, from.z).g > 0.06 and s <= DOWN_MAX and not _wall(from, mv):
		return to
	if s > UP_MAX:
		_say("Too steep to climb. A rope would do it.")
		return from
	if s < -DOWN_MAX:
		_say("A long drop. Not without a rope.")
		return from
	return to


## a real cliff over the water, not a bank: he can't climb a waterfall out of its pool
func _wall(p: Vector3, mv: Vector2) -> bool:
	var d := mv.normalized() * 4.0
	return main.ground.planet_w(p.x, p.z) >= 1.0 and _h(p.x + d.x, p.z + d.y) - _h(p.x, p.z) > 3.2


func _say(t: String) -> void:
	if _say_t > 0.0:
		return
	_say_t = 6.0
	play.note(t)


func speed_factor() -> float:
	if on_rope:
		return 0.35
	if slope_ahead > SCRAMBLE:
		return 0.55
	if slope_ahead < -35.0:
		return 0.7
	return 1.0


func can_run() -> bool:
	return not on_rope and not swimming and absf(slope_ahead) < SCRAMBLE


# ------------------------------------------------------------------ swimming (round G7: Version 2 let him swim deep water)
## deep water (over 1.2 m: the seep pool, the cave's pools; the creek can be waded) is swimmable with a light enough load: slow, no running, tiring,
## a head and shoulders above the surface (harder to see); a heavy pack keeps him to the bank
const SWIM_KG := 14.0
var swimming := false


func can_swim() -> bool:
	return play.kit.carried_kg() <= SWIM_KG and not play.body.dead


func _swim_tick(delta: float, cp: Vector3) -> void:
	var deep: bool = play.on("surface") and bool(play.surface.of(main.cs)["swim"])      # chest deep (V3Surface: river, pool, cave)
	if deep and not swimming:
		play.note("You swim. Slow going in your boots.")
	swimming = deep
	if swimming:
		play.body.rest = maxf(0.0, play.body.rest - delta * 0.004)


## the valley asks before every step into deep water
func swim_block_note() -> void:
	if _say_t <= 0.0:
		_say_t = 4.0
		play.note("Too much on your back to swim with. Lighten the pack.")


func _process(delta: float) -> void:
	if main == null:
		return
	_say_t = maxf(0.0, _say_t - delta)
	if not main.captain.visible:
		on_rope = false
		swimming = false
		slope_ahead = 0.0
		return
	var cp: Vector3 = main.captain.global_position
	_swim_tick(delta, cp)
	slope_ahead = slope_at(cp, main.captain.facing)
	on_rope = not rope_near(cp).is_empty()
	# picking his way down steep ground: now and then a foot goes
	var st = main.get("_stick")
	var moving: bool = st is Vector2 and (st as Vector2).length() > 0.08
	_slip_t = maxf(0.0, _slip_t - delta)
	if moving and not on_rope and slope_ahead < -SLIP_FROM and _slip_t <= 0.0:
		_slip_t = 1.0
		if randf() < 0.06:
			if play.on("moves"):
				play.moves.tumble(main.cs)
			play.body.damage(0.06, "a fall", &"leg")
			play.note("Your foot goes on the loose scree. You turn your ankle.")


# ------------------------------------------------------------------ ropes
func can_rig() -> bool:
	if not main.captain.visible or play.kit.pack.count("rope") <= 0:
		return false
	var s := slope_at(main.captain.global_position, main.captain.facing)
	return s > UP_MAX or s < -DOWN_MAX


func rig() -> String:
	if play.kit.pack.count("rope") <= 0:
		return "No rope in your pack. There is one in the ship's gear locker."
	if not can_rig():
		return "Nothing here needs a rope."
	var dir: Vector2 = (main.captain.facing as Vector2).normalized()
	var a: Vector3 = main.captain.global_position
	var pts := PackedVector3Array([a + Vector3(0, 0.15, 0)])
	var flat := 0.0
	var d := 0.0
	var p := a
	# follow the ground until it has been gentle for 2 m (the top lip or the foot below), or the rope runs out
	while d < ROPE_MAX:
		var np := p + Vector3(dir.x, 0, dir.y) * 0.5
		np.y = _h(np.x, np.z)
		var s := rad_to_deg(atan(absf(np.y - p.y) / 0.5))
		flat = flat + 0.5 if s < 20.0 else 0.0
		p = np
		d += 0.5
		pts.append(p + Vector3(0, 0.15, 0))
		if flat >= 2.0 and d > 3.0:
			break
	if d >= ROPE_MAX and flat < 2.0:
		return "The rope will not reach."
	play.kit.pack.take("rope", 1)
	var r := {"a": a, "b": p, "pts": pts}
	r["node"] = _draw(pts)
	ropes.append(r)
	return "Rope rigged: %d m, tied off %s." % [int(d), "at the top" if p.y > a.y else "below"]


func take(i: int) -> String:
	if i < 0 or i >= ropes.size():
		return ""
	if play.kit.pack.add("rope", 1) <= 0:
		return "Your pack is full."
	var r: Dictionary = ropes[i]
	(r["node"] as Node).queue_free()
	ropes.remove_at(i)
	return "Rope coiled and packed."


func _draw(pts: PackedVector3Array) -> MeshInstance3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.albedo_color = Color(0.78, 0.62, 0.36)
	var im := ImmediateMesh.new()
	# a flat ribbon 7 cm wide lying on the ground line (reads as a rope at the game's pixel size)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var fwd := (b - a)
		var side := Vector3(-fwd.z, 0, fwd.x).normalized() * 0.035
		for v in [a - side, a + side, b + side, a - side, b + side, b - side]:
			im.surface_add_vertex(v)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func markers() -> Array:
	var out := []
	if not main.captain.visible:
		return out
	var cp: Vector3 = main.captain.global_position
	for i in ropes.size():
		var r: Dictionary = ropes[i]
		for end in [r["a"], r["b"]]:
			if (end as Vector3).distance_to(cp) < 3.0:
				out.append({"title": "Rope", "key": "rope_%d" % i, "pos": (end as Vector3) + Vector3(0, 1.2, 0), "icon": "rope", "r": 3.0,
					"items": [["TAKE ROPE", "rope_take:%d" % i, false]]})
				break
	return out


func self_items() -> Array:
	return [["RIG ROPE", "rope_rig", true]] if can_rig() else []


func press(id: String) -> String:
	var a := id.split(":")
	match a[0]:
		"rope_rig": return rig()
		"rope_take": return take(int(a[1]) if a.size() > 1 else -1)
	return ""


func save_state() -> Dictionary:
	var out := []
	for r in ropes:
		var pts := []
		for p in (r["pts"] as PackedVector3Array):
			pts.append([p.x, p.y, p.z])
		out.append(pts)
	return {"ropes": out}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	for r in ropes:
		(r["node"] as Node).queue_free()
	ropes.clear()
	for list in d.get("ropes", []):
		var pts := PackedVector3Array()
		for e in list:
			pts.append(Vector3(float(e[0]), float(e[1]), float(e[2])))
		if pts.size() < 2:
			continue
		var r := {"a": pts[0] - Vector3(0, 0.15, 0), "b": pts[pts.size() - 1] - Vector3(0, 0.15, 0), "pts": pts}
		r["node"] = _draw(pts)
		ropes.append(r)
