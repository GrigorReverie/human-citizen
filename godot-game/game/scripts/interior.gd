extends Node3D
class_name Interior
## The Brask's inside: the finished layout v3 decks (interior thread, rounds A-C, 2026-12-13): two painted deck
## pictures (main deck + upper deck, PC renders from the room camera at the interior heading) projected onto the
## deck floors, the captain's-path doors animating on top, plus the walkable rooms, walls with real doorways,
## the hold stairs up to the port catwalk, and the stern ramp.
## Everything here is in SHIP-LOCAL glb coordinates (x = nose, y = up from the gear-down ground,
## z = -Blender y, so +z is the near side). People aboard keep ship-local positions (Vector2 x, z).
## Rooms, furniture and doors: cut.json (walk maps, rooms, doors) from the brask-rooms renders; aft hold: AREAS.
## Deck peel: on the main deck only the main deck picture shows; on the upper deck the upper picture lies over it.
## WALK MAPS (Grigor 2026-12-14: "if I can't pass through, then they should be walls. If I can, then I should be able
## to"): forward of the hold gallery (x > SPLIT_X) every deck is walked on a 10 cm walk map measured from the 3D rooms
## (walkmask.py + walk_game.py), so every open doorway is a way through and every wall and locker stops you. The main
## deck there lies under the upper deck, so its points live at x + MAIN_OFF (a second sheet of the same 2D plane):
## the hold floor crosses into it at SPLIT_X; to_world / ship_local / height_at know the sheet. Crawl hatches and the
## survey bay doors stay shut (drawn shut, not walkable). Aft of SPLIT_X the hand-made hold areas below still rule.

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
const SPLIT_X := -13.2          # forward of this: walk maps; aft: the hold areas
const MAIN_OFF := 99.75         # the forward main deck's sheet (a whole number of path cells, 285 x 0.35)
const SHEET_X := 50.0           # x beyond this = a point on the forward main deck's sheet

## walkable areas: name, x0, x1, Blender y0, y1, height at x0, height at x1, kind (r room / c corridor: corridors
## join each other anywhere; everything else only through a doorway in DOORS)
const AREAS := [
	["ramp", -28.8, -27.23, -3.9, 3.9, 2.75, 3.30, "c"],
	["ramp", -27.23, -22.0, -3.9, 3.9, 3.30, 4.80, "c"],
	# hold stairs against the port hull (Grigor 2026-12-14: off the cargo floor): foot x -16.9 on the main deck,
	# rising forward to the landing grate at x -14.5; the catwalk is open above them (x -18.2 .. -14.5)
	["stairs", -16.9, -14.5, -5.55, -4.75, F1, F2, "c"],
	["hold", -22.0, SPLIT_X, -4.4, 6.4, F1, F1, "c"],
	["hold", -18.2, -16.9, -5.55, -4.4, F1, F1, "c"],       # the stair foot, under the open stairwell
	["catwalk", -23.4, -18.2, -6.6, -4.4, F2, F2, "c"],
	["catwalk", -14.5, SPLIT_X, -6.6, -4.4, F2, F2, "c"],   # the landing grate at the stair top
]
## room ids of the walk-map decks -> the area names the rest of the game knows
const ALIAS := {"corrU": "corridor", "trunkU": "trunk", "fd": "deck", "holdU": "gallery", "corrM": "main corridor",
	"trunkM": "main trunk"}
