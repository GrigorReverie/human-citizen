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


## a picture file's pixels for the game's own sums. Asking the graphics for them makes Metal finish everything it has in hand
## first (a second each on the test Mac, while new land comes in), so there they come straight from the file
static func picture(path: String) -> Image:
	if on():
		var im := _file(path)
		if im != null:
			return im
	var tex: Texture2D = load(path)
	return tex.get_image() if tex else null


static func _file(path: String) -> Image:
	var c := ConfigFile.new()
	if c.load(path + ".import") != OK:
		return null
	var f := FileAccess.open(str(c.get_value("remap", "path", "")), FileAccess.READ)
	if f == null or f.get_length() < 60 or f.get_buffer(4).get_string_from_ascii() != "GST2":
		return null
	f.seek(36)                            # the header's nine words; then how it is packed, size, smaller copies, format
	var kind := f.get_32()
	var w := f.get_16()
	var h := f.get_16()
	f.get_32()
	f.get_32()
	if kind != 1 and kind != 2:           # (1 png, 2 webp; the others are for the graphics alone)
		return null
	var b := f.get_buffer(f.get_32())
	var im := Image.new()
	if (im.load_png_from_buffer(b) if kind == 1 else im.load_webp_from_buffer(b)) != OK or im.get_width() != w or im.get_height() != h:
		return null
	return im
