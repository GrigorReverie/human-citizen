extends SceneTree
## The lamps' shadow pictures (16 MB) are held only while lamps are lit, and come and go without a blink: from noon to
## night to noon the sun's shade in the softened picture, as the ground reads it, is the same before and after.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_lamp_memory_test.gd
var main
var fails := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _mb() -> float:
	return Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0


## the sun's shade as the ground reads it: the left half while the lamps have theirs, else all of it
func _shade() -> Image:
	var hf: HeightField = main.hf
	var img: Image = hf.soft_vp.get_texture().get_image()
	return img.get_region(Rect2i(0, 0, hf.px, hf.px))


func _differ(a: Image, b: Image) -> float:
	var n := 0
	for y in range(0, a.get_height(), 8):
		for x in range(0, a.get_width(), 8):
			if absf(a.get_pixel(x, y).r - b.get_pixel(x, y).r) > 0.3:
				n += 1
	return n / (a.get_width() * a.get_height() / 64.0)


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "12.0", "time_run": "0", "welcome": "0", "at": "100,-20", "zoom": "40", "wx": "0", "bits": "0", "traffic": "0"})
	root.add_child(main)
	for i in 120:
		await process_frame
	var hf: HeightField = main.hf
	ok(hf.exact and not hf._wide and hf.soft_vp.size == Vector2i(hf.px, hf.px) and hf.lamp_vp.size.x <= 2, "at noon nothing is held for the lamps")
	var day := _shade()
	var day_mb := _mb()
	# the lamps alone go on, the sun stays: only what they need may change
	var blink := 0
	main.set_process(false)
	hf.lamps_lit = true
	hf.lamps_out = false
	for i in 40:
		await process_frame
		if hf.soft_vp.size.x != hf.px * (2 if hf._wide else 1) or not hf._mask_ok:
			blink += 1
	ok(hf._wide and hf.lamps_ok and hf.soft_vp.size.x == hf.px * 2, "lamps on: their half is there and baked")
	ok(_mb() - day_mb > 12.0, "(they cost %.0f MB)" % (_mb() - day_mb))
	ok(_differ(day, _shade()) < 0.002, "the sun's shade stayed as it was (%.2f%% differ)" % (_differ(day, _shade()) * 100.0))
	hf.lamps_lit = false
	for i in 20:
		await process_frame
	ok(hf._wide, "lamps nearly out: still held")
	hf.lamps_out = true
	for i in 90:
		await process_frame
		if hf.soft_vp.size.x != hf.px * (2 if hf._wide else 1) or not hf._mask_ok:
			blink += 1
	ok(not hf._wide and not hf.lamps_ok and hf.lamp_vp.size.x <= 2 and _mb() - day_mb < 6.0, "lamps out: given back (%.0f MB more than at noon)" % (_mb() - day_mb))
	ok(_differ(day, _shade()) < 0.002, "and the sun's shade is the same again")
	ok(blink == 0, "no picture in between without the still shade (%d)" % blink)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
