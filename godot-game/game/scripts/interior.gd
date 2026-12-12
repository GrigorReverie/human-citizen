extends Node3D
class_name Interior
## The Brask's inside, greybox: the interior thread's whole-ship cutaway picture (ships/brask/interior/
## ship_cut_up.png, PC render from the parked camera) projected onto the decks, plus the walkable deck
## areas, the seats, a greybox stern ramp and greybox stairs from the hold to the upper deck.
## Everything here is in SHIP-LOCAL glb coordinates (x = nose, y = up from the gear-down ground,
## z = -Blender y, so +z is the near side). People aboard keep ship-local positions (Vector2 x, z).
## When the interior thread delivers a new render from the same camera, swap the png + json and adjust
## the AREAS table; nothing else changes.

const CUT := preload("res://shaders/cutaway.gdshader")
const CUT_FADE := preload("res://shaders/cutaway_fade.gdshader")
const FLAT := preload("res://shaders/flat.gdshader")
const PICTURE := preload("res://ships/brask/interior/ship_cut_up.png")

const LIFT := 2.4               # glb y of Blender z = 0
const F1 := 4.8                 # main deck (hold floor) in glb y
const F2 := 7.8                 # upper deck
const HINGE := Vector3(-22.0, 4.45, 0.0)
const RAMP_L := 5.4
const TOE_L := 1.5
const RAMP_W := 8.4
const FOOT_X := -28.7           # where the ramp meets the ground (kneeling)
const CELL := 0.35

## walkable areas: name, x0, x1, Blender y0, y1, height at x0, height at x1
const AREAS := [
	["ramp", -28.8, -27.23, -3.9, 3.9, 2.75, 3.30],
	["ramp", -27.23, -22.0, -3.9, 3.9, 3.30, 4.80],
	["hold", -22.0, -12.75, -2.3, 5.1, F1, F1],
	["hold", -22.0, -15.9, -5.1, -2.3, F1, F1],
	["stairs", -15.9, -12.3, -3.4, -2.45, F1, F2],
	["corridor", -12.3, 18.9, -3.35, -2.5, F2, F2],
	["galley", -3.8, -2.8, -2.5, -2.0, F2, F2],
	["galley", -11.6, -2.4, -2.0, 6.0, F2, F2],
	["cabin", -0.5, 0.4, -2.5, -2.0, F2, F2],
	["cabin", -1.5, 0.35, -2.0, 4.5, F2, F2],
	["med", 1.15, 2.1, -2.5, -2.0, F2, F2],
	["med", 1.15, 3.7, -2.0, 6.0, F2, F2],
	["crew", 6.0, 7.0, -2.5, -2.0, F2, F2],
	["crew", 4.5, 11.9, -2.0, 3.6, F2, F2],
	["lift", 13.4, 14.6, -2.5, -2.0, F2, F2],
	["lift", 12.55, 18.6, -2.0, 2.4, F2, F2],
	["deck", 18.6, 19.4, -0.6, 0.6, F2, F2],
	["deck", 19.4, 25.9, -2.3, 2.3, F2, F2],
]
## furniture people may not walk through: Blender x0, x1, y0, y1
const BLOCKS := [
	[-8.6, -5.6, 0.7, 2.6],        # mess table
	[-11.6, -9.9, 4.9, 6.0],       # galley counter
	[21.9, 22.9, -0.45, 0.45],     # command chair
	[24.6, 25.9, -1.5, -0.5],      # pilot seats
	[24.6, 25.9, 0.5, 1.5],
	[20.6, 22.2, 1.5, 2.3],        # systems desk
	[15.2, 17.8, -1.3, 1.3],       # lift shaft
]
const ROOM_NAMES := {"ramp": "on the ramp", "hold": "in the cargo hold", "stairs": "on the hold stairs",
	"corridor": "in the upper corridor", "galley": "in the galley", "cabin": "in the captain's cabin",
	"med": "in the med bay", "crew": "in the crew quarters", "lift": "in the lift and suit room",
	"deck": "on the flight deck"}
