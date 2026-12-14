extends Node3D
class_name Interior
## The Brask's inside: the finished layout v3 decks (interior thread, rounds A-C, 2026-12-13): two painted deck
## pictures (main deck + upper deck, PC renders from the room camera at the interior heading) projected onto the
## deck floors, the captain's-path doors animating on top, plus the walkable rooms, walls with real doorways,
## the hold stairs up to the port catwalk, and the stern ramp.
## Everything here is in SHIP-LOCAL glb coordinates (x = nose, y = up from the gear-down ground,
## z = -Blender y, so +z is the near side). People aboard keep ship-local positions (Vector2 x, z).
## Rooms, furniture and doors come from blender/brask-rooms/v3 data.py (Blender x, y): see AREAS, BLOCKS, DOORS.
## Deck peel: on the main deck only the main deck picture shows; on the upper deck the upper picture lies over it.

const CUT := preload("res://shaders/cutaway.gdshader")
const CUT_FADE := preload("res://shaders/cutaway_fade.gdshader")
const FLAT := preload("res://shaders/flat.gdshader")
const DIR := "res://ships/brask/interior_v3/"

const LIFT := 2.4               # glb y of Blender z = 0
const F1 := 4.8                 # main deck (hold floor) in glb y
const F2 := 7.8                 # upper deck
const HINGE := Vector3(-22.0, 4.45, 0.0)
const RAMP_L := 5.4
const TOE_L := 1.5
const RAMP_W := 8.4
const FOOT_X := -28.7           # where the ramp meets the ground (kneeling)
const CELL := 0.35
const STEP_H := 0.45            # the most a step may climb (stairs and ramp are made of small steps)

