class_name CavePlace
extends Node3D
## A generated cave in the game (cave generator round 2, 2026-12-14). Grigor: "bring the cave generator to have
## all the latest animations, effects and things like that". One seed = one cave baked by the generator
## (/mnt/project-files/human-citizen/cave-generator: caveplan.py -> cavebuild.py -> genpaint.py), shipped as a
## painted plate with its depth, normals, masks and walk maps in places/cave/seeds/<id>/.
##
## How it sits in the world: the cave's own frame (x right on screen, y into the scene, z up; the plate was rendered
## from exactly the game camera's direction) is laid so its entrance (the stub at s = 0) meets the mouth of the
## Halden cave rock. Walking in: the outside fades to the cave dark (cave_dark pass), the view zooms in, the cut-away
## plate opens as far as he has walked (reveal), the helmet lamp lights it. Walking out reverses all of it.
## The captain moves over the cave's walk map with the shared Traverse mechanics (mechanics/traverse.gd).

const PLATE := preload("res://shaders/cave_plate.gdshader")
const DARK := preload("res://shaders/cave_dark.gdshader")
const ROOT := "res://places/cave/seeds/"
const RIGHT3 := Vector3(0.70710678, 0.0, 0.70710678)
const UP3 := Vector3(0.70710678, 0.0, -0.70710678)
const BUD := 8.2                 # metres of walking the reveal reaches ahead (fully open within 5.4 m)
const ENTER_S := 0.4             # he switches onto the cave map this far past the rock face ...
const LEAVE_S := -0.25           # ... and back onto the open ground here

var main: Node3D
var seed_id := ""
var meta := {}
var plan := {}
var feats: Array = []
var stub: Array = []
var origin := Vector3.ZERO       # world point of cave (0, 0, 0)
var lip_y := 0.0                 # cave y of the rock face
var trav := Traverse.new()
var s := -20.0                   # how far into the cave he is along the entrance passage (smoothed)
var fade := 0.0
var gate := 0.0
var lamp_k := 0.0
var inside := false              # the captain is on the cave map
var seeds: Array = []
# walk map
var _wk := {}
var _wd: PackedByteArray
var _wd2: PackedByteArray
var _wat := PackedByteArray()      # water.png (cavewater.py): level hi / lo like walk.png, depth * 50; empty = a dry cave
var water: CaveWater               # the shared mechanics' view of it (mechanics/water), in the place's Waters
# reveal (0.4 m cells)
var _g := {}
var _rev_img: Image
var _rev_tex: ImageTexture
var _rev_t := 0.0
var _feet_z := NAN
# drawing
var plate: MeshInstance3D
var plate_mat: ShaderMaterial
var dark: MeshInstance3D
var dark_mat: ShaderMaterial
var ropes_mesh: MeshInstance3D
var _rope_sm: ShaderMaterial
var _was_lad := false
var _rope_mpp := 0.0
var _rope_sig := ""
var _hidden: Array = []          # world nodes switched off while only the cave shows
var _cap_shader: Shader
var _cap_shader_was: Shader
var _fx_surface := Callable()
var _fx_ground := Callable()
var _fx_indoor := Callable()
var _fx_col := Callable()


func _init() -> void:
	trav.map = self
	seeds = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "seeds.json"))


func _ready() -> void:
	plate = MeshInstance3D.new()
	plate_mat = ShaderMaterial.new()
	plate_mat.shader = PLATE
	plate_mat.render_priority = -20
	plate.material_override = plate_mat
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.extra_cull_margin = 16384.0
	plate.top_level = true
	add_child(plate)
	dark_mat = ShaderMaterial.new()
	dark_mat.shader = DARK
	dark_mat.render_priority = -30
	dark = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	dark.mesh = q
	dark.material_override = dark_mat
	dark.extra_cull_margin = 16384.0
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dark.visible = false
	if main and main.rig:
		main.rig.camera.add_child(dark)
		dark.position = Vector3(0, 0, -2)
	ropes_mesh = MeshInstance3D.new()
	ropes_mesh.top_level = true
	ropes_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rope_sm = ShaderMaterial.new()
	_rope_sm.shader = load("res://shaders/cave_rope.gdshader")
	_rope_sm.render_priority = 20                              # always under the captain (30), over the plate
	add_child(ropes_mesh)
	_cap_shader = _make_captain_shader()


# ------------------------------------------------------------------ seed
## load one baked cave and lay its entrance on the mouth: lip = world point on the floor at the rock face
func load_seed(id: String, lip: Vector3) -> void:
	seed_id = id
	var dir := ROOT + id + "/"
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir + "meta.json"))
	plan = meta["plan"]
	feats = meta["feats"]
	stub = meta["stub"]
	_wk = meta["walk"]
	_wd = _bytes(dir + "walk.png")
	_wd2 = _bytes(dir + "walk2.png")
	_wat = _bytes(dir + "water.png") if ResourceLoader.exists(dir + "water.png") else PackedByteArray()
	_hook_water(dir)
	# the stub point at s = 0 (the rock face) meets the lip
	var c0 := Vector3.ZERO
	var best := 1e9
	for q in stub:
		if absf(q[4]) < best:
			best = absf(q[4])
			c0 = Vector3(q[0], q[1], q[2])
	lip_y = c0.y
	origin = lip - RIGHT3 * c0.x - UP3 * c0.y - Vector3.UP * c0.z
	_build_plate(dir)
	_build_reveal()
	trav.reset_gear()
	trav.log.clear()
	trav.auto = false
	trav.way = []
	_draw_ropes()


