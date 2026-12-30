extends SceneTree
## Deep in Lowhollow the land's pictures leave video memory, and they are back before he can see out (12-30: his phone
## read 265 MB in there, budget 256; the desert, the herds and the spare crouch set held about 50 of them).
## godot --headless --fixed-fps 30 --path . -s res://tests/play_cave_mem_test.gd
var main
var f := 0
var fails := 0
var at_mouth := -1.0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "14", "at": "419,-78"})
	root.add_child(main)

func _shown(a: String) -> int:
	var n := 0
	for k in main.pieces.chunks:
		for c in main.pieces.chunks[k].get_children():
			if c.has_meta("real_atlas") and c.get_meta("real_atlas") == a and c.visible:
				n += 1
	return n

func _process(_d) -> bool:
	f += 1
	var pc = main.pieces
	var desert: ShaderMaterial = pc.mats["desert"]
	if f == 200:
		ok(main.play.cave.inside and pc.deep, "deep in the cave")
		ok(pc.away.has("desert") and desert.get_shader_parameter("col") == null and _shown("desert") == 0, "the desert's pictures are let go")
		ok(_shown("cave_cut") > 0 and _shown("town") > 0, "the cave and its rockfall stay")
		ok(not main.critters.sheets["grazer"]["mi"].visible, "and the herds")
		# as fast as he can go: from 11 m inside to the mouth at a run
		var m: Vector2 = PixelPlay.cave_mouth()
		var p: Vector2 = m + (V3Cave.pt(-3.0, 18.0) - m).normalized() * 11.8
		main.captain.position = main.play.cave._y(p)
	if f > 200 and at_mouth < 0.0 and not pc.away.has("desert"):
		at_mouth = (f - 200) / 30.0
		ok(at_mouth < 1.5, "the desert is back %.1f s after he turns for the mouth" % at_mouth)
		ok(desert.get_shader_parameter("col") != null and _shown("desert") > 0, "and drawn")
	if f == 330:
		ok(pc.away.is_empty(), "everything is back in %d frames" % 130)
		print("DONE fails=%d" % fails)
		quit(fails)
		return true
	return false
