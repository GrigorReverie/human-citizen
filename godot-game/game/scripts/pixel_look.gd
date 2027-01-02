class_name PixelLook
extends Node
## Pixel art look over the whole game (Grigor 2026-12-17 08:34Z "do it": "as if we reduce the resolution of the game
## and do the color pass"). No new art: the 3D world renders at a low resolution, a screen pass turns it into crisp
## square pixels and applies the colour pass matched to his Gemini picture. The HUD stays sharp (it sits on higher
## canvas layers). Sizes are named after the pictures he picked from: "3 px" = about 250 art pixels down the screen,
## like the Gemini picture pixelated at 3 px.
## The camera snaps to the pixel grid (no shimmer when walking or flying) and the leftover is shifted in the shader.
## Link options: pix=0|2|3|4, col=0|1|2 (game / soft / Gemini colours), ol=0|1|2 (outlines off / soft / full).
## Round 2 (Grigor 14:08Z): the Gemini colours felt forced and the dark outlines came out thick at pixel size,
## so the game's own colours and no outlines are the default; both stay as switches.
## Round 3 (Grigor 15:20Z): the pixel size adapts. AUTO (default): 2 px zoomed in, 3 px normal, 4 px zoomed out or flying
## high/fast (the camera widens with speed and height, so camera.size covers all of it), with hysteresis and a pause between
## changes. The quality governor coarsens the pixels first (before it cuts anything else) when the phone struggles.
## Far detail (plant cards, melt, FarSleep) is counted in ART pixels because it reads the scaled viewport.
## Speed round 1 (Grigor 12-18 "use the pixel art idea to increase effects but also FPS"): the engine itself now scales the
## low-res world up with NEAREST filtering, so the crisp pixels come for free. The full-screen pass (a copy of the whole
## phone screen every frame plus a full-resolution shader, ~2.8 M pixels on an iPhone) only runs when it is needed:
## the colour pass is on, or the old smooth sub-pixel glide is asked for (link pxp=1). Without it the camera simply
## moves in whole art pixels, as pixel-art games do.

const LUT := preload("res://shaders/pixel_lut.png")
const SHADER := preload("res://shaders/pixel_look.gdshader")
const ROWS := {2: 375.0, 3: 250.0, 4: 188.0}       # art pixels down the screen for each size
const DEFAULT_PIX := -1                           # -1 = AUTO
const PIX_QUALITY_K := [1.0, 0.85, 0.75, 0.65, 0.55]   # governor level -> rows multiplier (coarser pixels first)
const AUTO_DOWN := [24.0, 40.0]                   # camera.size (m of screen height) under which pixels go finer: 3 -> 2 at 24, 2 -> 3 at 40
const AUTO_UP := [100.0, 135.0]                   # 3 -> 4 at 135, 4 -> 3 at 100
const SWITCH_PAUSE := 0.8
## 12-31 the city street (Grigor: "transitional level of details based on zoom"): more, smaller steps, whole screen pixels per
## art pixel on his phone, and [zoomed in past this it goes finer, zoomed out past this coarser] in metres of view height
const STEPS := [3, 4, 5, 6]
const STEP_AT := [[0.0, 24.0], [20.0, 44.0], [37.0, 62.0], [50.0, 1.0e9]]
var stepped := true               # everywhere since the Halden round (link steps=0 = the three sizes before)
var _step := 1
## 01-01 (Grigor: "even when zoomed out, maybe we don't have to have big pixel boxes", "I want everything to look similar in
## terms of render"): one small art pixel at every zoom, SMALL screen pixels wide. STEPS is only how coarse it may get where
## the phone can't keep up: `extra` adds one at a time, never past STEPS, and comes back by itself (link small=0 = by zoom)
const SMALL := 3
var extra := 0
var _slow := 0.0
var _well := 0.0
var _wait := 20.0                 # s of good speed before a finer picture is tried; longer after each try that failed
var _tried := false
var _seen := 0
var auto := true
var _auto_pix := 3
var _hold := 0.0

var main: Node
var pix := DEFAULT_PIX            # 0 = off (the painted game as before)
const COL_MIX := [0.0, 0.4, 1.0]                 # game / soft / Gemini
const OL_K := [0.0, 0.35, 1.0]                   # outline strength x: off / soft / full
var colour := 0
var outline := 0
var _ol_strength := 0.75
var _layer: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _scale_before := 1.0
var fine := 1.0                   # link fine=2: art pixels half the size (HD pixel art, like the reference pictures)
var smooth_pass := false          # pxp=1: the old full-screen pass with the sub-pixel glide
var _mode_before := Viewport.SCALING_3D_MODE_BILINEAR


