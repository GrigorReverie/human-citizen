extends SceneTree
## The city street close up and far off: the fine pictures come and go with the zoom, bit by bit, video memory stays under the
## phone's budget all the way, and a building between him and the camera gives way and comes back.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 1179x2556 --fixed-fps 60 --path . -s res://tests/city_zoom_test.gd -- fine=1
var main
var f := 0
var bad := 0
var peak := 0.0
var jump := 0.0
var last := -1.0
var seen := {}


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"go": "street", "welcome": "0", "hud": "0", "zoom": "14"})
	root.add_child(main)


func ok(b: bool, s: String) -> void:
	print("PASS " if b else "FAIL ", s)
	bad += 0 if b else 1


func vm() -> float:
	return Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0


func zoom(z: float) -> void:
	main.rig._goal = z


func _process(_d) -> bool:
	f += 1
	var c: CityStreet = main.city
	RenderingServer.render_loop_enabled = f < 8 or f % 20 == 0        # (needs --fixed-fps)
	if f == 5:
		main.captain.position = c.spot(-12.7, 1.0)
	if f > 60:
		if vm() > peak + 4.0:
			print("  %d: %.0f MB at %.0f m, fine %s, away %s" % [f, vm(), main.rig.size, c._fine.keys(), main.pieces.away.keys()])
		peak = maxf(peak, vm())
		if f % 50 == 0:
			print("  at %d: %.0f MB, %.0f m, fine %.2f %s, coarse gone %s, away %s, cells %s" % [f, vm(), main.rig.size, c._fine_k, c._fine.keys(), c._bare.keys(), main.pieces.away.keys(), main.pieces._atlas_on.keys().filter(func(a): return main.pieces._atlas_on[a])])
		if last >= 0.0:
			jump = maxf(jump, absf(c._fine_k - last))
		last = c._fine_k
		seen[main.pixel._step] = true
	if f == 300:
		ok(c._fine.size() == 2 and c._fine_k > 0.99, "close up: the fine pictures are in (%.2f)" % c._fine_k)
		ok(main.pieces.street, "the desert's pictures are put away")
		print("MEMORY close up %.0f MB" % vm())
	if f > 300 and f <= 900:
		zoom(lerpf(14.0, 70.0, (f - 300) / 600.0))
	if f == 1300:
		ok(c._fine_k < 0.01 and c._fine.is_empty(), "far off: the coarse pictures, the fine ones let go")
		ok(not main.pieces.street and main.pieces.away.is_empty(), "the desert is back")
		ok(seen.size() == 4, "all four pixel sizes on the way %s" % str(seen.keys()))
		print("MEMORY far off %.0f MB" % vm())
	if f > 1300 and f <= 1500:
		zoom(lerpf(70.0, 16.0, (f - 1300) / 200.0))
	if f == 1800:
		ok(c._fine_k > 0.99, "and in again (%.2f)" % c._fine_k)
		ok(jump < 0.08, "never a jump (%.3f a frame at most)" % jump)
		ok(peak < 240.0, "video memory %.0f MB at most" % peak)
		main.captain.position = c.spot(24.4, 9.0)
	if f == 1900:
		ok(_gone(c, 16.6, 9.6), "behind the arcade: it gives way")
		ok(c._cuts.size() > 0 and main.pieces.has("city_cut_e"), "and its rooms lie open (%d)" % c._cuts.size())
		print("MEMORY in the alley %.0f MB" % vm())
		main.captain.position = c.spot(20, 0)
	if f == 2000:
		ok(not _gone(c, 16.6, 9.6), "out in the street: it is back")
		ok(c.see.boxes.filter(func(b): return b[8] > 0.0).is_empty(), "and nothing else is gone")
		ok(c._cuts.is_empty(), "no open rooms left lying about")
		print("DONE %d failed" % bad)
		quit(bad)
	return false


func _gone(c: CityStreet, x: float, y: float) -> bool:
	var p := c.spot(x, y)
	return c.see.boxes.any(func(b): return absf(b[6] - p.x) + absf(b[7] - p.z) < 0.2 and b[8] >= 1.0)
