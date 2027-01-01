extends Node
## V3 phase 2 round 4: walk-in buildings. Each Halden building with a cutaway picture (pixel/town, "<id>_cut": roof
## off, front walls cut low, the room furnished) swaps to it when the captain steps through its door: the outside
## dissolves in an ordered dither while the room dithers in (shader globals wi_box / wi_t, see piece_body.gdshaderinc),
## the indoor lamps come on (glow lamps that ignore the time of day), the people who work there appear, and the
## camera comes in a little closer. Walls with doorway gaps and the furniture blocks are solids (valley_scatter).

const FADE := 0.28          # seconds for the swap
const ZOOM_IN := 0.82       # camera size while inside, of its outdoor goal

var main: Node3D
var cur := -1               # index into main.scatter.inside of the building whose room is shown
var fade := 0.0
var deep := 0.0               # 0..1 how deep in the cave's dark parts he is (round 8: the fill light fades, torch only)
var _goal0 := -1.0
var _goal_set := -1.0          # the camera goal this set last (a different one = he pinched)
var _pinch_k := 1.0


func setup(m: Node3D) -> void:
	main = m
	_set_globals()


func current() -> Dictionary:
	if cur < 0 or cur >= main.scatter.inside.size():
		return {}
	return main.scatter.inside[cur]


func is_inside(id_or_index: Variant) -> bool:
	var c := current()
	if c.is_empty() or fade < 0.5:
		return false
	if id_or_index is int:
		return id_or_index == cur
	return c["id"] == id_or_index


## round 7: the walk-in cave is dark (no sun, no sky): how far into it the swap is, 0 outside / in a room
func cave_fade() -> float:
	var c := current()
	return fade if not c.is_empty() and c.has("cave") else 0.0


## how far into a lit building room (the torch is held low indoors; not in the cave, where it is the only light)
func room_fade() -> float:
	var c := current()
	return fade if not c.is_empty() and not c.has("cave") else 0.0


## indoor lamps of the room being shown: [pos, Color, reach, flicker, indoor]
func lamps() -> Array:
	var c := current()
	if c.is_empty() or fade <= 0.01:
		return []
	var out := []
	var at: Vector3 = c["p"]
	if c.has("storeys"):                 # a city house (CityStreet): the lamps of his storey
		for l in main.city.lamps():
			out.append([at + Vector3(l[0], l[2], l[1]), Color(l[4], l[5], l[6]) * 1.15 * float(l[3]) * fade, 6.5, 0.0, true])
		return out
	if c.has("ship"):                    # her own light strips: cool in the hold, warm in the cabin
		var k := 1.0
		if main.play != null and main.play.wear != null and main.play.wear.has_method("lamp_k"):
			k = main.play.wear.lamp_k()          # a tired or tripped power plant shows here first
		for l in (c["spec"]["lamps"] if main.sk.decks == null else main.sk.decks.lamps()):
			out.append([Vector3(at.x + float(l[0]), at.y + float(l[2]), at.z - float(l[1])), Color(l[4], l[5], l[6]) * 0.9 * float(l[3]) * fade * k, 5.0 if main.sk.decks == null else 7.0, 0.0 if main.sk.decks == null else -1.0, true])      # (-1: hung where the roof was, no lamp to see)
		return out
	if c.has("cave"):
		# the cave's own glow (fungus, crystals): coloured, soft, from the layout's origin at the slot mouth
		var o: Vector3 = c["o"]
		for l in c["spec"].get("lamps", []):
			var pos := Vector3(o.x + float(l[0]), o.y + float(l[2]), o.z - float(l[1]))
			var col := Color(float(l[4]), float(l[5]), float(l[6])) if l.size() >= 7 else Color(1.0, 0.7, 0.4)
			out.append([pos, col * 1.1 * float(l[3]) * fade, 6.5, 0.0, true])
		return out
	for l in c["spec"].get("lamps", []):
		var pos := Vector3(at.x + float(l[0]), at.y + float(l[2]), at.z - float(l[1]))
		var flick := 0.3 if float(l[3]) < 0.85 else 0.0          # the stove flickers
		out.append([pos, Color(1.0, 0.70, 0.40) * 1.25 * float(l[3]) * fade, 7.0, flick, true])
	return out


