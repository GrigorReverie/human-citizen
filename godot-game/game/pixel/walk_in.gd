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
var _goal0 := -1.0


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


## indoor lamps of the room being shown: [pos, Color, reach, flicker, indoor]
func lamps() -> Array:
	var c := current()
	if c.is_empty() or fade <= 0.01:
		return []
	var out := []
	var at: Vector3 = c["p"]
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
	if main.captain.visible and main._parked:
		var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
		for i in list.size():
			if _in(list[i], cp, -0.1):
				want = i
				break
		# stay inside while on the threshold (no flicker in the doorway)
		if want < 0 and cur >= 0 and cur < list.size() and _in(list[cur], cp, 0.5):
			want = cur
	if want != cur:
		fade = maxf(fade - delta / FADE, 0.0)
		if fade <= 0.0:
			main.pieces.drop_chunk("walkin")
			cur = want
			if cur >= 0:
				var b: Dictionary = list[cur]
				var sh: bool = main.pieces.shadows
				main.pieces.shadows = false
				main.pieces.begin_chunk("walkin")
				main.pieces.add(b["cut"], b["p"], 1.0)
				main.pieces.end_chunk()
				main.pieces.shadows = sh
			_set_globals()
	elif cur >= 0:
		fade = minf(fade + delta / FADE, 1.0)
	_set_globals()
	# the camera comes in a little while inside (the outdoor zoom comes back on the way out)
	if main.rig and main._parked and fade > 0.0:
		if _goal0 < 0.0:
			_goal0 = main.rig._goal
		main.rig._goal = lerpf(_goal0, _goal0 * ZOOM_IN, fade)
	elif _goal0 > 0.0:
		main.rig._goal = _goal0
		_goal0 = -1.0


## is the point inside this building's room (grown by g metres)? Round rooms (the dome) test their radius.
func _in(b: Dictionary, cp: Vector2, g: float) -> bool:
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
	RenderingServer.global_shader_parameter_set("wi_t", Vector4(fade if not c.is_empty() else 0.0, 0, 0, 0))
