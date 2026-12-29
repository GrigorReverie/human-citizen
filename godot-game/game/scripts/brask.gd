extends Node3D
class_name Brask
## The Brask (round 14 export) in the game: loads brask.glb + brask_export.json and drives
##  - damage per zone: exactly one of dmg_<zone>_L0..L3 shown per zone (+ decals per level)
##  - maintenance panels: open_<panel> shown instead of dmg_<zone>_L0 while that zone is clean
##  - liveries: paint-zone colours + livery_<name> stencils (engine stencils hide at pod level 2+)
##  - pivots: pivot_tilt_pod_N (flight 0 .. hover -90 deg) and pivot_break_<wing> (droop when wrecked, only once
##    landed with the engines off: in the air the pod's own thrust holds the broken wing up)
##  - ground groups (<group>_ground, round 15): debris and removed service plates lying on the pad. They stay in the
##    world (not on the ship), and damage debris only falls off once the ship has landed
##  - collision for the parts at captain height, switched with the groups
##  - effects from damage_model.json (thrust, lift, air venting) via DamageModel
## Blender coords (x fwd, y left, z up) -> Godot (x, z, -y). Nose is +X.

signal changed

const PAINT := preload("res://shaders/paint.gdshader")
const GLASS := preload("res://shaders/glass.gdshader")
const GLB := preload("res://ships/brask/brask.glb")
## art pass (round 16): crease shadows baked in Blender by brask-r10/bake.py. R form shadow, G crease dirt, B flatness
## (worn edges). Big skins read it through their UVs, small parts carry R and G in their vertex colours.
const BAKE := preload("res://ships/brask/brask_bake.png")
const ZONE_ORDER := ["pod_1", "pod_2", "pod_3", "pod_4", "wing_FL", "wing_FR", "wing_RL", "wing_RR",
	"side_bay_L", "side_bay_R", "roof", "cockpit", "hold"]
const TILT_TIME := 3.5          # s, flight <-> hover (round 10 mechanic)
const BREAK_TIME := 1.2
const DROP_H := 3.2             # m, debris falls from about the gear doors / wing underside
const WING_OF_POD := {"1": "wing_FL", "2": "wing_FR", "3": "wing_RL", "4": "wing_RR"}
const KIND := {"scorch": 1, "soot": 2, "scrape": 3, "bare": 4, "graze": 5, "primer": 6}
## material look table: name -> [metal, emission, paint_zone]
const MAT := {
	"baremetal": [1.0, 0.0, 0.0], "steel": [0.6, 0.0, 0.0], "frame_al": [0.5, 0.0, 0.0], "fanmetal": [0.8, 0.0, 0.0],
	"heatmetal": [0.7, 0.0, 0.0], "valve": [0.3, 0.0, 0.0], "screen": [0.0, 0.7, 0.0], "screen2": [0.0, 0.7, 0.0],
	"lampstrip": [0.0, 1.4, 0.0], "zone_main": [0.0, 0.0, 1.0], "zone_second": [0.0, 0.0, 1.0],
	"zone_under": [0.0, 0.0, 1.0], "zone_accent": [0.0, 0.0, 1.0], "zone_patch_a": [0.0, 0.0, 1.0],
	"zone_patch_b": [0.0, 0.0, 1.0], "hull": [0.0, 0.0, 1.0], "plate": [0.2, 0.0, 0.0],
}

var info: Dictionary            # brask_export.json
var model: DamageModel
var glb: Node3D
var lift := 2.4
var groups := {}                # group name -> Node3D
var group_shapes := {}          # group name -> [CollisionShape3D]
var pivots := {}                # "tilt_pod_1" -> Node3D
var pivot_rest := {}            # pivot -> Transform3D relative to the ship at rest
var frame_of := {}              # MeshInstance3D -> frame id ("ship", "tilt_pod_1", ...)
var mats := {}                  # key -> ShaderMaterial
var mats_by_frame := {}         # frame -> [ShaderMaterial]
var mats_by_name := {}          # material name -> [ShaderMaterial]
var glow_mats := {}             # "fire1".."fire4", "blue1".. -> [ShaderMaterial]
var mesh_instances: Array[MeshInstance3D] = []
var height_material: Material   # set by the height field before build()
var art := true                 # art pass on (set_art): baked shadows + the Blender paint recipe in the paint shader