func _bytes(path: String) -> PackedByteArray:
	var img: Image = (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	return img.get_data()


func _tex(path: String) -> Texture2D:
	return load(path)


func _build_plate(dir: String) -> void:
	var R := _v(meta["R"])
	var U := _v(meta["U"])
	var D := _v(meta["D"])
	var tgt := _v(meta["TARGET"])
	var cw: Dictionary = meta["cave_win"]
	var x0: float = cw["cx"] - cw["w"] / 100.0
	var x1: float = cw["cx"] + cw["w"] / 100.0
	var y0: float = cw["cy"] - cw["h"] / 100.0
	var y1: float = cw["cy"] + cw["h"] / 100.0
	var corners := [Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, y0), Vector2(x0, y0)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var pv := PackedVector3Array()
	var tv := PackedVector2Array()
	for i in [0, 1, 2, 0, 2, 3]:
		var c: Vector2 = corners[i]
		pv.append(to_world(tgt + R * c.x + U * c.y))
		tv.append(uvs[i])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_TEX_UV] = tv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	plate.mesh = m
	plate.global_transform = Transform3D.IDENTITY
	var dep: Texture2D = _tex(dir + "dep.png")
	plate_mat.set_shader_parameter("t_flat", _tex(dir + "flat.jpg"))
	plate_mat.set_shader_parameter("t_nrm", _tex(dir + "nrm.jpg"))
	plate_mat.set_shader_parameter("t_dep", dep)
	plate_mat.set_shader_parameter("t_mask", _tex(dir + "mask.png"))
	plate_mat.set_shader_parameter("t_shade", _tex(dir + "shade.png"))
	plate_mat.set_shader_parameter("t_ink", _tex(dir + "ink.png"))
	plate_mat.set_shader_parameter("win", Vector4(x0, y1, x1 - x0, y1 - y0))
	plate_mat.set_shader_parameter("walk_rect", Vector4(_wk["x0"], _wk["y0"], _wk["s"] * _wk["nx"], _wk["s"] * _wk["ny"]))
	plate_mat.set_shader_parameter("cam_c", tgt + D * 300.0)
	plate_mat.set_shader_parameter("R_c", R)
	plate_mat.set_shader_parameter("U_c", U)
	plate_mat.set_shader_parameter("D_c", D)
	plate_mat.set_shader_parameter("D_w", (to_world(D) - to_world(Vector3.ZERO)).normalized())
	plate_mat.set_shader_parameter("dep0", float(meta["DEP0"]))
	plate_mat.set_shader_parameter("depr", float(meta["DEPR"]))
	plate_mat.set_shader_parameter("d_tex", Vector2(1.0 / dep.get_width(), 1.0 / dep.get_height()))
	plate_mat.set_shader_parameter("lip_y", lip_y)


# ------------------------------------------------------------------ frames
func to_world(c: Vector3) -> Vector3:
	return origin + RIGHT3 * c.x + UP3 * c.y + Vector3.UP * c.z


func to_cave(w: Vector3) -> Vector3:
	var d := w - origin
	return Vector3(d.dot(RIGHT3), d.dot(UP3), d.y)


## a ground direction in the world (x, z) -> cave map (x, y), and back
func dir_to_cave(w: Vector2) -> Vector2:
	return Vector2(w.x * RIGHT3.x + w.y * RIGHT3.z, w.x * UP3.x + w.y * UP3.z)


func dir_to_world(c: Vector2) -> Vector2:
	var w := RIGHT3 * c.x + UP3 * c.y
	return Vector2(w.x, w.z)


# ------------------------------------------------------------------ the walk map (Traverse asks these)
func cell(x: float, y: float) -> Dictionary:
	var i := floori((x - _wk["x0"]) / _wk["s"])
	var j := floori((y - _wk["y0"]) / _wk["s"])
	if i < 0 or j < 0 or i >= int(_wk["nx"]) or j >= int(_wk["ny"]):
		return {}
	var o := (j * int(_wk["nx"]) + i) * 3
	var b := _wd[o + 2]
	var f := _wd2[o + 2]
	return {"h": (_wd[o] * 256 + _wd[o + 1]) / 65535.0 * 64.0 - 40.0, "ok": b > 0, "head": b / 255.0 * 5.1,
		"wl": _wd2[o] / 255.0, "clr": _wd2[o + 1] / 255.0, "zone": (f & 128) > 0, "room": (f & 64) > 0, "rock": (f & 32) > 0}


# ------------------------------------------------------------------ water (Grigor 2026-12-14: water in some caves)
func has_water() -> bool:
	return not _wat.is_empty()


## (surface z, depth over the bed) at a cave point; depth 0 = dry
func water_at(x: float, y: float) -> Vector2:
	if _wat.is_empty():
		return Vector2.ZERO
	var i := floori((x - _wk["x0"]) / _wk["s"])
	var j := floori((y - _wk["y0"]) / _wk["s"])
	if i < 0 or j < 0 or i >= int(_wk["nx"]) or j >= int(_wk["ny"]):
		return Vector2.ZERO
	var o := (j * int(_wk["nx"]) + i) * 3
	var d := _wat[o + 2] / 50.0
	if d <= 0.0:
		return Vector2.ZERO
	return Vector2((_wat[o] * 256 + _wat[o + 1]) / 65535.0 * 64.0 - 40.0, d)


func water_at_world(x: float, z: float) -> Vector2:
	var c := to_cave(Vector3(x, origin.y, z))
	return water_at(c.x, c.y)


## the cave's water joins the place's Waters once (so Fx, BodyState and the movers find it), and the plate gets the map
func _hook_water(dir: String) -> void:
	if water == null and main and main.get("place") and main.place.get("waters"):
		water = CaveWater.new(self)
		add_child(water)
		main.place.waters.add(water)
		if main.get("fx"):
			water.hook_fx(main.fx)
	plate_mat.set_shader_parameter("water_on", has_water())
	if has_water():
		plate_mat.set_shader_parameter("t_water", _tex(dir + "water.png"))


## GO THERE in the water (cavewater.py spots): pool = on the bank of the first pool, looking at it; wade / swim =
## in it; flood = at the start of the flooded passage, looking along it
func _start_at_water(cap, kind: String) -> bool:
	var bodies: Array = plan.get("water", [])
	for b in bodies:
		if kind == "flood" and b["kind"] != "flood":
			continue
		if kind in ["pool", "swim"] and b["kind"] != "pool":
			continue
		var sp: Dictionary = b["spots"]
		var at := Vector3.ZERO
		var look := Vector2(0, 1)
		match kind:
			"pool":
				var c := Vector2(b["c"][0], b["c"][1])
				var w := Vector2(sp["wade"][0], sp["wade"][1])
				var out := (w - c).normalized()
				var p2 := w + out * 1.6
				at = Vector3(p2.x, p2.y, b["floor"])
				look = -out
			"wade":
				at = Vector3(sp["wade"][0], sp["wade"][1], 0)
			"swim":
				if not sp.has("swim"):
					continue
				at = Vector3(sp["swim"][0], sp["swim"][1], 0)
			"flood":
				# stand on the dry floor before the flooded stretch, looking along it
				var w := Vector2(sp["wade"][0], sp["wade"][1])
				var m := Vector2(sp["mid"][0], sp["mid"][1])
				var back := (w - m).normalized()
				var p2 := w + back * 1.4
				at = Vector3(p2.x, p2.y, 0)
				look = -back
		trav.place(Vector2(at.x, at.y), atan2(look.y, look.x))
		var h := floor_h(at.x, at.y, NAN)
		trav.z = at.z if is_nan(h) else h
		inside = true
		s = 40.0
		reveal_to(trav.p)
		cap.enter_cave(self)
		return true
	return false


