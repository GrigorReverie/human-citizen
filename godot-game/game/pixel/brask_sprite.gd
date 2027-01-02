class_name BraskSprite
extends Node3D
## True pixel game (Grigor 12-21 04:11Z): the flying Brask as pre-rendered turns (tools/bake_ship_turns.gd), drawn as
## one camera-facing picture with the pieces' own shader (lit by the game's sun, lamps and rim like every other
## picture). No 3D model, no 245k vertices, no merge spike: the take-off and landing crashes on his iPhone came from
## loading and re-joining the 3D ship.
## Two sets: "hover" (gear down, pods down) and "cruise" (gear up, pods level); 32 headings from 17 pictures (the
## ship is left-right symmetric: the rest are mirrored). Keeps the few things the valley reads from the 3D Brask
## (gear, tilt, set_tilt_goal, merged_on ...), so the flight code does not care which one flies.

const DATA := "res://pixel/ships/brask_fly.json"
## Grigor 12-25 23:40Z, what he misses most from V1's flying: "The 3D and the inertia the most". She now shows her
## lean (FlightCore pitch / roll, read off her own basis): nose down when she pushes off, nose up when she brakes, the
## bank of a turn or a slide. Leaning pictures (tools/bake_ship_turns.gd set=lean) ride in their own atlas, loaded
## with this flying picture (made at lift-off, freed when she parks), so the pad and a walk in town never pay for it.
## Hysteresis: a lean shows past half of the baked angle and goes under 35 %.
const LEAN_DATA := "res://pixel/ships/brask_lean.json"
const LEAN_IN := 0.5
const LEAN_OUT := 0.35

var gear := 0.0
var tilt := 1.0
var tilt_goal := 1.0
var hang := 3.0
var kneel := 0.0
var ramp_shut := 1.0
var moving := false
var settled := false
var solid_below := -1000.0
var exterior := true
var merge_static := true
var merged_on := true            # always one draw (tests read it)
var pieces: PixelPieces           # set by the valley before add_child (its material list gets "night" etc.)
var data := DATA                  # another baked set (the Burro rover: res://pixel/ships/burro_turns.json)
var set_name := ""                # the set to draw ("" = hover / cruise by the gear)
## Grigor 12-24 NOTE ("When I zoom in, the rover visual quality is lost and becomes too pixelated"): a close-up set
## at twice the detail (hd_data, baked at mpp 0.03) is used while the camera is in close (view under 34 m, back off
## over 40 m) and lets go of its pictures again further out. On the phone it rides in its own small pack (hd_pack),
## fetched the first time he zooms in, so the game pack stays under 30 MB.
static var view_m := 60.0
static var focus := Vector2(1e9, 1e9)       # the camera's ground point (valley_main): only a rover near it goes close-up
var hd_data := ""
var hd_pack := ""
var _hd := false
var lean_data := ""               # set by the valley (link lean=0 leaves it empty)
var lean := ""                    # the lean shown now: "" / "nd" / "nu" / "bank" (tests)
var _ljs: Dictionary              # the lean atlas while loaded
var _lcol: Texture2D
var _lnh: Texture2D
var _base_col: Texture2D
var _base_nh: Texture2D
var _on_lean := false             # which atlas the material holds

var _js: Dictionary
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _mat: ShaderMaterial
var ghost := false                 # a faint silhouette shows where something hides it (the rover in the forest, 12-24)
var _gmat: ShaderMaterial
var _size := Vector2(2048, 2048)
var frame := ""                   # "hover 7 flip" (tests)


const MULE_GAIN := 1.2
const ROVER_GAIN := 0.85       # (the Outrider's white panels, outrider_sprite.gd: they burned out to pure white at noon)


func _gain_on() -> bool:
	var up := get_parent()
	while up != null:
		if up.get("opts") is Dictionary:
			return str(up.opts.get("shipgain", "1")) != "0"
		up = up.get_parent()
	return true