var levels := {}                # zone -> 0..3
var open_panels := {}           # panel -> true
var livery := "trader"
var tilt := 0.0                 # 0 flight .. 1 hover (current)
var tilt_goal := 0.0
var breaks := {}                # wing -> current droop 0..1
var glow_fire := 0.0            # burner glow level (0 parked, ~3 flight, ~7 hover)
var moving := false             # a pivot moved this frame (height buffer must redraw)
var settled := true             # landed, pods level, engines off (set by the game); broken wings sag, debris falls
var ground_rest := {}           # ground group -> Transform3D (world, ship parked at its spot)
var ground_centre := {}         # ground group -> Vector3 (world centre, for the tumble)
var ground_drop := {}           # ground group -> -1 not on the ground yet, else seconds since it started to fall
var _ground_want := {}          # ground groups the current state shows
var _frames := 0
var _dirty_vis := true
var solid_below := 2.3           # parts reaching below this height get collision (the slice kneels 2.6 m: 4.9)
var exterior := true            # false while the cutaway interior is shown (the hull keeps casting its shadow)
# moving parts (round 16): legs, gear-bay doors, stern ramp, keyed in brask_export.json "moving" (see brask-r10/moving.py)
var gear := 0.0                 # 0 down .. 1 up and stowed (bay doors open, legs fold in, doors close)
var hang := 0.0                 # height above the landed height, 0 .. 3 m: the legs stretch out as she lifts
var kneel := 0.0                # 0 standing .. 1 kneeling (the game lowers the ship 2.6 m itself)
var ramp_shut := 1.0            # stern ramp, 1 shut .. 0 down on the pad (only while kneeling)
var mv_chan := {}               # channel -> Array of values
var mv_keys := {}               # pivot name -> {channel: Array[Transform3D]} (already in the pivot's parent frame)
var _mv_state := ""
# merged drawing (pixel game): parts that keep still are drawn as one mesh for the hull + one per engine pod
var merge_static := false       # set before add_child; off = every part draws on its own (the 3D game)
var merged_on := false
var _mg := []                   # [{mi, mat, glass_mat, img, lut, src}] while merged
var _mg_cache := {}             # pose key -> [{node, mesh, src, glass}]
var _mg_pk := ""
var _mg_quiet := 0.0
var _mg_sync := false


func _ready() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://ships/brask/brask_export.json"))
	lift = float(info.get("lift", 2.4))
	model = DamageModel.new()
	for z in ZONE_ORDER:
		levels[z] = 0
	for w in ["FL", "FR", "RL", "RR"]:
		breaks[w] = 0.0
	glb = GLB.instantiate()
	add_child(glb)
	var root: Node3D = glb.get_node("Brask")
	for n in root.find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		if n is MeshInstance3D:
			continue
		if nm.begins_with("pivot_"):
			pivots[nm.substr(6)] = n
		else:
			groups[nm] = n
	for p in pivots:
		pivot_rest[p] = _rel(pivots[p])
	_read_moving()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		_dress(mi)
	for g in groups:
		if String(g).ends_with("_ground"):
			var n: Node3D = groups[g]
			ground_rest[g] = n.global_transform
			var box := AABB()
			var first := true
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				if mi.get_parent() != n:
					continue
				var a: AABB = mi.global_transform * mi.get_aabb()
				box = a if first else box.merge(a)
				first = false
			if box.position.y < 0.0:       # safety: a plate that dips into the pad sits on it instead
				n.global_position.y -= box.position.y
				box.position.y = 0.0
			ground_rest[g] = n.global_transform
			ground_centre[g] = box.get_center()
			ground_drop[g] = -100.0
			n.top_level = true
			n.global_transform = ground_rest[g]
	apply_all()


func _rel(n: Node3D) -> Transform3D:
	return global_transform.affine_inverse() * n.global_transform


## keys carry a piece's rest shape (ship frame) to its posed shape; turned here into the pivot's own transform:
## T = P^-1 * A * P * T0, P = the pivot's parent in the ship frame, T0 the pivot's rest transform
func _read_moving() -> void:
	var mv: Dictionary = info.get("moving", {})
	if mv.is_empty():
		return
	for c in mv["channels"]:
		mv_chan[c] = mv["channels"][c]
	for n in mv["parts"]:
		var pn := "move_" + String(n)
		if not pivots.has(pn):
			continue
		var node: Node3D = pivots[pn]
		var par := _rel(node.get_parent())
		var par_inv := par.affine_inverse()
		var t0 := node.transform
		var d := {}
		for c in mv_chan:
			var arr: Array = []
			for k in mv["parts"][n][c]:
				var a := Transform3D(Basis(Vector3(k[0], k[1], k[2]), Vector3(k[3], k[4], k[5]), Vector3(k[6], k[7], k[8])), Vector3(k[9], k[10], k[11]))
				arr.append(par_inv * a * par * t0)
			d[c] = arr
		mv_keys[pn] = d


func has_moving() -> bool:
	return not mv_keys.is_empty()


## exactly one channel at a time; they meet end to end (see moving.py)
func _moving_channel() -> Array:
	if kneel > 0.0005:
		if kneel >= 0.9995:
			return ["ramp", clampf(ramp_shut, 0.0, 1.0)]
		return ["kneel", kneel]
	if gear > 0.0005:
		return ["fold", gear]
	return ["hang", clampf(hang, 0.0, 3.0)]