## bilinear over the cells you can stand on (only those near the height you are at; zref NAN = any)
func floor_h(x: float, y: float, zref: float) -> float:
	var sz: float = _wk["s"]
	var fx: float = (x - _wk["x0"]) / sz - 0.5
	var fy: float = (y - _wk["y0"]) / sz - 0.5
	var i := floori(fx)
	var j := floori(fy)
	var tx := fx - i
	var ty := fy - j
	var sum := 0.0
	var w := 0.0
	for k in 4:
		var a := i + (k & 1)
		var b := j + (k >> 1)
		var kw := (tx if (k & 1) else 1.0 - tx) * (ty if (k >> 1) else 1.0 - ty)
		var c := cell(_wk["x0"] + (a + 0.5) * sz, _wk["y0"] + (b + 0.5) * sz)
		if not c.is_empty() and c["ok"] and (is_nan(zref) or absf(c["h"] - zref) < 0.6):
			sum += c["h"] * kw
			w += kw
	return sum / w if w > 0.0 else NAN


## how far along the entrance passage a cave point is (negative = still outside the rock face)
func s_of(p: Vector2) -> float:
	var best := 1e9
	var sv := -20.0
	var w := 2.0
	for q in stub:
		var d := Vector2(q[0], q[1]).distance_to(p)
		if d < best:
			best = d
			sv = q[4]
			w = q[3]
	if best < w + 2.2:
		return sv
	var c := cell(p.x, p.y)
	if (not c.is_empty() and c["zone"]) or p.y > lip_y + 6.5:
		return 40.0
	return minf(-1.2, -best)


## the world floor height under a world point when he is in the cave (fx prints, dust)
func floor_world(w: Vector3) -> float:
	var c := to_cave(w)
	var wa := water_at(c.x, c.y)
	if wa.y > 0.0:
		return origin.y + wa.x - wa.y            # under water: the bed (the walk map holds a swimmer's floating height)
	var h := floor_h(c.x, c.y, c.z)
	return origin.y + (c.z if is_nan(h) else h)


func near_captain(w: Vector3) -> bool:
	return inside and main and Vector2(w.x - main.captain.global_position.x, w.z - main.captain.global_position.z).length() < 4.0


# ------------------------------------------------------------------ the captain comes and goes
## world mode: has he stepped in past the rock face? (call every physics frame while he is on foot)
func check_enter(cap) -> bool:
	if plan.is_empty():
		return false
	var c := to_cave(cap.global_position)
	if c.y < lip_y - 4.0 or c.y > lip_y + 3.0:
		return false
	var sv := s_of(Vector2(c.x, c.y))
	if sv < ENTER_S or sv > 6.0:
		return false
	var h := floor_h(c.x, c.y, NAN)
	if is_nan(h):
		return false
	trav.place(Vector2(c.x, c.y), atan2(dir_to_cave(cap.facing).y, dir_to_cave(cap.facing).x))
	inside = true
	return true


## cave mode: back out past the rock face?
func check_leave() -> bool:
	return trav.mode == "walk" and s_of(trav.p) < LEAVE_S


## TEST panel / link: put him just inside the mouth
func start_inside(cap) -> void:
	var p := Vector2.ZERO
	for q in stub:
		if q[4] >= 1.5:
			p = Vector2(q[0], q[1])
			break
	trav.place(p, PI * 0.5)
	inside = true
	cap.enter_cave(self)


## test checklist "Go there": put him just before the first feature of a kind (climb, haul, gap, ladder, pitch,
## squeeze, crawl, knee), facing it. Returns false if this seed has none.
func start_at(cap, kind: String) -> bool:
	if kind == "haul":
		return _start_at_act(cap, "haul")
	if kind in ["pool", "wade", "swim", "flood"]:
		return _start_at_water(cap, kind)
	for f in feats:
		if f["type"] != kind:
			continue
		var at := Vector3.ZERO
		var look := Vector2.ZERO
		match kind:
			"climb", "haul", "gap":
				var fo := _v(f["foot"] if kind != "gap" else f["top"])
				var fc := Vector2(f["face"][0], f["face"][1])
				var dir := (fc - Vector2(fo.x, fo.y)).normalized()
				if kind == "gap":
					dir = (Vector2(f["far"][0], f["far"][1]) - Vector2(fo.x, fo.y)).normalized()
				at = fo - Vector3(dir.x, dir.y, 0.0) * 0.9
				look = dir
			"ladder":
				var n := Vector2(f["n"][0], f["n"][1])
				var fo := _v(f["foot"])
				at = fo + Vector3(n.x, n.y, 0.0) * 1.0
				look = -n
			"pitch":
				var n := Vector2(f["n"][0], f["n"][1])
				var li := _v(f["lip"])
				at = li - Vector3(n.x, n.y, 0.0) * 1.0
				look = n
			_:
				var mid := _v(f["mid"])
				at = mid
				look = Vector2(0, 1)
		trav.place(Vector2(at.x, at.y), atan2(look.y, look.x))
		var h := floor_h(at.x, at.y, at.z)
		trav.z = at.z if is_nan(h) else h
		inside = true
		s = 40.0
		reveal_to(trav.p)
		cap.enter_cave(self)
		return true
	return false


## GO THERE (test spots): open the cave as if he had walked the main route in from the mouth to here
func reveal_to(p: Vector2) -> void:
	if _g.is_empty():
		return
	var way: Array = meta["route"]
	var best := 1e9
	var bi := 0
	for i in way.size():
		var d: float = Vector2(way[i][0], way[i][1]).distance_to(p)
		if d < best:
			best = d
			bi = i
	for i in range(0, bi + 1, 3):
		_reveal(Vector2(way[i][0], way[i][1]))
	_reveal(p)
	_g["disp"] = _g["tgt"].duplicate()
	_g["rect"] = Rect2i(0, 0, _g["gnx"], _g["gny"])
	_g["dirty"] = true