## walkable areas: name, x0, x1, Blender y0, y1, height at x0, height at x1, kind (r room / c corridor: corridors
## join each other anywhere; everything else only through a doorway in DOORS)
const AREAS := [
	["ramp", -28.8, -27.23, -3.9, 3.9, 2.75, 3.30, "c"],
	["ramp", -27.23, -22.0, -3.9, 3.9, 3.30, 4.80, "c"],
	# hold stairs against the port hull (Grigor 2026-12-14: off the cargo floor): foot x -16.9 on the main deck,
	# rising forward to the landing grate at x -14.5; the catwalk is open above them (x -18.2 .. -14.5)
	["stairs", -16.9, -14.5, -5.55, -4.75, F1, F2, "c"],
	["hold", -22.0, -13.2, -4.4, 6.4, F1, F1, "c"],
	["hold", -18.2, -16.9, -5.55, -4.4, F1, F1, "c"],       # the stair foot, under the open stairwell
	["catwalk", -23.4, -18.2, -6.6, -4.4, F2, F2, "c"],
	["catwalk", -14.5, -13.2, -6.6, -4.4, F2, F2, "c"],     # the landing grate at the stair top
	["gallery", -13.2, -12.0, -6.6, 6.6, F2, F2, "c"],
	["corridor", -12.0, 14.0, -3.5, -2.3, F2, F2, "c"],
	["trunk", 5.0, 6.4, -6.4, -3.5, F2, F2, "c"],
	["alcove", 10.4, 14.0, -5.9, -3.5, F2, F2, "c"],
	["galley", -12.0, -2.0, -2.3, 6.4, F2, F2, "r"],
	["med", -2.0, 1.2, -2.3, 6.4, F2, F2, "r"],
	["crew", 1.2, 9.0, -2.3, 6.3, F2, F2, "r"],
	["cap", 9.0, 14.0, -2.3, 5.9, F2, F2, "r"],
	["survey", -12.0, 1.2, -8.1, -3.5, F2, F2, "r"],
	["wash", 1.2, 5.0, -6.6, -3.5, F2, F2, "r"],
	["arms", 6.4, 10.4, -6.3, -3.5, F2, F2, "r"],
	["lobby", 14.0, 19.0, -5.6, 5.6, F2, F2, "r"],
	["deck", 19.0, 26.0, -3.8, 3.8, F2, F2, "r"],
]
## doorways people walk through (Blender x, y): axis "x" = in a wall across the ship at x, "y" = in a wall along
## the ship at y; width. The crawl and escape hatches of v3 stay shut (not walkable).
const DOORS := [
	[-12.0, -2.9, "x", 1.1], [-3.3, -2.3, "y", 1.1], [-0.4, -2.3, "y", 1.1], [1.2, -2.9, "x", 1.1], [2.4, -2.3, "y", 1.1],
	[7.6, -2.3, "y", 1.1], [9.0, -2.9, "x", 1.1], [10.2, -2.3, "y", 1.1], [14.0, 0.95, "x", 1.0], [14.0, -2.9, "x", 1.1],
	[19.0, 0.0, "x", 1.1], [-9.0, -3.5, "y", 1.4], [-1.5, -3.5, "y", 1.4], [3.2, -3.5, "y", 0.9], [8.4, -3.5, "y", 0.9],
]
## furniture people may not walk through: Blender x0, x1, y0, y1 (v3 data.py FURN)
const BLOCKS := [
	[-11.6, -8.4, 5.5, 6.4], [-7.3, -4.7, 5.4, 6.4], [-8.3, -5.7, 1.4, 2.4], [-12.0, -11.4, 0.2, 3.2],
	[-1.5, 0.7, 5.3, 6.3], [0.7, 1.15, 1.6, 3.2], [-1.95, -1.55, 1.7, 3.9],
	[25.0, 25.8, 0.4, 1.3], [25.0, 25.8, -1.3, -0.4], [21.9, 22.9, -0.55, 0.55], [20.0, 21.6, 2.2, 3.3], [19.2, 19.7, -3.7, -1.6],
	[1.5, 3.5, 5.3, 6.2], [4.1, 6.1, 5.3, 6.2], [6.7, 8.7, 5.3, 6.1], [4.0, 6.2, -0.7, 0.3], [8.4, 8.9, -2.1, 0.2],
	[9.6, 11.4, -1.7, -0.8], [11.4, 13.2, -0.1, 1.2], [9.3, 11.4, 4.3, 5.8], [12.5, 13.9, 3.8, 5.8],
	[15.4, 17.6, -1.1, 1.1], [14.2, 14.7, 2.2, 5.0], [15.6, 17.6, 3.8, 4.4],
	[-11.6, -9.6, -8.0, -7.0], [-8.6, -4.6, -8.1, -7.3], [-4.0, -1.4, -8.0, -7.1], [-7.2, -5.6, -5.6, -4.4],
	[1.5, 3.1, -6.4, -5.4], [3.3, 4.9, -6.4, -5.4], [6.7, 9.1, -6.0, -5.3], [9.5, 10.2, -6.0, -4.3], [10.7, 13.8, -5.6, -5.0],
	[5.3, 6.1, -4.7, -3.9],
]
const ROOM_NAMES := {"ramp": "on the ramp", "hold": "in the cargo hold", "stairs": "on the hold stairs",
	"catwalk": "on the hold catwalk", "gallery": "in the forward gallery", "corridor": "in the upper corridor",
	"trunk": "at the ladder trunk", "alcove": "at the lockers", "galley": "in the galley", "med": "in the med bay",
	"crew": "in the crew quarters", "cap": "in the captain's quarters", "survey": "in the survey bay",
	"wash": "in the washroom", "arms": "in the armoury", "lobby": "in the lift lobby", "deck": "on the flight deck"}
## named spots: Blender x, y
const SPOTS := {
	"chair": Vector2(22.4, 0.0), "chair_side": Vector2(21.3, -1.0),
	"pilot": Vector2(24.6, 0.85), "copilot": Vector2(24.6, -0.85), "systems": Vector2(20.8, 1.7),
	"deck_aft": Vector2(20.0, -1.2), "deck_aft2": Vector2(20.0, 0.9),
	"hold_ramp": Vector2(-19.5, -1.6), "hold_fwd": Vector2(-14.6, 2.6), "hold_far": Vector2(-17.5, 4.2),
	"hold_mid": Vector2(-17.0, 0.6), "hold_line": Vector2(-14.6, 0.0),
	"galley_a": Vector2(-9.2, 4.2), "galley_b": Vector2(-4.9, 0.5), "galley_c": Vector2(-7.0, 3.6),
	"galley_d": Vector2(-9.4, 0.0), "med": Vector2(-0.4, 2.6), "med_door": Vector2(-0.4, -1.6),
	"suit": Vector2(16.5, 3.0), "crew": Vector2(5.0, 1.5), "corr_mid": Vector2(4.0, -2.9),
}

