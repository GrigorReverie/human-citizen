extends Node3D
class_name HeightField
## The global height buffer (project rule: live shadows from height maps).
## Two orthographic passes over the pad see only render layer 2, where every shadow caster keeps a
## copy of its mesh with the height shader: TOP looks down (highest surface per cell), BOTTOM looks
## up (lowest surface = the back-face layer, so light passes under wings and the belly).
## Same 16-bit encoding as the Blender bakes. Redrawn only when something moved.
## Mode "baked" swaps in the Blender walk-top height map (P14_walk_top_h) for comparison.

const HEIGHT_PASS := preload("res://shaders/height_pass.gdshader")
const SHADOW_MASK := preload("res://shaders/shadow_mask.gdshader")
const BAKED := preload("res://ships/brask/P14_walk_top_h_rg.png")
const HEIGHT_PASS_MOVER := preload("res://shaders/height_pass_mover.gdshader")
## Shadow tier 3 (2026-12-14): a MOVING ship is taken out of the world buffer into its own small buffer (render
## layer 8), drawn in her own frame (cameras turn and climb with her, heights relative to her), so flying, turning
## and climbing redraw nothing; only a shape change (pods, gear, ramp, pitch, roll) redraws her, at most every
## MOVER_EVERY frames. The world buffer (layer 2) then only changes when the view moves on or the sun moves.
const MOVER_PX := 512
const MOVER_EVERY := 3
const MOVER_Z := Vector2(-24.0, 40.0)    # height range kept, relative to her origin (m)

var origin := Vector2(-56, -56)     # world x, z of the buffer's top-left corner
var extent := 112.0                 # metres
var px := 1024
var steps := 40
var mode := "live"                  # live | baked | off
var material: ShaderMaterial
var top_vp: SubViewport
var bot_vp: SubViewport
var _empty: ImageTexture
var _dirty := 2
var z1 := 39.0                     # top of the height range (grows when the ship flies high)
var march := 80.0                 # longest shadow ray (m)
var _cams: Array[Camera3D] = []
## still shadows (performance round 1): baked once the buffer and the sun hold still, live march while they move
var still_shadows := true
var mask_vp: SubViewport
var _mask_wait := 2                 # 2 = needs a bake, 1 = bake drawn this frame, 0 = valid
var mask_bakes := 0
var mover: Node3D = null
var mover_material: ShaderMaterial
var mover_ext := 84.0
var mover_redraws := 0
var world_redraws := 0
var _mov_root: Node3D
var _mov_vps: Array[SubViewport] = []
var _mov_cams: Array[Camera3D] = []
var _mov_copies: Array[MeshInstance3D] = []
var _mov_sig := PackedFloat32Array()
var _mov_age := 99
var _mov_force := false


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = HEIGHT_PASS
	material.set_shader_parameter("out_srgb", 0.0)


func _ready() -> void:
	top_vp = _pass(true)
	bot_vp = _pass(false)
	var img := Image.create(1, 1, false, Image.FORMAT_RGB8)
	img.fill(Color(0, 0, 0))
	_empty = ImageTexture.create_from_image(img)
	_build_mask()
	_build_mover()
	if OS.get_cmdline_user_args().has("still=0"):
		still_shadows = false
	set_mode(mode)


func _build_mask() -> void:
	mask_vp = SubViewport.new()
	mask_vp.size = Vector2i(px, px)
	mask_vp.transparent_bg = false
	mask_vp.msaa_3d = Viewport.MSAA_DISABLED
	mask_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mask_vp.positional_shadow_atlas_size = 0
	mask_vp.own_world_3d = true
	add_child(mask_vp)
	var cam := Camera3D.new()
	cam.cull_mask = 4
	cam.current = true
	mask_vp.add_child(cam)
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	q.layers = 4
	q.extra_cull_margin = 16384.0
	var m := ShaderMaterial.new()
	m.shader = SHADOW_MASK
	q.material_override = m
	q.position = Vector3(0, 0, -2)
	cam.add_child(q)
	RenderingServer.global_shader_parameter_set("hf_mask", mask_vp.get_texture())


## the sun moved: the still shadows must be baked again (live march until then)
func sun_changed() -> void:
	_mask_wait = 2


