extends SceneTree
## Pip (Grigor 12-18): fly the T-20 away from where he boarded, land, step out: he must stand on the ground, never fall through the map.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/t20_far_exit_test.gd -- km=1.5
## 1 while flying, the ground streams round the T-20 (not round the empty boarding spot)
## 2 after landing, the ground under the crew door has collision
## 3 stepping out, he stays on the ground for 6 s (no fall through)
var main
var ok := 0
var bad := 0
var km := 1.5
func check(name: String, cond: bool, note := "") -> void:
	if cond: ok += 1
	else: bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "km": km = float(kv[1])
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	run()
func secs(s: float) -> void:
	for i in int(s * 30.0):
		await process_frame
func run() -> void:
	await secs(1.0)
	var t2: T20Ship = main.t20
	var pl = main.place
	while not pl.idle():
		await process_frame
	main.captain.place_world(t2.door_world())
	await secs(0.3)
	main.hud.press("t20_board")
	main.hud.press("t20_up")
	await secs(4.0)
	# fly out at 60 m/s along +x, 30 m up (the core is moved by hand so the test does not depend on the stick feel)
	var dist := km * 1000.0
	var flown := 0.0
	var dir := Vector2(1, 0.3).normalized()
	while flown < dist:
		var step := 60.0 / 30.0
		t2.core.pos += dir * step
		t2.core.y = main.ground_height(t2.core.pos.x, t2.core.pos.y) + 30.0
		t2.core.vel = dir * 60.0
		flown += step
		await process_frame
	t2.core.vel = Vector2.ZERO
	await secs(3.0)
	var sp := Vector2(t2.global_position.x, t2.global_position.z)
	var near_ship := 0
	for cell in pl.chunks:
		if int(pl.chunks[cell]["lvl"]) == 2 and pl.cell_dist(cell, sp) < 130.0:
			near_ship += 1
	check("ground streams round the flying T-20", near_ship >= 1, "fine chunks by her: %d, stream focus %s" % [near_ship, pl.focus.name])
	t2.land()
	var t := 0.0
	while t2.phase != "parked" and t < 60.0:
		await secs(0.5)
		t += 0.5
	check("T-20 landed", t2.phase == "parked", "%.0f s" % t)
	var dw := t2.door_world()
	check("ground under the door is solid", pl.has_method("solid_at") and pl.solid_at(dw.x, dw.z))
	main.hud.press("t20_exit")
	var low := 1.0e9
	for i in 180:
		await process_frame
		var c: Vector3 = main.captain.global_position
		low = minf(low, c.y - main.ground_height(c.x, c.z))
	var c2: Vector3 = main.captain.global_position
	check("stepped out: he stands on the ground (6 s)", low > -0.3, "lowest %.2f m vs ground, %.0f m from boarding spot" % [low, Vector2(c2.x, c2.z).length()])
	check("stream follows him again on foot", pl.focus == main.captain)
	print("t20_far_exit_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad else 0)
