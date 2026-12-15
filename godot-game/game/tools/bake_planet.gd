extends SceneTree
## Bakes the planet map (seed 7) to rows of raw bytes: per pixel 2 bytes height (16 bit, (h+400)/4400) + 3 bytes biome colour.
## godot --headless --path . -s res://tools/bake_planet.gd -- px=2048 band=0 bands=4 out=/tmp/bake
func _initialize() -> void:
	var px := 2048
	var band := 0
	var bands := 1
	var out := "/tmp/bake"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("px="): px = int(a.substr(3))
		elif a.begins_with("band="): band = int(a.substr(5))
		elif a.begins_with("bands="): bands = int(a.substr(6))
		elif a.begins_with("out="): out = a.substr(4)
	var map := PlanetMap.new(7)
	var mpp := PlanetMap.SIZE / float(px)
	var r0 := px * band / bands
	var r1 := px * (band + 1) / bands
	var buf := PackedByteArray()
	buf.resize((r1 - r0) * px * 5)
	var i := 0
	var t0 := Time.get_ticks_msec()
	for y in range(r0, r1):
		var z := (y + 0.5) * mpp - PlanetMap.HALF
		for x in px:
			var wx := (x + 0.5) * mpp - PlanetMap.HALF
			var h := map.height(wx, z)
			var v := int(clampf((h + 400.0) / 4400.0, 0.0, 1.0) * 65535.0)
			var c: Color = map.colour(map.biome(wx, z, h))
			buf[i] = v >> 8; buf[i + 1] = v & 255
			buf[i + 2] = int(c.r * 255.0); buf[i + 3] = int(c.g * 255.0); buf[i + 4] = int(c.b * 255.0)
			i += 5
		if (y - r0) % 64 == 0:
			print("band %d row %d / %d  %.0f s" % [band, y - r0, r1 - r0, (Time.get_ticks_msec() - t0) / 1000.0])
	DirAccess.make_dir_recursive_absolute(out)
	var f := FileAccess.open("%s/band_%d.bin" % [out, band], FileAccess.WRITE)
	f.store_buffer(buf)
	f.close()
	quit()