## a room ledge has no spot of its own: walk the route by himself (off screen, in one go) until that move starts
func _start_at_act(cap, kind: String) -> bool:
	var p0 := Vector2.ZERO
	for q in stub:
		if q[4] >= 1.5:
			p0 = Vector2(q[0], q[1])
			break
	trav.place(p0, PI * 0.5)
	trav.reset_gear()
	trav.log.clear()
	trav.way = meta["route"]
	var best := 1e9
	for i in trav.way.size():          # join the route where it is nearest
		var d: float = Vector2(trav.way[i][0], trav.way[i][1]).distance_to(p0)
		if d < best:
			best = d
			trav.ai = i
	trav.auto = true
	for i in 12000:
		trav.step(1.0 / 30.0, Vector2.ZERO)
		if trav.mode == "act" and trav.act.get("kind", "") == kind:
			var fr: Dictionary = trav.act["from"]
			var to: Dictionary = trav.act["to"]
			var dir := (Vector2(to["x"], to["y"]) - Vector2(fr["x"], fr["y"])).normalized()
			var at := Vector2(fr["x"], fr["y"]) - dir * 0.6
			trav.auto = false
			trav.way = []
			trav.log.clear()
			trav.place(at, atan2(dir.y, dir.x))
			var h := floor_h(at.x, at.y, float(fr["z"]))
			trav.z = float(fr["z"]) if is_nan(h) else h
			inside = true
			s = 40.0
			reveal_to(trav.p)
			cap.enter_cave(self)
			return true
		if not trav.auto:
			break
	trav.auto = false
	trav.way = []
	return false


func world_of_captain() -> Vector3:
	return to_world(Vector3(trav.p.x, trav.p.y, trav.z))


# ------------------------------------------------------------------ actions for the HUD
func actions() -> Array:
	var out := []
	if not inside:
		return out
	if trav.act_label != "":
		out.append([trav.act_label, "cave_" + trav.act_id, true])
	if out.size() < 3:
		out.append(["LAMP", "cave_lamp", false])
	return out


var lamp_mode := "auto"           # auto | on | off


func press(id: String) -> void:
	if id == "cave_lamp":
		lamp_mode = {"auto": "off", "off": "on", "on": "auto"}[lamp_mode]
		return
	trav.press(id.substr(5))
	_draw_ropes()


# ------------------------------------------------------------------ each frame
func _process(delta: float) -> void:
	if plan.is_empty() or main == null:
		return
	var cap = main.captain
	var c3 := to_cave(cap.global_position)
	var sv := s_of(trav.p) if inside else (s_of(Vector2(c3.x, c3.y)) if absf(c3.x) < 30.0 and c3.y > lip_y - 14.0 and c3.y < lip_y + 4.0 else -20.0)
	s += (sv - s) * minf(1.0, delta * 3.0)
	fade = smoothstep(-1.5, 8.0, s)
	gate = smoothstep(-0.6, 1.4, s)
	var lamp_on := lamp_mode == "on" or (lamp_mode == "auto" and s > 0.0)
	lamp_k += ((1.0 if lamp_on else 0.0) - lamp_k) * minf(1.0, delta * 5.0)
	dark.visible = fade > 0.002
	dark_mat.set_shader_parameter("fade", fade)
	plate.visible = gate > 0.002
	plate_mat.set_shader_parameter("gate", gate)
	plate_mat.set_shader_parameter("fade", fade)
	plate_mat.set_shader_parameter("lamp_k", lamp_k)
	_lamp()
	var on_lad := trav.mode == "ladder"
	if (trav.mode == "act" and trav.act.get("kind", "") in ["rig", "unrig"]) or _rope_sig != str(trav.rig.keys()) or on_lad or _was_lad \
			or absf(_m_per_px() - _rope_mpp) > _rope_mpp * 0.04:
		_draw_ropes()
	_was_lad = on_lad
	_rev_t -= delta
	if _rev_t <= 0.0 and s > -9.0:
		_reveal()
		_rev_t = 0.12
	_reveal_draw(delta)
	_world_shown(fade < 0.985)
	# the view: zoom toward the passage as he walks in (approved walk-in: about 2x by 7 m in)
	var rig = main.rig
	if rig and "view_mix" in rig:
		rig.view_mix = smoothstep(-7.0, 7.0, s)
	if main.get("weather") and main.weather.get("_post"):
		main.weather._post.visible = fade < 0.6
	_captain_light()


func _lamp() -> void:
	var f := trav.face_s
	var lad := trav.mode == "ladder"
	var fd := Vector3(cos(f), sin(f), -0.6 if lad else -0.2).normalized()
	var h := 1.68
	if trav.mode == "walk":
		h = {"stand": 1.68, "stoop": 1.2, "crawl": 0.45, "squeeze": 1.6}[trav.posture]
	var lp := Vector3(trav.p.x, trav.p.y, trav.z + h) + fd * (-0.25 if lad else 0.14)
	if not inside:
		var c := to_cave(main.captain.global_position)
		var fc: Vector2 = dir_to_cave(main.captain.facing)
		fd = Vector3(fc.x, fc.y, -0.2).normalized()
		lp = c + Vector3(0, 0, 1.68) + fd * 0.14
	plate_mat.set_shader_parameter("lamp_p", lp)
	plate_mat.set_shader_parameter("lamp_d", fd)
	_rope_sm.set_shader_parameter("lamp_w", to_world(lp))
	_rope_sm.set_shader_parameter("lamp_dw", RIGHT3 * fd.x + UP3 * fd.y + Vector3.UP * fd.z)
	_rope_sm.set_shader_parameter("lamp_k", lamp_k)
	_rope_sm.set_shader_parameter("fade", fade)
	_rope_sm.set_shader_parameter("gate", gate)
	if main and main.rig and main.rig.camera:
		_rope_sm.set_shader_parameter("cam_dw", main.rig.camera.global_transform.basis.z)
	for k in [["cave_dep", "t_dep"], ["cave_mask", "t_mask"], ["cave_rev", "t_rev"], ["cave_rev_rect", "rev_rect"], ["cave_win", "win"],
			["cave_cam", "cam_c"], ["cave_R", "R_c"], ["cave_U", "U_c"], ["cave_D", "D_c"], ["cave_dep0", "dep0"], ["cave_depr", "depr"]]:
		_rope_sm.set_shader_parameter(k[0], plate_mat.get_shader_parameter(k[1]))
	_rope_sm.set_shader_parameter("cave_o", origin)
	if has_water() and main and main.get("fx"):
		# the shared Fx rings and wake on the cave water (copied, not registered: no wind dashes or rain rings in here)
		var fxm: Fx = main.fx
		plate_mat.set_shader_parameter("cave_o", origin)
		plate_mat.set_shader_parameter("fx_ripples", fxm._rip)
		plate_mat.set_shader_parameter("fx_now", fxm.now)
		plate_mat.set_shader_parameter("fx_wx", Vector4(1, 0, 0, 0))
		plate_mat.set_shader_parameter("fx_ice", 0.0)
		plate_mat.set_shader_parameter("fx_trail", fxm._trail)
		plate_mat.set_shader_parameter("fx_head", fxm._head)
		plate_mat.set_shader_parameter("fx_head_depth", fxm._head_depth)
	# the floor he stands on: lower ground sinks into the dark, higher reads nearer (eased, so a climb doesn't snap)
	var fz := lp.z - (h if inside else 1.68)
	_feet_z = fz if is_nan(_feet_z) or absf(fz - _feet_z) > 6.0 else lerpf(_feet_z, fz, 0.08)
	plate_mat.set_shader_parameter("feet_z", _feet_z)


