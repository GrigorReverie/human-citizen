extends SceneTree
## Pixel look auto size test (2026-12-17): godot --headless --fixed-fps 60 --path . -s res://tests/pixel_auto_test.gd
var main
var f := 0
var fails := 0
var step := 0
var want := 1.0
func check(name: String, ok: bool, extra := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + "  " + extra)
	if not ok: fails += 1
func _initialize() -> void:
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _go(zoom: float) -> void:
	main.rig._goal = zoom
	main.rig.snap()
func _process(_d: float) -> bool:
	f += 1
	var px = main.get("pixel")
	if f == 30:
		check("pixel look exists and is on AUTO", px != null and px.auto)
		check("starts at 3 px at default zoom", px.pix == 3, str(px.pix))
		_go(15.0)
	elif f == 120:
		check("zoomed in -> 2 px", px.pix == 2, "%d at %.0f m" % [px.pix, main.rig.camera.size])
		_go(32.0)
	elif f == 220:
		check("hysteresis: 32 m stays 2 px", px.pix == 2, str(px.pix))
		_go(60.0)
	elif f == 320:
		check("normal zoom -> 3 px", px.pix == 3, str(px.pix))
		_go(170.0)
	elif f == 420:
		check("wide view -> 4 px", px.pix == 4, str(px.pix))
		# 4 px = 188 art rows down the SHORT side: scale = 188 / min(window w, h) (0.26 at 720p, 0.48 on a 393 px wide phone)
		var short := float(minf(root.size.x, root.size.y))
		want = clampf(188.0 / maxf(short, 1.0), 0.05, 1.0)
		check("world drawn at 4 px rows (or full size without a real window)", is_equal_approx(root.scaling_3d_scale, want) or short < 2.0, "%.3f want %.3f (short side %.0f)" % [root.scaling_3d_scale, want, short])
		_go(115.0)
	elif f == 520:
		check("hysteresis: 115 m stays 4 px", px.pix == 4, str(px.pix))
		px.set_pix(3)
		check("fixed 3 px turns auto off", not px.auto)
		px.set_pix(-1)
		check("AUTO back on", px.auto)
		px.set_pix(0)
		check("PAINTED restores the full-size scale", root.scaling_3d_scale > want + 0.001 or want >= 0.99, str(root.scaling_3d_scale))
		print("pixel_auto_test: ", "ALL OK" if fails == 0 else "%d FAILED" % fails)
		quit(fails)
		return true
	return false