var main: Node3D
var ship: Brask
var areas := []                  # {name, rect: Rect2 (x, z), h0, h1, kind}
var blocks: Array[Rect2] = []
var doors := []                  # {axis, at (x or z), lo, hi} in ship-local x, z
var astar: AStar2D
var gw := 0
var gh := 0
var grid_origin := Vector2(-29.4, -7.0)
var deck_meshes := {}            # "main" / "up" -> MeshInstance3D
var _mats := {}                  # deck -> [settled, fading]
var door_fx := []                # {mesh, mat, centre (x, z), deck, n, open}
var deck_shown := "main"         # which deck is peeled to (the captain's)
var ramp_pivot: Node3D
var toe_pivot: Node3D
var hold_box: Node3D
var dark: MeshInstance3D
var _dark_mat: ShaderMaterial
var _dbg: Node3D
var lines := {}                  # deck -> MeshInstance3D (every wall base + doorway bar on that deck, depth-tested)
var lines_through := {}          # area name -> MeshInstance3D (that room's outline, drawn through walls)
var _info := {}


func _ready() -> void:
	for a in AREAS:
		areas.append({"name": a[0], "rect": Rect2(a[1], -a[4], a[2] - a[1], a[4] - a[3]), "h0": a[5], "h1": a[6], "kind": a[7]})
	for b in BLOCKS:
		blocks.append(Rect2(b[0], -b[3], b[1] - b[0], b[3] - b[2]))
	for d in DOORS:
		var half: float = d[3] * 0.5 - 0.12
		if d[2] == "x":
			doors.append({"axis": "x", "at": d[0], "lo": -d[1] - half, "hi": -d[1] + half})
		else:
			doors.append({"axis": "z", "at": -d[1], "lo": d[0] - half, "hi": d[0] + half})
	_build_grid()
	_build_cut()
	_build_ramp()
	_build_dark()
	_build_lines()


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
	var a := area_at(p)
	if a.is_empty():
		return false
	if a["name"] == "stairs":
		return true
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


## main or up: which deck a point aboard is on (half way up the stairs counts as up)
func deck_of(p: Vector2) -> String:
	return "up" if height_at(p) > (F1 + F2) * 0.5 else "main"


## can someone step from a to b (short step)? same area, two corridors, or through a doorway; never up a wall
func can_step(a: Vector2, b: Vector2) -> bool:
	if not walkable(b):
		return false
	if absf(height_at(a) - height_at(b)) > STEP_H:
		return false
	var ra := area_at(a)
	var rb := area_at(b)
	if ra.is_empty() or ra == rb:
		return true
	if ra["kind"] == "c" and rb["kind"] == "c":
		return true
	return _through_door(a, b)


func _through_door(a: Vector2, b: Vector2) -> bool:
	for d in doors:
		if d["axis"] == "x":
			if (a.x - d["at"]) * (b.x - d["at"]) <= 0.0:
				var t: float = 0.5 if is_equal_approx(a.x, b.x) else (float(d["at"]) - a.x) / (b.x - a.x)
				var z := lerpf(a.y, b.y, t)
				if z >= d["lo"] and z <= d["hi"]:
					return true
		else:
			if (a.y - d["at"]) * (b.y - d["at"]) <= 0.0:
				var t2: float = 0.5 if is_equal_approx(a.y, b.y) else (float(d["at"]) - a.y) / (b.y - a.y)
				var x := lerpf(a.x, b.x, t2)
				if x >= d["lo"] and x <= d["hi"]:
					return true
	return false


func to_world(p: Vector2) -> Vector3:
	return ship.global_transform * Vector3(p.x, height_at(p), p.y)


func ship_local(w: Vector3) -> Vector2:
	var l := ship.global_transform.affine_inverse() * w
	return Vector2(l.x, l.z)