# ------------------------------------------------------------------ while only the cave shows, the rest of the world rests
func _world_shown(on: bool) -> void:
	if on == _hidden.is_empty():
		return
	if not on:
		for n in main.get_children():
			if n == self or n == main.captain or n == main.rig or n is WorldEnvironment or n is DirectionalLight3D or n is CanvasLayer:
				continue
			if n.get_class() == "Node" or not (n is Node3D):
				continue
			if n == main.get("fx") or n == main.get("hf"):
				continue
			if n.visible:
				n.visible = false
				_hidden.append(n)
	else:
		for n in _hidden:
			if is_instance_valid(n):
				n.visible = true
		_hidden.clear()


# ------------------------------------------------------------------ the captain in the cave: lamp-lit, sorted against the plate
func _make_captain_shader() -> Shader:
	var code: String = CaptainSprite.SPRITE.code
	var a := "render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;"
	var b := "\tALBEDO = lit;\n}"
	if code.find(a) < 0 or code.rfind(b) < 0:
		push_warning("CavePlace: captain shader changed; cave light off")
		return null
	# OpenGL writes no depth while the depth test is off, so the plate cannot hand its baked depth to the depth
	# buffer: the captain sorts against the plate himself (same frame maths as cave_plate.gdshader). Where rock the
	# plate shows stands in front of his feet he turns into the faint ghost; the outside rock never hides him.
	code = code.replace(a, "render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_test_disabled;\n"
		+ "uniform float cave_k = 0.0;\nuniform vec3 cave_fwd = vec3(0.0, 0.0, 1.0);\nuniform float cave_lamp = 0.0;\n"
		+ "uniform sampler2D cave_dep : filter_nearest, repeat_disable;\nuniform sampler2D cave_mask : filter_linear, repeat_disable;\n"
		+ "uniform sampler2D cave_rev : filter_linear, repeat_disable;\nuniform vec4 cave_rev_rect;\n"
		+ "uniform vec4 cave_win;\nuniform vec3 cave_o;\nuniform vec3 cave_cam;\nuniform vec3 cave_R;\nuniform vec3 cave_U;\nuniform vec3 cave_D;\n"
		+ "uniform float cave_dep0 = 150.0;\nuniform float cave_depr = 300.0;\nuniform float cave_gate = 0.0;\nvarying vec3 cave_wq;")
	var vv := "void vertex() {\n"
	if code.find(vv) < 0:
		push_warning("CavePlace: captain vertex() changed; cave light off")
		return null
	code = code.replace(vv, vv + "\tcave_wq = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n")
	var i := code.rfind(b)
	code = code.substr(0, i) + """	// in a cave (Grigor 14:13Z 12-14: realistic light): only the cave's own dim light, and a little of his
	// flashlight on his face and chest (the parts that face where it points); no glow round his body
	if (cave_k > 0.0) {
		float face_k = smoothstep(0.1, 0.9, dot(n, normalize(cave_fwd)));
		vec3 cl = base * (vec3(0.30, 0.30, 0.345) + vec3(1.0, 0.88, 0.7) * cave_lamp * (0.05 + 0.25 * face_k));
		lit = mix(lit, cl, cave_k);
	}
	ALBEDO = lit;
	ALPHA = 1.0;
	if (cave_gate > 0.01) {
		vec3 d = cave_wq - cave_o;
		vec3 c = vec3(dot(d, vec3(0.70710678, 0.0, 0.70710678)), dot(d, vec3(0.70710678, 0.0, -0.70710678)), d.y);
		vec2 vp = vec2(dot(c - cave_cam, cave_R), dot(c - cave_cam, cave_U));
		vec2 puv = vec2((vp.x - cave_win.x) / cave_win.z, (cave_win.y - vp.y) / cave_win.w);
		if (puv.x > 0.0 && puv.x < 1.0 && puv.y > 0.0 && puv.y < 1.0) {
			vec4 mk = texture(cave_mask, puv);
			vec3 e = texture(cave_dep, puv).rgb;
			float dp = cave_dep0 + (e.r * 255.0 * 256.0 + e.g * 255.0) / 65535.0 * cave_depr;
			vec3 fd = foot - cave_o;
			vec3 fc = vec3(dot(fd, vec3(0.70710678, 0.0, 0.70710678)), dot(fd, vec3(0.70710678, 0.0, -0.70710678)), fd.y);
			float dc = dot(cave_cam - fc, cave_D);
			vec3 cq = cave_cam + cave_R * vp.x + cave_U * vp.y - cave_D * dp;
			float rv = texture(cave_rev, (cq.xy - cave_rev_rect.xy) / cave_rev_rect.zw).r;
			float hid = step(0.5, mk.r) * step(0.45, mk.g) * step(dp, dc - 0.45) * step(0.3, rv * cave_gate);
			ALBEDO = mix(lit, vec3(0.32, 0.30, 0.28) * (0.35 + 0.65 * cave_lamp), hid);
			ALPHA = mix(1.0, 0.42, hid);
		}
	}
}""" + code.substr(i + b.length())
	var sh := Shader.new()
	sh.code = code
	return sh