func setup(m: Node, opts: Dictionary) -> void:
	main = m
	process_priority = 1000                       # after the camera rig has placed the camera this frame
	var want := str(opts.get("pix", "auto"))
	auto = want == "auto"
	pix = 3 if auto else int(want)
	if not ROWS.has(pix):
		pix = 0
		auto = false
	colour = clampi(int(opts.get("col", "0")), 0, 2)
	outline = clampi(int(opts.get("ol", "0")), 0, 2)
	smooth_pass = str(opts.get("pxp", "0")) == "1"
	stepped = str(opts.get("steps", "1")) != "0" and main.get("pieces") != null
	fine = clampf(float(opts.get("fine", "1")), 0.5, 3.0)
	if str(opts.get("small", "1")) == "0":
		extra = -1
	elif OS.has_feature("web"):
		extra = STEPS[-1] - SMALL                 # (a browser has less room: it starts as it was and works its way finer)
	if main.get("outline") != null:
		var st = main.outline.material_override.get_shader_parameter("strength")
		_ol_strength = float(st) if st != null else 0.75
	_layer = CanvasLayer.new()
	_layer.name = "PixelLook"
	_layer.layer = 0                              # over the world and the painted effects (-1), under every HUD layer
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("lut", LUT)
	_rect.material = _mat
	_layer.add_child(_rect)
	main.add_child(_layer)
	_scale_before = get_viewport().scaling_3d_scale
	_mode_before = get_viewport().scaling_3d_mode
	apply()


## true when the full-screen pass has to run (colour pass, or the smooth glide)
func pass_needed() -> bool:
	return colour != 0 or (pix != 0 and smooth_pass)


func set_smooth(on: bool) -> void:
	smooth_pass = on
	apply()


func set_pix(n: int) -> void:                       # n = -1: AUTO
	if pix == 0 and n != 0:
		_scale_before = get_viewport().scaling_3d_scale
	auto = n == -1
	pix = 3 if auto else (n if ROWS.has(n) else 0)
	_auto_pix = pix if pix != 0 else 3
	if pix == 0:
		get_viewport().scaling_3d_scale = _scale_before
		if main.has_method("_fit_resolution"):
			main._fit_resolution()
	apply()


func set_colour(n: int) -> void:
	colour = n
	apply()


func set_outline(n: int) -> void:
	outline = n
	apply()


func apply() -> void:
	_layer.visible = pass_needed()
	# the engine's own upscale does the crisp pixels; the pass (when it runs) does them as before
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if pix != 0 else _mode_before
	_mat.set_shader_parameter("pix_on", 1.0 if pix != 0 else 0.0)
	_mat.set_shader_parameter("lut_mix", COL_MIX[colour])
	if main.get("outline") != null:
		var k: float = OL_K[outline] if pix != 0 else 1.0
		main.outline.material_override.set_shader_parameter("strength", _ol_strength * k)
		main.outline.visible = k > 0.0


func scale_for(px: Vector2) -> float:
	var k := 1.0
	var q = main.get("quality")
	if q != null:
		k = PIX_QUALITY_K[clampi(q.level, 0, 4)]
	# a whole number of screen pixels per art pixel. Grigor 12-21 (recording in the cantina): "the building is
	# warping when I'm moving". At 3.14 screen pixels per art pixel the stretch made some art pixels 3 wide and some
	# 4, so every step of the camera re-cut the picture and lines breathed and slid
	if stepped and auto:
		# (named for a screen 1179 wide; the quality governor's first two levels leave it alone, the last two add one)
		var q2: int = (q.level if q != null else 0) - 2
		return clampf(1.0 / maxf(roundf((screen_px() + maxi(q2, 0)) * minf(px.x, px.y) / 1179.0 / fine), 1.0), 0.05, 1.0)
	var per := roundf(maxf(minf(px.x, px.y), 1.0) / maxf(ROWS[pix] * k * fine, 1.0))
	return clampf(1.0 / maxf(per, 1.0), 0.05, 1.0)


## screen pixels an art pixel is wide now (on a screen 1179 wide)
func screen_px() -> int:
	return STEPS[_step] if extra < 0 else mini(SMALL + extra, STEPS[_step])


