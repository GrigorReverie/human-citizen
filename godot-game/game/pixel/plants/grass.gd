class_name LongGrass
extends MultiMeshInstance3D
## The long grass round the view (pixel/plants/grass.gdshader): one grid of tufts, moved along in whole cells so every tuft
## stays where it grows. Where grass stands comes from grass_mask.png (tools/bake_grass.gd); the game asks tall_at() for
## the rustle of steps and for hiding in it.

const S := 0.5                      # metres between tufts
const MOST := 44000                 # tufts at most: a phone held upright needs about 9,000 on foot; 44,000 fill the picture
                                    # up to a 101 m view (cover_view), past which the grass sinks away before it could end inside it
const HARD := 130.0                 # past this view (flying) the grass sinks away even while it is in the picture
const FADE := Vector2(72.0, 96.0)   # the view's height (m) over which the grass sinks into the painted ground
## a phone that can't keep up (under 25 pictures a second for 4 s with grass in the picture) stops drawing the grass in
## wide views first, then keeps it only close by; the painted grass is always there underneath
const FADES := [FADE, Vector2(40.0, 54.0), Vector2(22.0, 30.0)]
const RIGHT := Vector2(0.70711, 0.70711)
const UP := Vector2(0.70711, -0.70711)
const TUFTS := [["meadow_grass_a", 1.25, 1.15], ["meadow_grass_b", 1.25, 1.15], ["meadow_grass_c", 1.25, 1.15],
	["tall_grass_a", 1.12, 1.32], ["tall_grass_b", 1.12, 1.32]]      # piece, wider by, taller by

var mat: ShaderMaterial
var ease_off := 0                   # which of FADES is used
var _slow := 0.0
var _fade := FADE
var _mask: Image
var _near: Mesh                     # a card in three rows, so it can curve
var _wide: Mesh                     # one row, for wide views where a tuft is a few pixels (half the work)
var _any: PackedByteArray           # 16 m blocks: 1 where any grass grows, 0 none, 2 not looked at yet
var _any_w := 0
var _any_h := 0
var _seen_t := 0.0                  # time since grass was last in or near the picture
var _show := -1.0                   # how much grass is drawn: changed only while no grass is in or near the picture
var _held_t := 0.0                  # how long a slower phone's thinning has waited for the grass to leave the picture
var _forcing := false               # that wait ran out: the grass thins in the picture after all
var pop_old := false                # link grasspop=1: the old sparse look-around (grass could switch on inside the picture)


func setup(lib: Dictionary) -> void:
	name = "LongGrass"
	_mask = (load("res://pixel/plants/grass_mask.png") as Texture2D).get_image()
	if _mask.is_compressed():
		_mask.decompress()
	mat = ShaderMaterial.new()
	mat.shader = load("res://pixel/plants/grass.gdshader")
	mat.render_priority = 108       # after his ghost (107): legs in grass show no ghost. Under the storm (109)
	mat.set_shader_parameter("mask", ImageTexture.create_from_image(_mask))
	mat.set_shader_parameter("col", load(lib["atlases"]["blender"]["col"]))
	var sz: Array = lib["atlases"]["blender"]["size"]
	var rects := PackedVector4Array()
	var dims := PackedVector4Array()
	for t in TUFTS:
		var d: Dictionary = lib["pieces"][t[0]]
		var r: Array = d["rect"]
		rects.append(Vector4(float(r[0]) / sz[0], float(r[1]) / sz[1], float(r[2]) / sz[0], float(r[3]) / sz[1]))
		dims.append(Vector4(float(r[2]) * float(d["m_per_px"]) * t[1], float(r[3]) * float(d["m_per_px"]) * t[2], 1.0 - float(d["anchor"][1]) / float(r[3]), 0.0))
	mat.set_shader_parameter("tuft", rects)
	mat.set_shader_parameter("tuft_m", dims)
	material_override = mat
	_build_any()
	_near = _card(3)
	_wide = _card(1)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _near
	multimesh.instance_count = MOST            # (once: growing it later would stall a frame)
	for i in MOST:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)      # (blank ones have no size, and the engine leaves them out)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-150000, -500, -150000), Vector3(300000, 3000, 300000))