## named spots: Blender x, y
const SPOTS := {
	"chair": Vector2(22.4, 0.0), "chair_side": Vector2(21.4, -0.9),
	"pilot": Vector2(24.3, 1.0), "copilot": Vector2(24.3, -1.0), "systems": Vector2(21.4, 1.2),
	"deck_aft": Vector2(20.2, -1.4), "deck_aft2": Vector2(20.2, 0.9),
	"hold_ramp": Vector2(-19.5, -1.6), "hold_fwd": Vector2(-14.2, 2.6), "hold_far": Vector2(-17.5, 4.2),
	"hold_mid": Vector2(-17.0, 0.6), "hold_line": Vector2(-13.6, 0.0),
	"galley_a": Vector2(-9.2, 4.2), "galley_b": Vector2(-4.9, 1.0), "galley_c": Vector2(-7.0, 3.6),
	"galley_d": Vector2(-9.4, 0.0), "med": Vector2(2.6, 3.0), "med_door": Vector2(1.6, -1.2),
	"suit": Vector2(13.6, 1.2), "crew": Vector2(8.0, 0.6), "corr_mid": Vector2(4.0, -2.9),
}

var main: Node3D
var ship: Brask
var areas := []                  # {name, rect: Rect2 (x, z), h0, h1}
var blocks: Array[Rect2] = []
var astar: AStar2D
var gw := 0
var gh := 0
var grid_origin := Vector2(-29.4, -7.0)
var cut: MeshInstance3D
var _mat_cut: ShaderMaterial
var _mat_fade: ShaderMaterial
var stairs: Node3D
var ramp_pivot: Node3D
var toe_pivot: Node3D
var hold_box: Node3D
var dark: MeshInstance3D
var _dark_mat: ShaderMaterial
var _dbg: Node3D


func _ready() -> void:
	for a in AREAS:
		areas.append({"name": a[0], "rect": Rect2(a[1], -a[4], a[2] - a[1], a[4] - a[3]), "h0": a[5], "h1": a[6]})
	for b in BLOCKS:
		blocks.append(Rect2(b[0], -b[3], b[1] - b[0], b[3] - b[2]))
	_build_grid()
	_build_cut()
	_build_stairs()
	_build_ramp()
	_build_dark()


static func spot(key: String) -> Vector2:
	var s: Vector2 = SPOTS[key]
	return Vector2(s.x, -s.y)


# ------------------------------------------------------------------ walk areas
func area_at(p: Vector2) -> Dictionary:
	for a in areas:
		if a["rect"].has_point(p):
			return a
	return {}


func walkable(p: Vector2) -> bool:
	if area_at(p).is_empty():
		return false
	for b in blocks:
		if b.has_point(p):
			return false
	return true


func height_at(p: Vector2) -> float:
	var a := area_at(p)
	if a.is_empty():
		return F1
	var r: Rect2 = a["rect"]
	return lerpf(a["h0"], a["h1"], clampf((p.x - r.position.x) / r.size.x, 0.0, 1.0))


func room_at(p: Vector2) -> String:
	var a := area_at(p)
	return a.get("name", "")


func to_world(p: Vector2) -> Vector3:
	return ship.global_transform * Vector3(p.x, height_at(p), p.y)


func ship_local(w: Vector3) -> Vector2:
	var l := ship.global_transform.affine_inverse() * w
	return Vector2(l.x, l.z)


## one step of walking with sliding along walls; returns the new position
func slide(p: Vector2, d: Vector2) -> Vector2:
	if walkable(p + d):
		return p + d
	if walkable(p + Vector2(d.x, 0)):
		return p + Vector2(d.x, 0)
	if walkable(p + Vector2(0, d.y)):
		return p + Vector2(0, d.y)
	return p


func _build_grid() -> void:
	# one point per free cell; neighbours are joined only when the step between them is walkable all
	# the way and stays on one level (so nobody hops sideways onto the stairs or the ramp)
	astar = AStar2D.new()
	gw = int(ceil((26.4 - grid_origin.x) / CELL))
	gh = int(ceil(14.0 / CELL))
	for y in gh:
		for x in gw:
			var p := grid_origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			if walkable(p):
				astar.add_point(y * gw + x, p)
	for y in gh:
		for x in gw:
			var id := y * gw + x
			if not astar.has_point(id):
				continue
			for o in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var nx: int = x + o.x
				var ny: int = y + o.y
				if nx < 0 or nx >= gw or ny >= gh:
					continue
				var nid := ny * gw + nx
				if astar.has_point(nid) and _step_ok(astar.get_point_position(id), astar.get_point_position(nid)):
					astar.connect_points(id, nid)


func _step_ok(a: Vector2, b: Vector2) -> bool:
	for i in range(1, 6):
		var q := a.lerp(b, i / 6.0)
		if not walkable(q):
			return false
	if absf(height_at(a) - height_at(b)) > 0.45:
		return false
	# a diagonal may not cut a corner
	if a.x != b.x and a.y != b.y:
		return walkable(Vector2(a.x, b.y)) and walkable(Vector2(b.x, a.y))
	return true


