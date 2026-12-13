extends Node3D
class_name Foliage
## The biome kit in the world: every plant, rock and cliff piece is an instance of a kit mesh (MultiMesh per
## 32 m chunk, so only what is on screen is drawn). Plants move in the kit shader: wind sway comes from the
## weather globals, a bush parts around anyone inside it (movers), and keeps rustling for a moment after.
## Also the record the cover rules read: where every bush is, how tall and how dense.

const KIT := preload("res://shaders/kit.gdshader")
const KIT_PLANT := preload("res://shaders/kit_plant.gdshader")
const CHUNK := 32.0            # was 64 m: smaller chunks = far fewer off-screen leaves drawn (2026-12-13 lag check)
const CELL := 4.0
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
		mats[k] = sm


## names of the kit variants under a key such as "plant:sage:live" or "rock:boulderM"
func variants(key: String) -> Array:
	var out := []
	for m in meta.get(key, []):
		out.append(m["name"])
	return out


func add(mesh_name: String, pos: Vector3, yaw: float, scl: float, kind: String, dens := 0.0, sight_block := false) -> void:
	var cx := int(floor(pos.x / CHUNK))
	var cz := int(floor(pos.z / CHUNK))
	var key := "%d,%d|%s|%s" % [cx, cz, mesh_name, kind]
	if not _pending.has(key):
		_pending[key] = {"mesh": mesh_name, "kind": kind, "xf": [], "bush": []}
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
		mi.material_override = mats[kind]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if KINDS[kind][3] and hf and not OS.get_cmdline_user_args().has("notwin=1"):
			var tw := MultiMeshInstance3D.new()
			tw.multimesh = mm
			tw.layers = 2
			tw.material_override = hf.material
			tw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(tw)
	_pending.clear()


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
		if b["mm"]:
			var c: Vector2 = b.get("contact", Vector2.ZERO)
			b["mm"].set_instance_custom_data(b["idx"], Color(c.x, c.y, b["shake"], b.get("rad", 1.0)))
		if b["shake"] <= 0.0:
			_active.erase(bi)
