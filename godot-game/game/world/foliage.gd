extends Node3D
class_name Foliage
## The biome kit in the world: every plant, rock and cliff piece is an instance of a kit mesh (MultiMesh per
## 32 m chunk, so only what is on screen is drawn). Plants move in the kit shader: wind sway comes from the
## weather globals, a bush parts around anyone inside it (movers), and keeps rustling for a moment after.
## Also the record the cover rules read: where every bush is, how tall and how dense.

const KIT := preload("res://shaders/kit.gdshader")
const KIT_PLANT := preload("res://shaders/kit_plant.gdshader")
const KIT_CARD := preload("res://shaders/kit_card.gdshader")
const PLANT_SHADOW := preload("res://shaders/plant_shadow.gdshader")
## Shadow tiers (2026-12-14): kinds in PAINTED_SHADOW lay a painted contact shadow cut from their card (tier 1) and
## stay OUT of the height buffer; other casting kinds (rocks, trees) stay in it and bake with the world (tier 2).
## A place can change the list (e.g. the forest: firs painted too) before commit().
var painted_shadow := ["bush", "stiff", "cactus"]
var shadow_mat: ShaderMaterial
const CARDS := "res://places/halden/kit/cards/"
## pixel rule (performance round 1, 2026-12-13): a plant group draws as its full mesh while it is at least CARD_PX
## render pixels tall, as a painted card below that, and melts into the ground tint below MELT_PX (1.5 px: specks still read). Bushes, grass and
## yucca within NEAR_M of the captain always stay full meshes (hiding and shaking stay exactly as they are).
const CARD_PX := 40.0
const MELT_PX := 1.5
const NEAR_M := 10.0
const CHUNK := 32.0            # was 64 m: smaller chunks = far fewer off-screen leaves drawn (2026-12-13 lag check)
const CELL := 4.0
const ROCK_CHUNK := 96.0
const CARD_CHUNK := 96.0
const CLUTTER_MELT_PX := 3.0     # a twig patch melts while its patch is under 3 px (specks no longer read)
## kind -> [sway, flutter, part, casts a shadow, lift]
const KINDS := {
	"rock": [0.0, 0.0, 0.0, true, 0.0], "clutter": [0.0, 0.0, 0.0, false, 0.0],
	"bush": [0.16, 1.0, 1.0, true, 2.6], "grass": [0.30, 0.6, 1.0, false, 1.6], "stiff": [0.05, 0.3, 0.4, true, 3.2],
	"cactus": [0.006, 0.0, 0.0, true, 1.8], "tree": [0.03, 1.3, 0.0, true, 8.5], "deadtree": [0.012, 0.0, 0.0, true, 8.5],
}

var lib: MeshLibrary
var meta: Dictionary
var info := {}                  # mesh name -> {mesh, rad, h}
var mats := {}
var bushes: Array = []          # {pos, r, h, dens, mm, idx, shake, push, phase, name}
var blockers: Array = []        # rocks that block sight: {pos, r, h}
var movers: Array = []          # Node3D
var _pending := {}
var _grid := {}
var _active := {}
var _prev := {}
# pixel rule
var lod_on := true               # lod=0 on the link: everything full, plant turns not snapped (the "before")
var lod_card_px := CARD_PX
var melt_rocks := false          # true on the streamed planet's mid chunks: rocks melt with the clutter rule (3 px) instead of staying full
static var quality_k := 1.0           # the quality governor (round B) pushes painted cards closer when the phone struggles
var camera: Camera3D
var focus: Node3D               # the captain: bushes round him stay full meshes
var groups: Array = []          # {mi, rep, c: Vector2i, near: bool, card: bool}
var card_mis: Array = []
var card_mat: ShaderMaterial
var _card_idx := {}             # mesh name -> plant index in the card atlas
var _card_turns := 8
var _cards := {}                # chunk Vector2i -> {xf: [], cd: []}
var _lod_key := Vector4(-1, -1, -1, -1)
var _lod_near := Vector4(0, 0, -1, -1)
var cover_rect := Rect2()        # set by the place: the cover map (melted plants' colour in the ground) covers this
var cover_material: ShaderMaterial
var _mean := {}                 # mesh name -> painted mean colour (linear)
var mesh_mats := {}             # mesh name -> material that replaces its kind's (a place's own shader, e.g. forest trees)
## per-rock land colour (planet streaming): rock_biome.call(x, z) names the land under each rock, rock_tints maps that land to
## Vector4(tint rgb, mix). Without it every rock in a chunk takes the chunk's one tint (a 255 m chunk spans several lands).
var rock_biome: Callable
var rock_tints := {}
var _rock_mats := {}


