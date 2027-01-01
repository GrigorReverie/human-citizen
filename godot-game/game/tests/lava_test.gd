extends SceneTree
## Lava is one thing for everybody (01-01, Grigor: "I can drink from it apparently somehow"; "For the yellow, I should not be
## able to walk over it"; "Red should be like a little stream ... I need to be quick. I can't just stop on it").
## godot --headless --path . --fixed-fps 30 -s res://tests/lava_test.gd
## with a screen (xvfb-run) and -- shots=/tmp/l it also keeps pictures of what it looks like: /tmp/l_<what>.png
var main
var bad := 0
var shots := ""
var want := ""                # the picture to take after the next step


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "1", "t": "10.5", "wx": "0", "welcome": "0", "zoom": "14", "traffic": "0", "squad": "pick"})
	root.add_child(main)
	_run()


func _wait(n: int) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = want != ""
		await process_frame
		if want != "":
			for j in 3:
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%s.png" % [shots, want])
			want = ""
	RenderingServer.render_loop_enabled = false


func _shot(what: String) -> void:
	if shots != "":
		main.hf.mark_dirty()
		RenderingServer.render_loop_enabled = true
		for i in 12:
			await process_frame
		want = what
		await _wait(1)


func _ok(yes: bool, what: String) -> void:
	print("  ok   " if yes else "  FAIL ", what)
	bad += 0 if yes else 1


func _put(at: Vector2) -> void:
	main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	main.rig.snap()


## he runs (or walks) from a towards b for n pictures, by the stick
func _go(a: Vector2, b: Vector2, push: float, n: int, each := Callable()) -> void:
	_put(a)
	await _wait(3)
	var cam: Camera3D = main.rig.camera
	var r := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var u := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
	for i in n:
		var d := (b - a).normalized()
		main._stick_id = 99
		main._stick = Vector2(d.dot(r), d.dot(u)) * push
		await _wait(1)
		if each.is_valid():
			each.call()
	main._stick = Vector2.ZERO
	main._stick_id = -1


