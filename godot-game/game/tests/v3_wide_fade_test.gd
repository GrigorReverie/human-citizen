extends SceneTree
## The sun's cross-fade from the air (01-02, Grigor's recording from the ship at 123 m over the forest: "Something weird
## going on with shadows"): once the flying square halves the maps, the copy of the old shade must still be the whole
## picture at its size, not a quarter of it twice too big; the drifting mist is left to the view on foot.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_wide_fade_test.gd
var main
var f := 0
var fails := 0
var seen := false


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10.8", "fly": "1", "falt": "123", "welcome": "0", "at": "1944,56", "ship_at": "1944,56", "bits": "0", "wx": "0"})
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	var hf: HeightField = main.hf
	if f > 100 and not seen and hf._fade < 0.3:
		seen = true
		var soft: Image = hf.soft_vp.get_texture().get_image()
		var hold: Image = hf.hold_vp.get_texture().get_image()
		ok(hf.px == 512 and hf.exact, "the wide flying square, with the exact shade (px %d)" % hf.px)
		ok(hf._hold_rect.size == Vector2(hf.px, hf.px), "the copy is drawn at the maps' size (%s)" % hf._hold_rect.size)
		var off := 0
		for y in range(0, hf.px, 4):
			for x in range(0, hf.px, 4):
				if absf(soft.get_pixel(x, y).r - hold.get_pixel(x, y).r) > 0.3:
					off += 1
		ok(off < hf.px * hf.px / 16 / 50, "the copy holds the shade as it was (%d of %d spots differ)" % [off, hf.px * hf.px / 16])
		var sheet: Node3D = main.get_node_or_null("MoodGround")
		ok(sheet == null or not sheet.visible or (sheet.material_override as ShaderMaterial).get_shader_parameter("lies").x < 0.01, "no mist drifting under the trees seen from 123 m")
	if f > 600 or seen:
		print("DONE fails=%d" % fails)
		return true
	return false
