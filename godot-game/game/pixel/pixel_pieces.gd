class_name PixelPieces
extends Node3D
## Pixel pivot: the shared library pieces (pixel/atlas/pieces.json) drawn in batches. Pieces are placed per chunk
## (begin_chunk / add / end_chunk): one MultiMesh per atlas per chunk = a couple of draws for hundreds of plants, and
## the whole chunk is dropped when it leaves the view. Each piece also gets a simple stand-in shape (cone for upright
## things, dome for mounds) in the global height buffer (render layer 2), so it casts real sun and lamp shadows.

const SHADER := preload("res://pixel/piece.gdshader")
const SHADER_CUT := preload("res://pixel/piece_cut.gdshader")     # walk-in cutaway pictures (true per-pixel depth)
const SHADER_TOWN := preload("res://pixel/piece_town.gdshader")   # 12-29: per-pixel depth (doorway over people)
const COS_P := 0.81915
const TO_CAM := Vector3(-0.57923, 0.57358, 0.57923)      # from any point towards the eye (35 deg up, from the south-west)
const SHIP_HEIGHT := preload("res://pixel/ship_height.gdshader")

var lib := {}
var looks_on := true              # layers over the base pictures (link looks=0 = the bare ones)
var mats := {}                   # atlas name -> ShaderMaterial
var hmat: Material               # height buffer material (HeightField.material)
var chunks := {}                 # key -> Node3D
var _quad: Mesh
var _quad_bend: Mesh              # the same card in three rows, so a plant can curve
## plants in the prop kits (rendered with the town's things) that were marked rigid and never moved: how freely they
## give way and sway (12-30). Everything in pieces.json carries its own "sway"
const BEND := {"dsr_brittle": 0.55, "dsr_marigold": 0.6, "nat_saltbush": 0.5, "nat_whips": 0.6, "dsr_ocotillo": 0.4,
	"fn_ferns": 0.85, "wd_bramble": 0.4}
var _cone: Mesh
var _dome: Mesh
var _post: Mesh
var _split := 0.0
const CARD_UP := 22.0              # height cards stand this far above their picture's ground point (y0 = origin - this)
var _card_pl: PlaneMesh = null
var _cells: Array = []            # split chunks: [node, centre (x, z), atlas or "", card material or null, card picture]
var _atlas_on := {}               # atlas -> its pictures are loaded
var _atlas_idle := {}             # atlas -> seconds nothing near has used it
var _cur := {}                   # atlas -> Array of [Transform3D, Color, Color] while a chunk is being filled
var _cur_sh := {"cone": [], "dome": [], "post": []}
var _cur_key: Variant = null
var _cur_cards: Array = []       # ship height cards (top-down outline in the shadow buffer) for this chunk
var shadows := true
## gameplay (pixel/play/v3_props.gd): every piece placed in a chunk, [id, ground point, scale, atlas, instance index],
## so rocks and trunks can be solid and cover, and brush the rover drives over can be flattened in its MultiMesh
var obs := {}                    # chunk key -> Array
var _cur_obs: Array = []
## thin poles (street lamp shafts): lamp rays test them exactly (MovingLights hands the nearest to the shaders as
## pole0..pole3), since a 0.3 m pole is only 2-3 texels of the height buffer and marched rays stepped over it
const POLES := {"town_lamp": [0.16, 6.0], "lamp_post": [0.12, 4.0]}   # id -> [radius, height] (m)
var poles := {}                  # Vector2i (dm) -> Vector4(x, z, radius, top y)
static var tree_art := "r"       # "gem" = the Gemini forest trees (link trees=gem), set before PixelPieces.new()
var right_axis := Vector3(0.70711, 0, -0.70711)   # the camera's right on the ground; the scene sets it from its camera