func _pose_moving() -> void:
	if mv_keys.is_empty():
		return
	var ch := _moving_channel()
	var c: String = ch[0]
	var v: float = ch[1]
	var st := "%s%.4f" % [c, v]
	if st == _mv_state:
		return
	_mv_state = st
	moving = true
	var vals: Array = mv_chan[c]
	var i := 0
	while i < vals.size() - 2 and v > float(vals[i + 1]):
		i += 1
	var a := float(vals[i])
	var b := float(vals[i + 1])
	var t := clampf((v - a) / maxf(b - a, 1e-6), 0.0, 1.0)
	for pn in mv_keys:
		var arr: Array = mv_keys[pn][c]
		var x: Transform3D = arr[i]
		var y: Transform3D = arr[i + 1]
		pivots[pn].transform = Transform3D(Basis(x.basis.x.lerp(y.basis.x, t), x.basis.y.lerp(y.basis.y, t), x.basis.z.lerp(y.basis.z, t)), x.origin.lerp(y.origin, t))


## world positions of the four landing pads' soles (for gear prints and dust); empty without moving parts
func gear_pads() -> Array:
	var out := []
	for pn in ["move_LEG_f-1_pad", "move_LEG_f1_pad", "move_LEG_r-1_pad", "move_LEG_r1_pad"]:
		if not pivots.has(pn):
			continue
		var box := AABB()
		var first := true
		for mi in pivots[pn].find_children("*", "MeshInstance3D", true, false):
			var a: AABB = mi.global_transform * mi.get_aabb()
			box = a if first else box.merge(a)
			first = false
		if not first:
			out.append(box)
	return out


# ------------------------------------------------------------------ materials
func _frame_for(n: Node) -> String:
	var p := n.get_parent()
	while p and p != glb:
		var nm := String(p.name)
		if nm.ends_with("_ground"):
			return "g:" + nm
		if nm.begins_with("pivot_"):
			return nm.substr(6)
		p = p.get_parent()
	return "ship"


func _decal_zone(group: String) -> String:
	if group.begins_with("dmg_"):
		var core := group.substr(4).get_slice("__", 0).trim_suffix("_ground")       # e.g. pod_1_L2 / side_bay_R_L3
		return core.substr(0, core.length() - 3)
	if group.begins_with("base__tilt_pod_"):
		return "pod_" + group.substr(15)
	return ""


func _dress(mi: MeshInstance3D) -> void:
	mesh_instances.append(mi)
	var group := String(mi.get_parent().name)
	var frame := _frame_for(mi)
	frame_of[mi] = frame
	var dz := _decal_zone(group)
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var is_glass := false
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s)
		var mname := String(src.resource_name) if src else "steel"
		if mname == "glass":
			is_glass = true
		var fmt: int = mi.mesh.surface_get_format(s)
		var bake: int = 1 if fmt & Mesh.ARRAY_FORMAT_TEX_UV else (2 if fmt & Mesh.ARRAY_FORMAT_COLOR else 0)
		mi.set_surface_override_material(s, _material(mname, frame, dz, src, bake))
	# height buffer copy (top + bottom passes see layer 2 only); glass casts no shadow
	if height_material and not is_glass:
		var h := MeshInstance3D.new()
		h.mesh = mi.mesh
		h.layers = 2
		h.material_override = height_material
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(h)
	# collision for whatever reaches down to captain height (gear, legs, belly, ramp)
	var aabb := mi.global_transform * mi.get_aabb()
	if aabb.position.y < solid_below and not is_glass:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
		if not group_shapes.has(group):
			group_shapes[group] = []
		group_shapes[group].append(cs)


func _material(mname: String, frame: String, dz: String, src: Material, bake := 0) -> ShaderMaterial:
	var key := "%s|%s|%s" % [mname, frame, dz] if bake == 0 else "%s|%s|%s|%d" % [mname, frame, dz, bake]
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	var col := Color(0.5, 0.5, 0.5)
	if src is BaseMaterial3D:
		col = src.albedo_color
	if mname == "glass":
		m.shader = GLASS
	else:
		m.shader = PAINT
		m.set_shader_parameter("albedo", col)
		var t: Array = MAT.get(mname, [0.0, 0.0, 0.0])
		m.set_shader_parameter("metal", t[0])
		m.set_shader_parameter("emission", t[1])
		m.set_shader_parameter("emission_color", col.lightened(0.3))
		m.set_shader_parameter("paint_zone", t[2])
		m.set_shader_parameter("grain", 0.035 if t[2] > 0.5 else 0.02)
		m.set_shader_parameter("art", 1.0 if art else 0.0)
		m.set_shader_parameter("bake_src", bake)
		m.set_shader_parameter("bake_map", BAKE)
		m.set_shader_parameter("ship_lift", lift)
		if mname.begins_with("glow_"):
			var blue := mname == "glow_blue"
			m.set_shader_parameter("albedo", Color(0.2, 0.2, 0.22))
			m.set_shader_parameter("emission_color", Color(0.45, 0.7, 1.0) if blue else Color(1.0, 0.55, 0.2))
			var pod := frame.substr(9) if frame.begins_with("tilt_pod_") else "0"
			var gk := ("blue" if blue else "fire") + pod
			if not glow_mats.has(gk):
				glow_mats[gk] = []
			glow_mats[gk].append(m)
	if not mats_by_frame.has(frame):
		mats_by_frame[frame] = []
	mats_by_frame[frame].append(m)
	if not mats_by_name.has(mname):
		mats_by_name[mname] = []
	mats_by_name[mname].append(m)
	m.set_meta("decal_zone", dz)
	m.set_meta("pkey", "%s|%d" % [mname, bake])
	mats[key] = m
	return m


