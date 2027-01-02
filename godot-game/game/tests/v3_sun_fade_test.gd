extends SceneTree
## Grigor 12-29 NOTE ("The shadow is moving by steps. Make it more fade from one step to another"): with the clock
## running, the still shadow mask is re-baked as the sun creeps on. Counts, frame to frame, the ground pixels whose
## shade jumps by more than 10 of 255: with the fade no frame has a big burst of them (old: one frame per step).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_sun_fade_test.gd [-- opts=sunfade:0]
var main
var f := 0
var prev: Image
var counts := []
var o := {"save": "0", "t": "9.8", "at": "1081,156", "zoom": "49", "hud": "0", "crit": "0", "wx": "0",
	"bits": "0", "treewind": "0", "grass": "0"}      # still air: plants moving in the wind are not what is counted
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opts="):
			for kv in a.substr(5).split(";"):
				var p := kv.split(":")
				o[p[0]] = p[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	if f > 120 and f <= 480:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 3, img.get_height() / 3, Image.INTERPOLATE_NEAREST)
		if prev != null:
			var n := 0
			for y in range(20, img.get_height() - 20, 1):
				for x in range(0, img.get_width(), 1):
					var a := img.get_pixel(x, y)
					var b := prev.get_pixel(x, y)
					if absf(a.get_luminance() - b.get_luminance()) > 10.0 / 255.0:
						n += 1
			counts.append(n)
		prev = img
	if f == 481:
		var s := counts.duplicate()
		s.sort()
		var mx: int = s[-1]
		var p50: int = s[s.size() / 2]
		print("CHANGED px per frame: p50 %d p95 %d max %d (frames %d)" % [p50, s[int(s.size() * 0.95)], mx, s.size()])
		var ok: bool = mx < 250
		print(("PASS" if ok else "FAIL") + " the sun's shadow steps fade (no frame with a burst of shade jumps)")
		print("sun_fade fails=%d" % (0 if ok else 1))
		quit(0 if ok else 1)
	return false