func _init() -> void:
	lib = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/atlas/pieces.json"))
	# Blender pieces (blender/pixel_plants/plants.py): their own atlas, real normal + height passes
	if FileAccess.file_exists("res://pixel/atlas/blender_pieces.json"):
		var bl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/atlas/blender_pieces.json"))
		for id in bl["pieces"]:
			lib["pieces"][id] = bl["pieces"][id]
		for at in bl["atlases"]:
			lib["atlases"][at] = bl["atlases"][at]
	# forest trees rendered in Blender (blender/pixel_trees/trees.py) over the Gemini spruce / pine / birch
	# (Grigor 12-24: "hard to read ... maybe because the trees are images and not renders"); link trees=gem = old
	if tree_art != "gem" and FileAccess.file_exists("res://pixel/atlas/trees_pieces.json"):
		var tr: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/atlas/trees_pieces.json"))
		for id in tr["pieces"]:
			lib["pieces"][id] = tr["pieces"][id]
		for at in tr["atlases"]:
			lib["atlases"][at] = tr["atlases"][at]
	# town and outpost buildings (blender/pixel_town/town.py): own atlas, AO baked in, window glow in nh alpha
	if FileAccess.file_exists("res://pixel/town/town_pieces.json"):
		var tw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/town/town_pieces.json"))
		for id in tw["pieces"]:
			lib["pieces"][id] = tw["pieces"][id]
		for at in tw["atlases"]:
			lib["atlases"][at] = tw["atlases"][at]
	# building styles (blender/pixel_town/layers.py): "town_hab+forest" is a look laid over town_hab, "bld_round+forest" a
	# whole building; one atlas per style, each in a pack of its own that is fetched only near a place built that way (look_here)
	if FileAccess.file_exists("res://pixel/looks/looks.json"):
		var lk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/looks/looks.json"))
		lib["pieces"].merge(lk["pieces"], true)
		lib["atlases"].merge(lk["atlases"], true)
	# extras laid over a piece (blender/pixel_town/extras.py): a tank's stairs, a roof's skylights (PieceLooks)
	if FileAccess.file_exists("res://pixel/extras/extras.json"):
		var ex: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/extras/extras.json"))
		lib["pieces"].merge(ex["pieces"], true)
		lib["atlases"].merge(ex["atlases"], true)
	# the planet's lands (blender/pixel_lands/lands.py): trees, plants and rocks, one small atlas and pack per land (LandKits)
	if FileAccess.file_exists("res://pixel/lands/lands.json"):
		var ld: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/lands/lands.json"))
		lib["pieces"].merge(ld["pieces"], true)
		lib["atlases"].merge(ld["atlases"], true)
	# ore in the land (blender/pixel_ore/ore.py): the valley's boulders with what is in them showing (V3Ore)
	if FileAccess.file_exists("res://pixel/ore/ore.json"):
		var oe: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/ore/ore.json"))
		lib["pieces"].merge(oe["pieces"], true)
		lib["atlases"].merge(oe["atlases"], true)
	# generated caves (blender/pixel_town/cave_gen.py): the rock round the mouth and the cutaway, a pack each (art_here)
	if FileAccess.file_exists("res://pixel/caves/caves.json"):
		var cv: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/caves/caves.json"))
		lib["pieces"].merge(cv["pieces"], true)
		lib["atlases"].merge(cv["atlases"], true)
	# the snow land's trees, rocks and ice (blender/pixel_snow/snow_kit.py): a pack of their own (SnowDress)
	if FileAccess.file_exists("res://pixel/snow/snow_pieces.json"):
		var sw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/snow/snow_pieces.json"))
		lib["pieces"].merge(sw["pieces"], true)
		lib["atlases"].merge(sw["atlases"], true)
	# ships baked by tools/bake_ship_sprite.gd: one picture each (their own atlas)
	if FileAccess.file_exists("res://pixel/ships/ships.json"):
		var ships: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/ships/ships.json"))
		for id in ships:
			var d: Dictionary = ships[id]
			lib["pieces"][id] = d
			lib["atlases"][id] = {"col": "res://pixel/ships/%s_col.png" % id, "nh": "res://pixel/ships/%s_nh.png" % id, "size": [d["rect"][2], d["rect"][3]]}
	# the Mule (blender/pixel_ships/mule.py): her parked poses and her cutaway
	if FileAccess.file_exists("res://pixel/ships/mule_pieces.json"):
		var mu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/ships/mule_pieces.json"))
		lib["pieces"].merge(mu["pieces"], true)
		lib["atlases"].merge(mu["atlases"], true)
	# the Brask (blender/pixel_ships/brask.py, brask_decks.py): body, ramp and pod poses, a cutaway per storey, what moves inside
	if FileAccess.file_exists("res://pixel/ships/brask_pieces.json"):
		var br: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/ships/brask_pieces.json"))
		lib["pieces"].merge(br["pieces"], true)
		lib["atlases"].merge(br["atlases"], true)
	# a capital's street (blender/pixel_city/city_street.py): one pack, fetched only where such a street stands (CityStreet)
	if FileAccess.file_exists("res://pixel/city/city_pieces.json"):
		var ct: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/city/city_pieces.json"))
		lib["pieces"].merge(ct["pieces"], true)
		lib["atlases"].merge(ct["atlases"], true)
	for a in lib["atlases"]:
		var m := ShaderMaterial.new()
		m.shader = SHADER_CUT if str(a).ends_with("_cut") else (SHADER_TOWN if str(a) in ["town", "extras"] or str(a).begins_with("look_") else SHADER)
		mats[a] = m          # (its pictures are loaded when a batch first uses them: _need)
	_quad = _card(1)
	_quad_bend = _card(3)
	var c := CylinderMesh.new()
	c.top_radius = 0.05
	c.bottom_radius = 1.0
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	_cone = c
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 10
	s.rings = 5
	s.is_hemisphere = true
	_dome = s
	var po := CylinderMesh.new()       # a pole's shaft / a lamp head (unit radius and height, base at its origin)
	po.top_radius = 1.0
	po.bottom_radius = 1.0
	po.height = 1.0
	po.radial_segments = 6
	po.rings = 1
	_post = po