func _init() -> void:
	# lighter plant meshes (tools/lighten_kit.gd, about a third of the triangles); kit=full on the link = originals
	var lite := "res://places/halden/kit/halden_kit_lite.res"
	lib = load(lite if ResourceLoader.exists(lite) and not OS.get_cmdline_user_args().has("kit=full") else "res://places/halden/kit/halden_kit.res")
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://places/halden/kit/halden_kit.json"))
	var by_name := {}
	for id in lib.get_item_list():
		by_name[lib.get_item_name(id)] = lib.get_item_mesh(id)
	for key in meta:
		for m in meta[key]:
			info[m["name"]] = {"mesh": by_name[m["name"]], "rad": float(m["rad"]), "h": float(m["ext"][1])}
	for k in KINDS:
		var sm := ShaderMaterial.new()
		sm.shader = KIT_PLANT if KINDS[k][0] > 0.0 and not OS.get_cmdline_user_args().has("opaque=1") else KIT
		if KINDS[k][0] > 0.0:
			sm.render_priority = 104
		sm.set_shader_parameter("sway", KINDS[k][0])
		sm.set_shader_parameter("flutter", KINDS[k][1])
		sm.set_shader_parameter("part", KINDS[k][2])
		sm.set_shader_parameter("lift", KINDS[k][4])
		sm.set_shader_parameter("give", {"grass": 1.0, "bush": 0.32, "stiff": 0.15, "cactus": 0.02, "tree": 0.0, "deadtree": 0.0}.get(k, 0.0))
		if k == "rock":
			sm.set_shader_parameter("rock_paint_on", 1.0)    # cave-test sandstone (kit_shade.rock_paint)
		mats[k] = sm
	var args := OS.get_cmdline_user_args()
	if args.has("lod=0"):
		lod_on = false
	for a in args:
		if a.begins_with("lodpx="):
			lod_card_px = float(a.substr(6))
	if lod_on and FileAccess.file_exists(CARDS + "cards.json"):
		_load_cards()


func _load_cards() -> void:
	var cj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CARDS + "cards.json"))
	_card_turns = int(cj["turns"])
	var arr := PackedVector4Array()
	arr.resize(64)
	var i := 0
	for pl in cj["plants"]:
		_card_idx[pl["name"]] = i
		arr[i] = Vector4(pl["size"], pl["off_r"], pl["off_u"], pl["hscale"])
		i += 1
	card_mat = ShaderMaterial.new()
	card_mat.shader = KIT_CARD
	card_mat.render_priority = 104
	card_mat.set_shader_parameter("card_paint", load(CARDS + "paint.png"))
	card_mat.set_shader_parameter("card_form", load(CARDS + "form.png"))
	card_mat.set_shader_parameter("cards", arr)
	card_mat.set_shader_parameter("grid", Vector3(cj["cols"], cj["rows"], cj["cell"]))
	card_mat.set_shader_parameter("chunk", CHUNK)
	card_mat.set_shader_parameter("sway", 0.16)
	shadow_mat = ShaderMaterial.new()
	shadow_mat.shader = PLANT_SHADOW
	shadow_mat.render_priority = 103
	shadow_mat.set_shader_parameter("card_paint", load(CARDS + "paint.png"))
	shadow_mat.set_shader_parameter("cards", arr)
	shadow_mat.set_shader_parameter("grid", Vector3(cj["cols"], cj["rows"], cj["cell"]))


## the land's plant colour: one multiplier on every plant mesh and on the painted cards (rocks keep their own rock_tint)
func set_plant_tint(t: Vector3) -> void:
	for k in mats:
		if k != "rock":
			mats[k].set_shader_parameter("plant_tint", t)
	if card_mat != null:
		card_mat.set_shader_parameter("plant_tint", t)