## furniture people may not walk through: Blender x0, x1, y0, y1 (v3 data.py FURN)
const BLOCKS := []             # furniture: the walk maps carry it now
const ROOM_NAMES := {"ramp": "on the ramp", "hold": "in the cargo hold", "stairs": "on the hold stairs",
	"catwalk": "on the hold catwalk", "gallery": "in the forward gallery", "corridor": "in the upper corridor",
	"trunk": "at the ladder trunk", "alcove": "at the lockers", "galley": "in the galley", "med": "in the med bay",
	"crew": "in the crew quarters", "cap": "in the captain's quarters", "survey": "in the survey bay",
	"wash": "in the washroom", "arms": "in the armoury", "lobby": "in the lift lobby", "deck": "on the flight deck",
	"main corridor": "in the main corridor", "main trunk": "at the ladder trunk", "power": "in the power room",
	"shop": "in the workshop", "grow": "in the grow room", "life": "in life support", "store": "in the stores",
	"prep": "in the prep room", "av": "in the avionics bay"}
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
var doors := []                  # {axis, at (x or z), lo, hi} in ship-local x, z (aft areas only: none now)
var walk := {}                   # "up" / "main" -> {d: PackedByteArray, x0, y0, cell, nx, ny} (Blender x, y grid)
var rooms := []                  # walk-map rooms: {name, sheet ("up" / "main"), rect (game x, z), h0, h1, kind}
var doorways := []                # every doorway from cut.json: {id, deck, c (game x, z), real (ship x, z), axis, ow, lock}
var astar: AStar2D
var gw := 0
var gh := 0
var grid_origin := Vector2(-29.4, -7.0)
var deck_meshes := {}            # "main" / "up" -> MeshInstance3D
var _mats := {}                  # deck -> [settled, fading]
## deck pictures, height maps and door strips are loaded only when the captain walks up to the ship (they were ~250 MB of
## graphics memory at start, and the phone's page was killed during the initial load: Grigor 12-17)
var _lazy: Array = []             # [material, parameter, path]
var _lazy_done := false
const LAZY_NEAR := 40.0           # metres from the ship at which they start to load, a couple per frame
const LAZY_PER_FRAME := 2
## Pip's crash check (Grigor 12-17 16:52Z "the game refreshes / crashes once in a while"): once loaded they stayed for good,
## ~127 MB of graphics memory through every flight and town walk, and an iPhone page that runs out of memory is simply
## reloaded. Now they are let go when nobody can see them (flying from the chair with the outside view, or the captain far
## from the ship) and come back while the stand-up sequence darkens the outside, or as he walks back up to her.
const UNLOAD_FAR := 90.0          # metres from the ship past which the pictures are let go
const UNLOAD_AFTER := 4.0         # s of not being needed before they go (no churn on a quick sit / stand)
const STANDUP_PER_FRAME := 6      # the 0.6 s dark fade + swing of the stand-up covers the reload
var _all_lazy: Array = []
var _idle_t := 0.0
var pictures_unloads := 0         # tests read it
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
	_load_walk()
	_build_grid()
	_build_cut()
	_build_ramp()
	_build_dark()
	_build_lines()


static func spot(key: String) -> Vector2:
	var s: Vector2 = SPOTS[key]
	return Vector2(s.x, -s.y)


# ------------------------------------------------------------------ walk maps (cut.json: walk, rooms, doors)
func _load_walk() -> void:
	_info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "cut.json"))
	var wj: Dictionary = _info.get("walk", {})
	for dk in wj:
		var g: Dictionary = wj[dk]
		var img: Image = (load(DIR + g["file"]) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_L8)
		walk[dk] = {"d": img.get_data(), "x0": float(g["x0"]), "y0": float(g["y0"]), "cell": float(g["cell"]),
			"nx": int(g["nx"]), "ny": int(g["ny"])}
	for r in _info.get("rooms", []):
		var q: Array = r["r"]
		if r["id"] in ["hold", "gal", "fuelP", "fuelS", "nose"]:
			if r["id"] != "hold":
				continue          # crawl spaces behind shut hatches
		var x0: float = maxf(float(q[0]), SPLIT_X)
		var rect := Rect2(x0, -float(q[3]), float(q[1]) - x0, float(q[3]) - float(q[2]))
		if rect.size.x <= 0.0:
			continue
		var sheet: String = r["deck"]
		if sheet == "main":
			rect.position.x += MAIN_OFF
		var h: float = F1 if sheet == "main" else F2
		rooms.append({"name": ALIAS.get(r["id"], r["id"]), "sheet": sheet, "rect": rect, "h0": h, "h1": h, "kind": "r"})
	for d in _info.get("doors", []):
		var real := Vector2(float(d["c"][0]), -float(d["c"][1]))
		var c := real
		if d["deck"] == "main" and real.x >= SPLIT_X:
			c.x += MAIN_OFF
		doorways.append({"id": d["id"], "deck": d["deck"], "c": c, "real": real, "axis": d.get("axis", "y"),
			"ow": float(d.get("ow", 0.9)), "lock": bool(d.get("lock", false))})


## which sheet a point is on: "aft" (hand-made hold areas), "up" (upper deck walk map) or "main" (main deck walk map)
static func sheet_of(p: Vector2) -> String:
	if p.x > SHEET_X:
		return "main"
	return "up" if p.x >= SPLIT_X else "aft"


## the ship-local x, z of a deck point (the main deck sheet shifted back under the upper deck)
static func real(p: Vector2) -> Vector2:
	return p - Vector2(MAIN_OFF, 0.0) if p.x > SHEET_X else p