## one step of walking with sliding along walls; returns the new position
func slide(p: Vector2, d: Vector2) -> Vector2:
	if can_step(p, p + d):
		return p + d
	if can_step(p, p + Vector2(d.x, 0)):
		return p + Vector2(d.x, 0)
	if can_step(p, p + Vector2(0, d.y)):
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
	var prev := a
	for i in range(1, 7):
		var q := a.lerp(b, i / 6.0)
		if not can_step(prev, q):
			return false
		prev = q
	# a diagonal may not cut a corner
	if a.x != b.x and a.y != b.y:
		var c1 := Vector2(a.x, b.y)
		var c2 := Vector2(b.x, a.y)
		return can_step(a, c1) and can_step(c1, b) and can_step(a, c2) and can_step(c2, b)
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


# ------------------------------------------------------------------ the deck pictures and the doors
## ship-local glb point -> pixel of a deck picture: o + ppm * (right . p, -up . p), p from the deck's origin
func _deck_mat(sh: Shader, tex: Texture2D, dk: Dictionary, floor_y: float, crop: Vector4) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex)
	var R: Array = dk["R"]
	# Blender (x, y, z) -> glb (x, z, -y)
	var right := Vector3(R[0][0], R[0][2], -R[0][1])
	var up := Vector3(R[1][0], R[1][2], -R[1][1])
	var w := float(dk["w"])
	var h := float(dk["h"])
	var ppm := float(dk["ppm"])
	var o: Array = dk["o"]
	# the picture's centre, as a ship-local point on this deck's floor plane
	var cu := (w * 0.5 - float(o[0])) / ppm
	var cv := (float(o[1]) - h * 0.5) / ppm
	var n := right.cross(up)
	var target := Vector3(0, floor_y, 0) + right * cu + up * cv
	# slide the centre along the view line back onto the floor (the projection does not care, depth does)
	if absf(n.y) > 1e-4:
		target -= n * ((target.y - floor_y) / n.y)
	m.set_shader_parameter("target", target)
	m.set_shader_parameter("cam_right", right)
	m.set_shader_parameter("cam_up", up)
	m.set_shader_parameter("size_m", Vector2(w / ppm, h / ppm))
	m.set_shader_parameter("crop", crop)
	return m


