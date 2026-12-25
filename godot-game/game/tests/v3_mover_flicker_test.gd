extends SceneTree
## Grigor 12-25 video + "Yes it did a little": the flying Brask (and the rover) flickered darker/brighter while moving.
## Flies her across open sand and measures her brightness frame to frame: steady (p90 jump under 4 of 255).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_mover_flicker_test.gd
var main
var f := 0
var vals := []
var o := {"save": "0", "t": "11", "time_run": "0", "fly": "1", "falt": "40", "at": "600,-300", "ship_at": "600,-300"}
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opts="):
			for kv in a.substr(5).split(";"):
				var p := kv.split(":")
				o[p[0]] = p[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func _process(d) -> bool:
	f += 1
	if o.get("full", "0") == "1":
		root.scaling_3d_scale = 1.0
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if f > 60 and main.core and o.get("mv", "1") == "1":
		main.core.pos += Vector2(0.6, -0.8) * 1.0
	if f > 100 and f <= 190:
		var img := root.get_viewport().get_texture().get_image()
		var sp := Vector2(200, 462)
		var s := 0.0
		var n := 0
		for y in range(int(sp.y) - 60, int(sp.y) + 50):
			for x in range(int(sp.x) - 90, int(sp.x) + 90):
				if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
					var c := img.get_pixel(x, y)
					if c.r - c.b < 0.22 and c.r > 0.25:
						s += c.r * 0.3 + c.g * 0.6 + c.b * 0.1
						n += 1
		vals.append(snappedf(s / max(n, 1) * 255.0, 0.1))
	if f == 191:
		var dif := []
		for i in range(1, vals.size()):
			dif.append(absf(vals[i] - vals[i - 1]))
		dif.sort()
		var p90: float = dif[int(dif.size() * 0.9)]
		print("JUMPS p50 %.1f p90 %.1f max %.1f" % [dif[dif.size() / 2], p90, dif[-1]])
		print(("PASS" if p90 < 4.0 else "FAIL") + " flying, her brightness holds steady frame to frame")
		print("mover_flicker fails=%d" % (0 if p90 < 4.0 else 1))
		quit(0 if p90 < 4.0 else 1)
	return false