## walk map value at a deck point: 255 stand, 128 floor too near a wall, 0 nothing
func walk_v(p: Vector2) -> int:
	var sh := sheet_of(p)
	if sh == "aft" or not walk.has(sh):
		return 0
	var g: Dictionary = walk[sh]
	var r := real(p)
	var i := int(floor((r.x - g["x0"]) / g["cell"]))
	var j := int(floor((-r.y - g["y0"]) / g["cell"]))
	if i < 0 or j < 0 or i >= g["nx"] or j >= g["ny"]:
		return 0
	return g["d"][j * g["nx"] + i]


func area_at(p: Vector2) -> Dictionary:
	if sheet_of(p) == "aft":
		for a in areas:
			if a["rect"].has_point(p):
				return a
		return {}
	for a in rooms:
		if a["rect"].has_point(p):
			return a
	return {}


func walkable(p: Vector2) -> bool:
	if sheet_of(p) != "aft":
		return walk_v(p) == 255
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
	match sheet_of(p):
		"main":
			return F1
		"up":
			return F2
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


## where a step from a towards b really lands: the hold floor and the forward main deck are one floor on two sheets
func cross(a: Vector2, b: Vector2) -> Vector2:
	var sa := sheet_of(a)
	if sa == "aft" and b.x >= SPLIT_X and height_at(a) < (F1 + F2) * 0.5:
		return b + Vector2(MAIN_OFF, 0.0)
	if sa == "main" and b.x - MAIN_OFF < SPLIT_X:
		return b - Vector2(MAIN_OFF, 0.0)
	return b


## can someone step from a to b (short step)? b must be standable and no higher or lower than a step; the walk
## maps already hold every wall, so only doorways lead between rooms
func can_step(a: Vector2, b: Vector2) -> bool:
	b = cross(a, b)
	if not walkable(b):
		return false
	if absf(height_at(a) - height_at(b)) > STEP_H:
		return false
	return true


func to_world(p: Vector2) -> Vector3:
	var r := real(p)
	return ship.global_transform * Vector3(r.x, height_at(p), r.y)


func ship_local(w: Vector3) -> Vector2:
	var l := ship.global_transform.affine_inverse() * w
	if l.y < (F1 + F2) * 0.5 and l.x >= SPLIT_X and l.y > F1 - 1.0:
		return Vector2(l.x + MAIN_OFF, l.z)
	return Vector2(l.x, l.z)


## one step of walking with sliding along walls; returns the new position
func slide(p: Vector2, d: Vector2) -> Vector2:
	for dd in [d, Vector2(d.x, 0), Vector2(0, d.y)]:
		if dd != Vector2.ZERO and can_step(p, p + dd):
			return cross(p, p + dd)
	return p


func _build_grid() -> void:
	# one point per free cell; neighbours are joined only when the step between them is walkable all
	# the way and stays on one level (so nobody hops sideways onto the stairs or the ramp). The forward main deck's
	# sheet is the same grid MAIN_OFF further on (285 cells), joined to the hold floor across SPLIT_X.
	astar = AStar2D.new()
	grid_origin = Vector2(-29.4, -9.0)
	gw = int(ceil((28.4 + MAIN_OFF - grid_origin.x) / CELL))
	gh = int(ceil(18.0 / CELL))
	var shift := int(round(MAIN_OFF / CELL))
	for y in gh:
		for x in gw:
			var p := grid_origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			if p.x > 28.4 and p.x < SPLIT_X + MAIN_OFF:
				continue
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
			# across SPLIT_X on the main deck: the hold cell joins the next cell on the main deck's sheet
			var p0 := astar.get_point_position(id)
			if sheet_of(p0) == "aft" and p0.x + CELL >= SPLIT_X and height_at(p0) < (F1 + F2) * 0.5:
				var mid := y * gw + x + 1 + shift
				if astar.has_point(mid):
					astar.connect_points(id, mid)