## the rock material for one land: the chunk's rock material with that land's tint (cached, shared by every rock on that land)
func _rock_mat(land: StringName, kind: String) -> ShaderMaterial:
	if not rock_tints.has(land):
		return mats[kind]
	var ck := "%s|%s" % [land, kind]
	if not _rock_mats.has(ck):
		var m: ShaderMaterial = mats[kind].duplicate()
		var rt: Vector4 = rock_tints[land]
		m.set_shader_parameter("rock_tint", Vector3(rt.x, rt.y, rt.z))
		if kind == "rock":
			m.set_shader_parameter("rock_mix", rt.w)
		else:
			m.set_shader_parameter("stone_mix", rt.w * 0.85)    # chips: a touch less than the boulders, so they still read as loose stones
		_rock_mats[ck] = m
	return _rock_mats[ck]


## names of the kit variants under a key such as "plant:sage:live" or "rock:boulderM"
func variants(key: String) -> Array:
	var out := []
	for m in meta.get(key, []):
		out.append(m["name"])
	return out


## adds a mesh built elsewhere (a place's greybox stand-ins, a palette swap of a kit piece) under a kit key, so the
## scatter, cover, height buffer and pixel rule treat it like any kit piece. Its vertex colours follow the kit rule
## (rgb = paint, a = leafiness). Forest round 1 (places/forest/forest_kit.gd) uses it.
func register_mesh(key: String, mesh_name: String, mesh: Mesh) -> void:
	var ab := mesh.get_aabb()
	var rad := maxf(maxf(absf(ab.position.x), absf(ab.end.x)), maxf(absf(ab.position.z), absf(ab.end.z)))
	info[mesh_name] = {"mesh": mesh, "rad": rad, "h": ab.end.y}
	if not meta.has(key):
		meta[key] = []
	meta[key].append({"name": mesh_name, "rad": rad, "ext": [ab.size.x, ab.end.y, ab.size.z]})


## full = a hand-made landmark (Wren): never swapped for a card or melted
func add(mesh_name: String, pos: Vector3, yaw: float, scl: float, kind: String, dens := 0.0, sight_block := false, full := false) -> void:
	# rocks and ground clutter are cheap in triangles but many in draw calls: they group in 96 m blocks (round 1)
	var csz := CHUNK if KINDS[kind][0] > 0.0 else ROCK_CHUNK
	var cx := int(floor(pos.x / csz))
	var cz := int(floor(pos.z / csz))
	var land := &""
	# stone takes the colour of the land it lies on: rocks, and the pebble and flat-stone chips (twigs and branches stay wood)
	var stone := kind == "rock" or (kind == "clutter" and (mesh_name.begins_with("pebbles") or mesh_name.begins_with("flatstones")))
	if stone and not full and rock_biome.is_valid():
		land = rock_biome.call(pos.x, pos.z)
	var key := "%d,%d|%s|%s%s|%s" % [cx, cz, mesh_name, kind, "|L" if full else "", land]
	if not _pending.has(key):
		_pending[key] = {"mesh": mesh_name, "kind": kind, "xf": [], "bush": [], "turn": [], "c": Vector2i(cx, cz), "full": full, "land": land}
	var turn := -1
	if card_mat and not full and KINDS[kind][0] > 0.0 and _card_idx.has(mesh_name):
		# plants stand at one of the 8 baked turns, so mesh and card show exactly the same plant
		turn = posmod(roundi(yaw / (TAU / _card_turns)), _card_turns)
		yaw = turn * TAU / _card_turns
	_pending[key]["turn"].append(turn)
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scl)
	_pending[key]["xf"].append(Transform3D(b, pos))
	var inf: Dictionary = info[mesh_name]
	if dens > 0.0:
		bushes.append({"pos": pos, "r": maxf(inf["rad"] * scl * 0.85, 0.45), "h": inf["h"] * scl, "dens": dens, "mm": null, "idx": 0,
			"shake": 0.0, "push": Vector2.ZERO, "phase": randf(), "name": mesh_name.get_slice("_", 0)})
		_pending[key]["bush"].append(bushes.size() - 1)
		var cell := Vector2i(int(floor(pos.x / CELL)), int(floor(pos.z / CELL)))
		if not _grid.has(cell):
			_grid[cell] = []
		_grid[cell].append(bushes.size() - 1)
	else:
		_pending[key]["bush"].append(-1)
	if sight_block:
		blockers.append({"pos": pos, "r": inf["rad"] * scl * 0.8, "h": inf["h"] * scl})


