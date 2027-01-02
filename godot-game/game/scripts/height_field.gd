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
const MASK_SOFT := preload("res://shaders/shadow_mask_soft.gdshader")
const BAKED := preload("res://ships/brask/P14_walk_top_h_rg.png")

var origin := Vector2(-56, -56)     # world x, z of the buffer's top-left corner
var extent := 112.0                 # metres
var px := 1024
var steps := 40
var mode := "live"                  # live | baked | off
var material: ShaderMaterial
var top_vp: SubViewport
var bot_vp: SubViewport
var _empty: ImageTexture
var _dirty := 2                    # > 0 while a pass still has to catch up with the newest change
var _seq := 1                      # changes so far (mark_dirty / frame bump it)
var _top_seq := 0                  # the change each pass last drew
var _bot_seq := 0
var _last_top := false
var z1 := 39.0                     # top of the height range (grows when the ship flies high)
## bottom of the height range. Shadow audit 12-22: the height passes go through an sRGB round trip that crushes
## small high bytes (3>0, 8>1, 13>8), so with the range starting at -1 m everything near the ground was stored 1.5-3 m
## too low and most props cast no shadow (94 of 129 kinds in Halden). Starting 40 m down keeps the high byte large.
## Link hfold=1 brings back -1.
var z0 := -40.0
## more room before a surface shades itself (m, per metre along the ray's start): long natural slopes at a grazing sun came
## out speckled, because a cell of a wide square is over a metre. 0 in the valley; the wide land sets it (Grow the map)
var slack := 0.0
var march := 80.0                 # longest shadow ray (m)
var _cams: Array[Camera3D] = []
## still shadows (performance round 1): baked once the buffer and the sun hold still, live march while they move
var still_shadows := true
var mask_vp: SubViewport
var soft_vp: SubViewport           # the mask softened once per bake (round 17); the mask viewport sits inside it
var _mask_wait := 2                 # 2 = needs a bake, 3 = being drawn slice by slice, 1 = finished this frame, 0 = valid
## 12-29 speed: one bake cost as much as four whole pictures, all in one frame, every 8 m of driving and every ~2 s of
## sun: a hitch each time. It is drawn in SLICES frames now, the old mask staying in use until the last slice is in
## (link bake=1 = in one go as before; without an old mask it is always one go)
var slices := 4
var _slice := 0
var _slab: ColorRect
var _soft_rect: ColorRect
var _far_vp: SubViewport
var _blk_vp: SubViewport
var mask_bakes := 0
## round 17: a mask stays usable while the square only MOVES (it keeps its own rect, hf_mask_rect), so following
## the camera never flips the ground between baked and live shadows; it is dropped only when something in it moved
## or the sun turned
var _mask_ok := false
## Grigor 12-29 NOTE ("The shadow is moving by steps. Make it more fade from one step to another"): when only the sun
## moved, the mask in use is first copied (hold_vp), the new one baked, and the ground fades from the copy to the new
## one over FADE_T (hf_mask_on.z = the old one's weight). A new step waits until the fade is done. crossfade = false
## (link sunfade=0) = the old jump
var crossfade := true
const FADE_T := 1.6
var hold_vp: SubViewport
var _sun_only := false
var _copy := 0                     # 1 = the copy was drawn this frame: bake next
var _fade := 1.0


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
	if OS.get_cmdline_user_args().has("still=0"):
		still_shadows = false
	set_mode(mode)