func _build_cut() -> void:
	_info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "cut.json"))
	var decks := {}
	for dk in _info["decks"]:
		decks[dk["id"]] = dk
	for id in ["main", "up"]:
		var dk: Dictionary = decks[id]
		var tex: Texture2D = load(DIR + dk["file"])
		var fy: float = (F1 if id == "main" else F2) - 0.02
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var z0 := -40.0
		var z1 := 40.0
		if id == "main":
			# aft of the hinge the main deck picture lies on the slope down to the ramp foot
			var y_aft := 2.64
			_quad(st, Vector3(-95, y_aft, z0), Vector3(FOOT_X, y_aft, z0), Vector3(FOOT_X, y_aft, z1), Vector3(-95, y_aft, z1))
			_quad(st, Vector3(FOOT_X, y_aft, z0), Vector3(-22, fy, z0), Vector3(-22, fy, z1), Vector3(FOOT_X, y_aft, z1))
			_quad(st, Vector3(-22, fy, z0), Vector3(75, fy, z0), Vector3(75, fy, z1), Vector3(-22, fy, z1))
		else:
			_quad(st, Vector3(-60, fy, z0), Vector3(75, fy, z0), Vector3(75, fy, z1), Vector3(-60, fy, z1))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 200.0
		var settled := _deck_mat(CUT, tex, dk, fy, Vector4(0, 0, 1, 1))
		var fading := _deck_mat(CUT_FADE, tex, dk, fy, Vector4(0, 0, 1, 1))
		_set_height(settled, dk)
		settled.render_priority = 0 if id == "main" else 1
		fading.render_priority = 60 if id == "main" else 61
		_mats[id] = [settled, fading]
		mi.material_override = settled
		mi.visible = false
		add_child(mi)
		deck_meshes[id] = mi
	# doors: a strip of painted frames each (0 shut .. n-1 open), drawn over their deck picture; every doorway people
	# walk through has one (c = Blender x, y of the doorway; so / sc = the frame sequences to open / close: unlock,
	# slide, settle, as on the interior page). Older data: the five captain's-path doors, frames played straight.
	var centres := {"corrU_A0": Vector2(-12.0, 2.9), "corrU_pd1": Vector2(1.2, 2.9), "corrU_pd2": Vector2(9.0, 2.9),
		"corrU_F6": Vector2(14.0, 2.9), "lobby_F2": Vector2(19.0, 0.0)}
	for d in _info["doors"]:
		var dk: Dictionary = decks[d["deck"]]
		var o: Array = dk["o"]
		var at: Array = d["at"]
		var wh: Array = d["wh"]
		var w := float(dk["w"])
		var h := float(dk["h"])
		var crop := Vector4((float(o[0]) + float(at[0])) / w, (float(o[1]) + float(at[1])) / h, float(wh[0]) / w, float(wh[1]) / h)
		var fy: float = (F1 if d["deck"] == "main" else F2) - 0.01
		var m := _deck_mat(CUT, load(DIR + d["file"]), dk, fy, crop)
		m.shader = DOOR_SHADER
		m.set_shader_parameter("frames", float(d["n"]))
		m.render_priority = 2
		_set_height(m, dk)
		m.set_shader_parameter("h_bias", 0.12)
		var c: Vector2 = centres.get(d["id"], Vector2.ZERO)
		if d.has("c"):
			c = Vector2(float(d["c"][0]), -float(d["c"][1]))
		var st2 := SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		_quad(st2, Vector3(c.x - 6, fy, c.y - 6), Vector3(c.x + 6, fy, c.y - 6), Vector3(c.x + 6, fy, c.y + 6), Vector3(c.x - 6, fy, c.y + 6))
		var mi2 := MeshInstance3D.new()
		mi2.mesh = st2.commit()
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi2.extra_cull_margin = 50.0
		mi2.material_override = m
		mi2.visible = false
		add_child(mi2)
		var so: Array = d.get("so", range(int(d["n"])))
		var sc: Array = d.get("sc", range(int(d["n"]) - 1, -1, -1))
		door_fx.append({"mesh": mi2, "mat": m, "centre": c, "deck": d["deck"], "n": int(d["n"]), "so": so, "sc": sc,
			"state": "shut", "t": 0.0, "clear": 0.0})


## the deck's height map (deck_height.py): how far each painted pixel stands in front of the floor, into the depth
func _set_height(m: ShaderMaterial, dk: Dictionary) -> void:
	if not dk.has("hfile") or not ResourceLoader.exists(DIR + dk["hfile"]):
		return
	m.set_shader_parameter("htex", load(DIR + dk["hfile"]))
	m.set_shader_parameter("hmax", float(dk.get("hmax", 8.0)))
	m.set_shader_parameter("has_h", true)


const DOOR_SHADER := preload("res://shaders/cutaway_door.gdshader")
const LINE := preload("res://shaders/floor_line.gdshader")
const LINE_THROUGH := preload("res://shaders/floor_line_through.gdshader")
const LINE_W := 0.05             # trim width (m): about 2 px at the walking zoom
const LINE_IN := 0.05            # inset from the wall line into the room
const SILL_W := 0.12             # the doorway bar
const LINE_COL := Color(0.95, 0.88, 0.72, 1.0)
const SILL_COL := Color(1.0, 0.74, 0.32, 1.0)