## builds the MultiMeshes; casters get a twin on render layer 2 for the global height buffer
func commit(hf: HeightField) -> void:
	for key in _pending:
		var p: Dictionary = _pending[key]
		var kind: String = p["kind"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = KINDS[kind][2] > 0.0
		mm.use_colors = mm.use_custom_data      # the Compatibility renderer loses vertex colours with custom data alone
		mm.mesh = info[p["mesh"]]["mesh"]
		mm.instance_count = p["xf"].size()
		for i in p["xf"].size():
			mm.set_instance_transform(i, p["xf"][i])
			if mm.use_custom_data:
				mm.set_instance_custom_data(i, Color(0, 0, 0, 1.0))
				mm.set_instance_color(i, Color.WHITE)
			var bi: int = p["bush"][i]
			if bi >= 0:
				bushes[bi]["mm"] = mm
				bushes[bi]["idx"] = i
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mesh_mats.get(p["mesh"], _rock_mat(p["land"], kind) if p["land"] != &"" else mats[kind])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		# pixel rule: how tall this group stands on screen per pixel-per-metre (mean of its plants)
		var inf: Dictionary = info[p["mesh"]]
		var rep := 0.0
		for xf: Transform3D in p["xf"]:
			rep += xf.basis.x.length()
		rep /= float(p["xf"].size())
		var card: bool = p["turn"][0] >= 0
		if p["full"]:
			rep = -1.0
		elif kind == "clutter":
			rep *= inf["rad"]                        # twigs and pebbles read as specks across the patch: keep them while the patch is 3+ px
		elif KINDS[kind][0] > 0.0:
			rep *= maxf(inf["h"], inf["rad"] * 1.6)
		elif melt_rocks and kind == "rock":
			rep *= inf["rad"] * 2.0                  # the mid ring of the streamed planet: a boulder melts while it is under ~3 px
		else:
			rep = -1.0                               # rocks and cliffs: always full (round 1)
		groups.append({"mi": mi, "rep": rep, "c": p["c"], "near": KINDS[kind][2] > 0.0, "card": card})
		if card:
			# cards are 4 corners each: they group in 96 m blocks (fewer draw calls), the shader still decides per plant
			var cc := Vector2i(int(floor(p["xf"][0].origin.x / CARD_CHUNK)), int(floor(p["xf"][0].origin.z / CARD_CHUNK)))
			if not _cards.has(cc):
				_cards[cc] = {"xf": [], "cd": [], "sh": []}
			var pi: int = _card_idx[p["mesh"]]
			for i in p["xf"].size():
				var xf: Transform3D = p["xf"][i]
				var s := xf.basis.x.length()
				_cards[cc]["xf"].append(Transform3D(Basis().scaled(Vector3.ONE * s), xf.origin))
				_cards[cc]["cd"].append(Color(pi * _card_turns + p["turn"][i], rep, 1.0 if KINDS[kind][2] > 0.0 else 0.0, KINDS[kind][4]))
				_cards[cc]["sh"].append(KINDS[kind][3] and kind in painted_shadow)
		var painted: bool = card and kind in painted_shadow and shadow_mat != null
		if KINDS[kind][3] and hf and not painted and not OS.get_cmdline_user_args().has("notwin=1"):
			var tw := MultiMeshInstance3D.new()
			tw.multimesh = mm
			tw.layers = 2
			tw.material_override = hf.material
			tw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(tw)
	_build_cover()
	_pending.clear()
	_build_cards()


## painted mean colour of a kit mesh, as the plant reads from far away (linear, a bit darker for its own shade)
func _mean_colour(name: String, plant: bool) -> Color:
	if _mean.has(name):
		return _mean[name]
	var cols: PackedColorArray = info[name]["mesh"].surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var acc := Vector3.ZERO
	for c in cols:
		var a := Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2))
		if plant:
			var l := a.dot(Vector3(0.3, 0.55, 0.15))
			a = (Vector3(l, l, l).lerp(a, 1.3) * 1.2).clamp(Vector3.ZERO, Vector3.ONE)
		acc += a
	acc /= maxf(cols.size(), 1)
	var out := Color(acc.x, acc.y, acc.z) * (0.72 if plant else 0.85)
	_mean[name] = out
	return out