## deck path between two ship-local points (empty if there is none)
func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	if astar.get_point_count() == 0:
		return PackedVector2Array()
	var ia := astar.get_closest_point(a)
	var ib := astar.get_closest_point(b)
	var pts := astar.get_point_path(ia, ib)
	if pts.is_empty():
		return pts
	var out := PackedVector2Array()
	for i in pts.size():
		if i == 0 or i == pts.size() - 1:
			out.append(pts[i])
		else:
			var d0 := (pts[i] - pts[i - 1]).normalized()
			var d1 := (pts[i + 1] - pts[i]).normalized()
			if d0.dot(d1) < 0.999:
				out.append(pts[i])
	if walkable(b) and _step_ok(out[out.size() - 1], b) and out[out.size() - 1].distance_to(b) < CELL * 1.5:
		out.append(b)
	return out


# ------------------------------------------------------------------ the picture on the decks
func _build_cut() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ships/brask/interior/ship_cut_up.json"))
	var w := float(info["w"])
	var h := float(info["h"])
	var crop: Array = info.get("crop", [0, 0, w, h])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_aft := 2.64
	var y_deck := F1 - 0.02
	var z0 := -70.0
	var z1 := 50.0
	_quad(st, Vector3(-95, y_aft, z0), Vector3(FOOT_X, y_aft, z0), Vector3(FOOT_X, y_aft, z1), Vector3(-95, y_aft, z1))
	_quad(st, Vector3(FOOT_X, y_aft, z0), Vector3(-22, y_deck, z0), Vector3(-22, y_deck, z1), Vector3(FOOT_X, y_aft, z1))
	_quad(st, Vector3(-22, y_deck, z0), Vector3(75, y_deck, z0), Vector3(75, y_deck, z1), Vector3(-22, y_deck, z1))
	cut = MeshInstance3D.new()
	cut.mesh = st.commit()
	cut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cut.extra_cull_margin = 200.0
	for sh in [CUT, CUT_FADE]:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("tex", PICTURE)
		var t: Array = info["target"]
		# Blender (x, y, z) in the kneeling pose -> glb coords: y up, +2.6 because the glb stands on its full gear
		m.set_shader_parameter("target", Vector3(t[0], t[2] + 2.6, -t[1]))
		m.set_shader_parameter("size_m", Vector2(float(info["ortho"]), float(info["ortho"]) * h / w))
		m.set_shader_parameter("crop", Vector4(crop[0] / w, crop[1] / h, (crop[2] - crop[0]) / w, (crop[3] - crop[1]) / h))
		if sh == CUT:
			_mat_cut = m
		else:
			m.render_priority = 60
			_mat_fade = m
	cut.material_override = _mat_cut
	cut.visible = false
	add_child(cut)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


func _build_stairs() -> void:
	stairs = Node3D.new()
	add_child(stairs)
	var mat: Material = main.toon(Color("9a9c98"), 0.0, 0.0)
	var edge: Material = main.toon(Color("d6b24a"), 0.0, 0.0)
	var n := 14
	var x0 := -15.9
	var x1 := -12.4
	for i in n:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var top := F1 + (F2 - F1) * float(i + 1) / n
		bm.size = Vector3((x1 - x0) / n, 0.06, 0.95)
		mi.mesh = bm
		mi.material_override = mat if i % 2 == 0 else edge
		mi.position = Vector3(x0 + (x1 - x0) * (i + 0.5) / n, top - 0.06, 2.925)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stairs.add_child(mi)
	stairs.visible = false


func _build_ramp() -> void:
	var plate: Material = main.toon(Color("8b8e8c"), 0.0, 0.02)
	var rail: Material = main.toon(Color("c9772e"), 0.0, 0.0)
	ramp_pivot = Node3D.new()
	ramp_pivot.position = HINGE
	add_child(ramp_pivot)
	_slab(ramp_pivot, Vector3(-RAMP_L * 0.5, 0, 0), Vector3(RAMP_L, 0.35, RAMP_W), plate)
	for s in [-1, 1]:
		_slab(ramp_pivot, Vector3(-RAMP_L * 0.5, 0.25, s * 4.05), Vector3(RAMP_L, 0.22, 0.12), rail)
	toe_pivot = Node3D.new()
	toe_pivot.position = Vector3(-RAMP_L, 0, 0)
	ramp_pivot.add_child(toe_pivot)
	_slab(toe_pivot, Vector3(-TOE_L * 0.5, 0, 0), Vector3(TOE_L, 0.28, RAMP_W), plate)
	# what you see through the open stern from outside: a dim hold (the glb has no inside)
	hold_box = Node3D.new()
	add_child(hold_box)
	var wall: Material = _flat(Color(0.12, 0.105, 0.09))
	var floor_m: Material = _flat(Color(0.33, 0.31, 0.28))
	_slab(hold_box, Vector3(-17.4, F1 - 0.03, 0), Vector3(9.0, 0.04, 8.6), floor_m)
	_slab(hold_box, Vector3(-17.4, 9.6, 0), Vector3(9.0, 0.04, 8.6), wall)
	_slab(hold_box, Vector3(-12.9, 7.2, 0), Vector3(0.04, 4.9, 8.6), wall)
	for s in [-1, 1]:
		_slab(hold_box, Vector3(-17.4, 7.2, s * 4.28), Vector3(9.0, 4.9, 0.04), wall)
	hold_box.visible = false
	ramp_pivot.visible = false


