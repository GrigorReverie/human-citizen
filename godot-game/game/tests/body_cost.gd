extends SceneTree
## What live bodies cost: script time per body and frame, draws and triangles, for 1, 7 and 27 of them in the trial's yard.
## xvfb godot --fixed-fps 60 --script tests/body_cost.gd
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var t0 := Time.get_ticks_usec()
	BodyData.ready_up()
	var t1 := Time.get_ticks_usec()
	for p in BodyData.pieces:
		BodyData.mesh(p)
	var t2 := Time.get_ticks_usec()
	print("read the moves %.0f ms, all %d pieces %.0f ms" % [(t1 - t0) / 1000.0, BodyData.pieces.size(), (t2 - t1) / 1000.0])
	var bodies := []
	for n in [1, 7, 27]:
		while bodies.size() < n:
			var b := LiveBody.new()
			b.plain = bodies.size() > 3
			root.add_child(b)
			b.wear(Wardrobe.LOOKS.values()[bodies.size() % 6])
			bodies.append(b)
		var us := 0
		for i in 60:
			RenderingServer.render_loop_enabled = i > 57
			var a := Time.get_ticks_usec()
			for k in bodies.size():
				var b: LiveBody = bodies[k]
				b.wind = Vector3(8, 0, 2)
				b.step(1.0 / 60.0, Vector3(0, 0, i * 0.03), Vector2(0, 1), "walk", fposmod(i / 60.0 + k * 0.1, 1.0), 1.8)
				b.aim(Basis(Vector3.RIGHT, -0.6), Vector3(0, 0, i * 0.03), 1.0 / 60.0)
			us += Time.get_ticks_usec() - a
			await process_frame
		print("%d bodies: script %.2f ms a frame (%.3f each), draws %d, triangles %d, video memory %.1f MB" % [n, us / 60000.0, us / 60000.0 / n,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
	quit()