func _build_mask() -> void:
	soft_vp = SubViewport.new()
	soft_vp.size = Vector2i(px, px)
	soft_vp.transparent_bg = false
	soft_vp.disable_3d = true          # (lean 12-21: it only softens the mask picture, 2D: no 3D buffers)
	soft_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(soft_vp)
	mask_vp = SubViewport.new()
	mask_vp.size = Vector2i(px, px)
	mask_vp.transparent_bg = false
	mask_vp.disable_3d = true
	mask_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER     # each slice keeps the ones before it
	mask_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	soft_vp.add_child(mask_vp)     # drawn before soft_vp each bake
	# 12-29 speed: the tallest thing ahead of each block of cells, two tiny pictures drawn at the start of a bake (nested,
	# so they are drawn before the mask)
	_far_vp = _small_vp(preload("res://shaders/shadow_far.gdshader"))
	_blk_vp = _small_vp(preload("res://shaders/shadow_blocks.gdshader"))
	mask_vp.add_child(_far_vp)
	_far_vp.add_child(_blk_vp)
	(_far_vp.get_child(0) as ColorRect).material.set_shader_parameter("blocks", _blk_vp.get_texture())
	_slab = ColorRect.new()
	_slab.size = Vector2(px, px)
	var m := ShaderMaterial.new()
	m.shader = SHADOW_MASK
	m.set_shader_parameter("far_top", _far_vp.get_texture())
	_slab.material = m
	mask_vp.add_child(_slab)
	var r := ColorRect.new()
	r.size = Vector2(px, px)
	var sm := ShaderMaterial.new()
	sm.shader = MASK_SOFT
	sm.set_shader_parameter("src", mask_vp.get_texture())
	r.material = sm
	soft_vp.add_child(r)
	_soft_rect = r
	RenderingServer.global_shader_parameter_set("hf_mask", soft_vp.get_texture())
	hold_vp = SubViewport.new()
	hold_vp.size = Vector2i(px, px)
	hold_vp.transparent_bg = false
	hold_vp.disable_3d = true
	hold_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(hold_vp)
	var hr := TextureRect.new()
	hr.texture = soft_vp.get_texture()
	hr.size = Vector2(px, px)
	hr.stretch_mode = TextureRect.STRETCH_SCALE
	# 01-02 (Grigor's recording from the ship at 123 m over the forest: "Something weird going on with shadows"): a
	# TextureRect will not be smaller than its picture, so after the wide flying square halved the maps (_set_px) the
	# copy kept its old 1024 size and held a quarter of the shade, twice too big: at every sun step the shadows swelled
	# into wrong shapes and slid back over 1.6 s. Its size is only ever the one given here
	hr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hold_vp.add_child(hr)
	_hold_rect = hr
	RenderingServer.global_shader_parameter_set("hf_mask_prev", hold_vp.get_texture())


## a street of tall houses: the still picture also keeps how high the shade stands on a wall at every spot (shadow_mask),
## measured from y0. 12-31: the walls' own marching was the dearest thing on the city street, and left rows of dots
func walls(y0: float) -> void:
	for vp in [mask_vp, soft_vp, hold_vp]:
		vp.transparent_bg = true               # four channels
	for m in [_slab.material, _soft_rect.material]:
		(m as ShaderMaterial).set_shader_parameter("walls_on", 1.0)
	(_slab.material as ShaderMaterial).set_shader_parameter("wall_y0", y0)
	var raw := Shader.new()
	raw.code = "shader_type canvas_item;\nrender_mode blend_disabled;\nvoid fragment() {\n\tCOLOR = texture(TEXTURE, UV);\n}\n"
	_hold_rect.material = ShaderMaterial.new()
	(_hold_rect.material as ShaderMaterial).shader = raw
	_mask_ok = false
	_mask_wait = 2
	_sun_only = false


var _hold_rect: TextureRect

## 01-01 (Grigor: "better more accurate and dynamic shadows", link rich=0 = off): exact = the still shadows look at every cell on
## the ray's way, and the lamps that stand still get shadows of their own, baked beside the sun's. The softened picture is
## then twice as wide: left the sun's, right the lamps' (four of them, one a channel), so no program needs one picture more
var exact := false
var lamp_vp: SubViewport
var _lamp_slab: ColorRect
var _lamp_soft: ColorRect
var _lamps: Array = []             # [Vector3 at, reach]
var _lamp_ch: PackedInt32Array = []
var _lamp_due := true              # the lamps' picture is older than the square or what stands in it
var lamps_lit := false
var lamps_out := true              # they give no light worth a shadow: their pictures can go
## 01-02: the lamps' two pictures (16 MB, each with the depth a target always brings) are held only while lamps are lit, not
## at noon or far from any house. They come and go with a bake's last slice, in the same picture as its new shade: no blink
var _wide := false                 # the softened picture has its right half, the lamps'
var _wide_next := false
var lamps_ok := false              # the lamps' half is good to use
var _lamp_now := false
var wall_y0 := 0.0


