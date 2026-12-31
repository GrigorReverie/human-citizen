extends SceneTree
## The planet's ground is worked out twice, here (feet, gear, wheels) and in the shader (what is seen): this reads the
## heights the shader drew into the shadow buffer and compares them with Planet's. -- go=<land> (dunes, snow, ...)
var main
var f := 0
var o := {"save": "0", "time_run": "0", "t": "12", "fly": "1", "falt": "200", "wx": "0", "welcome": "0", "go": "dunes"}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	main.pieces.visible = false          # (trees and rocks stand in that buffer too: here only the bare ground counts)
	if f == 30:
		main.hf.mark_dirty()
	if f < 40:
		return false
	var hf = main.hf
	if o.has("dbg"):
		var im: Image = main.ground.tex_h.get_image()
		print("  at dbg ", im.get_size(), im.get_pixel(1024 + 100, 1024 + 100), im.get_pixel(1024 + 300, 1024 + 77), im.get_pixel(1124, 1636), " tile ", main.ground.planet._t1.slice(0, 8), " uv ", main.ground.planet.uv())
		var im2: Image = main.ground.tex_k.get_image()
		print("  at dbg ", im2.get_size(), im2.get_pixel(1124, 868), im2.get_pixel(1124, 868 + 512))
	var img: Image = hf.top_vp.get_texture().get_image()
	var n: int = img.get_width()
	var worst := 0.0
	var sum := 0.0
	var lo := 1e9
	var hi := -1e9
	var bad := 0
	for j in 24:
		for i in 24:
			var px := Vector2i((i + 0.5) / 24.0 * n, (j + 0.5) / 24.0 * n)
			var c := img.get_pixelv(px)
			var y: float = hf.z0 + (c.r8 * 256.0 + c.g8) / 65535.0 * (hf.z1 - hf.z0)
			var x: float = hf.origin.x + (px.x + 0.5) / n * hf.extent
			var z: float = hf.origin.y + (px.y + 0.5) / n * hf.extent
			var g: float = main.ground.height_at(x, z)
			lo = minf(lo, g)
			hi = maxf(hi, g)
			sum += absf(y - g)
			worst = maxf(worst, absf(y - g))
			if absf(y - g) > 1.5:
				bad += 1
				if bad < 5:
					print("  at %.0f,%.0f drawn %.2f told %.2f" % [x, z, y, g])
	print("%s ground %.0f..%.0f m, buffer %.0f..%.0f, square %.0f m, cell %.0f m" % [main.place_name(), lo, hi, hf.z0, hf.z1, hf.extent, main.ground._cell])
	print("%s %s: drawn and told heights agree: mean %.2f m, worst %.2f m (%d of 576 over 1.5 m)" % ["PASS" if bad < 12 and sum / 576.0 < 0.5 else "FAIL", o["go"], sum / 576.0, worst, bad])
	quit()
	return true