## melt layer: every plant and twig patch lays its mean colour into a 1.25 m ground map, weighted by its footprint
func _build_cover() -> void:
	if cover_rect.size.x <= 0.0 or cover_material == null:
		return
	var n := 512
	var tx := cover_rect.size.x / n
	var col := PackedVector3Array()
	col.resize(n * n)
	var cov := PackedFloat32Array()
	cov.resize(n * n)
	var rep := PackedFloat32Array()
	rep.resize(n * n)
	for key in _pending:
		var p: Dictionary = _pending[key]
		var kind: String = p["kind"]
		var plant: bool = KINDS[kind][0] > 0.0
		if p["full"] or not (plant or kind == "clutter"):
			continue
		var inf: Dictionary = info[p["mesh"]]
		var mc := _mean_colour(p["mesh"], plant)
		var cv := Vector3(mc.r, mc.g, mc.b)
		for xf: Transform3D in p["xf"]:
			var s := xf.basis.x.length()
			var r: float = inf["rad"] * s * (0.75 if plant else 0.6)
			var w: float = 0.9 if plant else 0.35
			var size: float = s * (maxf(inf["h"], inf["rad"] * 1.6) if plant else inf["rad"])
			var cx := (xf.origin.x - cover_rect.position.x) / tx
			var cz := (xf.origin.z - cover_rect.position.y) / tx
			var rr := maxf(r / tx, 0.5)
			var total := w * PI * rr * rr          # texels of cover this plant brings
			var cells := []
			var wsum := 0.0
			for j in range(int(floor(cz - rr - 1)), int(ceil(cz + rr + 1)) + 1):
				for i in range(int(floor(cx - rr - 1)), int(ceil(cx + rr + 1)) + 1):
					if i < 0 or j < 0 or i >= n or j >= n:
						continue
					var d := Vector2(i + 0.5 - cx, j + 0.5 - cz).length()
					var k := clampf(1.0 - d / (rr + 0.7), 0.0, 1.0)
					if k > 0.0:
						cells.append([j * n + i, k])
						wsum += k
			for c in cells:
				var a: float = total * c[1] / wsum
				cov[c[0]] += a
				col[c[0]] += cv * a
				rep[c[0]] += size * a
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var simg := Image.create(n, n, false, Image.FORMAT_L8)
	for j in n:
		for i in n:
			var k := j * n + i
			var a := cov[k]
			if a <= 0.0:
				img.set_pixel(i, j, Color(0, 0, 0, 0))
				simg.set_pixel(i, j, Color(1, 1, 1))
				continue
			var c := col[k] / a
			img.set_pixel(i, j, Color(c.x, c.y, c.z, clampf(a, 0.0, 1.0) * 0.85))
			simg.set_pixel(i, j, Color(rep[k] / a / 4.0, 0, 0))
	cover_material.set_shader_parameter("cover_map", ImageTexture.create_from_image(img))
	cover_material.set_shader_parameter("cover_size", ImageTexture.create_from_image(simg))
	cover_material.set_shader_parameter("cover_rect", Vector4(cover_rect.position.x, cover_rect.position.y, cover_rect.size.x, 1.0 if lod_on else 0.0))