func _run() -> void:
	await _wait(60)
	for s in main.jump_spots():
		if s["id"] == "lava":
			main.jump_to(s["ll"])
	for k in 900:
		await _wait(1)
		if not main.jumper.busy:
			break
	await _wait(20)
	var c: Vector2 = main.here_xz()
	var si: PlanetSights = main.ground.planet.sights
	si.step(c, true)
	var body = main.play.body
	var sf: V3Surface = main.play.surface
	# red: a stream with level, open ground on both sides; wide: one with a dry shore; crust: a bridge over it
	var red := Vector2.INF
	var way := Vector2.ZERO
	var wide := Vector2.INF
	var crust := Vector2.INF
	var drinks := 0
	for k in 60000:
		var q := c + Vector2(sqrt(float(k)) * 3.1, 0).rotated(k * 2.4)
		var v := si.lava(q.x, q.y)
		if v.y <= 0.0:
			continue
		if v.x > -1.5 and (main.ground.kinds_at(q.x, q.y).g > 0.0 or sf.water_at(Vector3(q.x, 0, q.y)) > 0.0 or si.liquid_at(q.x, q.y) != "lava"):
			drinks += 1
		if red == Vector2.INF and v.y > 0.9 and v.y <= 1.6 and v.x > v.y - 0.15:
			for t in 12:
				var d := Vector2.from_angle(TAU * t / 12.0)
				var fine := true
				for o in [-9.0, -7.0, -5.0, -3.0, 3.0, 5.0, 7.0, 9.0]:
					var p: Vector2 = q + d * o
					fine = fine and si.lava(p.x, p.y).x < -1.0 and main.walker().open(Vector3(p.x, 0, p.y)) and absf(main.ground.height_at(p.x, p.y) - main.ground.height_at(q.x, q.y)) < 1.6
				if fine and si.lava(q.x + d.x * 2.0, q.y + d.y * 2.0).x < 0.1:
					red = q
					way = d
					break
		if wide == Vector2.INF and v.y > 2.0 and v.x > 0.0 and v.x < 0.5:
			wide = q
		if crust == Vector2.INF and v.y > 3.0 and v.x < -2.6 and v.x > -3.3 and main.ground.planet.ground(q.x, q.y).w > 0.5:
			crust = q
	_ok(drinks == 0, "no lava counts as water (%d spots do)" % drinks)
	_ok(red != Vector2.INF and wide != Vector2.INF and crust != Vector2.INF, "there are red streams, wide ones and crust to cross them by")
	# wide
	var out := Vector2.INF
	var rim := Vector2.INF
	for k in 8000:
		var q := wide + Vector2(sqrt(float(k)) * 0.4, 0).rotated(k * 2.4)
		var v := si.lava(q.x, q.y)
		if rim == Vector2.INF and v.x < -0.8 and v.x > -1.2 and v.y > 2.0:
			rim = q
		if out == Vector2.INF and v.x < -5.0 and v.x > -7.0 and main.walker().open(Vector3(q.x, 0, q.y)):
			out = q
	_ok(main._solid(Vector3(wide.x, 0, wide.y)) and not main.walker().open(Vector3(wide.x, 0, wide.y)), "nobody walks into a wide one")
	_ok(main.fauna == null or main.fauna.land(wide).z > 5.0, "no animal either")
	if main.rover != null:
		_ok(main.rover._hits(Vector3(wide.x, 0, wide.y)) and not main.rover._hits(Vector3(red.x, 0, red.y)), "the rover stops at it, and rolls over a red one")
	await _go(out, wide, 1.0, 60)
	var at := Vector2(main.captain.position.x, main.captain.position.z)
	_ok(si.lava(at.x, at.y).x < 0.1, "running at it he stops on its shore (%.1f m)" % si.lava(at.x, at.y).x)
	body.hp = 1.0
	_put(rim)
	await _wait(60)
	await _shot("edge")
	_ok(body.hp < 0.97, "its edge burns (%.2f left after 2 s)" % body.hp)
	_ok(not body.near_water(), "no drink is offered there")
	_ok(main.walker().open(Vector3(crust.x, 0, crust.y)) and main.ground.kinds_at(crust.x, crust.y).g == 0.0, "crust carries him, and is no water")
	# red: at a run he leaps, at a walk he scorches, standing he dies
	body.hp = 1.0
	body.dead = false
	var top := [0.0, false]
	await _go(red - way * 7.0, red + way * 7.0, 1.0, 80, func():
		top[0] = maxf(top[0], main.cs.position.y)
		if shots != "" and not top[1] and main.cs.position.y > 0.5:
			top[1] = true
			want = "leap")
	at = Vector2(main.captain.position.x, main.captain.position.z)
	_ok((at - red).dot(way) > 2.0 and top[0] > 0.3, "at a run he leaps over a red one (%.2f m up, %.1f m past it)" % [top[0], (at - red).dot(way)])
	_ok(body.hp > 0.94 and main.play.lava.soles < 0.1 and main.cs.position.y < 0.01 and main.cs.position.y > -0.08, "and comes down unhurt (%.2f)" % body.hp)
	body.hp = 1.0
	_put(red)
	await _wait(75)
	await _shot("burn")
	_ok(body.hp < 0.75, "standing in it burns him (%.2f left after 2.5 s)" % body.hp)
	_ok(main.play.lava.soles >= 1.0, "his soles are hot")
	# the squad's way: round a red one when that is near, across when it is not
	var r0: Array = main.walker().route(Vector3((red - way * 8.0).x, 0, (red - way * 8.0).y), Vector3((red + way * 8.0).x, 0, (red + way * 8.0).y))
	_ok(not r0.is_empty(), "the squad finds a way to the other side (%d corners)" % r0.size())
	# ships
	_ok(not main.play.land_check(red)["ok"] and not main.play.land_check(wide)["ok"], "no ship sets down on it")
	var clear := 0
	for i in 12:
		var q = main.jumper.dry(c + Vector2(400.0 + i * 260.0, 0).rotated(i * 2.4))
		clear += 1 if q != null and main.play.land_check(q)["ok"] else 0
	_ok(clear >= 11, "and there is room for her beside it (%d of 12 places)" % clear)
	# ash
	var n := 0
	var sum := 0.0
	for k in 2000:
		var q := c + Vector2(sqrt(float(k)) * 9.0, 0).rotated(k * 2.4)
		if main.ground.planet.feel(q.x, q.y).z > 0.9:
			n += 1
			sum += si.ash(q.x, q.y)
	_ok(sum / maxf(n, 1) > 0.4, "most of the ground lies under ash (%.2f)" % (sum / maxf(n, 1)))
	if shots != "":
		body.hp = 1.0
		main.time_run = false
		_put(crust)
		await _wait(50)
		await _shot("crust")
		main.hour = 22.0
		_put(rim)
		if main.rover != null:
			main.rover.position = Vector3(out.x, main.ground.height_at(out.x, out.y), out.y)
		await _wait(50)
		await _shot("night")
	print("SPOTS edge ", rim, " red ", red, " crust ", crust, " wide ", wide)
	print("DONE %d wrong" % bad)
	quit(1 if bad > 0 else 0)