func _pass(top: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.positional_shadow_atlas_size = 0
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = extent
	cam.cull_mask = 2
	cam.near = 0.5
	cam.far = 80.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	cam.environment = env
	vp.add_child(cam)
	var c := Vector3(origin.x + extent * 0.5, 0, origin.y + extent * 0.5)
	if top:
		cam.position = c + Vector3(0, 60, 0)
		cam.look_at_from_position(cam.position, c, Vector3(0, 0, -1))
	else:
		cam.position = c + Vector3(0, -4, 0)
		cam.look_at_from_position(cam.position, c + Vector3(0, 10, 0), Vector3(0, 0, 1))
	cam.current = true
	_cams.append(cam)
	return vp


## Moves the buffer: centre (world x, z), size in metres, and the highest thing it must hold (m).
## On the pad with the ship parked this is the fixed 112 m square at the origin, as before.
## shadows follow the zoom (performance round 1): the place can ask for a square that covers the whole view
## (view_ext > 0); on the ground it wins over the ship's own 112 m square, in the air the bigger one wins
var view_center := Vector2.ZERO
var view_ext := 0.0


func frame(center: Vector2, ext: float, top: float, reach: float) -> void:
	if view_ext > 0.0 and view_ext >= ext:
		center = view_center
		ext = view_ext
	var texel := ext / float(px)
	var o := Vector2(snappedf(center.x - ext * 0.5, texel), snappedf(center.y - ext * 0.5, texel))
	var nz := maxf(39.0, ceilf(top / 8.0) * 8.0)
	if o.is_equal_approx(origin) and is_equal_approx(ext, extent) and is_equal_approx(nz, z1) and is_equal_approx(reach, march):
		return
	origin = o
	extent = ext
	z1 = nz
	march = reach
	var c := Vector3(origin.x + extent * 0.5, 0, origin.y + extent * 0.5)
	if _cams.size() == 2:
		_cams[0].size = extent
		_cams[0].far = z1 + 41.0
		_cams[0].position = c + Vector3(0, z1 + 21.0, 0)
		_cams[1].size = extent
		_cams[1].far = z1 + 41.0
		_cams[1].position = c + Vector3(0, -4, 0)
	if mode == "live":
		RenderingServer.global_shader_parameter_set("hf_rect", Vector4(origin.x, origin.y, extent, steps))
		RenderingServer.global_shader_parameter_set("hf_z", Vector4(-1.0, z1, march, 0.0))
	mark_dirty()


func _build_mover() -> void:
	mover_material = ShaderMaterial.new()
	mover_material.shader = HEIGHT_PASS_MOVER
	_mov_root = Node3D.new()
	_mov_root.name = "MoverFrame"
	add_child(_mov_root)
	for top in [true, false]:
		var vp := SubViewport.new()
		vp.size = Vector2i(MOVER_PX, MOVER_PX)
		vp.transparent_bg = false
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.positional_shadow_atlas_size = 0
		add_child(vp)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = mover_ext
		cam.cull_mask = 8
		cam.near = 0.5
		cam.far = MOVER_Z.y - MOVER_Z.x + 30.0
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		cam.environment = env
		vp.add_child(cam)
		cam.current = true
		_mov_vps.append(vp)
		_mov_cams.append(cam)
	RenderingServer.global_shader_parameter_set("hfm_top", _mov_vps[0].get_texture())
	RenderingServer.global_shader_parameter_set("hfm_bot", _mov_vps[1].get_texture())
	RenderingServer.global_shader_parameter_set("hfm_z", Vector4(0.0, MOVER_Z.x, MOVER_Z.y, 0.0))


## A ship starts moving: her height copies leave the world buffer for the mover buffer. Returns false if another
## mover holds it (that one then keeps the old way: the world buffer redrawn while she moves).
func take_mover(n: Node3D, ext := 84.0) -> bool:
	if mover == n:
		return true
	if mover != null and is_instance_valid(mover):
		return false
	mover = n
	mover_ext = ext
	_mov_copies.clear()
	_collect(n)
	for h in _mov_copies:
		h.layers = 8
		h.material_override = mover_material
	for c in _mov_cams:
		c.size = ext
	_mov_force = true
	mark_dirty()          # the world buffer drops her once
	return true


## She has settled (parked, ramp and gear still): back into the world buffer, baked with everything else.
func release_mover(n: Node3D) -> void:
	if mover != n:
		return
	for h in _mov_copies:
		if is_instance_valid(h):
			h.layers = 2
			h.material_override = material
	_mov_copies.clear()
	mover = null
	RenderingServer.global_shader_parameter_set("hfm_z", Vector4(0.0, MOVER_Z.x, MOVER_Z.y, 0.0))
	mark_dirty()


## her shape changed in a way the signature can't see (damage, parts dropped): redraw her next frame
func mover_dirty() -> void:
	_mov_force = true


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override == material:
			_mov_copies.append(c)
		_collect(c)


func _mover_step() -> void:
	if mover == null or not is_instance_valid(mover) or mode != "live":
		return
	var t: Transform3D = mover.global_transform
	var yaw := atan2(-t.basis.x.z, t.basis.x.x)
	var base := t.origin.y
	_mov_root.global_transform = Transform3D(Basis(Vector3.UP, yaw), t.origin)
	_mov_cams[0].transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, MOVER_Z.y + 21.0, 0.0))
	_mov_cams[1].transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, MOVER_Z.x - 4.0, 0.0))
	for i in 2:
		_mov_cams[i].global_transform = _mov_root.global_transform * _mov_cams[i].transform
	# what she looks like in her own frame: attitude + every moving part (pods, gear, ramp...)
	var rel := _mov_root.global_transform.affine_inverse() * t
	var sig := PackedFloat32Array([rel.basis.x.x, rel.basis.x.y, rel.basis.x.z, rel.basis.y.x, rel.basis.y.y, rel.basis.y.z])
	if mover.has_method("shadow_sig"):
		sig.append_array(mover.shadow_sig())
	_mov_age += 1
	var changed := _mov_force or sig.size() != _mov_sig.size()
	if not changed:
		for i in sig.size():
			if absf(sig[i] - _mov_sig[i]) > 0.008:
				changed = true
				break
	if changed and (_mov_age >= MOVER_EVERY or _mov_force):
		_mov_sig = sig
		_mov_age = 0
		_mov_force = false
		for vp in _mov_vps:
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		mover_redraws += 1
	# the height band she fills (relative), for the shadow march
	RenderingServer.global_shader_parameter_set("hfm_frame", Vector4(t.origin.x, t.origin.z, cos(yaw), sin(yaw)))
	RenderingServer.global_shader_parameter_set("hfm_z", Vector4(base, MOVER_Z.x, MOVER_Z.y, 1.0))
	RenderingServer.global_shader_parameter_set("hfm_ext", Vector4(mover_ext, -10.0, 26.0, 0.0))