func _step_ok(a: Vector2, b: Vector2) -> bool:
	if sheet_of(a) != sheet_of(b) and (sheet_of(a) == "main" or sheet_of(b) == "main"):
		return false
	var prev := a
	for i in range(1, 7):
		var q := a.lerp(b, i / 6.0)
		if not can_step(prev, q) or cross(prev, q) != q:
			return false            # (the hold floor's crossing onto the main deck sheet is joined in _build_grid)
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
			if d0.dot(d1) < 0.999 or pts[i].distance_to(pts[i - 1]) > 5.0 or pts[i].distance_to(pts[i + 1]) > 5.0:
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
		var settled := _deck_mat(CUT, null, dk, fy, Vector4(0, 0, 1, 1))
		var fading := _deck_mat(CUT_FADE, null, dk, fy, Vector4(0, 0, 1, 1))
		_defer(settled, "tex", DIR + dk["file"])
		_defer(fading, "tex", DIR + dk["file"])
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
		var m := _deck_mat(CUT, null, dk, fy, crop)
		m.shader = DOOR_SHADER
		m.set_shader_parameter("frames", float(d["n"]))
		m.render_priority = 2
		_set_height(m, dk)
		m.set_shader_parameter("h_bias", 0.12)
		var c: Vector2 = centres.get(d["id"], Vector2.ZERO)
		if d.has("c"):
			c = Vector2(float(d["c"][0]), -float(d["c"][1]))
		var gc := c                         # where people stand by it, on their sheet
		if d["deck"] == "main" and c.x >= SPLIT_X:
			gc.x += MAIN_OFF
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
		door_fx.append({"mesh": mi2, "mat": m, "centre": gc, "deck": d["deck"], "n": int(d["n"]), "so": so, "sc": sc,
			"state": "shut", "t": 0.0, "clear": 0.0, "lock": bool(d.get("lock", false)), "id": d.get("id", ""),
			"path": DIR + d["file"], "loaded": false})


func _defer(m: ShaderMaterial, param: String, path: String) -> void:
	_lazy.append([m, param, path])
	_all_lazy.append([m, param, path])


## let the deck pictures go (the materials keep their paths; load_pictures brings them back)
func unload_pictures() -> void:
	for e in _all_lazy:
		(e[0] as ShaderMaterial).set_shader_parameter(e[1], null)
	for d in door_fx:
		_door_tex(d, false)
	_lazy = _all_lazy.duplicate()
	_lazy_done = false
	_idle_t = 0.0
	pictures_unloads += 1


## load up to n of the waiting pictures (all of them when n < 0); true when none are left
func load_pictures(n: int) -> bool:
	while not _lazy.is_empty() and n != 0:
		var e: Array = _lazy.pop_front()
		(e[0] as ShaderMaterial).set_shader_parameter(e[1], load(e[2]))
		n -= 1
	_lazy_done = _lazy.is_empty()
	return _lazy_done


func _pictures_wanted(inside: float) -> void:
	var fl = main.get("flight") if main else null
	var cap = main.get("captain") if main else null
	var standing_up: bool = fl != null and fl.want_inside
	var seated_flying: bool = fl != null and cap != null and cap.mode == "seat" and fl.phase == "air" and not standing_up
	var d: float = cap.global_position.distance_to(ship.global_position) if cap != null and ship != null else 0.0
	if not _lazy_done:
		_idle_t = 0.0
		if inside > 0.0:
			load_pictures(-1)               # he is in the ship: everything now
		elif standing_up:
			load_pictures(STANDUP_PER_FRAME)
		elif d < LAZY_NEAR and not seated_flying:
			load_pictures(LAZY_PER_FRAME)
		return
	if inside <= 0.0 and (seated_flying or d > UNLOAD_FAR):
		_idle_t += get_process_delta_time()
		if _idle_t > UNLOAD_AFTER:
			unload_pictures()
	else:
		_idle_t = 0.0


## the deck's height map (deck_height.py): how far each painted pixel stands in front of the floor, into the depth
func _set_height(m: ShaderMaterial, dk: Dictionary) -> void:
	if not dk.has("hfile") or not ResourceLoader.exists(DIR + dk["hfile"]):
		return
	_defer(m, "htex", DIR + dk["hfile"])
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
	for a in areas + rooms:
		if a["name"] in ["ramp", "stairs"]:
			continue
		var r: Rect2 = a["rect"]
		var sx: float = MAIN_OFF if a.get("sheet", "") == "main" else 0.0      # drawn where it really is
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
					var qa := p0.lerp(p1, float(run_start) / n) + nin * LINE_IN - Vector2(sx, 0)
					var qb := p0.lerp(p1, t) + nin * LINE_IN - Vector2(sx, 0)
					for st in [by_deck[dk], by_area[a["name"]]]:
						_strip(st, qa, qb, y, LINE_W, LINE_COL)
					run_start = -1
	# doorway bars, on the wall line, across the opening (shut hatches get none)
	for d in doorways:
		if d["lock"]:
			continue
		var c: Vector2 = d["c"]
		var rc: Vector2 = d["real"]
		var half: float = d["ow"] * 0.5
		var along := Vector2(0, 1) if d["axis"] == "x" else Vector2(1, 0)
		var y: float = (F1 if d["deck"] == "main" else F2) + 0.016
		_strip(by_deck[d["deck"]], rc - along * half, rc + along * half, y, SILL_W, SILL_COL)
		for side in [-1.0, 1.0]:
			var a2 := area_at(c + along.orthogonal() * 0.4 * side)
			if a2 and by_area.has(a2["name"]):
				_strip(by_area[a2["name"]], rc - along * half, rc + along * half, y, SILL_W, SILL_COL)
	for k in by_deck:
		lines[k] = _line_mesh(by_deck[k], LINE, 3 if k == "main" else 4)
	for k in by_area:
		lines_through[k] = _line_mesh(by_area[k], LINE_THROUGH, 5)