## a picture's card: x -0.5..0.5, y 0..1, in this many rows
static func _card(rows: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in rows + 1:
		for x in 2:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(Vector2(x, 1.0 - float(y) / rows))
			st.add_vertex(Vector3(x - 0.5, float(y) / rows, 0.0))
	for y in rows:
		for i in [0, 2, 1, 1, 2, 3]:
			st.add_index(y * 2 + i)
	return st.commit()


## more pieces while the game runs (a small art pack that came later): their look follows a piece batch already here
func add_lib(path: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		return
	for id in d["pieces"]:
		lib["pieces"][id] = d["pieces"][id]
	for a in d["atlases"]:
		if mats.has(a):
			continue
		lib["atlases"][a] = d["atlases"][a]
		var m := ShaderMaterial.new()
		m.shader = SHADER_CUT if str(a).ends_with("_cut") else SHADER_TOWN if str(a) == "camp" else SHADER      # (camp: people stand in front of and behind a tent's long side)
		var like: ShaderMaterial = null
		for o in mats.values():
			if o.shader == SHADER or o.shader == SHADER_TOWN:
				like = o
				break
		if like != null:
			for u in SHADER.get_shader_uniform_list():
				if not (u["name"] in ["col", "nh", "fine", "fine_k", "fine_box", "fine_map"]):      # (a place's fine pictures are not the newcomer's)
					m.set_shader_parameter(u["name"], like.get_shader_parameter(u["name"]))
		mats[a] = m


func has(id: String) -> bool:
	return lib["pieces"].has(id)


func piece(id: String) -> Dictionary:
	return lib["pieces"].get(id, {})


func materials() -> Array:
	return mats.values()


## an extra shadow shape for a picture whose own footprint can't describe it (the arch: two legs and a span in the
## air): a dome of radius r and height h standing at p (p.y may be up in the air: the buffer keeps its underside)
func caster(p: Vector3, r: float, h: float) -> void:
	if shadows:
		_cur_sh["dome"].append(Transform3D(Basis.from_scale(Vector3(r, h, r)), p - Vector3(0, 0.05, 0)))


## split_m > 0: the chunk's pieces are grouped by ground cell (split_m metres) into their own batches and cards, which
## stream() shows and hides by distance (the valley-wide "fixed" chunk: its far landmarks no longer hold their
## pictures in video memory everywhere)
func begin_chunk(key: Variant, split_m := 0.0) -> void:
	_cur_key = key
	_split = split_m
	_cur = {}
	_cur_sh = {"cone": [], "dome": [], "post": []}
	_cur_cards = []
	_cur_obs = []


## a half-filled chunk put aside (ValleyScatter.breath), so another can be filled meanwhile, and taken up again
func aside() -> Array:
	var a := [_cur_key, _split, _cur, _cur_sh, _cur_cards, _cur_obs]
	begin_chunk(null)
	return a


func again(a: Array) -> void:
	_cur_key = a[0]
	_split = a[1]
	_cur = a[2]
	_cur_sh = a[3]
	_cur_cards = a[4]
	_cur_obs = a[5]


## put a piece on the ground point p. k scales it (0.8..1.2 for variety), flip mirrors it, sway_k scales its sway.
## look = its layers as a recipe says them (PieceLooks): paint, rust, dust, with
func add(id: String, p: Vector3, k := 1.0, flip := false, sway_k := 1.0, look := {}) -> void:
	var d: Dictionary = lib["pieces"].get(id, {})
	if d.is_empty():
		return
	var lay := PieceLooks.of(id, p, look) if looks_on else {}
	var at: String = d["atlas"]
	var r: Array = d["rect"]
	var sz: Array = lib["atlases"][at]["size"]
	var mpp: float = d["m_per_px"] * k
	var w: float = r[2] * mpp
	var hp: float = r[3] * mpp
	var anchor: float = 1.0 - float(d["anchor"][1]) / float(r[3])
	# the anchor sits on the ground point; shift sideways so its x is the picture's anchor x
	var ax: float = (float(d["anchor"][0]) / float(r[2]) - 0.5) * w * (-1.0 if flip else 1.0)
	var o := p - right_axis * ax
	# basis z: its sign mirrors the picture, its length - 1 = how far the visible faces stand out towards the camera
	# from the ground point (buildings: about half their footprint), so their light and shadow are read on the
	# outside, not inside their own walls
	var front := 0.0
	if d.has("footprint_m"):
		var fm: Array = d["footprint_m"]
		front = (float(fm[0]) + float(fm[1])) * 0.25 * k
	var b := Basis(Vector3(w, 0, 0), Vector3(0, hp, 0), Vector3(0, 0, (-1.0 if flip else 1.0) * (1.0 + front)))
	if not lay.is_empty():
		# its paint and wear ride in the card's unused numbers (a hundredth of them: they move no corner by a dot)
		var pc: Color = lay["paint"]
		b.x = Vector3(w, pc.r * 0.01, pc.g * 0.01)
		b.y = Vector3(pc.b * 0.01, hp, 0.01 * (roundf(float(lay["rust"]) * 15.0) * 16.0 + roundf(float(lay["dust"]) * 15.0)) / 255.0 + (0.02 if lay.has("stone") else 0.0))      # (2 more = a rock's layers)
	var custom := Color(float(r[0]) / sz[0], float(r[1]) / sz[1], float(r[2]) / sz[0], float(r[3]) / sz[1])
	var hgt: float = float(d["height_m"]) * k
	if d["kind"] == "layer" and not d.has("lay"):
		o += TO_CAM * 0.3                  # a look lies on its building: a step nearer the eye (the picture does not move)
	var sw: float = -float(BEND[id]) if BEND.has(id) else float(d["sway"])
	var swing := randf()
	if front > 0.0 and d.has("footprint_m"):
		swing = float(d["footprint_m"][0]) / (float(d["footprint_m"][0]) + float(d["footprint_m"][1]))      # (buildings do not sway: how wide against how deep)
	var colr := Color(sw * sway_k, swing, anchor, clampf(hgt / 64.0, 0.0, 1.0))
	# a ship's moving parts sort with her picture ("hull") or lie on the ground before her ("ground", a ramp to walk on)
	if d.has("lay"):
		var hd: Dictionary = lib["pieces"][d["lay_on"]]
		mats[at].set_shader_parameter("hull", Vector2(1.0 - float(hd["anchor"][1]) / float(hd["rect"][3]), float(hd["anchor"][1]) * mpp))
		colr.g = 3.0 if d["lay"] == "ground" else 2.0
	var ak := at
	if _split > 0.0:
		ak = "%s|%d,%d" % [at, floori(p.x / _split), floori(p.z / _split)]
	if not _cur.has(ak):
		_cur[ak] = []
	_cur[ak].append([Transform3D(b, o), colr, custom])
	_cur_obs.append([id, p, k, ak, _cur[ak].size() - 1])
	if POLES.has(id):
		var pr: Array = POLES[id]
		poles[Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0))] = Vector4(p.x, p.z, pr[0] * k, p.y + pr[1] * k)
	if shadows and POLES.has(id):
		# a street lamp's top-down picture is its arm and head, and the buffer keeps no underside for a picture, so
		# it stood as a 1.6 m wall from the ground up: torches threw a wide broken shadow behind it. Just the thin
		# shaft instead (a head hung in the air still shadowed the torch: the buffer kept no gap under it by the pole)
		var pq: Array = POLES[id]
		var ph: float = pq[1] * k
		_cur_sh["post"].append(Transform3D(Basis.from_scale(Vector3(pq[0] * k, ph, pq[0] * k)), p + Vector3(0, ph * 0.5 - 0.05, 0)))
	elif shadows and d.has("top"):
		_cur_cards.append([d["top"], p + Vector3(0, 0.03 if d["kind"] == "layer" else 0.0, 0), k, flip, sw * sway_k > 0.01 and hgt > 3.1])      # (an extra's card lies just over its base's)
	var fr: float = float(d["footprint_r"]) * k
	if shadows and fr > 0.05 and hgt > 0.4 and not d.has("top") and d["kind"] != "layer" and not POLES.has(id):     # pictures with a top card cast their true shape
		var kind: String = d["kind"]
		var up: bool = kind == "tree" or (kind == "plant" and hgt > 2.0) or kind == "prop" and hgt > 1.4 and fr < 0.3
		if up:
			# a tree: crown cone from a third up (the trunk alone barely shades)
			var cr: float = maxf(fr * 3.2, hgt * 0.22) if kind == "tree" else fr
			var t := Transform3D(Basis.from_scale(Vector3(cr, hgt * 0.72, cr)), p + Vector3(0, hgt * 0.64, 0))
			_cur_sh["cone"].append(t)
		else:
			var t2 := Transform3D(Basis.from_scale(Vector3(fr, hgt, fr)), p - Vector3(0, 0.05, 0))
			_cur_sh["dome"].append(t2)
	_extras(lay, p, k, flip)