func _ready() -> void:
	var base := data.get_basename()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://pixel/piece.gdshader")
	# 12-25: lit by a live march, not the still shade mask (it blinked in and out of its own old shadow); link mover=0 = old
	var mv := 1.0
	var up := get_parent()
	while up != null:
		if up.get("opts") is Dictionary:
			mv = 0.0 if str(up.opts.get("mover", "1")) == "0" else 1.0
			break
		up = up.get_parent()
	_mat.set_shader_parameter("mover", mv)
	# Grigor 12-30 note: "The mule seems darker than the rover. Both should look the same". Her grey hull is painted
	# about a fifth darker than the Outrider's white panels; both are brought to the same paint (link shipgain=0 = old)
	if base.get_file().begins_with("mule") and _gain_on():
		_mat.set_shader_parameter("gain", MULE_GAIN)
	elif base.get_file().begins_with("burro") and _gain_on():      # (the Outrider's turns, burro_rover.gd)
		_mat.set_shader_parameter("gain", ROVER_GAIN)
	_use(data)
	if pieces:
		pieces.mats[base.get_file()] = _mat         # night, lit ... follow the other pictures
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0.5, 0)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = q
	_mm.instance_count = 1
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.material_override = _mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.top_level = true
	_mmi.extra_cull_margin = 80.0
	add_child(_mmi)
	if ghost:
		_gmat = ShaderMaterial.new()
		_gmat.shader = preload("res://pixel/piece_ghost.gdshader")
		_gmat.render_priority = 107        # after the leaf cards, like the captain's ghost
		_gmat.set_shader_parameter("col", _mat.get_shader_parameter("col"))
		var g := MultiMeshInstance3D.new()
		g.multimesh = _mm
		g.material_override = _gmat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.top_level = true
		g.extra_cull_margin = 80.0
		add_child(g)
	_draw()


func _exit_tree() -> void:
	var key := data.get_basename().get_file()
	if pieces and pieces.mats.get(key) == _mat:
		pieces.mats.erase(key)


func set_tilt_goal(v: float) -> void:
	tilt_goal = clampf(v, 0.0, 1.15)


func set_glow(_fire: Dictionary, _blue := 0.0) -> void:
	pass


func set_exterior(v: bool) -> void:
	exterior = v
	visible = v


func _use(d: String) -> void:
	var base := d.get_basename()
	_js = JSON.parse_string(FileAccess.get_file_as_string(d))
	_size = Vector2(_js["size"][0], _js["size"][1])
	_base_col = load(base + "_col.png")
	_base_nh = load(base + "_nh.png")
	_mat.set_shader_parameter("col", _base_col)
	_mat.set_shader_parameter("nh", _base_nh)
	_on_lean = false
	if _gmat:
		_gmat.set_shader_parameter("col", _mat.get_shader_parameter("col"))


func _process(delta: float) -> void:
	tilt = move_toward(tilt, tilt_goal, delta / 2.0)
	if hd_data != "" and visible:
		var gp := Vector2(global_position.x, global_position.z)
		var want := view_m < (40.0 if _hd else 34.0) * (1.5 if AppBuild.on() else 1.0) and gp.distance_to(focus) < view_m * 1.3 + 12.0
		if want and not _hd:
			var probe := hd_data.get_basename() + "_col.png"
			if hd_pack == "" or OutfitPack.fetch(hd_pack, probe):
				_use(hd_data)
				_hd = true
		elif not want and _hd:
			_use(data)
			_hd = false
	# (01-02 the leaning pictures come in a small pack of their own, "ship_mule_lean": until it is here she flies level)
	if lean_data != "" and _ljs.is_empty() and OutfitPack.fetch("ship_brask" if "brask" in lean_data else "ship_mule_lean", lean_data.get_basename() + "_col.png"):
		var lb := lean_data.get_basename()
		_ljs = JSON.parse_string(FileAccess.get_file_as_string(lean_data))
		_lcol = load(lb + "_col.png")
		_lnh = load(lb + "_nh.png")
	_draw()


## her pitch (+ nose up) and roll (+ right side down) as the valley turned her (rotation y = h, local Z, local X)
func _attitude() -> Vector2:
	var b := global_basis.orthonormalized()
	var p := asin(clampf(b.x.y, -1.0, 1.0))
	var cp := maxf(cos(p), 0.2)
	var r := asin(clampf(-b.z.y / cp, -1.0, 1.0))
	return Vector2(p, r)


## which lean to show, with hysteresis; "" = level
func _lean_pick(mode: String) -> String:
	if _ljs.is_empty():
		return ""
	var la: Dictionary = _ljs.get("lean", {})
	if not la.has(mode + "_nd") or not la.has(mode + "_bank"):
		return ""
	var at := _attitude()
	var kp := absf(at.x) / deg_to_rad(absf(float(la[mode + "_nd"][0])))
	var kr := absf(at.y) / deg_to_rad(absf(float(la[mode + "_bank"][1])))
	var cur := lean
	var cur_k := kr if cur == "bank" else (kp if cur != "" else 0.0)
	if cur != "" and cur_k >= LEAN_OUT:
		var other := kp if cur == "bank" else kr
		if other < cur_k + 0.3:
			if cur != "bank":
				cur = "nu" if at.x > 0.0 else "nd"
			return cur
	if maxf(kp, kr) < LEAN_IN:
		return ""
	if kr >= kp:
		return "bank"
	return "nu" if at.x > 0.0 else "nd"