## too slow for a second and a half: one coarser; well for a good while: one finer is tried again
func _tend_speed(delta: float) -> void:
	if extra < 0 or not stepped or not auto or FrameCap.idle or delta > 0.25:
		_slow = 0.0
		return
	if FrameCap.cap_fps > 0.0:
		if FrameCap.drawn == _seen:
			return
		_seen = FrameCap.drawn
		delta = FrameCap.render_dt
	delta /= maxf(Engine.time_scale, 0.01) if FrameCap.cap_fps <= 0.0 else 1.0
	# (an even 30 is enough for the small dots: a phone that can't hold 60 first rests at 30, FrameCap.judge, and the dots keep
	# their size. Judged by 60, they would have grown and shrunk each time it tries 60 again)
	var due := 1.0 / clampf(FrameCap.rate() if FrameCap.cap_fps > 0.0 else FrameCap.STEADY, 20.0, FrameCap.STEADY)
	_slow = clampf(_slow + (delta if delta > due * 1.35 else -delta * 1.5), 0.0, 2.0)
	_well = _well + delta if delta < due * 1.35 else maxf(_well - delta * 4.0, 0.0)
	if _slow > 1.5 and screen_px() < STEPS[_step]:
		if _tried and _well < 15.0:
			_wait = minf(_wait * 3.0, 600.0)
		extra += 1
		_tried = false
		_slow = 0.0
		_well = 0.0
	elif _well > _wait and extra > 0 and SMALL + extra - 1 < STEPS[_step]:
		extra -= 1
		_tried = true
		_well = 0.0


func _tend_auto(delta: float, cam_size: float) -> void:
	_hold = maxf(_hold - delta, 0.0)
	if _hold > 0.0:
		return
	if stepped:
		if cam_size < STEP_AT[_step][0]:
			_step -= 1
			_hold = 0.35
		elif cam_size > STEP_AT[_step][1]:
			_step += 1
			_hold = 0.35
		return
	var n := pix
	if pix == 3:
		if cam_size < AUTO_DOWN[0]:
			n = 2
		elif cam_size > AUTO_UP[1]:
			n = 4
	elif pix == 2 and cam_size > AUTO_DOWN[1]:
		n = 3
	elif pix == 4 and cam_size < AUTO_UP[0]:
		n = 3
	if n != pix:
		pix = n
		_hold = SWITCH_PAUSE


func low_size() -> Vector2:
	var vs := Vector2(get_viewport().size)
	var s := get_viewport().scaling_3d_scale
	return Vector2(maxf(1.0, floorf(vs.x * s)), maxf(1.0, floorf(vs.y * s)))


func readout() -> String:
	if pix == 0:
		return "pixel look off" + ("  ·  colour pass %d%%" % int(COL_MIX[colour] * 100) if colour else "")
	var ls := low_size()
	return "pixel look %s%d px: world drawn at %d x %d  ·  colour pass %d%%  ·  outlines %s  ·  %s" % ["auto " if auto else "", pix, ls.x, ls.y, int(COL_MIX[colour] * 100), ["off", "soft", "full"][outline], "screen pass ON" if pass_needed() else "engine pixels (no screen pass)"]


func _process(delta: float) -> void:
	if pix == 0:
		return
	var vp := get_viewport()
	_tend_speed(delta)
	if auto and main.get("rig") != null:
		_tend_auto(delta, main.rig.tier_size() if main.rig.has_method("tier_size") else main.rig.camera.size)
	var want := scale_for(Vector2(vp.size))
	if not is_equal_approx(vp.scaling_3d_scale, want):
		vp.scaling_3d_scale = want                 # holds against the quality governor's resolution steps
	if main.get("outline") != null:
		main.outline.material_override.set_shader_parameter("width", 1.0)
	var ls := low_size()
	_mat.set_shader_parameter("low_size", ls)
	# snap the camera to the pixel grid along its own right / up axes (it never turns), keep the rest as a shift
	var cam: Camera3D = main.rig.camera if main.get("rig") != null else vp.get_camera_3d()
	if vp.scaling_3d_mode != Viewport.SCALING_3D_MODE_NEAREST:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	if cam == null or cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_mat.set_shader_parameter("shift", Vector2.ZERO)
		return
	var texel := cam.size / ls.y                   # metres per art pixel (keep height)
	var b := cam.global_transform.basis
	var p := cam.global_position
	var x := p.dot(b.x) / texel
	var y := p.dot(b.y) / texel
	var rx := x - roundf(x)
	var ry := y - roundf(y)
	cam.global_position = p - b.x * (rx * texel) - b.y * (ry * texel)
	_mat.set_shader_parameter("shift", Vector2(rx, -ry))