# ------------------------------------------------------------------ floor lines (Grigor 2026-12-14)
## a thin trim along every wall base and an amber bar across every doorway, so the floor plan reads at a glance;
## the room you are in also gets its outline drawn through walls and lockers (faint), so even when the captain is
## a ghost behind them you see where that room's walls and doorways are.
func _build_lines() -> void:
	var by_deck := {"main": SurfaceTool.new(), "up": SurfaceTool.new()}
	var by_area := {}
	for k in by_deck:
		by_deck[k].begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in areas:
		if a["name"] in ["ramp", "stairs"]:
			continue
		var r: Rect2 = a["rect"]
		var y: float = a["h0"] + 0.015
		var dk := "up" if a["h0"] > (F1 + F2) * 0.5 else "main"
		if not by_area.has(a["name"]):
			var st0 := SurfaceTool.new()
			st0.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_area[a["name"]] = st0
		# the four edges: start, end, inward normal
		var edges := [[r.position, Vector2(r.end.x, r.position.y), Vector2(0, 1)],
			[Vector2(r.end.x, r.position.y), r.end, Vector2(-1, 0)],
			[r.end, Vector2(r.position.x, r.end.y), Vector2(0, -1)],
			[Vector2(r.position.x, r.end.y), r.position, Vector2(1, 0)]]
		for e in edges:
			var p0: Vector2 = e[0]
			var p1: Vector2 = e[1]
			var nin: Vector2 = e[2]
			var n := int(ceil(p0.distance_to(p1) / 0.1))
			var run_start := -1
			for i in n + 1:
				var t := float(i) / n
				var q := p0.lerp(p1, t)
				var wall := i < n and _is_wall(a, q + (p1 - p0).normalized() * 0.05, nin)
				if wall and run_start < 0:
					run_start = i
				elif not wall and run_start >= 0:
					var qa := p0.lerp(p1, float(run_start) / n) + nin * LINE_IN
					var qb := p0.lerp(p1, t) + nin * LINE_IN
					for st in [by_deck[dk], by_area[a["name"]]]:
						_strip(st, qa, qb, y, LINE_W, LINE_COL)
					run_start = -1
	# doorway bars, on the wall line, across the opening
	for d in DOORS:
		var c := Vector2(d[0], -d[1])
		var half: float = d[3] * 0.5 - 0.08
		var along := Vector2(0, 1) if d[2] == "x" else Vector2(1, 0)
		var y := height_at(c + along.orthogonal() * 0.3) + 0.016
		var dk := "up" if y > (F1 + F2) * 0.5 else "main"
		_strip(by_deck[dk], c - along * half, c + along * half, y, SILL_W, SILL_COL)
		for side in [-1.0, 1.0]:
			var a2 := area_at(c + along.orthogonal() * 0.3 * side)
			if a2 and by_area.has(a2["name"]):
				_strip(by_area[a2["name"]], c - along * half, c + along * half, y, SILL_W, SILL_COL)
	for k in by_deck:
		lines[k] = _line_mesh(by_deck[k], LINE, 3 if k == "main" else 4)
	for k in by_area:
		lines_through[k] = _line_mesh(by_area[k], LINE_THROUGH, 5)


## is the edge of area a at point q a wall? (the step across it, 0.15 m, is not allowed)
func _is_wall(a: Dictionary, q: Vector2, nin: Vector2) -> bool:
	var outside := q - nin * 0.15
	var rb := area_at(outside)
	if rb.is_empty() or rb["name"] == "stairs":
		return true
	if absf(a["h0"] - height_at(outside)) > STEP_H:
		return true
	if a == rb or (a["kind"] == "c" and rb["kind"] == "c"):
		return false
	return not _through_door(q + nin * 0.15, outside)


