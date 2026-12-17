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

const LUT := preload("res://shaders/pixel_lut.png")
const SHADER := preload("res://shaders/pixel_look.gdshader")
const ROWS := {2: 375.0, 3: 250.0, 4: 188.0}       # art pixels down the screen for each size
const DEFAULT_PIX := 3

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


func setup(m: Node, opts: Dictionary) -> void:
	main = m
	process_priority = 1000                       # after the camera rig has placed the camera this frame
	pix = int(opts.get("pix", str(DEFAULT_PIX)))
	if not ROWS.has(pix):
		pix = 0
	colour = clampi(int(opts.get("col", "0")), 0, 2)
	outline = clampi(int(opts.get("ol", "0")), 0, 2)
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
	apply()


func set_pix(n: int) -> void:
	if pix == 0 and n != 0:
		_scale_before = get_viewport().scaling_3d_scale
	pix = n if ROWS.has(n) else 0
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
	_layer.visible = pix != 0 or colour != 0
	_mat.set_shader_parameter("pix_on", 1.0 if pix != 0 else 0.0)
	_mat.set_shader_parameter("lut_mix", COL_MIX[colour])
	if main.get("outline") != null:
		var k: float = OL_K[outline] if pix != 0 else 1.0
		main.outline.material_override.set_shader_parameter("strength", _ol_strength * k)
		main.outline.visible = k > 0.0


func scale_for(px: Vector2) -> float:
	return clampf(ROWS[pix] / maxf(minf(px.x, px.y), 1.0), 0.05, 1.0)


func low_size() -> Vector2:
	var vs := Vector2(get_viewport().size)
	var s := get_viewport().scaling_3d_scale
	return Vector2(maxf(1.0, floorf(vs.x * s)), maxf(1.0, floorf(vs.y * s)))


func readout() -> String:
	if pix == 0:
		return "pixel look off" + ("  ·  colour pass %d%%" % int(COL_MIX[colour] * 100) if colour else "")
	var ls := low_size()
	return "pixel look %d px: world drawn at %d x %d  ·  colour pass %d%%  ·  outlines %s" % [pix, ls.x, ls.y, int(COL_MIX[colour] * 100), ["off", "soft", "full"][outline]]


func _process(_delta: float) -> void:
	if pix == 0:
		return
	var vp := get_viewport()
	var want := scale_for(Vector2(vp.size))
	if not is_equal_approx(vp.scaling_3d_scale, want):
		vp.scaling_3d_scale = want                 # holds against the quality governor's resolution steps
	if main.get("outline") != null:
		main.outline.material_override.set_shader_parameter("width", 1.0)
	var ls := low_size()
	_mat.set_shader_parameter("low_size", ls)
	# snap the camera to the pixel grid along its own right / up axes (it never turns), keep the rest as a shift
	var cam: Camera3D = main.rig.camera if main.get("rig") != null else vp.get_camera_3d()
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
