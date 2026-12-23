class_name PixelPieces
extends Node3D
## Pixel pivot: the shared library pieces (pixel/atlas/pieces.json) drawn in batches. Pieces are placed per chunk
## (begin_chunk / add / end_chunk): one MultiMesh per atlas per chunk = a couple of draws for hundreds of plants, and
## the whole chunk is dropped when it leaves the view. Each piece also gets a simple stand-in shape (cone for upright
## things, dome for mounds) in the global height buffer (render layer 2), so it casts real sun and lamp shadows.

const SHADER := preload("res://pixel/piece.gdshader")
const SHADER_CUT := preload("res://pixel/piece_cut.gdshader")     # walk-in cutaway pictures (true per-pixel depth)
const COS_P := 0.81915
const SHIP_HEIGHT := preload("res://pixel/ship_height.gdshader")

var lib := {}
var mats := {}                   # atlas name -> ShaderMaterial
var hmat: Material               # height buffer material (HeightField.material)
var chunks := {}                 # key -> Node3D
var _quad: QuadMesh
var _cone: Mesh
var _dome: Mesh
var _post: Mesh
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
	# town and outpost buildings (blender/pixel_town/town.py): own atlas, AO baked in, window glow in nh alpha
	if FileAccess.file_exists("res://pixel/town/town_pieces.json"):
		var tw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/town/town_pieces.json"))
		for id in tw["pieces"]:
			lib["pieces"][id] = tw["pieces"][id]
		for at in tw["atlases"]:
			lib["atlases"][at] = tw["atlases"][at]
	# ships baked by tools/bake_ship_sprite.gd: one picture each (their own atlas)
	if FileAccess.file_exists("res://pixel/ships/ships.json"):
		var ships: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/ships/ships.json"))
		for id in ships:
			var d: Dictionary = ships[id]
			lib["pieces"][id] = d
			lib["atlases"][id] = {"col": "res://pixel/ships/%s_col.png" % id, "nh": "res://pixel/ships/%s_nh.png" % id, "size": [d["rect"][2], d["rect"][3]]}
	for a in lib["atlases"]:
		var m := ShaderMaterial.new()
		m.shader = SHADER_CUT if str(a).ends_with("_cut") else SHADER
		m.set_shader_parameter("col", load(lib["atlases"][a]["col"]))
		m.set_shader_parameter("nh", load(lib["atlases"][a]["nh"]))
		mats[a] = m
	_quad = QuadMesh.new()
	_quad.size = Vector2(1, 1)
	_quad.center_offset = Vector3(0, 0.5, 0)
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


func begin_chunk(key: Variant) -> void:
	_cur_key = key
	_cur = {}
	_cur_sh = {"cone": [], "dome": [], "post": []}
	_cur_cards = []
	_cur_obs = []


## put a piece on the ground point p. k scales it (0.8..1.2 for variety), flip mirrors it, sway_k scales its sway.
func add(id: String, p: Vector3, k := 1.0, flip := false, sway_k := 1.0) -> void:
	var d: Dictionary = lib["pieces"].get(id, {})
	if d.is_empty():
		return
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
	var custom := Color(float(r[0]) / sz[0], float(r[1]) / sz[1], float(r[2]) / sz[0], float(r[3]) / sz[1])
	var hgt: float = float(d["height_m"]) * k
	var colr := Color(float(d["sway"]) * sway_k, randf(), anchor, clampf(hgt / 64.0, 0.0, 1.0))
	if not _cur.has(at):
		_cur[at] = []
	_cur[at].append([Transform3D(b, o), colr, custom])
	_cur_obs.append([id, p, k, at, _cur[at].size() - 1])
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
		_cur_cards.append([d["top"], p, k, flip])
	var fr: float = float(d["footprint_r"]) * k
	if shadows and fr > 0.05 and hgt > 0.4 and not d.has("top") and not POLES.has(id):     # pictures with a top card cast their true shape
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
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
			mm.set_instance_custom_data(i, list[i][2])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mats[at]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 40.0
		mi.set_meta("atlas", at)
		node.add_child(mi)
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
		for cd in _cur_cards:
			var top: Dictionary = cd[0]
			var pl := PlaneMesh.new()
			pl.size = Vector2(top["size"][0], top["size"][1]) * cd[2]
			var cm := ShaderMaterial.new()
			cm.shader = SHIP_HEIGHT
			cm.set_shader_parameter("hb", load(top["img"]))
			cm.set_shader_parameter("y0", cd[1].y)
			cm.set_shader_parameter("range", float(top["range"]) * cd[2])
			# a mirrored picture (flip) is mirrored across the camera's depth line: on the card that swaps x and z
			cm.set_shader_parameter("flip_xz", 1.0 if cd.size() > 3 and cd[3] else 0.0)
			var card := MeshInstance3D.new()
			card.mesh = pl
			card.layers = 2
			card.material_override = cm
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			card.position = cd[1] + Vector3(0, 22.0, 0)
			node.add_child(card)
			if under_on and _has_under(String(top["img"])):
				# the underside (G): its own card under everything, seen only by the buffer's bottom pass (which keeps
				# the lowest surface per cell), so light passes under an arch's span or an awning
				var um := cm.duplicate() as ShaderMaterial
				um.set_shader_parameter("bottom", 1.0)
				var ucard := MeshInstance3D.new()
				ucard.mesh = pl
				ucard.layers = 2
				ucard.material_override = um
				ucard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ucard.position = Vector3(cd[1].x, -3.4, cd[1].z)
				node.add_child(ucard)
	add_child(node)
	if _cur_key != null:
		chunks[_cur_key] = node
		obs[_cur_key] = _cur_obs
	_cur_obs = []
	_cur = {}
	_cur_key = null
	return node


var _under := {}
var under_on := true                # link under=0: no underside cards (the shadows before 12-23)


## does this top card carry an underside (G > 0 anywhere)? read once per picture
func _has_under(path: String) -> bool:
	if not _under.has(path):
		var tex: Texture2D = load(path)
		var img := tex.get_image() if tex else null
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


func drop_chunk(key: Variant) -> void:
	if chunks.has(key):
		chunks[key].queue_free()
		chunks.erase(key)
	obs.erase(key)


func count() -> int:
	var n := 0
	for k in chunks:
		for c in chunks[k].get_children():
			if c is MultiMeshInstance3D and c.layers == 1:
				n += c.multimesh.instance_count
	return n