## the extras of what was just added (called by add)
func _extras(lay: Dictionary, p: Vector3, k: float, flip: bool) -> void:
	for e in lay.get("with", []):
		if has(e):
			add(e, p, k, flip, 1.0, {"plain": true})


func end_chunk() -> Node3D:
	var node := Node3D.new()
	node.name = "Chunk_%s" % str(_cur_key)
	for at in _cur:
		var list: Array = _cur[at]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _quad
		for e in list:
			if absf((e[1] as Color).r) > 0.01:
				mm.mesh = _quad_bend
				break
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
			mm.set_instance_custom_data(i, list[i][2])
		var real: String = String(at).get_slice("|", 0)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mats[real]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 40.0
		mi.set_meta("atlas", at)
		mi.set_meta("real_atlas", real)
		mi.set_meta("spots", _spots(list))
		node.add_child(mi)
		if close_r > 0.0 and _held_back.has(real) and not _atlas_on.get(real, false):
			mi.visible = false            # (laid while its pictures are let go for the close view: stream() shows it)
			mi.set_meta("far_off", true)
		elif not _need(real):
			mi.visible = false            # (its pictures are still being fetched: stream() shows it when they are in)
			mi.set_meta("far_off", true)
		if String(at).contains("|"):
			var cs: PackedStringArray = String(at).get_slice("|", 1).split(",")
			_cells.append([mi, (Vector2(float(cs[0]), float(cs[1])) + Vector2(0.5, 0.5)) * _split, real, null, "", mi.get_meta("spots")])
	if hmat != null:
		for kind in ["cone", "dome", "post"]:
			var ts: Array = _cur_sh[kind]
			if ts.is_empty():
				continue
			var mm2 := MultiMesh.new()
			mm2.transform_format = MultiMesh.TRANSFORM_3D
			mm2.mesh = _cone if kind == "cone" else (_dome if kind == "dome" else _post)
			mm2.instance_count = ts.size()
			for i in ts.size():
				mm2.set_instance_transform(i, ts[i])
			var sh := MultiMeshInstance3D.new()
			sh.multimesh = mm2
			sh.layers = 2
			sh.material_override = hmat
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(sh)
	if hmat != null:
		# Grigor 12-24 flight film (lag, 13,000-28,000 draws in a third of the frames over the forest): every tree's
		# top-down height card was its own MeshInstance, and the height buffer redraws them all each time its square
		# moves (all the time in flight). Cards of one picture now share one MultiMesh per chunk cell: one draw each.
		var groups := {}
		for cd in _cur_cards:
			var top: Dictionary = cd[0]
			var p3: Vector3 = cd[1]
			var gk := String(top["img"])
			if _split > 0.0:
				gk += "|%d,%d" % [floori(p3.x / _split), floori(p3.z / _split)]
			if not groups.has(gk):
				groups[gk] = []
			(groups[gk] as Array).append(cd)
		for gk in groups:
			var list: Array = groups[gk]
			var top0: Dictionary = list[0][0]
			var img := String(top0["img"])
			var centre := Vector2.ZERO
			for cd in list:
				centre += Vector2(cd[1].x, cd[1].z)
			centre /= float(list.size())
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			var paged := top0.has("rect")              # many pictures on one page: each card says which part is its own
			mm.use_colors = paged
			mm.mesh = _card_plane()
			mm.instance_count = list.size()
			var any_under := false
			for i2 in list.size():
				var cd: Array = list[i2]
				var top: Dictionary = cd[0]
				var sz := Vector2(top["size"][0], top["size"][1]) * float(cd[2])
				mm.set_instance_transform(i2, Transform3D(Basis.from_scale(Vector3(sz.x, 1.0, sz.y)), cd[1] + Vector3(0, CARD_UP, 0)))
				# a mirrored picture (flip) is mirrored across the camera's depth line: on the card that swaps x and z
				mm.set_instance_custom_data(i2, Color(float(top["range"]) * float(cd[2]), 1.0 if cd.size() > 3 and cd[3] else 0.0, 1.0 if cd.size() > 4 and cd[4] else 0.0, 0.0))
				if paged:
					mm.set_instance_color(i2, Color(top["rect"][0], top["rect"][1], top["rect"][2], top["rect"][3]))
			var cm := ShaderMaterial.new()
			cm.shader = SHIP_HEIGHT
			cm.set_shader_parameter("hb", load(img))
			cm.set_shader_parameter("inst", 1.0)
			cm.set_shader_parameter("paged", 1.0 if paged else 0.0)
			if _split > 0.0:
				_cells.append([null, centre, "", cm, img])
			var card := MultiMeshInstance3D.new()
			card.multimesh = mm
			card.layers = 2
			card.material_override = cm
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			card.extra_cull_margin = 40.0
			node.add_child(card)
			if under_on and _has_under(img):
				# the underside (G): its own cards under everything, seen only by the buffer's bottom pass (which keeps
				# the lowest surface per cell), so light passes under an arch's span or an awning
				var um := cm.duplicate() as ShaderMaterial
				um.set_shader_parameter("bottom", 1.0)
				if _split > 0.0:
					_cells.append([null, centre, "", um, img])
				var mmu := MultiMesh.new()
				mmu.transform_format = MultiMesh.TRANSFORM_3D
				mmu.use_custom_data = true
				mmu.use_colors = paged
				mmu.mesh = mm.mesh
				mmu.instance_count = list.size()
				for i2 in list.size():
					var t := mm.get_instance_transform(i2)
					t.origin.y = -3.4
					mmu.set_instance_transform(i2, t)
					var cc := mm.get_instance_custom_data(i2)
					cc.b = list[i2][1].y            # the underside card sits at -3.4: its picture's ground height rides here
					cc.a = 1.0
					mmu.set_instance_custom_data(i2, cc)
					if paged:
						mmu.set_instance_color(i2, mm.get_instance_color(i2))
				var ucard := MultiMeshInstance3D.new()
				ucard.multimesh = mmu
				ucard.layers = 2
				ucard.material_override = um
				ucard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ucard.extra_cull_margin = 40.0
				node.add_child(ucard)
	add_child(node)
	if _cur_key != null:
		chunks[_cur_key] = node
		obs[_cur_key] = _cur_obs
	_cur_obs = []
	_cur = {}
	_split = 0.0
	_cur_key = null
	return node