func _captain_light() -> void:
	var cs: CaptainSprite = main.captain.sprite
	if cs == null or _cap_shader == null:
		return
	var m: ShaderMaterial = cs._mat
	var want := fade > 0.002
	if want and m.shader != _cap_shader:
		_cap_shader_was = m.shader
		m.shader = _cap_shader
		m.render_priority = 30
		for k in [["cave_dep", "t_dep"], ["cave_mask", "t_mask"], ["cave_rev", "t_rev"], ["cave_rev_rect", "rev_rect"], ["cave_win", "win"],
				["cave_cam", "cam_c"], ["cave_R", "R_c"], ["cave_U", "U_c"], ["cave_D", "D_c"], ["cave_dep0", "dep0"], ["cave_depr", "depr"]]:
			m.set_shader_parameter(k[0], plate_mat.get_shader_parameter(k[1]))
		m.set_shader_parameter("cave_o", origin)
	elif not want and m.shader == _cap_shader:
		m.shader = _cap_shader_was if _cap_shader_was else CaptainSprite.SPRITE
		m.render_priority = 0
	if want:
		var fw: Vector2 = dir_to_world(Vector2(cos(trav.face_s), sin(trav.face_s))) if inside else main.captain.facing
		m.set_shader_parameter("cave_k", fade)
		m.set_shader_parameter("cave_fwd", Vector3(fw.x, 0.25, fw.y))
		m.set_shader_parameter("cave_lamp", lamp_k)
		m.set_shader_parameter("cave_gate", gate)
	cs.ghost_on = not want                       # in the cave the sprite does its own hide-behind look


# ------------------------------------------------------------------ effects: prints and dust on the cave floor
func hook_fx(fx: Fx) -> void:
	_fx_surface = fx.surface_fn
	_fx_ground = fx.ground_fn
	_fx_indoor = fx.indoor_fn
	_fx_col = fx.ground_col_fn
	fx.ground_col_fn = func(p: Vector3) -> Color:
		if near_captain(p):
			return Color(0, 0, 0, 0)             # cave floor: the table's dust, not the land above
		return _fx_col.call(p) if _fx_col.is_valid() else Color(0, 0, 0, 0)
	fx.surface_fn = func(p: Vector3) -> StringName:
		if near_captain(p):
			return &"dust"
		return _fx_surface.call(p) if _fx_surface.is_valid() else &"dust"
	fx.ground_fn = func(p: Vector3) -> float:
		if near_captain(p):
			return floor_world(p)
		return _fx_ground.call(p) if _fx_ground.is_valid() else 0.0
	fx.indoor_fn = func(p: Vector3) -> bool:
		if near_captain(p):
			return true
		return _fx_indoor.call(p) if _fx_indoor.is_valid() else false


# ------------------------------------------------------------------ ropes he rigged, rope ladders, bolt hangers
# (Grigor 14:13Z 12-14) real rope, not a glowing line: round strands lit only by the cave and his lamp (cave_rope.gdshader).
# Ladders are hand-made rope ladders (two hemp ropes, lashed wooden rungs) tied off behind the lip and hanging down
# the face; the plates are baked without a ladder (cavebuild NOLADDER=1) so it is never drawn over him.
const ROPE_C := 0       # material ids for cave_rope.gdshader (colours live there): worn kernmantle
const HEMP_C := 1       # the ladder's hemp
const WOOD_C := 2       # lashed wooden rungs
const METAL_C := 3      # steel hanger


func _draw_ropes() -> void:
	var im := ImmediateMesh.new()
	var segs := []          # [a, b, half width, colour, along0] in world
	var ak: String = trav.act.get("kind", "") if trav.mode == "act" else ""
	var cam_d := Vector3(-0.41, 0.57, 0.71)
	if main and main.rig and main.rig.camera:
		cam_d = main.rig.camera.global_transform.basis.z
	var tnow := Time.get_ticks_msec() / 1000.0
	for f in feats:
		if f["type"] == "pitch":
			var n := Vector2(f["n"][0], f["n"][1])
			var shown := 1.0 if trav.rig.has(f["tube"]) else 0.0
			if ak in ["rig", "unrig"] and trav.act["to"].get("tube", -1) == f["tube"]:
				var u: float = trav.act["t"]
				shown = smoothstep(0.58, 1.0, u) if ak == "rig" else 1.0 - smoothstep(0.0, 0.7, u)
			if shown <= 0.0:
				continue
			var an := _v(f["anchor"])
			_hanger(segs, an, n)
			var pts := [an + Vector3(n.x * 0.05, n.y * 0.05, 0.07), _v(f["lip"]) + Vector3(0, 0, 0.04),
				_v(f["lip"]) + Vector3(n.x * 0.22, n.y * 0.22, -0.3), _v(f["foot"]) + Vector3(-n.x * 0.18, -n.y * 0.18, 0.04)]
			_polyline(segs, pts, shown, 0.028, ROPE_C)
			if shown >= 1.0:                  # the tail lies coiled a little on the floor at the foot
				var ft: Vector3 = pts[3]
				var sd := Vector3(-n.y, n.x, 0)
				_polyline(segs, [ft, ft + sd * 0.25 + Vector3(n.x, n.y, 0) * 0.15, ft + sd * 0.05 + Vector3(n.x, n.y, 0) * 0.35], 1.0, 0.028, ROPE_C)
		elif f["type"] == "ladder":
			_rope_ladder(segs, f, tnow)
	# real rope is a centimetre or two: on a phone that is under a pixel, so every strand keeps at least ~3.5 px
	var mpp := _m_per_px()
	var any := false
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _rope_sm)
	for sg in segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		var w: float = maxf(sg[2], mpp * (1.0 if sg[3] == METAL_C else 1.75))
		var col: int = sg[3]
		var l0: float = sg[4]
		var dd := (b - a).normalized()
		var sd := dd.cross(cam_d).normalized()
		var fr := (cam_d - dd * cam_d.dot(dd)).normalized()
		var ext := dd * w * 0.6            # a little overlap so joints stay round
		a -= ext
		b += ext
		var l1 := l0 + a.distance_to(b)
		var vs := [[a - sd * w, -1.0, l0], [a + sd * w, 1.0, l0], [b + sd * w, 1.0, l1], [a - sd * w, -1.0, l0], [b + sd * w, 1.0, l1], [b - sd * w, -1.0, l1]]
		for vv in vs:
			im.surface_set_uv2(Vector2(col, 0.0))
			im.surface_set_normal(sd)
			im.surface_set_tangent(Plane(fr, 1.0))
			im.surface_set_uv(Vector2(vv[1], vv[2]))
			im.surface_add_vertex(vv[0])
		any = true
	if any:
		im.surface_end()
	else:
		im = null
	ropes_mesh.mesh = im
	_rope_sig = str(trav.rig.keys()) + ak
	_rope_mpp = mpp