# ------------------------------------------------------------------ state
func set_level(zone: String, lvl: int) -> void:
	levels[zone] = clampi(lvl, 0, 3)
	_dirty_vis = true
	changed.emit()


func set_levels(d: Dictionary) -> void:
	for z in ZONE_ORDER:
		levels[z] = clampi(int(d.get(z, 0)), 0, 3)
	_dirty_vis = true
	changed.emit()


func set_panel(panel: String, open: bool) -> void:
	if open:
		open_panels[panel] = true
	else:
		open_panels.erase(panel)
	_dirty_vis = true
	changed.emit()


func panel_allowed(panel: String) -> bool:
	return panel_block(panel) == ""


## why a service panel can't be opened now ("" = it can): only on the ground, only on a clean zone, and a cowl's
## armour goes on the pad beside its engine, so not under a broken wing (that wing's debris lies there)
func panel_block(panel: String) -> String:
	if not settled:
		return "landed only"
	if levels[info["panels"][panel]["zone"]] != 0:
		return "damaged"
	if panel.begins_with("cowl_") and int(levels[WING_OF_POD[panel.substr(5)]]) >= 3:
		return "wing broken"
	return ""


func set_livery(name: String) -> void:
	livery = name
	_dirty_vis = true
	changed.emit()


## Art pass on / off (the TEST panel's before / after switch).
func set_art(on: bool) -> void:
	art = on
	for m in mats.values():
		if m.shader == PAINT:
			m.set_shader_parameter("art", 1.0 if on else 0.0)
	_mg_sync = true
	changed.emit()


func set_tilt_goal(v: float) -> void:
	tilt_goal = clampf(v, 0.0, 1.15)        # a little past straight down when backing up


func state() -> Dictionary:
	return model.state(levels)


func apply_all() -> void:
	# hide every switchable group, then show what the state asks for
	for g in groups:
		if g == "base" or g.begins_with("base__"):
			_show(g, true)
		elif g.begins_with("dmg_") or g.begins_with("open_") or g.begins_with("livery_"):
			_show(g, false)
	var zones: Dictionary = info["zones"]
	_ground_want.clear()
	for z in zones:
		var lvl := int(levels[z])
		var shown: Array = zones[z]["groups"][str(lvl)]
		var panel_open := false
		if lvl == 0:
			for p in info["panels"]:
				if info["panels"][p]["zone"] == z and open_panels.has(p):
					panel_open = true
					for g in info["panels"][p]["groups"]:
						_show(g, true)
					for g in info["panels"][p].get("ground", []):
						_ground_want[g] = "panel"
		if not panel_open:
			for g in shown:
				_show(g, true)
			for g in zones[z].get("ground", {}).get(str(lvl), []):
				_ground_want[g] = "debris"
	var lv: Dictionary = info["liveries"][livery]
	for g in lv["groups"]:
		_show(g, true)
	for pod in lv["engine_stencils"]:
		var hide: bool = int(levels["pod_" + pod]) >= 2 or open_panels.has("cowl_" + pod)
		for g in lv["engine_stencils"][pod]:
			_show(g, not hide)
	_apply_livery_colours()
	_apply_decals()
	_dirty_vis = false
	moving = true
	if merge_static:            # what is shown changed: build the merged meshes again once she keeps still
		_merge_off()
		_mg_cache.clear()
		_mg_quiet = 0.0


func _show(g: String, v: bool) -> void:
	if not groups.has(g):
		return
	groups[g].visible = v
	for cs in group_shapes.get(g, []):
		cs.disabled = not v


func _apply_livery_colours() -> void:
	var lv: Dictionary = info["liveries"][livery]
	var c: Dictionary = lv["colours"]
	var zone_mats: Dictionary = info["paint_zone_materials"]
	for mname in zone_mats:
		var key: String = zone_mats[mname]
		if not c.has(key):
			continue
		var a: Array = c[key]
		var col := Color(a[0], a[1], a[2]).linear_to_srgb()
		for m in mats_by_name.get(mname, []):
			m.set_shader_parameter("albedo", col)
	for list in mats_by_name.values():
		for m in list:
			m.set_shader_parameter("wear", c.get("wear", 0.0))
			m.set_shader_parameter("grime", c.get("grime", 0.0))
			m.set_shader_parameter("rust", c.get("rust", 0.0))
			m.set_shader_parameter("fade", c.get("fade", 0.0))
			m.set_shader_parameter("swap", c.get("swap", 0.0))


## Blender model coords (+lift) -> Godot ship space
func b2g(v: Array, add_lift := true) -> Vector3:
	return Vector3(v[0], v[2] + (lift if add_lift else 0.0), -v[1])