func set_mode(m: String) -> void:
	mode = m
	if m == "off":
		RenderingServer.global_shader_parameter_set("hf_mode", 0.0)
		return
	RenderingServer.global_shader_parameter_set("hf_mode", 1.0)
	if m == "baked":
		# P14_walk_top_h: ortho 72 m centred on Blender (-1.5, 0), 0.1 m per pixel, no back-face layer
		RenderingServer.global_shader_parameter_set("hf_top", BAKED)
		RenderingServer.global_shader_parameter_set("hf_bot", _empty)
		RenderingServer.global_shader_parameter_set("hf_rect", Vector4(-37.5, -36.0, 72.0, steps))
		RenderingServer.global_shader_parameter_set("hf_z", Vector4(-1.0, 39.0, 80.0, 0.0))
	else:
		RenderingServer.global_shader_parameter_set("hf_top", top_vp.get_texture())
		RenderingServer.global_shader_parameter_set("hf_bot", bot_vp.get_texture())
		RenderingServer.global_shader_parameter_set("hf_rect", Vector4(origin.x, origin.y, extent, steps))
		RenderingServer.global_shader_parameter_set("hf_z", Vector4(-1.0, z1, march, 0.0))
		mark_dirty()


func set_steps(n: int) -> void:
	steps = n
	set_mode(mode)


func mark_dirty() -> void:
	_dirty = 2
	_mask_wait = 2


func _process(_delta: float) -> void:
	_mover_step()
	if _dirty > 0 and mode == "live":
		top_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		bot_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_dirty -= 1
		world_redraws += 1
	# still shadows: bake one frame after the buffer settles, use it the frame after that
	var valid := false
	if mode == "live" and still_shadows and _dirty == 0:
		if _mask_wait == 2:
			mask_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			_mask_wait = 1
			mask_bakes += 1
		elif _mask_wait == 1:
			_mask_wait = 0
		valid = _mask_wait == 0
	RenderingServer.global_shader_parameter_set("hf_mask_on", Vector4(1.0 if valid else 0.0, 0.3, 0.0, 0.0))


## Adds a height copy of a mesh instance (props, people) to the buffer.
func add_caster(mi: MeshInstance3D) -> void:
	var h := MeshInstance3D.new()
	h.mesh = mi.mesh
	h.layers = 2
	h.material_override = material
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(h)