func _process(delta: float) -> void:
	if main == null or main.captain == null:
		return
	var list: Array = main.scatter.inside
	var want := -1
	if (main.captain.visible or main.aboard_parked or main.rover_in_view()) and main._parked:
		var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
		for i in list.size():
			if _in(list[i], cp, -0.1):
				want = i
				break
		# stay inside while on the threshold (no flicker in the doorway)
		if want < 0 and cur >= 0 and cur < list.size() and _in(list[cur], cp, 0.5):
			want = cur
	if cur >= 0 and cur < list.size() and list[cur].has("ship") and want == cur and _cut_on != "" and _cut_on != main.ship_cut():
		_show_cut(list[cur])                    # her ramp has folded: the cutaway with it up (or down)
	var fs: float = ShipAloft.ROOF_S if main.aloft != null and main.aloft.phase in ["close", "open"] else FADE
	if want != cur:
		fade = maxf(fade - delta / fs, 0.0)
		if fade < 1.0:
			_outside_shown(true)
		if fade <= 0.0:
			main.pieces.drop_chunk("walkin")
			if main.sk.decks != null:
				main.sk.decks.show(false)
			if main.city != null:
				main.city.show(false)
			var was_cave := not current().is_empty() and current().has("cave")
			cur = want
			if cur >= 0:
				_show_cut(list[cur])
			if was_cave or (cur >= 0 and list[cur].has("cave")):
				main.hf.mark_dirty()
			_mist(cur >= 0 and list[cur].has("cave"))
			_set_globals()
	elif cur >= 0:
		fade = minf(fade + delta / fs, 1.0)
		if fade >= 1.0:
			_outside_shown(false)
	var dg := 0.0
	if cur >= 0 and list[cur].has("cave") and main.scatter.has_method("cave_in"):
		var c3: Vector3 = main.captain.global_position
		dg = 1.0 if main.scatter.cave_in("deep", c3.x, c3.z, 1.5) else 0.0
	deep = move_toward(deep, dg, delta / 1.5)
	_set_globals()
	# the camera comes in a little while inside (the outdoor zoom comes back on the way out)
	# Grigor 12-24 NOTE in the cave: "I should be able to zoom in and out when I'm in the cave same as when I'm
	# outside". The pull-in was set every frame, so a pinch was undone at once; a pinch inside now scales it.
	if main.rig and main._parked and fade > 0.0:
		var rg = main.rig
		if _goal0 < 0.0:
			_goal0 = rg._goal
			_pinch_k = 1.0
		elif _goal_set > 0.0 and absf(rg._goal - _goal_set) > 0.01:
			_pinch_k *= rg._goal / _goal_set
		var base := lerpf(_goal0, _goal0 * float(current().get("zoom", ZOOM_IN)), fade)
		var g := clampf(base * _pinch_k, rg.zoom_min, rg.zoom_max)
		_pinch_k = g / base
		rg._goal = g
		_goal_set = g
	elif _goal0 > 0.0:
		main.rig._goal = _goal0
		_goal0 = -1.0
		_goal_set = -1.0


var _cut_on := ""             # the cutaway piece on show


func _show_cut(b: Dictionary) -> void:
	_cut_on = main.ship_cut() if b.has("ship") else str(b["cut"])
	if b.has("storeys"):
		main.city.show(true)
		return
	if b.has("ship") and main.sk.decks != null:
		main.sk.decks.show(true)                # (one picture a storey, cross-faded; her doors and lift move)
		return
	var sh: bool = main.pieces.shadows
	# the cave casts its cut walls into the height buffer (the torch throws wall shadows); rooms do not
	main.pieces.shadows = b.has("cave")
	main.pieces.drop_chunk("walkin")
	main.pieces.begin_chunk("walkin")
	# (cave round 9: its cutaway is drawn standing 2 m up, so its sunken floors have heights: set down as much lower)
	main.pieces.add(_cut_on, b["p"] + Vector3(0, float(b["spec"].get("cut_dy", 0.0)) if b.has("spec") else 0.0, 0), 1.0)
	main.pieces.end_chunk()
	main.pieces.shadows = sh