func _apply_decals() -> void:
	var by_zone := {}
	for z in ZONE_ORDER:
		var lvl := int(levels[z])
		var a := []
		var b := []
		var c := []
		if lvl > 0 and info["decals"].has(z):
			for d in info["decals"][z].get(str(lvl), []):
				if a.size() >= 8:
					break
				var kind: int = KIND.get(d["kind"], 0)
				var p := b2g(d["c"])
				a.append(Vector4(p.x, p.y, p.z, kind))
				var dir := b2g(d.get("dir", [0, 0, 0]), false)
				b.append(Vector4(dir.x, dir.y, dir.z, float(d.get("L", 0.0))))
				if d["kind"] == "primer":
					var h: Array = d["half"]
					c.append(Vector4(h[0], 1.0, h[2], h[1]))      # half x, alpha, half y(up), half z
				else:
					c.append(Vector4(float(d.get("r", d.get("w", 1.0))), float(d.get("a", 0.85)), 0.0, 0.0))
		while a.size() < 8:
			a.append(Vector4.ZERO)
			b.append(Vector4.ZERO)
			c.append(Vector4.ZERO)
		by_zone[z] = [a, b, c, mini(8, info["decals"].get(z, {}).get(str(lvl), []).size()) if lvl > 0 else 0]
	for m in mats.values():
		var dz: String = m.get_meta("decal_zone")
		if dz == "" or not by_zone.has(dz):
			continue
		var d: Array = by_zone[dz]
		m.set_shader_parameter("dec_a", d[0])
		m.set_shader_parameter("dec_b", d[1])
		m.set_shader_parameter("dec_c", d[2])
		m.set_shader_parameter("dec_n", d[3])


# ------------------------------------------------------------------ pivots + glow
func _process(delta: float) -> void:
	if _dirty_vis:
		apply_all()
	moving = false
	_frames += 1
	_ground_step(delta)
	if not is_equal_approx(tilt, tilt_goal):
		tilt = move_toward(tilt, tilt_goal, delta / TILT_TIME)
		moving = true
	for w in breaks:
		var goal := 1.0 if int(levels["wing_" + w]) >= 3 and settled else 0.0
		if not is_equal_approx(breaks[w], goal):
			breaks[w] = move_toward(breaks[w], goal, delta / BREAK_TIME)
			moving = true
	_pose()
	_pose_moving()
	_update_frames()
	if merge_static:
		_merge_step(delta)


func _pose() -> void:
	var pv: Dictionary = info["pivots"]
	for w in ["FL", "FR", "RL", "RR"]:
		var k: String = "break_wing_" + w
		if pivots.has(k):
			var ang: float = deg_to_rad(float(pv[k]["wrecked_deg"])) * _ease(breaks[w])
			pivots[k].basis = Basis(Vector3.RIGHT, ang)
	for i in range(1, 5):
		var k := "tilt_pod_%d" % i
		if pivots.has(k):
			var ang := deg_to_rad(float(pv[k]["hover_deg"])) * (_ease(tilt) if tilt <= 1.0 else tilt)
			# Blender axis +Y = Godot -Z
			pivots[k].basis = Basis(Vector3(0, 0, -1), ang)


## Ground groups: removed panels are simply there (the crew laid them down); damage debris falls off the ship
## once it has landed (at the start of the game it is already lying there). Nothing appears on the pad in flight.
func _ground_step(delta: float) -> void:
	const OFF := -100.0
	var fall := sqrt(2.0 * DROP_H / 9.8)
	var i := 0
	for g in ground_drop:
		i += 1
		var n: Node3D = groups[g]
		var want: String = _ground_want.get(g, "")
		var t: float = ground_drop[g]
		if want == "":
			t = OFF
		elif t <= OFF + 1.0:
			if want == "panel" or _frames < 4:
				t = 99.0                         # already lying there
			elif settled:
				t = -0.18 * float(i % 5)         # starts to fall after a small stagger
		elif t < 50.0:
			t += delta
		ground_drop[g] = t
		var on := t >= 0.0
		if n.visible != on:
			_show(g, on)
		if not on:
			continue
		var x: Transform3D = ground_rest[g]
		if t < fall + 0.35:
			var dy := 0.0
			var ang := 0.0
			if t < fall:
				var k := t / fall
				dy = DROP_H * (1.0 - k * k)
				ang = 0.5 * (1.0 - k)
			else:
				dy = 0.14 * sin((t - fall) / 0.35 * PI)
			var c: Vector3 = ground_centre[g]
			var axis := Vector3(1, 0, 0.6 * (1.0 if i % 2 == 0 else -1.0)).normalized()
			x = Transform3D(Basis(axis, ang), c + Vector3(0, dy, 0)) * Transform3D(Basis(), -c) * x
			moving = true
		n.global_transform = x


func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