func _m_per_px() -> float:
	var cam: Camera3D = main.rig.camera if main and main.rig else null
	if cam == null or cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return 0.0
	var vh := float(get_viewport().get_visible_rect().size.y)
	return cam.size / maxf(vh, 1.0) if cam.keep_aspect == Camera3D.KEEP_HEIGHT else cam.size / maxf(float(get_viewport().get_visible_rect().size.x), 1.0)


## a run of rope through cave points, cut at the shown fraction (rig / take back)
func _polyline(segs: Array, pts: Array, shown: float, w: float, col: int) -> void:
	var lens := []
	var tot := 0.0
	for k in pts.size() - 1:
		lens.append((pts[k] as Vector3).distance_to(pts[k + 1]))
		tot += lens[k]
	var left := tot * shown
	var along := 0.0
	for k in pts.size() - 1:
		if left <= 0.0:
			break
		var e: float = minf(1.0, left / maxf(lens[k], 0.001))
		var a: Vector3 = pts[k]
		var b: Vector3 = a.lerp(pts[k + 1], e)
		segs.append([to_world(a), to_world(b), w, col, along])
		along += lens[k]
		left -= lens[k]


## a steel hanger on the bolt: a plate on the rock and a ring standing up toward the drop, with the rope's knot in it
func _hanger(segs: Array, an: Vector3, n: Vector2) -> void:
	var c := an + Vector3(0, 0, 0.06)
	var nn := Vector3(n.x, n.y, 0)
	segs.append([to_world(c - nn * 0.03), to_world(c + nn * 0.05), 0.03, METAL_C, 0.0])
	var rc := c + nn * 0.08 + Vector3(0, 0, 0.03)
	var k := 9
	for i in k:
		var a0 := TAU * i / k
		var a1 := TAU * (i + 1) / k
		var p0 := rc + nn * cos(a0) * 0.035 + Vector3(0, 0, sin(a0) * 0.035)
		var p1 := rc + nn * cos(a1) * 0.035 + Vector3(0, 0, sin(a1) * 0.035)
		segs.append([to_world(p0), to_world(p1), 0.008, METAL_C, 0.0])


## a hand-made rope ladder: tied to a bolt back from the lip, over the edge, hanging down the face to the floor.
## It sways a little while he is on it.
func _rope_ladder(segs: Array, f: Dictionary, tnow: float) -> void:
	var n := Vector3(f["n"][0], f["n"][1], 0)
	var sd := Vector3(-n.y, n.x, 0)
	var top := _v(f["top"])
	var fc := top - n * 0.16                       # the lip edge
	var zb: float = f["foot"][2]
	var tie := fc - n * 0.75 + Vector3(0, 0, 0.04)
	var lipp := fc + n * 0.08 + Vector3(0, 0, 0.03)
	var bot := fc + n * 0.47                         # his rung line: 0.26 m in front of his climb line (captain thread f61d7e8)
	bot.z = zb + 0.06
	var on: bool = trav.mode == "ladder" and int(trav.lad.get("f", {}).get("tube", -1)) == int(f["tube"])
	var sway := sin(tnow * 2.1) * 0.02 if on else 0.0
	_hanger(segs, tie - Vector3(0, 0, 0.04) - n * 0.1, Vector2(n.x, n.y))
	var nr := maxi(3, int(round((lipp.z - bot.z) / 0.3)))
	for s in [-1.0, 1.0]:
		var o: Vector3 = sd * 0.19 * s
		var pts := [tie - n * 0.1 + sd * 0.03 * s, tie + o, lipp + o]
		for i in range(1, 7):                        # a slight belly away from the face, more at the bottom when he's on it
			var u := i / 6.0
			var p: Vector3 = lipp.lerp(bot, u) + o
			p += n * (sin(u * PI) * 0.06 + u * sway) + sd * sway * 0.5 * u
			pts.append(p)
		_polyline(segs, pts, 1.0, 0.024, HEMP_C)
	for i in range(1, nr + 1):
		var u := float(i) / (nr + 0.35)
		var c := lipp.lerp(bot, u) + n * (sin(u * PI) * 0.06 + u * sway) + sd * sway * 0.5 * u
		var tilt := Vector3(0, 0, sin(i * 12.9898 + float(f["tube"]) * 3.7) * 0.025)    # hand-cut rungs, never quite level
		segs.append([to_world(c - sd * 0.21 - tilt), to_world(c + sd * 0.21 + tilt), 0.026, WOOD_C, float(i) * 0.37])


# ------------------------------------------------------------------ the reveal: the rock opens as far as your steps reach, and stays open
func _build_reveal() -> void:
	var q := 4
	var nx: int = _wk["nx"]
	var ny: int = _wk["ny"]
	var gnx := ceili(nx / float(q))
	var gny := ceili(ny / float(q))
	var n := gnx * gny
	_g = {"q": q, "gnx": gnx, "gny": gny, "n": n, "s": _wk["s"] * q, "ok": PackedByteArray(), "room": PackedByteArray(),
		"h": PackedFloat32Array(), "seen": PackedFloat32Array(), "tgt": PackedFloat32Array(), "disp": PackedFloat32Array(),
		"px": PackedByteArray(), "rect": Rect2i(), "dirty": true}
	for k in ["ok", "room", "px"]:
		_g[k].resize(n)
	for k in ["h", "seen", "tgt", "disp"]:
		_g[k].resize(n)
	for j in gny:
		for i in gnx:
			var c := 0
			var r := 0
			var hs := 0.0
			for b in q:
				for a in q:
					var ii := i * q + a
					var jj := j * q + b
					if ii >= nx or jj >= ny:
						continue
					var o := (jj * nx + ii) * 3
					if _wd[o + 2] > 0:
						c += 1
						hs += (_wd[o] * 256 + _wd[o + 1]) / 65535.0 * 64.0 - 40.0
						if _wd2[o + 2] & 64:
							r += 1
			var k := j * gnx + i
			_g["ok"][k] = 1 if c > 0 else 0
			_g["h"][k] = hs / c if c > 0 else 0.0
			_g["room"][k] = 1 if r * 2 > c else 0
	_rev_img = Image.create_from_data(gnx, gny, false, Image.FORMAT_L8, _g["px"])
	_rev_tex = ImageTexture.create_from_image(_rev_img)
	plate_mat.set_shader_parameter("t_rev", _rev_tex)
	plate_mat.set_shader_parameter("rev_rect", Vector4(_wk["x0"], _wk["y0"], _g["s"] * gnx, _g["s"] * gny))


