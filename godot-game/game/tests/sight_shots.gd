extends SceneTree
## Stills of a sight by itself (01-01): no ship, no people, no signs over it.
## xvfb-run -a -s "-screen 0 590x1278x24" godot --path . --rendering-driver opengl3 --resolution 590x1278 --fixed-fps 30 -s res://tests/sight_shots.gd -- at=lava sight=cone,falls view=150 out=/tmp/a [dx=0 dz=0] [t=10]
## at: a land or lat,lon; sight: kinds (nearest of each), or "here" for the spot itself, or a wonder's id; view: metres of
## picture height, several with commas; one still per sight and view: <out>_<sight>_<view>.png
var main
var o := {"save": "0", "time_run": "0", "t": "10", "fly": "1", "wx": "0", "welcome": "0", "traffic": "0", "falt": "60"}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1]
	o["go"] = o.get("at", "lava")
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	_run()
func _wait(n: int, draw := 0) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - draw      # (it needs --fixed-fps)
		await process_frame
func _run() -> void:
	await _wait(40, 2)
	var pl: Planet = main.ground.planet
	var c: Vector2 = main.core.pos
	pl.sights.step(c, true)
	print("SIGHTS ready ", pl.sights.ready, " kinds ", pl.sights.book.size())
	var eye := Node3D.new()
	main.add_child(eye)
	main.hud.visible = false
	if main.ship != null:
		main.ship.visible = false
	var all := pl.sights.near(c, int(o.get("reach", "40")))
	for e in all:
		print("  ", e["id"], " ", e["at"].round(), " ", roundi(e["at"].distance_to(c)), " m off")
	for id in String(o.get("sight", "here")).split(","):
		var at := c
		for e in all:
			if e["id"] == id:
				at = e["at"]
		if id == "river":                                      # the widest water of a river close by
			var top := 0.0
			for k in 3000:
				var q := c + Vector2(sqrt(float(k)) * 45.0, 0).rotated(k * 2.4)
				var r := pl.sights.line(q.x, q.y, false)
				if r.y > top + 0.05 and pl.ground(q.x, q.y).w > 0.3 and absf(r.x) < 8.0:
					top = r.y
					at = q
		for w in pl.sights.wonders:
			if w["id"] == id:
				at = pl.here_of(w["at"], c)
		at += Vector2(float(o.get("dx", "0")), float(o.get("dz", "0")))
		for v in String(o.get("view", "150")).split(","):
			main.core.pos = at
			main.core.vel = Vector2.ZERO
			main.core.hold_pos = at
			main.core.y = main.ground.height_at(at.x, at.y) + 40.0
			eye.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
			main.rig.target = eye
			main.rig.zoom_min = 8.0
			main.rig.zoom_max = 6000.0
			main.rig._goal = float(v)
			main.rig.camera.size = float(v)
			main.rig.snap()
			var was := main.jumps as int
			await _wait(3, 1)
			if main.jumps != was:                  # (the game's numbers jumped: everything but this test's own things stepped along)
				at = main.core.pos
				eye.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
				main.core.hold_pos = at
				main.rig.snap()
				c = at
				all = pl.sights.near(c, int(o.get("reach", "40")))
			for q in 8:                                    # (flying sets the view: ask until it is the one wanted)
				main.fly_zoom *= float(v) / main.rig.camera.size
				main.rig.snap()
				await _wait(1)
				main.rig._boost = main.rig.boost
				await _wait(1)
			main.hf.mark_dirty()
			await _wait(int(o.get("wait", "50")), 16)
			main.hf.mark_dirty()
			await _wait(4, 4)
			if o.has("speed"):                             # (speed=1: what a picture costs there, drawn 20 times)
				RenderingServer.render_loop_enabled = true
				await process_frame
				var t0 := Time.get_ticks_usec()
				for q in 20:
					await process_frame
				print("SPEED ", id, " ", v, " ", (Time.get_ticks_usec() - t0) / 20000, " ms")
			var f := "%s_%s_%s.png" % [o.get("out", "/tmp/sight"), id, v]
			root.get_texture().get_image().save_png(f)
			print("SHOT ", f, " ", main.place_name(), " view ", main.rig.camera.size, " MB ", roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
	quit()