## rest_from_world for every frame, so paint noise and decals ride on tilting pods and drooping wings
func _update_frames() -> void:
	var ship_inv := global_transform.affine_inverse()
	for f in mats_by_frame:
		var x: Transform3D
		if f == "ship":
			x = ship_inv
		elif f.begins_with("g:"):
			var g: String = f.substr(2)
			x = ground_rest[g] * groups[g].global_transform.affine_inverse()
		else:
			x = pivot_rest[f] * pivots[f].global_transform.affine_inverse()
		var m4 := Projection(x)
		for m in mats_by_frame[f]:
			m.set_shader_parameter("rest_from_world", m4)


## The cutaway interior hides the hull: the meshes leave the camera's layer, their height-buffer copies stay.
func set_exterior(v: bool) -> void:
	if v == exterior:
		return
	exterior = v
	for mi in mesh_instances:
		mi.layers = 1 if v and not merged_on else 0
	for e in _mg:
		e["mi"].layers = 1 if v else 0


## Greybox until the glb has a real ramp: cut the closed stern ramp out of the hull paint.
func set_ramp_clip(open: bool) -> void:
	if has_moving():
		open = false             # the real ramp opens itself
	for m in mats_by_frame.get("ship", []):
		if m.shader == PAINT:
			m.set_shader_parameter("ramp_open", 1.0 if open else 0.0)


func set_glow(fire: Dictionary, blue := 0.0) -> void:
	## fire = {"1": level, ...}: burner glow per pod (a dead pod stays dark)
	for i in range(1, 5):
		for m in glow_mats.get("fire%d" % i, []):
			m.set_shader_parameter("emission", float(fire.get(str(i), 0.0)))
		for m in glow_mats.get("blue%d" % i, []):
			m.set_shader_parameter("emission", blue)
	_mg_sync = true


# ------------------------------------------------------------------ hits
## Ray (world) against the zone hit boxes; pods and wings follow their pivots. Returns "" if none.
func hit_zone(from: Vector3, dir: Vector3) -> String:
	var best := ""
	var best_t := INF
	for z in info["zones"]:
		var frame := "ship"
		if z.begins_with("pod_"):
			frame = "tilt_pod_" + z.substr(4)
		elif z.begins_with("wing_"):
			frame = "break_wing_" + z.substr(5)
		var x: Transform3D = global_transform.affine_inverse() if frame == "ship" else pivot_rest[frame] * pivots[frame].global_transform.affine_inverse()
		var o := x * from
		var d := (x.basis * dir).normalized()
		for hb in info["zones"][z]["hit_boxes"]:
			var lo := Vector3(hb[0], hb[4], -hb[3])
			var hi := Vector3(hb[1], hb[5], -hb[2])
			var t := _ray_box(o, d, lo, hi)
			if t >= 0.0 and t < best_t:
				best_t = t
				best = z
	return best


static func _ray_box(o: Vector3, d: Vector3, lo: Vector3, hi: Vector3) -> float:
	var t0 := -INF
	var t1 := INF
	for i in 3:
		if absf(d[i]) < 1e-8:
			if o[i] < lo[i] or o[i] > hi[i]:
				return -1.0
		else:
			var a := (lo[i] - o[i]) / d[i]
			var b := (hi[i] - o[i]) / d[i]
			t0 = maxf(t0, minf(a, b))
			t1 = minf(t1, maxf(a, b))
	if t1 < maxf(t0, 0.0):
		return -1.0
	return maxf(t0, 0.0)


# ------------------------------------------------------------------ where things vent, burn and leak (ship space)
const VENT_AT := {
	"engineering": [Vector3(3.6, 13.33, 1.4), Vector3(0, 1, 0)],          # roof hole
	"hold": [Vector3(-17.2, 13.6, 4.4), Vector3(0, 1, 0)],                # hold roof hole
	"cockpit": [Vector3(24.0, 9.6, 2.6), Vector3(0.2, 0.35, 1.0)],        # shattered right side pane
}


func vent_points(breach: Dictionary) -> Array:
	## [room, position, direction] for each breached room (crew deck vents through the side bay holes)
	var out := []
	for room in breach:
		if room == "crew_deck":
			if int(levels["side_bay_L"]) >= 3:
				out.append([room, Vector3(-1.8, 9.0, -8.7), Vector3(0, 0.15, -1)])
			if int(levels["side_bay_R"]) >= 3:
				out.append([room, Vector3(-1.8, 9.0, 8.7), Vector3(0, 0.15, 1)])
		elif VENT_AT.has(room):
			out.append([room, VENT_AT[room][0], VENT_AT[room][1].normalized()])
	return out


# ------------------------------------------------------------------ merged drawing (pixel game)
## The 3D game draws ~290 parts one by one (each gear leg piece, door and pod part is its own moving piece, so each
## needs its own draw). Once nothing has moved for a moment, the pixel game draws the hull and everything fixed to it
## as ONE mesh and each engine pod as one more (pods tilt on their own pivots), plus glass: about 10 draws.
## Each vertex carries its material's number in UV2.x; the values sit in a small picture the paint shader reads.
## Anything that moves again (gear, doors, ramp, a wing breaking, damage shown) switches back to the parts first.
func _pose_key() -> String:
	var k := _mv_state
	for w in breaks:
		k += "|%.3f" % breaks[w]
	return k