func forget() -> void:
	if _g.is_empty():
		return
	_g["seen"].fill(0.0)
	_g["tgt"].fill(0.0)
	_g["disp"].fill(0.0)
	_g["px"].fill(0)
	_g["dirty"] = true


func _reveal(at := Vector2.INF) -> void:
	var gnx: int = _g["gnx"]
	var gny: int = _g["gny"]
	var gs: float = _g["s"]
	var pp := trav.p if inside else Vector2(to_cave(main.captain.global_position).x, to_cave(main.captain.global_position).y)
	if at != Vector2.INF:
		pp = at
	var ci := floori((pp.x - _wk["x0"]) / gs)
	var cj := floori((pp.y - _wk["y0"]) / gs)
	if ci < 1 or cj < 1 or ci >= gnx - 1 or cj >= gny - 1:
		return
	var ok: PackedByteArray = _g["ok"]
	var hh: PackedFloat32Array = _g["h"]
	var room: PackedByteArray = _g["room"]
	var seen: PackedFloat32Array = _g["seen"]
	var tgt: PackedFloat32Array = _g["tgt"]
	var k0 := cj * gnx + ci
	if not ok[k0]:
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var k: int = (cj + dd.y) * gnx + ci + dd.x
			if ok[k]:
				k0 = k
				break
	var dist := {k0: 0.0}
	var heap := [[0.0, k0]]
	var i0 := ci
	var i1 := ci
	var j0 := cj
	var j1 := cj
	while not heap.is_empty():
		var top: Array = _hpop(heap)
		var d: float = top[0]
		var k: int = top[1]
		if d > dist.get(k, 1e9):
			continue
		var i := k % gnx
		var j := k / gnx
		i0 = mini(i0, i); i1 = maxi(i1, i); j0 = mini(j0, j); j1 = maxi(j1, j)
		var r := 1.0 - smoothstep(BUD - 2.8, BUD, d)
		if r > seen[k]:
			seen[k] = r
		for b in range(-1, 2):
			for a in range(-1, 2):
				if a == 0 and b == 0:
					continue
				var ii := i + a
				var jj := j + b
				if ii < 0 or jj < 0 or ii >= gnx or jj >= gny:
					continue
				var k2 := jj * gnx + ii
				if not ok[k2]:
					continue
				var nd := d + gs * (1.414 if (a != 0 and b != 0) else 1.0) * (0.3 if room[k2] else 1.0) + absf(hh[k2] - hh[k]) * 0.45
				if nd < BUD and nd < dist.get(k2, 1e9):
					dist[k2] = nd
					_hpush(heap, [nd, k2])
	# the walls around what you have seen open with it
	i0 = maxi(0, i0 - 4); i1 = mini(gnx - 1, i1 + 4); j0 = maxi(0, j0 - 4); j1 = mini(gny - 1, j1 + 4)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * gnx + i
			var m := seen[k]
			if not ok[k]:
				for b in range(-3, 4):
					for a in range(-3, 4):
						var ii := i + a
						var jj := j + b
						if ii < 0 or jj < 0 or ii >= gnx or jj >= gny:
							continue
						m = maxf(m, seen[jj * gnx + ii])
			tgt[k] = m
	var rc := Rect2i(i0, j0, i1 - i0 + 1, j1 - j0 + 1)
	_g["rect"] = rc if _g["rect"].size == Vector2i.ZERO else _g["rect"].merge(rc)


func _reveal_draw(delta: float) -> void:
	if _g.is_empty():
		return
	var rc: Rect2i = _g["rect"]
	if rc.size == Vector2i.ZERO and not _g["dirty"]:
		return
	var gx: int = _g["gnx"]
	var gy: int = _g["gny"]
	var e := minf(1.0, delta * 2.6)
	var tgt: PackedFloat32Array = _g["tgt"]
	var d: PackedFloat32Array = _g["disp"]
	var px: PackedByteArray = _g["px"]
	var still := true
	for j in range(rc.position.y, rc.end.y):
		for i in range(rc.position.x, rc.end.x):
			var k := j * gx + i
			var t := tgt[k]
			if t != d[k]:
				var v := d[k] + (t - d[k]) * e
				if absf(t - v) < 0.004:
					v = t
				d[k] = v
				still = false
	# soft front: each cell shows the blend of itself and its neighbours (no blocky edge where the opened part ends)
	for j in range(maxi(1, rc.position.y - 1), mini(gy - 1, rc.end.y + 1)):
		for i in range(maxi(1, rc.position.x - 1), mini(gx - 1, rc.end.x + 1)):
			var k := j * gx + i
			var v := (d[k] * 4.0 + (d[k - 1] + d[k + 1] + d[k - gx] + d[k + gx]) * 2.0 + d[k - gx - 1] + d[k - gx + 1] + d[k + gx - 1] + d[k + gx + 1]) / 16.0
			px[k] = int(clampf(v, 0.0, 1.0) * 255.0)
	_rev_img.set_data(gx, gy, false, Image.FORMAT_L8, px)
	_rev_tex.update(_rev_img)
	_g["dirty"] = false
	if still:
		_g["rect"] = Rect2i()


static func _hpush(h: Array, it: Array) -> void:
	h.append(it)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if h[p][0] <= h[i][0]:
			break
		var t = h[p]; h[p] = h[i]; h[i] = t
		i = p


static func _hpop(h: Array) -> Array:
	var t: Array = h[0]
	var l: Array = h.pop_back()
	if not h.is_empty():
		h[0] = l
		var i := 0
		while true:
			var a := i * 2 + 1
			var b := a + 1
			var m := i
			if a < h.size() and h[a][0] < h[m][0]:
				m = a
			if b < h.size() and h[b][0] < h[m][0]:
				m = b
			if m == i:
				break
			var tt = h[m]; h[m] = h[i]; h[i] = tt
			i = m
	return t


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