func set_exact() -> void:
	exact = true
	walls(0.0)
	var m := _slab.material as ShaderMaterial
	m.set_shader_parameter("exact", 1.0)
	m.set_shader_parameter("blocks", _blk_vp.get_texture())
	lamp_vp = SubViewport.new()
	lamp_vp.size = Vector2i(2, 2)
	lamp_vp.transparent_bg = true
	lamp_vp.disable_3d = true
	lamp_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	lamp_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	soft_vp.add_child(lamp_vp)
	soft_vp.move_child(lamp_vp, 0)
	_lamp_slab = ColorRect.new()
	_lamp_slab.size = Vector2(px, px)
	_lamp_slab.material = ShaderMaterial.new()
	(_lamp_slab.material as ShaderMaterial).shader = load("res://shaders/shadow_lamps.gdshader")
	lamp_vp.add_child(_lamp_slab)
	_lamp_soft = ColorRect.new()
	_lamp_soft.size = Vector2(px, px)
	_lamp_soft.position = Vector2(px, 0)
	var sm := ShaderMaterial.new()
	sm.shader = MASK_SOFT
	sm.set_shader_parameter("src", lamp_vp.get_texture())
	sm.set_shader_parameter("all4", 1.0)
	_lamp_soft.material = sm
	_lamp_soft.visible = false
	soft_vp.add_child(_lamp_soft)
	# the copy for the cross-fade keeps the sun's half only
	var at := AtlasTexture.new()
	at.atlas = soft_vp.get_texture()
	at.region = Rect2(0, 0, px, px)
	_hold_rect.texture = at


## the lamps that stand still: each gets one of four channels, so that two lamps whose light meets never share one.
## Gives back each lamp's channel (1-4, 0 = none free: it lights without a shadow)
func set_lamps(list: Array) -> PackedInt32Array:
	_lamps = list
	_lamp_ch.resize(list.size())
	_lamp_ch.fill(0)
	for i in list.size():
		var used := 0
		for j in i:
			if _lamp_ch[j] > 0 and list[i][0].distance_to(list[j][0]) < list[i][1] + list[j][1]:
				used |= 1 << _lamp_ch[j]
		for c in range(1, 5):
			if not used & (1 << c):
				_lamp_ch[i] = c
				break
	_lamp_due = true
	return _lamp_ch


func _lamps_to_bake() -> void:
	var mid := Vector3(origin.x + extent * 0.5, 0, origin.y + extent * 0.5)
	var near := []
	for i in _lamps.size():
		var l: Array = _lamps[i]
		if _lamp_ch[i] > 0 and maxf(absf(l[0].x - mid.x), absf(l[0].z - mid.z)) < extent * 0.5 + l[1]:
			near.append([Vector2(l[0].x - mid.x, l[0].z - mid.z).length(), i])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var at := []
	var ch := []
	for e in near.slice(0, 32):
		at.append(Vector4(_lamps[e[1]][0].x, _lamps[e[1]][0].y, _lamps[e[1]][0].z, _lamps[e[1]][1]))
		ch.append(float(_lamp_ch[e[1]]))
	var n := at.size()
	while at.size() < 32:
		at.append(Vector4.ZERO)
		ch.append(0.0)
	var m := _lamp_slab.material as ShaderMaterial
	m.set_shader_parameter("lamp_at", at)
	m.set_shader_parameter("lamp_ch", ch)
	m.set_shader_parameter("lamp_n", n)


func _small_vp(sh: Shader) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(64, 64)
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var r := ColorRect.new()
	r.size = Vector2(64, 64)
	r.material = ShaderMaterial.new()
	(r.material as ShaderMaterial).shader = sh
	vp.add_child(r)
	return vp


## the sun moved: the still shadows must be baked again. Grigor 12-23 (video, "some sort of flickering"): every ~2 s,
## as the sun crept on, the mask was dropped for the bake's two frames and the live march drew them instead (on the
## phone a coarser march: shadows thinned and came back, a blink). The old mask is only 0.01 of sun away, so it stays
## in use until the new one is drawn (the bake renders before the main view in its frame).
func sun_changed() -> void:
	if _mask_wait == 3:
		return                         # a bake is being drawn right now, with this very sun
	if _mask_wait != 2:
		_sun_only = true
	_mask_wait = 2