func _merge_step(delta: float) -> void:
	var pk := _pose_key()
	if pk != _mg_pk:
		_mg_pk = pk
		_mg_quiet = 0.0
		_merge_off()
		return
	_mg_quiet += delta
	if not merged_on and _mg_quiet > 0.35:
		_merge_on(pk)
	if merged_on:
		var ship_inv := Projection(global_transform.affine_inverse())
		for e in _mg:
			var f: String = e["frame"]
			var x := Projection(ship_inv) if f == "ship" else Projection(pivot_rest[f] * pivots[f].global_transform.affine_inverse())
			e["mat"].set_shader_parameter("rest_from_world", x)
		if _mg_sync:
			_merge_sync()


func _merge_target(mi: MeshInstance3D) -> String:
	var p := mi.get_parent()
	while p and p != glb:
		var nm := String(p.name)
		if nm.ends_with("_ground"):
			return ""                    # lies on the ground on its own
		if nm.begins_with("pivot_tilt_pod_"):
			return nm.substr(6)
		p = p.get_parent()
	return "ship"


## Packed arrays joined directly (Grigor 12-21: the test link crashed on his iPhone while taking off: the old
## SurfaceTool join of ~245k vertices took ~56 MB on top for a moment, each time the gear folded). Same mesh, far less
## memory: one set of packed arrays per target and kind, vertices moved into the target's frame as they are added.
func _merge_build() -> Array:
	var tools := {}                     # target -> {"paint": acc, "glass": acc, "src": [], "idx": {}, "glass_mat": m}
	for mi in mesh_instances:
		if not mi.is_visible_in_tree():
			continue
		var t := _merge_target(mi)
		if t == "":
			continue
		if not tools.has(t):
			tools[t] = {"paint": null, "glass": null, "src": [], "idx": {}, "glass_mat": null}
		var d: Dictionary = tools[t]
		var ref: Node3D = self if t == "ship" else pivots[t]
		var xf := ref.global_transform.affine_inverse() * mi.global_transform
		var nxf := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)
		for s in mi.mesh.get_surface_count():
			var m: ShaderMaterial = mi.get_surface_override_material(s)
			var arr := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: int = vs.size()
			if n == 0:
				continue
			var kind := "glass" if m.shader == GLASS else "paint"
			var id := 0
			if kind == "paint":
				var pk: String = m.get_meta("pkey", "")
				if not d["idx"].has(pk):
					d["idx"][pk] = d["src"].size()
					d["src"].append(m)
				id = d["idx"][pk]
			elif d["glass_mat"] == null:
				d["glass_mat"] = m
			if d[kind] == null:
				d[kind] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(),
					"c": PackedColorArray(), "i": PackedInt32Array()}
			var a: Dictionary = d[kind]
			# packed arrays are values: take each out, grow it, put it back
			var av: PackedVector3Array = a["v"]
			var an: PackedVector3Array = a["n"]
			var auv: PackedVector2Array = a["uv"]
			var auv2: PackedVector2Array = a["uv2"]
			var ac: PackedColorArray = a["c"]
			var dst: PackedInt32Array = a["i"]
			var base: int = av.size()
			av.append_array(xf * vs)
			var nr = arr[Mesh.ARRAY_NORMAL]
			if nr != null and (nr as PackedVector3Array).size() == n:
				an.append_array(nxf * (nr as PackedVector3Array))
			else:
				var z := PackedVector3Array()
				z.resize(n)
				z.fill(Vector3.UP)
				an.append_array(z)
			var uv = arr[Mesh.ARRAY_TEX_UV]
			if uv != null and (uv as PackedVector2Array).size() == n:
				auv.append_array(uv)
			else:
				var z2 := PackedVector2Array()
				z2.resize(n)
				auv.append_array(z2)
			var u2 := PackedVector2Array()
			u2.resize(n)
			u2.fill(Vector2(id, 0))
			auv2.append_array(u2)
			var col = arr[Mesh.ARRAY_COLOR]
			if col != null and (col as PackedColorArray).size() == n:
				ac.append_array(col)
			else:
				var zc := PackedColorArray()
				zc.resize(n)
				zc.fill(Color.WHITE)
				ac.append_array(zc)
			var ix = arr[Mesh.ARRAY_INDEX]
			var at := dst.size()
			if ix != null and (ix as PackedInt32Array).size() > 0:
				var src_i: PackedInt32Array = ix
				dst.append_array(src_i)
				if base > 0:
					for k in src_i.size():
						dst[at + k] += base
			else:
				dst.resize(at + n)
				for k in n:
					dst[at + k] = base + k
			a["v"] = av
			a["n"] = an
			a["uv"] = auv
			a["uv2"] = auv2
			a["c"] = ac
			a["i"] = dst
	var res := []
	for t in tools:
		var d: Dictionary = tools[t]
		var mesh := ArrayMesh.new()
		for kind in ["paint", "glass"]:
			if d[kind] == null:
				continue
			var a: Dictionary = d[kind]
			var out := []
			out.resize(Mesh.ARRAY_MAX)
			out[Mesh.ARRAY_VERTEX] = a["v"]
			out[Mesh.ARRAY_NORMAL] = a["n"]
			out[Mesh.ARRAY_TEX_UV] = a["uv"]
			out[Mesh.ARRAY_TEX_UV2] = a["uv2"]
			out[Mesh.ARRAY_COLOR] = a["c"]
			out[Mesh.ARRAY_INDEX] = a["i"]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
			d[kind] = null
		res.append({"frame": t, "mesh": mesh, "src": d["src"], "glass_mat": d["glass_mat"], "has_paint": mesh.get_surface_count() > 0 and d["src"].size() > 0})
	return res


