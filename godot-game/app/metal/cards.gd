extends "res://tests/metal_shot.gd"
## Are the height cards' pictures on the graphics chip what their files say? Run like metal_shot.gd (only=rainship).
## One line per picture that differs; "all of it solid" = the card stamps a whole square into the height buffer.
func _process(d):
	var r = super(d)
	if OS.get_cmdline_user_args().has("drawall=1"):
		RenderingServer.render_loop_enabled = true          # (as on the phone: no picture is left out)
	if f == 131:
		var seen := {}
		var bad := 0
		for e in main.pieces._cells:
			if e[0] != null or e[3] == null or seen.has(e[4]):
				continue
			var t: Texture2D = e[3].get_shader_parameter("hb")
			if t == null:
				continue
			seen[e[4]] = true
			var a := _plain(RenderingServer.texture_2d_get(t.get_rid()))                    # what the chip has
			var b := _plain(MetalLook.picture(String(e[4])))                                # what the file has
			if a.get_data() != b.get_data():
				bad += 1
				var n := 0
				for y in a.get_height():
					for x in a.get_width():
						n += 1 if a.get_pixel(x, y).a > 0.5 else 0
				print("CARD DIFFERS %s: %d of %d dots solid" % [String(e[4]).get_file(), n, a.get_width() * a.get_height()])
		print("CARDS %d looked at, %d differ" % [seen.size(), bad])
	return r

func _plain(i: Image) -> Image:
	i = i.duplicate()
	if i.is_compressed():
		i.decompress()
	i.clear_mipmaps()
	i.convert(Image.FORMAT_RGBA8)
	return i