func _card(rows: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in rows + 1:
		for x in 2:
			st.set_uv(Vector2(x, 1.0 - float(y) / rows))
			st.add_vertex(Vector3(x - 0.5, float(y) / rows, 0.0))
	for y in rows:
		for i in [0, 1, 2, 2, 1, 3]:
			st.add_index(y * 2 + i)
	return st.commit()


## focus = the ground point in the middle of the picture, view = metres of screen height, aspect = width / height
## the widest view (m) at which the grid of MOST tufts still covers the picture from side to side, with the margins
## follow() adds (footprint d = view / 0.5736 + 24, width view * aspect + 6)
static func cover_view(aspect: float) -> float:
	var a := aspect / 0.5736
	var b := 24.0 * aspect + 6.0 / 0.5736
	var c := 144.0 - MOST * S * S
	return (-b + sqrt(b * b - 4.0 * a * c)) / (2.0 * a) - 2.0      # (less a little for the steps of 8 tufts)


func follow(focus: Vector2, view: float, aspect: float, busy: bool) -> void:
	var near := _any_near_old(focus, view) if pop_old else (_any_near(focus, view, aspect) or _any_out(focus, view, aspect))
	if near:
		_seen_t = 0.0
	var show := 0.0
	if pop_old:
		_fade = _fade.lerp(FADES[ease_off], 0.05)
		show = 1.0 - smoothstep(_fade.x, _fade.y, view)
	else:
		# Grigor 12-30 (driving, view 71 m): "It should draw offscreen as I approach it and go away offscreen too".
		# How much grass is drawn changes only while none is in or near the picture; flying high it sinks away anyway,
		# and a phone that keeps struggling gets its thinning after 10 s even in a meadow
		if _fade != FADES[ease_off] and near:
			_held_t += get_process_delta_time()
			if _held_t > 10.0:
				_forcing = true
		# before the widest view the grid of tufts fills side to side, the grass sinks away evenly over 10 m of view:
		# kept on, it would end in a straight line inside the picture (about 101 m on an upright phone)
		var top := minf(HARD, cover_view(aspect))
		var hold := near and _show >= 0.0 and view < top - 10.0 and not _forcing
		if not hold:
			_fade = FADES[ease_off]
			_held_t = 0.0
		var want := 1.0 - smoothstep(_fade.x, _fade.y, view)
		if view >= top - 10.0:
			want = minf(want, 1.0 - smoothstep(top - 10.0, top, view))
		if not hold:
			_show = want if (_show < 0.0 or not near) else move_toward(_show, want, 0.02)
		elif want > _show:
			_show = move_toward(_show, want, 0.02)      # (zoomed in from far: it grows back, it never thins in the picture)
		if _forcing and is_equal_approx(_show, want):
			_forcing = false
		show = _show
	# (kept on for a moment after the last grass leaves: no switching on and off along a patch's edge)
	visible = show > 0.01 and not busy and (near or _seen_t < 1.5)
	if not visible:
		return
	var card := _wide if view > (30.0 if multimesh.mesh == _wide else 33.0) else _near
	if multimesh.mesh != card:
		multimesh.mesh = card
	# the view's footprint on the ground: its height is stretched by the 55 degree look down; a margin for tall tufts
	# below the picture's edge and for land higher or lower than the focus
	var d := view / 0.5736 + (10.0 if pop_old else 24.0)     # (land lower than the focus shows farther ground)
	var w := view * aspect + (3.0 if pop_old else 6.0)
	w = minf(w, MOST * S * S / d)
	var n := Vector2i(int(ceil(w / S / 8.0)) * 8, int(ceil(d / S / 8.0)) * 8)      # (steps of 8: the pinch doesn't resize it every frame)
	while n.x * n.y > MOST:
		n.x -= 8
	multimesh.visible_instance_count = n.x * n.y
	var q := Vector2(focus.dot(RIGHT), focus.dot(UP)) / S
	mat.set_shader_parameter("grid", Vector4(floorf(q.x) - n.x / 2, floorf(q.y) - n.y / 2, n.x, S))
	mat.set_shader_parameter("focus", focus)
	mat.set_shader_parameter("reach", n.x * S * 0.5 if n.x * S < view * aspect else 1.0e6)
	mat.set_shader_parameter("show", show)
	_look_land(focus, maxf(Vector2(n).length() * S, 0.0))


## the planet's ground round the view for the tufts (grass_land.gdshader): worked out again when he has walked 8 m, the
## view has grown, or the game has moved the planet under him
const LAND_N := 160
const LAND_STEP := 8.0
var _land_vp: SubViewport
var _land_mat: ShaderMaterial
var _land_key := []


func setup_land(tex_h: Texture2D, tex_k: Texture2D, pl: Planet) -> void:
	planet = pl
	mat.set_shader_parameter("hmap", tex_h)
	mat.set_shader_parameter("kmap", tex_k)
	if planet == null:
		return
	_land_vp = SubViewport.new()
	_land_vp.size = Vector2i(LAND_N * 2, LAND_N)
	_land_vp.transparent_bg = true                    # (all four channels are kept)
	_land_vp.disable_3d = true
	var r := ColorRect.new()
	r.size = Vector2(_land_vp.size)
	_land_mat = ShaderMaterial.new()
	_land_mat.shader = load("res://pixel/plants/grass_land.gdshader")
	_land_mat.set_shader_parameter("hmap", tex_h)
	_land_mat.set_shader_parameter("kmap", tex_k)
	_land_mat.set_shader_parameter("at", Vector4(0, 0, 1, LAND_N))
	r.material = _land_mat
	_land_vp.add_child(r)
	add_child(_land_vp)
	_land_vp.render_target_update_mode = SubViewport.UPDATE_ONCE      # (drawn once while loading: its program is ready then)
	mat.set_shader_parameter("land", _land_vp.get_texture())


func _look_land(focus: Vector2, across: float) -> void:
	if _land_vp == null or Planet.weight(focus.x + across * signf(focus.x), focus.y + across * signf(focus.y)) <= 0.5:
		return
	var span := ceilf((across + 2.0 * LAND_STEP) / 32.0) * 32.0      # (in steps: a pinch doesn't bake every frame)
	var c := (focus / LAND_STEP).round() * LAND_STEP
	var key := [c, span, planet.uv()]
	if key == _land_key:
		return
	_land_key = key
	var cell := span / (LAND_N - 2)
	var at := Vector4(c.x - cell * LAND_N * 0.5, c.y - cell * LAND_N * 0.5, cell, LAND_N)
	var base := floorf(planet.ground(c.x, c.y).x) - 128.0
	for m in [_land_mat, mat]:
		m.set_shader_parameter("at" if m == _land_mat else "land_at", at)
		m.set_shader_parameter("base" if m == _land_mat else "land_base", base)
	_land_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(dt: float) -> void:
	_seen_t += dt
	if FrameCap.cap_fps <= 0.0 or not visible:
		return
	judge(dt, FrameCap.picture_fps(), FrameCap.idle)


func judge(dt: float, fps: float, resting: bool) -> void:
	if resting or fps >= 25.0:
		_slow = maxf(_slow - dt, 0.0)
		return
	_slow += dt
	if _slow > 4.0 and ease_off < FADES.size() - 1:
		_slow = -4.0                 # (time to see whether that was enough)
		ease_off += 1


## 16 m blocks where grass grows (filled in the first time each block is asked about: no wait at the start)
func _build_any() -> void:
	_any_w = int(ceil(_mask.get_width() / 4.0))
	_any_h = int(ceil(_mask.get_height() / 4.0))
	_any = PackedByteArray()
	_any.resize(_any_w * _any_h)
	_any.fill(2)


func _block(bx: int, by: int) -> bool:
	var k := by * _any_w + bx
	if _any[k] == 2:
		var on := 0
		for y in range(by * 4, mini(by * 4 + 4, _mask.get_height())):
			for x in range(bx * 4, mini(bx * 4 + 4, _mask.get_width())):
				if _mask.get_pixel(x, y).r > 0.05:
					on = 1
		_any[k] = on
	return _any[k] == 1


## is there any grass in the picture or just past its edges? (over bare sand the draw is left out). Every 16 m block
## over the picture's whole footprint on the ground, plus 16 m of margin, so grass is drawn before it comes into view
func _any_near(f: Vector2, view: float, aspect: float) -> bool:
	var half := Vector2(view * aspect + 6.0, view / 0.5736 + 24.0) * 0.5
	var r := half.length() + 16.0
	var lo := Vector2i(((f - Vector2(r, r) - Vector2(ValleyMap.X0, ValleyMap.Z0)) / 16.0).floor())
	var hi := Vector2i(((f + Vector2(r, r) - Vector2(ValleyMap.X0, ValleyMap.Z0)) / 16.0).floor())
	for by in range(maxi(lo.y, 0), mini(hi.y + 1, _any_h)):
		for bx in range(maxi(lo.x, 0), mini(hi.x + 1, _any_w)):
			if _block(bx, by):
				return true
	return false


## the planet's grassy lands (Planet.feel): is any of them in the picture or close to it?
var planet: Planet = null
func _any_out(f: Vector2, view: float, aspect: float) -> bool:
	if planet == null:
		return false
	var r := (Vector2(view * aspect + 6.0, view / 0.5736 + 24.0) * 0.5).length() + 64.0
	for j in range(-1, 2):
		for i in range(-1, 2):
			var q := f + Vector2(i, j) * r
			if Planet.weight(q.x, q.y) > 0.4 and planet.feel(q.x, q.y).x > 0.05:
				return true
	return false


func _any_near_old(f: Vector2, view: float) -> bool:
	var r := int(ceil(view * 0.95 / 4.0))
	var c := Vector2i(((f - Vector2(ValleyMap.X0, ValleyMap.Z0)) / 4.0).floor())
	for j in range(-r, r + 1, 3):
		for i in range(-r, r + 1, 3):
			var p := c + Vector2i(i, j)
			if p.x >= 0 and p.y >= 0 and p.x < _mask.get_width() and p.y < _mask.get_height() and _mask.get_pixelv(p).r > 0.05:
				return true
	return false


## how tall and thick the grass is here (0 none .. 1 up to the waist)
func tall_at(p: Vector2) -> float:
	if planet != null and Planet.weight(p.x, p.y) > 0.5:
		return planet.grass_at(p.x, p.y)
	if p.x < ValleyMap.X0 + 4.0 or p.y < ValleyMap.Z0 + 4.0 or p.x > ValleyMap.X0 + ValleyMap.W - 8.0 or p.y > ValleyMap.Z0 + ValleyMap.D - 8.0:
		return 0.0
	var t := (p - Vector2(ValleyMap.X0, ValleyMap.Z0)) / 4.0 - Vector2(0.5, 0.5)
	var i := Vector2i(t.floor())
	var f := t - Vector2(i)
	var a := lerpf(_mask.get_pixel(i.x, i.y).r, _mask.get_pixel(i.x + 1, i.y).r, f.x)
	var b := lerpf(_mask.get_pixel(i.x, i.y + 1).r, _mask.get_pixel(i.x + 1, i.y + 1).r, f.x)
	return lerpf(a, b, f.y)