func _merge_on(pk: String) -> void:
	if not _mg_cache.has(pk):
		if _mg_cache.size() > 3:
			_mg_cache.clear()
		_mg_cache[pk] = _merge_build()
	for b in _mg_cache[pk]:
		var t: String = b["frame"]
		var mi := MeshInstance3D.new()
		mi.name = "merged_" + t
		mi.mesh = b["mesh"]
		mi.layers = 1 if exterior else 0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var src: Array = b["src"]
		var img := Image.create(maxi(src.size(), 1), 3, false, Image.FORMAT_RGBA8)   # 8-bit: float pictures read black on some phones
		var lut := ImageTexture.create_from_image(img)
		var mat := ShaderMaterial.new()
		mat.shader = PAINT
		var first: ShaderMaterial = src[0] if src.size() > 0 else null
		if first:
			for u in ["art", "bake_map", "ship_lift", "wear", "grime", "rust", "fade", "swap", "ramp_open"]:
				mat.set_shader_parameter(u, first.get_shader_parameter(u))
		mat.set_shader_parameter("merged", 1.0)
		mat.set_shader_parameter("mat_lut", lut)
		# decals: the zones of this part of the ship (at most 8 in all)
		var da := []
		var db := []
		var dc := []
		var seen := {}
		for m in src:
			var dz: String = m.get_meta("decal_zone")
			if dz == "" or seen.has(dz):
				continue
			seen[dz] = true
			var dn: int = int(m.get_shader_parameter("dec_n"))
			var A = m.get_shader_parameter("dec_a")
			var B = m.get_shader_parameter("dec_b")
			var C = m.get_shader_parameter("dec_c")
			for i in dn:
				if da.size() < 8:
					da.append(A[i])
					db.append(B[i])
					dc.append(C[i])
		var dn_all := da.size()
		while da.size() < 8:
			da.append(Vector4.ZERO)
			db.append(Vector4.ZERO)
			dc.append(Vector4.ZERO)
		mat.set_shader_parameter("dec_a", da)
		mat.set_shader_parameter("dec_b", db)
		mat.set_shader_parameter("dec_c", dc)
		mat.set_shader_parameter("dec_n", dn_all)
		var s := 0
		if b["has_paint"]:
			mi.set_surface_override_material(0, mat)
			s = 1
		if b["glass_mat"] != null and s < b["mesh"].get_surface_count():
			mi.set_surface_override_material(s, b["glass_mat"])
		var parent: Node3D = self if t == "ship" else pivots[t]
		parent.add_child(mi)
		_mg.append({"frame": t, "mi": mi, "mat": mat, "img": img, "lut": lut, "src": src})
	for mi in mesh_instances:
		if _merge_target(mi) != "":
			mi.layers = 0
	merged_on = true
	_merge_sync()


func _merge_sync() -> void:
	_mg_sync = false
	for e in _mg:
		var img: Image = e["img"]
		var src: Array = e["src"]
		for i in src.size():
			var m: ShaderMaterial = src[i]
			var a: Color = m.get_shader_parameter("albedo")
			var ec: Color = m.get_shader_parameter("emission_color")
			img.set_pixel(i, 0, Color(a.r, a.g, a.b, float(m.get_shader_parameter("paint_zone"))))
			# row 1 packed for 8 bits: metal, emission / 8, bake_src / 4, grain * 10 (paint.gdshader unpacks)
			img.set_pixel(i, 1, Color(float(m.get_shader_parameter("metal")), clampf(float(m.get_shader_parameter("emission")) / 8.0, 0.0, 1.0),
				float(m.get_shader_parameter("bake_src")) / 4.0, clampf(float(m.get_shader_parameter("grain")) * 10.0, 0.0, 1.0)))
			img.set_pixel(i, 2, ec)
		(e["lut"] as ImageTexture).update(img)
		if src.size() > 0:
			e["mat"].set_shader_parameter("art", src[0].get_shader_parameter("art"))


func _merge_off() -> void:
	if not merged_on:
		return
	for e in _mg:
		e["mi"].queue_free()
	_mg.clear()
	merged_on = false
	for mi in mesh_instances:
		mi.layers = 1 if exterior else 0