func _strip(st: SurfaceTool, a: Vector2, b: Vector2, y: float, w: float, col: Color) -> void:
	var dir := (b - a).normalized()
	var nrm := dir.orthogonal() * (w * 0.5)
	var ea := a - dir * (w * 0.5)
	var eb := b + dir * (w * 0.5)
	var v := [Vector3(ea.x + nrm.x, y, ea.y + nrm.y), Vector3(eb.x + nrm.x, y, eb.y + nrm.y),
		Vector3(eb.x - nrm.x, y, eb.y - nrm.y), Vector3(ea.x - nrm.x, y, ea.y - nrm.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.add_vertex(v[i])


func _line_mesh(st: SurfaceTool, sh: Shader, prio: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 60.0
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = prio
	mi.material_override = m
	mi.visible = false
	add_child(mi)
	return mi


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


## doors open when someone aboard comes within NEAR m (unlock, slide, settle: the frame sequence so) and close
## behind them once nobody has been near for a moment (sequence sc); STEP s per sequence entry
const DOOR_NEAR := 2.4
const DOOR_STEP := 0.065
func _doors_step(delta: float, show: bool) -> void:
	var near: Array[Vector2] = []
	if main and main.captain and main.captain.mode == "ship":
		near.append(main.captain.lp)
	if main and main.people:
		for p in main.people.crew:
			if p.mode == "ship":
				near.append(p.lp)
	for d in door_fx:
		var want := false
		for q in near:
			if q.distance_to(d["centre"]) < DOOR_NEAR:
				want = true
				break
		d["clear"] = 0.0 if want else d["clear"] + delta
		var st: String = d["state"]
		if want and (st == "shut" or st == "closing"):
			# a door caught while closing reopens from its current frame (no second unlock)
			var cur := int(_door_frame(d))
			var so: Array = d["so"]
			var k0 := 0
			if st == "closing":
				for i in so.size():
					if int(so[i]) >= cur:
						k0 = i
						break
			d["state"] = "opening"
			d["t"] = k0 * DOOR_STEP
		elif st == "open" and d["clear"] > 0.6:
			d["state"] = "closing"
			d["t"] = 0.0
		d["t"] += delta
		var seq: Array = d["so"] if d["state"] == "opening" else d["sc"]
		if d["state"] in ["opening", "closing"] and d["t"] >= seq.size() * DOOR_STEP:
			d["state"] = "open" if d["state"] == "opening" else "shut"
		d["mat"].set_shader_parameter("frame", _door_frame(d))
		d["mesh"].visible = show and (d["deck"] == "main" or deck_shown == "up")


func _door_frame(d: Dictionary) -> float:
	match d["state"]:
		"open":
			return float(d["n"] - 1)
		"shut":
			return 0.0
	var seq: Array = d["so"] if d["state"] == "opening" else d["sc"]
	var i := clampi(int(d["t"] / DOOR_STEP), 0, seq.size() - 1)
	return float(seq[i])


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
	_slab(hold_box, Vector3(-17.6, F1 - 0.03, 0), Vector3(8.8, 0.04, 12.8), floor_m)
	_slab(hold_box, Vector3(-17.6, 10.8, 0), Vector3(8.8, 0.04, 12.8), wall)
	_slab(hold_box, Vector3(-13.2, 7.8, 0), Vector3(0.04, 6.0, 12.8), wall)
	for s in [-1, 1]:
		_slab(hold_box, Vector3(-17.6, 7.8, s * 6.4), Vector3(8.8, 6.0, 0.04), wall)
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
	# cutaway: the main deck always, the upper deck over it when the captain is up there (deck peel)
	if main and main.captain and main.captain.mode in ["ship", "seat"]:
		deck_shown = deck_of(main.captain.lp) if main.captain.mode == "ship" else "up"
	for id in deck_meshes:
		var mi: MeshInstance3D = deck_meshes[id]
		mi.visible = inside > 0.0 and (id == "main" or deck_shown == "up")
		if inside >= 0.999:
			mi.material_override = _mats[id][0]
		else:
			mi.material_override = _mats[id][1]
			_mats[id][1].set_shader_parameter("fade", inside)
	_doors_step(get_process_delta_time(), inside >= 0.999)
	var here := ""
	if main and main.captain and main.captain.mode == "ship":
		here = area_at(main.captain.lp).get("name", "")
	for k in lines:
		lines[k].visible = inside >= 0.999 and (k == "main" or deck_shown == "up")
	for k in lines_through:
		lines_through[k].visible = inside >= 0.999 and k == here
	var o := ship.global_position
	RenderingServer.global_shader_parameter_set("indoor_min", Vector4(o.x - 22.3, o.y + F1 - 0.2, o.z - 9.0, 1.0 if inside >= 0.999 else 0.0))
	RenderingServer.global_shader_parameter_set("indoor_max", Vector4(o.x + 30.0, o.y + 12.0, o.z + 9.0, 0.0))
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
		_slab(_dbg, Vector3(b.get_center().x, height_at(b.get_center()) + 0.05, b.get_center().y), Vector3(b.size.x, 0.03, b.size.y), _flat(Color(0.9, 0.25, 0.2)))