func _pass(top: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.positional_shadow_atlas_size = 0
	vp.use_hdr_2d = MetalLook.on()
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
## the lowest top the buffer may have (m): a place with high ground (forest round 1: mountains to ~260 m) sets it, so
## trees on the slopes stay inside the height range whatever the ship asks for
var min_top := 0.0


func frame(center: Vector2, ext: float, top: float, reach: float) -> void:
	if view_ext > 0.0 and view_ext >= ext:
		center = view_center
		ext = view_ext
	var texel := ext / float(px)
	var o := Vector2(snappedf(center.x - ext * 0.5, texel), snappedf(center.y - ext * 0.5, texel))
	var nz := maxf(maxf(39.0, min_top), ceilf(top / 8.0) * 8.0)
	if o.is_equal_approx(origin) and is_equal_approx(ext, extent) and is_equal_approx(nz, z1) and is_equal_approx(reach, march):
		return
	origin = o
	extent = ext
	_set_px(512 if ext >= 320.0 else 1024)      # speed round 3: a wide (flying) square uses a half-size map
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
	_dirty = 2
	_seq += 1
	_mask_wait = 2
	_sun_only = false
	if mode == "live":
		RenderingServer.global_shader_parameter_set("hf_rect", Vector4(origin.x, origin.y, extent, steps))
		RenderingServer.global_shader_parameter_set("hf_z", Vector4(z0, z1, march, slack))
		# Grigor 12-21 (screen recordings, driving and flying): big dark shapes flickered over the land. The new square's
		# rect went to the shaders at once, but the two passes were redrawn one per frame, so for a frame the bottom
		# pass still held the OLD square read through the NEW rect: false shadows shaped like the land. When the
		# square moves, both passes draw this very frame, before the main view, together with their rect.
		top_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		bot_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_top_seq = _seq
		_bot_seq = _seq
		_hold = 1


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
		RenderingServer.global_shader_parameter_set("hf_z", Vector4(z0, z1, march, slack))
		mark_dirty()


func set_steps(n: int) -> void:
	steps = n
	set_mode(mode)


func mark_dirty() -> void:
	_dirty = 2
	_seq += 1
	_mask_wait = 2
	_sun_only = false
	_mask_ok = false


## something new appeared at the edge of the square (streamed scenery): redraw the passes and bake the still shadows
## again, but keep the old still shadows until the new ones are ready (no live march over the whole view meanwhile)
func mark_added() -> void:
	_dirty = 2
	_seq += 1
	_mask_wait = 2
	_sun_only = false


var _hold := 0                     # frames to wait after a move before the still mask bakes (passes drawn in frame())


func _process(_delta: float) -> void:
	if _hold > 0:
		_hold -= 1
		RenderingServer.global_shader_parameter_set("hf_mask_on", Vector4(1.0 if (mode == "live" and still_shadows and _mask_ok) else 0.0, 0.3, _old_k(), _half_k()))
		return
	# 2026-12-14 (speed round 2): a re-bake draws ONE pass per frame, top and bottom in turn, instead of both passes
	# twice in a row (a hitch of four full caster passes every time the square moved). If something keeps changing
	# the passes simply take turns. The still mask keeps its own rect meanwhile, so the ground does not jump.
	if mode == "live" and (_top_seq < _seq or _bot_seq < _seq):
		var do_top := _top_seq < _seq and (_bot_seq >= _seq or not _last_top)
		if do_top:
			top_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			_top_seq = _seq
		else:
			bot_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			_bot_seq = _seq
		_last_top = do_top
		_dirty = 1
	else:
		_dirty = 0
	if exact and _mask_wait == 0 and (lamps_lit and not _wide or lamps_out and _wide):
		_sun_only = true                   # the lamps went on or out: the next bake brings or drops their half
		_mask_wait = 2
	# still shadows: bake one frame after the buffer settles, use it the frame after that
	var valid := false
	if _fade < 1.0:
		_fade = minf(1.0, _fade + _delta / FADE_T)
	if mode == "live" and still_shadows and _dirty == 0:
		if _mask_wait == 2 and _sun_only and crossfade and _mask_ok and _fade < 1.0:
			pass                                       # the last step is still fading in: this one waits
		elif _mask_wait == 2 and _sun_only and crossfade and _mask_ok and _copy == 0:
			hold_vp.render_target_update_mode = SubViewport.UPDATE_ONCE     # keep the mask in use
			_copy = 1
		elif _mask_wait == 2:
			if not _sun_only:
				_copy = 0                  # the square moved or changed since the copy: no fade (one rect serves both)
			_slice = 0
			_mask_wait = 3
			if not _sun_only:
				_lamp_due = true
				if exact:
					(_slab.material as ShaderMaterial).set_shader_parameter("wall_y0", wall_y0)
			_wide_next = exact and (lamps_lit or _wide and not lamps_out)
			if _wide_next and not _wide:
				lamp_vp.size = Vector2i(px, px)
				_lamp_due = true
			_lamp_now = exact and _lamp_due and lamps_lit
			if _lamp_now:
				_lamps_to_bake()
			_blk_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			_far_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		elif _mask_wait == 1:
			_mask_wait = 0
			_mask_ok = true
		if _mask_wait == 3:
			_bake_slice()
		valid = _mask_wait == 0
	if mode == "live" and still_shadows and _mask_ok:
		valid = true
	RenderingServer.global_shader_parameter_set("hf_mask_on", Vector4(1.0 if valid else 0.0, 0.3, _old_k(), _half_k()))


## hf_mask_on.w: 1 = the sun's shade is the left half, the lamps' the right; 2 = no lamps in it, all of it is the sun's
func _half_k() -> float:
	return 0.0 if not exact else 1.0 if _wide else 2.0


func _old_k() -> float:
	return 0.0 if _fade >= 1.0 else 1.0 - smoothstep(0.0, 1.0, _fade)


## Adds a height copy of a mesh instance (props, people) to the buffer.
func add_caster(mi: MeshInstance3D) -> void:
	var h := MeshInstance3D.new()
	h.mesh = mi.mesh
	h.layers = 2
	h.material_override = material
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(h)


func _set_px(n: int) -> void:
	if n == px or top_vp == null:
		return
	px = n
	for vp in [top_vp, bot_vp, mask_vp, soft_vp, hold_vp]:
		vp.size = Vector2i(px, px)
	for c in soft_vp.get_children() + hold_vp.get_children():
		if c is Control:
			c.size = Vector2(px, px)
	if exact:
		lamp_vp.size = Vector2i(px, px) if _wide or _wide_next else Vector2i(2, 2)
		soft_vp.size = Vector2i(px * 2 if _wide else px, px)
		_lamp_soft.position = Vector2(px, 0)
		(_hold_rect.texture as AtlasTexture).region = Rect2(0, 0, px, px)
		lamps_ok = false
	_fade = 1.0
	_copy = 0
	_mask_ok = false                   # the resized pictures are empty: march live until the bake (one go) is in


## the next slice of the bake; with the last one the softened mask, its square and the sun's cross-fade change over
## together (all drawn before the main view of this frame)
func _bake_slice() -> void:
	var n := slices if _mask_ok else 1
	var a := px * _slice / n
	var b := px * (_slice + 1) / n
	_slab.position = Vector2(0, a)
	_slab.size = Vector2(px, b - a)
	_slab.material.set_shader_parameter("slice", Vector2(float(a) / px, float(b) / px))
	mask_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _lamp_now:
		_lamp_slab.position = Vector2(0, a)
		_lamp_slab.size = Vector2(px, b - a)
		_lamp_slab.material.set_shader_parameter("slice", Vector2(float(a) / px, float(b) / px))
		lamp_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_slice += 1
	if _slice < n:
		return
	soft_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_fade = 0.0 if _copy == 1 else 1.0
	_copy = 0
	_sun_only = false
	_mask_wait = 1
	mask_bakes += 1
	if _lamp_now:
		_lamp_due = false
	if _wide != _wide_next:
		_wide = _wide_next
		soft_vp.size = Vector2i(px * 2 if _wide else px, px)
		_lamp_soft.visible = _wide
		if not _wide:
			lamp_vp.size = Vector2i(2, 2)
			_lamp_due = true
	lamps_ok = _wide and not _lamp_due
	RenderingServer.global_shader_parameter_set("hf_mask_rect", Vector4(origin.x, origin.y, extent, wall_y0 + 1000.0 if exact and wall_y0 > -900.0 else 0.0))