func _slab(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _flat(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLAT
	m.set_shader_parameter("color", c)
	return m


func _build_dark() -> void:
	dark = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	dark.mesh = pm
	_dark_mat = _flat(Color(0.02, 0.02, 0.025))
	dark.material_override = _dark_mat
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dark.extra_cull_margin = 2000.0
	dark.visible = false
	add_child(dark)


# ------------------------------------------------------------------ per frame (called by the flight model)
## ramp 0 shut .. 1 down, kneel 0..1, inside 0..1 (cutaway fade), darkness 0..1, world y of the ground below
func update(ramp: float, kneel: float, inside: float, darkness: float, ground_y: float) -> void:
	# ramp leaf: shut = 43.4 degrees up and aft, open = down to the ground (angle from the hinge height)
	var hinge_h: float = ship.global_position.y + HINGE.y - ground_y
	var open_deg := minf(30.0, rad_to_deg(asin(clampf((hinge_h - 0.3) / (RAMP_L + TOE_L * 0.6), 0.0, 1.0))))
	var e := ramp * ramp * (3.0 - 2.0 * ramp)
	var a := deg_to_rad(43.4 - (43.4 + open_deg) * e)
	ramp_pivot.rotation.z = -a
	var end_h := hinge_h + sin(a) * RAMP_L
	var a2 := -asin(clampf((end_h - 0.14) / TOE_L, 0.0, 0.9))
	toe_pivot.rotation.z = lerpf(0.0, a - a2, e)
	var outside := inside < 0.999
	ship.set_ramp_clip(ramp > 0.02)
	ramp_pivot.visible = ramp > 0.02 and outside and not ship.has_moving()     # greybox plate until the glb had a real ramp
	hold_box.visible = ramp > 0.02 and outside
	# cutaway
	cut.visible = inside > 0.0
	if inside >= 0.999:
		cut.material_override = _mat_cut
	else:
		cut.material_override = _mat_fade
		_mat_fade.set_shader_parameter("fade", inside)
	stairs.visible = inside >= 0.999
	var o := ship.global_position
	RenderingServer.global_shader_parameter_set("indoor_min", Vector4(o.x - 22.3, o.y + F1 - 0.2, o.z - 7.5, 1.0 if inside >= 0.999 else 0.0))
	RenderingServer.global_shader_parameter_set("indoor_max", Vector4(o.x + 28.0, o.y + 12.0, o.z + 7.5, 0.0))
	ship.set_exterior(outside)
	# outside goes dark (only while flying): a sheet under the hull
	dark.visible = darkness > 0.0
	if dark.visible:
		_dark_mat.set_shader_parameter("fade", darkness)
		dark.global_position = Vector3(ship.global_position.x, maxf(ground_y + 0.3, ship.global_position.y - 6.0), ship.global_position.z)
		dark.global_rotation = Vector3.ZERO
	if _dbg:
		_dbg.visible = inside >= 0.999


## test aid (link option dbg=walk): outlines of the walk areas and blocks on the decks
func show_debug() -> void:
	_dbg = Node3D.new()
	add_child(_dbg)
	for a in areas:
		var r: Rect2 = a["rect"]
		var mi := _slab(_dbg, Vector3(r.get_center().x, (a["h0"] + a["h1"]) * 0.5 + 0.02, r.get_center().y), Vector3(r.size.x - 0.06, 0.02, r.size.y - 0.06), _flat(Color(0.2, 0.8, 0.5)))
		mi.rotation.z = atan2(a["h1"] - a["h0"], r.size.x)
	for b in blocks:
		_slab(_dbg, Vector3(b.get_center().x, F2 + 0.05, b.get_center().y), Vector3(b.size.x, 0.03, b.size.y), _flat(Color(0.9, 0.25, 0.2)))