## is the edge of area a at point q a wall? (on a walk map: no floor just across it; aft: the hold areas' rule)
func _is_wall(a: Dictionary, q: Vector2, nin: Vector2) -> bool:
	var outside := q - nin * 0.15
	if a.has("sheet"):
		return walk_v(outside) == 0 or walk_v(q + nin * 0.15) == 0
	var rb := area_at(outside)
	if rb.is_empty() or rb["name"] == "stairs":
		return true
	if absf(a["h0"] - height_at(outside)) > STEP_H:
		return true
	return not (a == rb or (a["kind"] == "c" and rb["kind"] == "c"))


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
	_doors_stream(show)
	var near: Array[Vector2] = []
	if main and main.captain and main.captain.mode == "ship":
		near.append(main.captain.lp)
	if main and main.people:
		for p in main.people.crew:
			if p.mode == "ship":
				near.append(p.lp)
	for d in door_fx:
		var want := false
		for q in near if not d["lock"] else []:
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
		d["mesh"].visible = show and _lazy_done and d["loaded"] and (d["deck"] == "main" or deck_shown == "up")


## Speed round 1 (12-19): the 45 door strips were ~65 MB of graphics memory, held whenever the captain was near the ship
## (half of what was loaded when Grigor's iPhone dropped the page). A strip is now loaded only while its door can be on
## screen: on the deck that is shown and within the camera's view of the captain (with room to walk), and let go again
## well outside it. A door whose strip is not loaded is not drawn (the shut door is painted on the deck picture).
const DOOR_VIEW_ADD := 5.0        # m beyond the screen's corner from him: loads before it walks into view
const DOOR_KEEP_ADD := 12.0        # let go only this much further out (no churn at the edge)
const DOOR_LOADS_PER_FRAME := 4
var door_strips_loaded := 0        # tests + SPEED read it


func _door_tex(d: Dictionary, on: bool) -> void:
	if d["loaded"] == on:
		return
	d["loaded"] = on
	(d["mat"] as ShaderMaterial).set_shader_parameter("tex", load(d["path"]) if on else null)
	door_strips_loaded += 1 if on else -1


func _doors_stream(show: bool) -> void:
	var cap = main.captain if main else null
	var in_ship: bool = cap != null and cap.mode == "ship"
	var size: float = main.rig.camera.size if main and main.get("rig") != null else 40.0
	# what the screen covers of the deck round him: half its width, and half its height stretched by the 35 deg look-down
	var vs := Vector2(get_viewport().size) if get_viewport() else Vector2(16, 9)
	var half := Vector2(size * vs.x / maxf(vs.y, 1.0) * 0.5, size * 0.5 / 0.574)
	var r_in := half.length() + DOOR_VIEW_ADD
	var r_out := r_in + DOOR_KEEP_ADD
	var loads := 0
	for d in door_fx:
		var on_deck: bool = d["deck"] == "main" or deck_shown == "up"
		var dist: float = cap.lp.distance_to(d["centre"]) if in_ship else 1e9
		if show and _lazy_done and on_deck and dist < r_in:
			if not d["loaded"] and loads < DOOR_LOADS_PER_FRAME:
				_door_tex(d, true)
				loads += 1
		elif d["loaded"] and (not on_deck or dist > r_out or not _lazy_done):
			_door_tex(d, false)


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
	_pictures_wanted(inside)
	var outside := inside < 0.999
	ship.set_ramp_clip(ramp > 0.02)
	ramp_pivot.visible = ramp > 0.02 and outside and not ship.has_moving()     # greybox plate until the glb had a real ramp
	hold_box.visible = ramp > 0.02 and outside
	# cutaway: the main deck always, the upper deck over it when the captain is up there (deck peel)
	if main and main.captain and main.captain.mode in ["ship", "seat"]:
		deck_shown = deck_of(main.captain.lp) if main.captain.mode == "ship" else "up"
	for id in deck_meshes:
		var mi: MeshInstance3D = deck_meshes[id]
		mi.visible = inside > 0.0 and (id == "main" or deck_shown == "up") and _lazy_done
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