## the cave's still air: slow pale mist lying low on the floor, drifting through the torch and the fungus light
var _mist_n: CPUParticles3D = null
func _mist(on: bool) -> void:
	if not on:
		if _mist_n:
			_mist_n.queue_free()
			_mist_n = null
		return
	var c := current()
	var r: Rect2 = c["rect"]
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.2, 1.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr
	m.albedo_texture = g
	m.render_priority = 2
	q.material = m
	p.mesh = q
	p.amount = 22
	p.lifetime = 16.0
	p.preprocess = 16.0
	# only over the cave floor (a box over the whole rect hung grey blobs over the solid rock)
	var pts := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2209
	var ctr := r.get_center()
	for i in 400:
		var x := rng.randf_range(r.position.x, r.end.x)
		var z := rng.randf_range(r.position.y, r.end.y)
		if main.scatter.cave_walkable(x, z) and main.scatter.in_cave(x, z):
			pts.append(Vector3(x - ctr.x, main.scatter.cave_floor_dy(x, z) + rng.randf_range(-0.1, 0.3), z - ctr.y))
		if pts.size() >= 60:
			break
	if pts.is_empty():
		return
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.emission_points = pts
	p.direction = Vector3(1, 0, -0.4)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.12
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.55, 0.62, 0.72, 0.0))
	ramp.add_point(0.3, Color(0.55, 0.62, 0.72, 0.09))
	ramp.add_point(0.7, Color(0.55, 0.62, 0.72, 0.07))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.55, 0.62, 0.72, 0.0))
	p.color_ramp = ramp
	var at: Vector3 = c["p"]
	p.position = Vector3(r.get_center().x, at.y + 0.6, r.get_center().y)
	main.add_child(p)
	_mist_n = p


## the cave: once its cutaway has fully dithered in, the ledge and the growth on the land over it are hidden (in the
## height buffer they would stand in the way of every lamp down here), and shown again as soon as the swap back starts
var _rover_off := false
func _outside_shown(on: bool) -> void:
	var c := current()
	if c.is_empty() or not c.has("cave") or not main.pieces.chunks.has(c.get("out", "cave_out")):
		return
	var n: Node3D = main.pieces.chunks[c.get("out", "cave_out")]
	if n.visible != on:
		n.visible = on
		var rv = main.get("rover")          # parked over the cave: the land she stands on is out of sight
		if rv != null and not on and rv.visible and (c["rect"] as Rect2).grow(3.0).has_point(Vector2(rv.global_position.x, rv.global_position.z)):
			rv.visible = false
			_rover_off = true
		elif rv != null and on and _rover_off:
			rv.visible = true
			_rover_off = false
		main.hf.mark_dirty()


## is the point inside this building's room (grown by g metres)? Round rooms (the dome) test their radius.
func _in(b: Dictionary, cp: Vector2, g: float) -> bool:
	if b.has("ship"):
		return main.ship_room_on(cp)
	if b.has("storeys"):
		return main.city.level != ""
	if b.has("cave"):
		return b["id"] == main.scatter.cave.get("id", "") and main.scatter.in_cave(cp.x, cp.y, g)
	if b.has("round"):
		var at: Vector3 = b["p"]
		return cp.distance_to(Vector2(at.x, at.z)) < float(b["round"]) - 0.3 + g
	return (b["rect"] as Rect2).grow(g).has_point(cp)


func _set_globals() -> void:
	var c := current()
	var box := Vector4(1e6, 1e6, -1e6, -1e6)
	if not c.is_empty():
		var r: Rect2 = c["rect"]
		box = Vector4(r.position.x - 0.5, r.position.y - 0.5, r.end.x + 0.5, r.end.y + 0.5)
	RenderingServer.global_shader_parameter_set("wi_box", box)
	RenderingServer.global_shader_parameter_set("wi_t", Vector4(fade if not c.is_empty() else 0.0, cave_fade(), deep, fade * (1.0 + main.city.deep) if c.has("storeys") else 0.0))     # (w: 1 in a house with a cellar, 2 down in it)