## one card MultiMesh per chunk: every card-able plant in it, a 4-corner quad each (the shader places and hides them)
func _build_cards() -> void:
	if card_mat == null:
		return
	var quad := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 2, 0), Vector3(1, 2, 0), Vector3(-1, 0, 0), Vector3(1, 0, 0)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2])
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	quad.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 9, 10))   # the shader draws the card up to ~5 m round its base
	for c in _cards:
		var d: Dictionary = _cards[c]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = quad
		mm.instance_count = d["xf"].size()
		for i in d["xf"].size():
			mm.set_instance_transform(i, d["xf"][i])
			mm.set_instance_custom_data(i, d["cd"][i])
			mm.set_instance_color(i, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = card_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Cards_%d_%d" % [c.x, c.y]
		add_child(mi)
		card_mis.append(mi)
		# tier 1 shadows: one painted shadow quad per casting plant in this block
		var n := 0
		for f in d["sh"]:
			if f:
				n += 1
		if n > 0 and shadow_mat:
			var sq := ArrayMesh.new()
			var sa := []
			sa.resize(Mesh.ARRAY_MAX)
			sa[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1)])
			sa[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
			sa[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2])
			sq.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa)
			sq.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 30, 80))
			var sm := MultiMesh.new()
			sm.transform_format = MultiMesh.TRANSFORM_3D
			sm.use_custom_data = true
			sm.use_colors = true
			sm.mesh = sq
			sm.instance_count = n
			var k := 0
			for i in d["xf"].size():
				if d["sh"][i]:
					sm.set_instance_transform(k, d["xf"][i])
					sm.set_instance_custom_data(k, d["cd"][i])
					sm.set_instance_color(k, Color.WHITE)
					k += 1
			var smi := MultiMeshInstance3D.new()
			smi.multimesh = sm
			smi.material_override = shadow_mat
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			smi.name = "Shadows_%d_%d" % [c.x, c.y]
			add_child(smi)
	_cards.clear()


## render pixels per metre on screen right now (orthographic camera: screen height in metres = camera.size)
func pixels_per_metre() -> float:
	if camera == null:
		return 20.0
	var vp := get_viewport()
	return vp.size.y * vp.scaling_3d_scale / maxf(camera.size, 0.1)


## the pixel rule, run every frame: cheap unless the zoom or the captain's chunk changed
func update_lod() -> void:
	var ppm := pixels_per_metre()
	var near := Vector4(0, 0, -1, -1)
	if focus and is_instance_valid(focus):
		var p := focus.global_position
		near = Vector4(floor((p.x - NEAR_M) / CHUNK), floor((p.z - NEAR_M) / CHUNK), floor((p.x + NEAR_M) / CHUNK), floor((p.z + NEAR_M) / CHUNK))
	var on := lod_on and card_mat != null
	RenderingServer.global_shader_parameter_set("lod_px", Vector4(ppm, lod_card_px * quality_k, MELT_PX, 1.0 if on else 0.0))
	# the ground detail's own pixel scale: screen pixels per metre at the 3 px art size, NOT the render size, so a quality step
	# (render at 85 %) or a pixel-size switch does not make the cracks and stones fade in and out at a fixed zoom (Grigor 12-18)
	if camera != null:
		RenderingServer.global_shader_parameter_set("ground_px", float(get_viewport().size.y) / 3.0 / maxf(camera.size, 0.1))
	RenderingServer.global_shader_parameter_set("lod_near", near)
	var key := Vector4(snappedf(ppm, 0.01), lod_card_px * quality_k, 1.0 if on else 0.0, 0.0)
	if key == _lod_key and near == _lod_near:
		return
	_lod_key = key
	_lod_near = near
	for g in groups:
		var show := true
		if on and g["rep"] > 0.0:
			var px: float = g["rep"] * ppm
			var is_near: bool = g["near"] and g["c"].x >= near.x and g["c"].x <= near.z and g["c"].y >= near.y and g["c"].y <= near.w
			show = is_near or px >= (lod_card_px * quality_k if g["card"] else CLUTTER_MELT_PX)
		g["mi"].visible = show
	for mi in card_mis:
		mi.visible = on


## what the pixel rule does right now (TEST > SPEED readout)
func lod_counts() -> Dictionary:
	var full := 0
	var hidden := 0
	for g in groups:
		if g["mi"].visible:
			full += g["mi"].multimesh.instance_count
		else:
			hidden += g["mi"].multimesh.instance_count
	return {"full": full, "swapped": hidden, "ppm": pixels_per_metre()}