## which picture: the heading seen from the fixed corner camera, mirrored for the far half
func _pick() -> Array:
	var f := -global_basis.z                  # heading from the nose (pitch and roll do not change the picture)
	var h := fposmod(rad_to_deg(atan2(-f.x, -f.z)), 360.0)
	var flip := false
	var step: float = _js["step"]
	var lo := 45.0 - step * 0.5
	var hi := 225.0 + step * 0.5
	if not (h >= lo and h < hi):
		h = fposmod(90.0 - h, 360.0)
		flip = true
	var i := clampi(roundi((h - 45.0) / step), 0, 16)
	var s := set_name
	if s == "":
		s = "cruise" if gear > 0.5 else "hover"
		if _js["sets"].has("lift"):        # the Mule: legs and pods are drawn apart (hover, lift, swing, cruise)
			s = "hover" if gear <= 0.5 else ("lift" if tilt > 0.7 else ("swing" if tilt > 0.3 else "cruise"))
	if set_name == "" and lean_data != "":
		lean = _lean_pick(s)
		if lean != "":
			var ls: float = _ljs["step"]
			var h0 := fposmod(rad_to_deg(atan2(-f.x, -f.z)), 360.0)
			if lean == "bank":
				# all the way round for a right bank; a left bank is the right bank seen from the mirrored side
				var hb := h0
				var fl := false
				if _attitude().y < 0.0:
					hb = fposmod(90.0 - h0, 360.0)
					fl = true
				var n: int = _ljs["sets"][s + "_bank"].size()
				return [s + "_bank", posmod(roundi((hb - 45.0) / ls), n), fl, true]
			var hl := h0
			var fl2 := false
			if not (hl >= 45.0 - ls * 0.5 and hl < 225.0 + ls * 0.5):
				hl = fposmod(90.0 - hl, 360.0)
				fl2 = true
			var n2: int = _ljs["sets"][s + "_" + lean].size()
			return [s + "_" + lean, clampi(roundi((hl - 45.0) / ls), 0, n2 - 1), fl2, true]
	return [s, i, flip, false]


func _draw() -> void:
	if _mm == null:
		return
	var pk := _pick()
	var on_l: bool = pk[3]
	if on_l != _on_lean:
		_mat.set_shader_parameter("col", _lcol if on_l else _base_col)
		_mat.set_shader_parameter("nh", _lnh if on_l else _base_nh)
		if _gmat:
			_gmat.set_shader_parameter("col", _lcol if on_l else _base_col)
		_on_lean = on_l
	var js: Dictionary = _ljs if on_l else _js
	var sz := Vector2(js["size"][0], js["size"][1])
	var fr: Dictionary = js["sets"][pk[0]][pk[1]]
	var flip: bool = pk[2]
	frame = "%s %d%s" % [pk[0], pk[1], " flip" if flip else ""]
	var r: Array = fr["rect"]
	var k: float = absf(global_transform.basis.get_scale().x)
	var mpp: float = float(js["mpp"]) * k
	var w: float = r[2] * mpp
	var hp: float = r[3] * mpp
	var anc: Array = fr["anchor"]
	var anchor: float = 1.0 - float(anc[1]) / float(r[3])
	var ax: float = (float(anc[0]) / float(r[2]) - 0.5) * w * (-1.0 if flip else 1.0)
	var ra: Vector3 = pieces.right_axis if pieces else Vector3(0.70711, 0, -0.70711)
	var p := global_position
	var o := p - ra * ax
	var b := Basis(Vector3(w, 0, 0), Vector3(0, hp, 0), Vector3(0, 0, -1.0 if flip else 1.0))
	_mm.set_instance_transform(0, Transform3D(b, o))
	var top: float = float(js["top_m"]) * k
	_mm.set_instance_color(0, Color(0.0, 0.5, anchor, clampf(top / 64.0, 0.0, 1.0)))
	_mm.set_instance_custom_data(0, Color(float(r[0]) / sz.x, float(r[1]) / sz.y, float(r[2]) / sz.x, float(r[3]) / sz.y))