## where on the ground the pictures of a batch stand
static func _spots(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for e in list:
		var o: Vector3 = (e[0] as Transform3D).origin
		out.append(Vector2(o.x, o.z))
	return out


## is any of these within r of p? (a cell is 200 m wide: in the close view it is the pictures themselves that count)
static func _any_near(spots: PackedVector2Array, p: Vector2, r: float) -> bool:
	var rr := r * r
	for s in spots:
		if s.distance_squared_to(p) < rr:
			return true
	return false


var _under := {}
var under_on := true                # link under=0: no underside cards (the shadows before 12-23)


## does this top card carry an underside (G > 0 anywhere)? read once per picture
func _has_under(path: String) -> bool:
	if not _under.has(path):
		var img := MetalLook.picture(path)
		var any := false
		if img:
			if img.is_compressed():
				img.decompress()
			var w := img.get_width()
			var h := img.get_height()
			for y in range(0, h, 2):
				for x in range(0, w, 2):
					var c := img.get_pixel(x, y)
					if c.a > 0.5 and c.g > 0.012:
						any = true
						break
				if any:
					break
		_under[path] = any
	return _under[path]


## an atlas's pictures, loaded the first time something uses them (and again after stream() let them go)
## is this building style ("dune", "forest", "salt" ...) here to be drawn? Asks for its pack the first time. A style without
## a pack, or no style at all, is always here
func look_here(style: String) -> bool:
	return art_here("look_" + style)


## the same for any atlas that comes in a pack of its own
func art_here(atlas: String) -> bool:
	var a: Dictionary = lib["atlases"].get(atlas, {})
	return not a.has("pack") or OutfitPack.fetch(a["pack"], a["col"])


## a copy of an atlas's material that a few cards draw with: its pictures come and go with the atlas's own (12-31: the
## rockfall in the cave held the town's pictures, 14 MB, wherever he was)
var _twins := {}                    # atlas -> [ShaderMaterial, ...]

func twin(a: String) -> ShaderMaterial:
	var m := (mats[a] as ShaderMaterial).duplicate() as ShaderMaterial
	_twins[a] = _twins.get(a, []) + [m]
	return m


## are an atlas's pictures on its material? They are put there if they are in the game's files. (Grigor 01-01: "a lot of
## white squares on each of the new biomes": a land's pack was still on its way after a jump, the empty pictures counted
## as loaded and were never asked for again. A batch without pictures is hidden now, never drawn.)
## 01-02: a set of pictures read from the file when it was first needed stood the game still for 70 ms in the cloud (his phone's
## "slowest 109 ms"). Where there is time they are read beside the game: ask() starts it, come() says whether they are in,
## and the load() that follows finds them there. Not on the web, where there is only the one thread.
static var beside := OS.has_feature("threads")
static var beside_n := 0              # how many so far (tests)
var _asked := {}                     # path -> true while it is being read, or the picture itself


## the pictures the chunk being filled will want
func _cur_wants() -> Array:
	var out := []
	for at in _cur:
		var a := String(at).get_slice("|", 0)
		if mats.has(a) and lib["atlases"].has(a) and not _atlas_on.get(a, false) and art_here(a):
			out.append(lib["atlases"][a]["col"])
			out.append(lib["atlases"][a]["nh"])
	for cd in _cur_cards:
		out.append(String(cd[0]["img"]))
	return out


func ask(paths: Array) -> void:
	if not beside:
		return
	for f in paths:
		if not _asked.has(f) and not ResourceLoader.has_cached(f) and ResourceLoader.exists(f):
			if ResourceLoader.load_threaded_request(f) == OK:
				_asked[f] = true
				beside_n += 1


func come(paths: Array) -> bool:
	for f in paths:
		if _asked.get(f) is bool:
			if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return false
			_asked[f] = ResourceLoader.load_threaded_get(f)
	return true


## they are in use now (or no longer wanted): nothing is held here
func took(paths: Array) -> void:
	for f in paths:
		if _asked.get(f) is bool:
			ResourceLoader.load_threaded_get(f)
		_asked.erase(f)


func _need(a: String) -> bool:
	_atlas_idle[a] = 0.0
	if _atlas_on.get(a, false) or not mats.has(a) or not lib["atlases"].has(a):
		return true
	if not art_here(a) or not ResourceLoader.exists(lib["atlases"][a]["col"]):
		return false
	var m: ShaderMaterial = mats[a]
	m.set_shader_parameter("col", load(lib["atlases"][a]["col"]))
	m.set_shader_parameter("nh", load(lib["atlases"][a]["nh"]))
	for t in _twins.get(a, []):
		t.set_shader_parameter("col", m.get_shader_parameter("col"))
		t.set_shader_parameter("nh", m.get_shader_parameter("nh"))
	_atlas_on[a] = true
	took([lib["atlases"][a]["col"], lib["atlases"][a]["nh"]])
	return true


## these will not be wanted again soon: gone at the next look round unless something still uses them (ShipAloft: her rooms
## and the land below at once were 255 MB)
func done_with(list: Array) -> void:
	for a in list:
		if _atlas_on.get(a, false):
			_atlas_idle[a] = 99.0


## Grigor 12-23 (video memory 255-260 MB at Halden and the farm, budget 256): every atlas and every landmark's shadow
## card used to stay in video memory wherever he was, the forest's and the wreck's 1 km away included. Now the split
## chunk's cells show within reach (+ a margin), cards far away let their picture go, and an atlas nothing near has
## used for 8 s lets its pictures go too (loaded again, ahead of time, when he comes back within reach + 250 m).
## 12-31 close_r > 0: he is zoomed in where fine pictures wait (ZoomDetail): what stands further off than this (m) lets its
## pictures go to make room, and they come back one at a time as he zooms out or walks up to them
var close_r := 0.0
var close_more := {}                # atlas -> m: pictures far bigger than the spot they are laid at (a ship), held that much longer
var _held_back := {}                # atlas -> true: let go for the close view

func making_room() -> bool:
	return _held_back.keys().any(func(a): return _atlas_on.get(a, false))


var _stream_t := 0.0
var lead := 160.0                    # m past the reach where a set of pictures is fetched (valley_main)

## behind a dark screen (a jump): what stands at the new place is fetched now, all at once, not a set a quarter second
func hurry() -> void:
	_held_back.clear()
	_stream_t = 1.0


func stream(focus: Vector2, reach: float, dt: float) -> void:
	_stream_t += dt
	if _stream_t < 0.25:
		return
	dt = _stream_t
	_stream_t = 0.0
	if AppBuild.on():                 # an installed app has the room: nothing in reach is put away for a close view
		close_r = 0.0
		deep = false
		street = false
	var near_atlas := {}
	var let_go := {}
	for e in _cells:
		var d: float = (e[1] as Vector2).distance_to(focus)
		if e[0] != null:
			var mi: MultiMeshInstance3D = e[0]
			if not is_instance_valid(mi):
				continue
			var near: bool = d < reach + lead and (close_r <= 0.0 or _any_near(e[5], focus, close_r + float(close_more.get(e[2], 0.0))))
			mi.visible = near and (_atlas_on.get(e[2], false) or not _held_back.has(e[2]) and art_here(e[2]))
			if near or close_r <= 0.0 and d < reach + lead + 90.0:
				near_atlas[e[2]] = true
			elif beside and d < reach + lead + 170.0 and not _atlas_on.get(e[2], false) and lib["atlases"].has(e[2]) and art_here(e[2]):
				ask([lib["atlases"][e[2]]["col"], lib["atlases"][e[2]]["nh"]])
			elif close_r > 0.0 and _atlas_on.get(e[2], false):
				let_go[e[2]] = true
		elif e[3] != null:
			var cm: ShaderMaterial = e[3]
			var want: bool = d < reach + 200.0
			var has: bool = cm.get_shader_parameter("hb") != null
			if want and not has:
				cm.set_shader_parameter("hb", load(String(e[4])))
			elif not want and has and d > reach + 300.0:
				cm.set_shader_parameter("hb", null)
	for k in chunks:
		if out_of_sight.has(k):
			continue
		for c in chunks[k].get_children():
			if c is MultiMeshInstance3D and c.has_meta("real_atlas") and not String(c.get_meta("atlas")).contains("|"):
				var a: String = c.get_meta("real_atlas")
				# (01-01: a chunk that is never split counted as near wherever he went: one crate out of the town's pictures in
				# Lowhollow kept all of them, 30 MB with the desert's, in the phone on the far side of the planet)
				if not _any_near(c.get_meta("spots"), focus, close_r + float(close_more.get(a, 0.0)) if close_r > 0.0 else maxf(reach + lead + 90.0, 600.0)):
					if c.visible:
						c.visible = false
						c.set_meta("far_off", true)
					if close_r > 0.0 and _atlas_on.get(a, false):
						let_go[a] = true
					continue
				near_atlas[a] = true
				if c.has_meta("far_off") and _atlas_on.get(a, false):
					c.visible = true
					c.remove_meta("far_off")
	if close_cam != null:
		_look_close(near_atlas)
	_put_away(near_atlas)
	for a in let_go:
		if not near_atlas.has(a):
			_held_back[a] = true
	var one := false
	for a in near_atlas:
		if _held_back.has(a) and not _atlas_on.get(a, false):
			if one:
				continue                    # back out of the close view: one a tick, so the zoom never stands still for them
			one = true
		_need(a)
		_held_back.erase(a)
	for a in _atlas_on.keys():
		if not _atlas_on[a] or near_atlas.has(a):
			continue
		_atlas_idle[a] = float(_atlas_idle.get(a, 0.0)) + dt
		if _atlas_idle[a] > (120.0 if AppBuild.on() else (0.8 if street else 2.0) if away.has(a) else 0.5 if close_r > 0.0 else 8.0):
			var m: ShaderMaterial = mats[a]
			for t in [m] + _twins.get(a, []):
				t.set_shader_parameter("col", null)
				t.set_shader_parameter("nh", null)
			_atlas_on[a] = false


## 12-30 (his phone read 265 MB in Lowhollow, budget 256): deep under the rock nothing of the desert is to be seen, yet
## its pictures stayed in video memory. deep = the captain is well inside: the atlases no cave chunk uses are hidden
## and let go. They come back one at a time once he turns for the mouth, before he can see out.
const DEEP_KEEP := ["cave", "walkin", "camp"]      # chunks that may stand in the cave (by the start of their key)
var deep := false
## 12-31 the city street close up: walls all round, nothing of the desert in view. Its pictures (34 MB) make room for the
## street's fine ones (CityStreet._fine_tick), and come back the same way as he zooms out or walks for the edge
const STREET_KEEP := ["city", "walkin", "camp"]
var street := false
var away := {}                       # atlas -> true while it is put away

func _put_away(near_atlas: Dictionary) -> void:
	if deep or street:
		_back.clear()
		var stay := {}
		for k in chunks:
			if (DEEP_KEEP if deep else STREET_KEEP).any(func(s): return String(str(k)).begins_with(s)) and str(k) != "cave_out" and not lib["pieces"].has(str(k).trim_prefix("cave_")):
				for c in chunks[k].get_children():
					if c.has_meta("real_atlas"):
						stay[c.get_meta("real_atlas")] = true
		for a in mats:
			if lib["atlases"].has(a) and not stay.has(a):
				near_atlas.erase(a)
				if _atlas_on.get(a, false):
					away[a] = true
	elif close_cam != null:
		if not close_keep:
			_back.clear()
	elif not away.is_empty():
		# one picture a quarter second, so the walk out never stands still for them
		var a: String = "desert" if away.has("desert") else String(away.keys()[0])
		for o in away:
			if String(o) == _own_atlas:          # the ship he is about to step out of: before the land round her
				a = o
		if not near_atlas.has(a):            # (nothing near him uses it any more)
			away.erase(a)
			_back.clear()
		else:
			_back.append(load(lib["atlases"][a]["col" if _back.is_empty() else "nh"]))
		if _back.size() == 2:
			away.erase(a)
			near_atlas[a] = true
			_need(a)
			_back.clear()
	elif not _was_away:
		return
	_was_away = not away.is_empty()
	for k in chunks:
		for c in chunks[k].get_children():
			if c is MultiMeshInstance3D and c.has_meta("real_atlas"):
				if away.has(c.get_meta("real_atlas")):
					c.visible = false
					c.set_meta("put_away", true)
				elif c.has_meta("put_away"):
					c.remove_meta("put_away")
					if not String(c.get_meta("atlas")).contains("|"):      # (a split cell is shown by its distance)
						c.visible = true
	for a in away:
		near_atlas.erase(a)

var _was_away := false


## 12-31 (his phone read 255 and 265 MB inside the Brask, budget 256): he is in a ship's rooms with her roof off, the camera
## close. Her own outside picture is drawn nowhere then, and most of the land's pictures are of things far out of view: both
## go. Checked one set of pictures at a time; whatever comes within CLOSE_M of the view's edge is back before it is seen.
## close_cam = the camera while he is in there (valley_main), close_own = the chunk her room stands in for.
const CLOSE_M := 11.0
var close_cam: Camera3D = null
var close_own: Variant = null
var close_keep := false              # her own pictures stay (or come back) all the same
var _own_atlas := ""
var _close_at := {}                  # atlas -> [[place, box round it in m on the screen], ...] near enough to matter
var _close_turn := 0
var _close_size := 0.0

func look_close(cam: Camera3D, own: Variant) -> void:
	if AppBuild.on():
		cam = null
	if cam == close_cam and (cam == null or str(own) == str(close_own)):
		return
	close_cam = cam
	_close_at.clear()
	if cam == null:
		return
	close_own = own
	_own_atlas = ""
	_close_size = cam.size
	var stay := {}
	for k in chunks:
		var room_k: bool = String(str(k)).begins_with("walkin")
		if room_k or str(k) != str(own) and String(str(k)).begins_with("ship"):      # (the other ships have sight())
			for c in chunks[k].get_children():
				if c.has_meta("real_atlas"):
					stay[c.get_meta("real_atlas")] = true
	for k in obs:
		for o in obs[k]:
			var d: Dictionary = lib["pieces"][o[0]]
			var a: String = d["atlas"]
			if stay.has(a):
				continue
			if str(k) == str(own):
				if _own_atlas == "":         # (her body comes first; what moves on her may lie on another sheet)
					_own_atlas = a
				continue
			if not _close_at.has(a):
				_close_at[a] = []
			var p: Vector3 = o[1]
			if absf(p.x - cam.global_position.x) + absf(p.z - cam.global_position.z) > 900.0:
				continue
			var m: float = float(d["m_per_px"]) * float(o[2])
			var r := Vector2(float(d["rect"][2]), float(d["rect"][3])) * m
			_close_at[a].append([p, r])


## her roof is going back on: her pictures have to be there now
func own_back() -> void:
	if not away.has(_own_atlas):
		return
	away.erase(_own_atlas)
	_back.clear()
	_need(_own_atlas)
	for k in chunks:
		for c in chunks[k].get_children():
			if c.has_meta("put_away") and String(c.get_meta("real_atlas", "")) == _own_atlas:
				c.remove_meta("put_away")
				c.visible = true


func _look_close(near_atlas: Dictionary) -> void:
	if _own_atlas != "" and not _close_at.has(_own_atlas):
		if not close_keep:
			away[_own_atlas] = true
		elif away.has(_own_atlas):               # he is in the pilot's seat: she closes any moment, one picture at a time
			_back.append(load(lib["atlases"][_own_atlas]["col" if _back.is_empty() else "nh"]))
			if _back.size() >= 2:
				own_back()
	var win := get_viewport().get_visible_rect().size
	var half := Vector2(close_cam.size * 0.5 * win.x / maxf(win.y, 1.0), close_cam.size * 0.5)
	var inv := close_cam.global_transform.affine_inverse()
	var turn := _close_at.keys()
	if turn.is_empty():
		return
	if absf(close_cam.size - _close_size) < 1.0:      # (he is not pinching: one at a time will do)
		_close_turn = (_close_turn + 1) % turn.size()
		turn = [turn[_close_turn]]
	_close_size = close_cam.size
	for a in turn:
		var lim := CLOSE_M + (0.0 if away.has(a) else 4.0)
		var seen := false
		for e in _close_at[a]:
			var c: Vector3 = inv * (e[0] as Vector3)
			var r: Vector2 = e[1]
			if absf(c.x) < half.x + r.x + lim and absf(c.y) < half.y + r.y + lim:
				seen = true
				break
		if not seen:
			away[a] = true
			near_atlas.erase(a)
		elif away.has(a):
			away.erase(a)
var _back: Array = []                # the pictures of the one on its way back


## 12-31 (both his ships at Halden: the street read 241 MB of 256): a big thing standing about (a parked ship) keeps its
## pictures only while it is in the camera's view or about to be; its shadow card stays. soon = metres on the screen
## that count as about to be. In view they are there in the same frame, on the way in one picture at a time.
var out_of_sight := {}               # chunk key -> true
var _coming := {}                    # atlas -> its first picture, on the way in

func sight(key: Variant, cam: Camera3D, soon: float) -> void:
	if AppBuild.on() or deep or not away.is_empty() and close_cam == null or not chunks.has(key):
		return
	var win := get_viewport().get_visible_rect().size
	var half := Vector2(cam.size * 0.5 * win.x / maxf(win.y, 1.0), cam.size * 0.5)
	var inv := cam.global_transform.affine_inverse()
	var gap := INF                       # m on the screen from the view's edge to the nearest of its pictures
	for o in obs.get(key, []):
		var d: Dictionary = lib["pieces"][o[0]]
		var m: float = float(d["m_per_px"]) * float(o[2])
		var c: Vector3 = inv * (o[1] as Vector3)
		var box := Rect2(c.x - float(d["anchor"][0]) * m, c.y - (float(d["rect"][3]) - float(d["anchor"][1])) * m, float(d["rect"][2]) * m, float(d["rect"][3]) * m)
		gap = minf(gap, maxf(maxf(box.position.x - half.x, -half.x - box.end.x), maxf(box.position.y - half.y, -half.y - box.end.y)))
	if out_of_sight.has(key):
		if gap > soon:
			for c in chunks[key].get_children():      # (hidden once the pictures are gone: a card without them would be drawn)
				if c.has_meta("real_atlas") and not _atlas_on.get(c.get_meta("real_atlas"), false):
					c.visible = false
			return
		for c in chunks[key].get_children():
			if not c.has_meta("real_atlas"):
				continue
			var a: String = c.get_meta("real_atlas")
			if gap > 1.0 and not _atlas_on.get(a, false) and not _coming.has(a):
				_coming[a] = load(lib["atlases"][a]["col"])
				return
			_need(a)
			_coming.erase(a)
			c.visible = true
		out_of_sight.erase(key)
	elif gap > soon + 6.0:
		out_of_sight[key] = true


func _card_plane() -> PlaneMesh:
	if _card_pl == null:
		_card_pl = PlaneMesh.new()
		_card_pl.size = Vector2(1, 1)
	return _card_pl


func drop_chunk(key: Variant) -> void:
	if chunks.has(key):
		chunks[key].queue_free()
		chunks.erase(key)
	out_of_sight.erase(key)
	obs.erase(key)


func count() -> int:
	var n := 0
	for k in chunks:
		for c in chunks[k].get_children():
			if c is MultiMeshInstance3D and c.layers == 1:
				n += c.multimesh.instance_count
	return n
