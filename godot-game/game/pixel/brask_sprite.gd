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

var _js: Dictionary
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _mat: ShaderMaterial
var ghost := false                 # a faint silhouette shows where something hides it (the rover in the forest, 12-24)
var _gmat: ShaderMaterial
var _size := Vector2(2048, 2048)
var frame := ""                   # "hover 7 flip" (tests)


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
	_mat.set_shader_parameter("col", load(base + "_col.png"))
	_mat.set_shader_parameter("nh", load(base + "_nh.png"))
	if _gmat:
		_gmat.set_shader_parameter("col", _mat.get_shader_parameter("col"))


func _process(delta: float) -> void:
	tilt = move_toward(tilt, tilt_goal, delta / 2.0)
	if hd_data != "" and visible:
		var gp := Vector2(global_position.x, global_position.z)
		var want := view_m < (40.0 if _hd else 34.0) and gp.distance_to(focus) < view_m * 1.3 + 12.0
		if want and not _hd:
			var probe := hd_data.get_basename() + "_col.png"
			if hd_pack == "" or OutfitPack.fetch(hd_pack, probe):
				_use(hd_data)
				_hd = true
		elif not want and _hd:
			_use(data)
			_hd = false
	_draw()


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
	var s := set_name if set_name != "" else ("cruise" if gear > 0.5 else "hover")
	return [s, i, flip]


func _draw() -> void:
	if _mm == null:
		return
	var pk := _pick()
	var fr: Dictionary = _js["sets"][pk[0]][pk[1]]
	var flip: bool = pk[2]
	frame = "%s %d%s" % [pk[0], pk[1], " flip" if flip else ""]
	var r: Array = fr["rect"]
	var k: float = absf(global_transform.basis.get_scale().x)
	var mpp: float = float(_js["mpp"]) * k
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
	var top: float = float(_js["top_m"]) * k
	_mm.set_instance_color(0, Color(0.0, 0.5, anchor, clampf(top / 64.0, 0.0, 1.0)))
	_mm.set_instance_custom_data(0, Color(float(r[0]) / _size.x, float(r[1]) / _size.y, float(r[2]) / _size.x, float(r[3]) / _size.y))