func add_mover(n: Node3D) -> void:
	movers.append(n)


func bushes_near(pos: Vector3, radius: float) -> Array:
	var out := []
	var c0 := Vector2i(int(floor((pos.x - radius) / CELL)), int(floor((pos.z - radius) / CELL)))
	var c1 := Vector2i(int(floor((pos.x + radius) / CELL)), int(floor((pos.z + radius) / CELL)))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for bi in _grid.get(Vector2i(cx, cz), []):
				var b: Dictionary = bushes[bi]
				if Vector2(b["pos"].x - pos.x, b["pos"].z - pos.z).length() < radius + b["r"]:
					out.append(bi)
	return out


## shakes the bushes around a point (dust devils, landing wash, a thrown rock)
func shake_at(pos: Vector3, radius: float, amount: float, dir := Vector2.ZERO) -> void:
	for bi in bushes_near(pos, radius):
		var b: Dictionary = bushes[bi]
		b["shake"] = maxf(b["shake"], amount)
		if dir != Vector2.ZERO:
			b["push"] = dir
		_active[bi] = true


## how much the plants around a point are still rustling from being walked through (0..1)
func rustle_level(pos: Vector3) -> float:
	# what a watcher can see: how hard the bush shakes and how much of it moves
	var r := 0.0
	for bi in bushes_near(pos, 0.6):
		var b: Dictionary = bushes[bi]
		r = maxf(r, b["shake"] * (0.4 + 0.6 * clampf(b.get("rad", 1.0) / 1.6, 0.0, 1.0)))
	return r


func _process(delta: float) -> void:
	update_lod()
	for i in 4:
		var v := Vector4(0, 0, 0, 0)
		if i < movers.size() and is_instance_valid(movers[i]):
			var p: Vector3 = movers[i].global_position
			v = Vector4(p.x, p.y, p.z, 0.6)
		RenderingServer.global_shader_parameter_set("mov%d" % i, v)
	for m in movers:
		if not is_instance_valid(m):
			continue
		var p: Vector3 = m.global_position
		var prev: Vector3 = _prev.get(m, p)
		_prev[m] = p
		var vel := Vector2(p.x - prev.x, p.z - prev.z) / maxf(delta, 1e-4)
		var spd := vel.length()
		if spd < 0.25 or spd > 30.0:
			continue
		# how hard the bush shakes (Grigor 2026-12-12): running full, walking about half, slower = less,
		# kneeling much less, crawling least
		var st: int = m.get("stance") if "stance" in m else 0
		var k := clampf(spd / 4.2, 0.0, 1.0)
		var level: float = (0.4 + 0.6 * k) * [1.0, 0.8, 0.6][st]
		# and how much of the bush moves: only the leaves within this radius of where you push through
		# (running ~1.6 m, walking ~0.8 m, kneeling ~0.45 m, crawling ~0.25 m)
		var rad: float = maxf(0.45, (0.6 + 1.0 * k) * [1.0, 0.8, 0.6][st])
		for bi in bushes_near(p, 0.25):
			var b: Dictionary = bushes[bi]
			if b["shake"] < level:
				b["shake"] = minf(level, b["shake"] + delta * 6.0)
			b["contact"] = Vector2(p.x - b["pos"].x, p.z - b["pos"].z)
			b["rad"] = maxf(rad, b.get("rad", 0.0) * 0.98) if b["shake"] > 0.05 else rad
			_active[bi] = true
	for bi in _active.keys():
		var b: Dictionary = bushes[bi]
		b["shake"] = maxf(0.0, b["shake"] - delta * 0.75)
		if b["mm"] and b["mm"].use_custom_data:        # cover that does not sway (a young fir drawn as "rock") just counts
			var c: Vector2 = b.get("contact", Vector2.ZERO)
			b["mm"].set_instance_custom_data(b["idx"], Color(c.x, c.y, b["shake"], b.get("rad", 1.0)))
		if b["shake"] <= 0.0:
			_active.erase(bi)
