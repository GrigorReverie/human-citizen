class_name MetalLook
extends RefCounted
## The graphics trial: what the Mobile renderer (Metal on an iPhone) needs to show the same picture as OpenGL (see make.py).

static var _on := -1


static func on() -> bool:
	if _on < 0:
		_on = int(RenderingServer.get_current_rendering_method() == "mobile")
	return _on == 1


## a plain material's colour, which that renderer would darken
static func col(c: Color) -> Color:
	return c.linear_to_srgb() if on() else c


## the last step of the picture: undoes the brightening, and has OpenGL's own small loss in the darkest tones
static func fit(env: Environment) -> void:
	if not on():
		return
	const N := 1024
	var im := Image.create(N, 1, false, Image.FORMAT_RGBF)
	for i in N:
		var y := i / float(N - 1)
		var x := Color(y, y, y).srgb_to_linear().r
		var l := x * (x * (x * 0.305306011 + 0.682171111) + 0.012522878)
		var v := maxf(1.055 * pow(l, 0.416666667) - 0.055, 0.0)
		im.set_pixel(i, 0, Color(v, v, v))
	env.adjustment_enabled = true
	env.adjustment_color_correction = ImageTexture.create_from_image(im)
	env.background_color = env.background_color.linear_to_srgb()
