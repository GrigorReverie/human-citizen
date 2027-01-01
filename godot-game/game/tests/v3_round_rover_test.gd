extends SceneTree
## He pushes the stick towards something behind the parked rover, square into each of her sides: he slips round her
## and gets there, he doesn't stand against her.
##   godot --headless --disable-render-loop --fixed-fps 30 --path . -s tests/v3_round_rover_test.gd
var main
var fails := 0


## nothing stands within 9 m, and the ground is even
func _open(at: Vector2) -> bool:
	for i in 24:
		for r in [3.0, 6.0, 9.0]:
			var q: Vector2 = at + Vector2.from_angle(i * TAU / 24.0) * r
			var y: float = main.ground.height_at(q.x, q.y)
			if main._solid_still(Vector3(q.x, y, q.y)) or absf(y - main.ground.height_at(at.x, at.y)) > 1.0:
				return false
	return true


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "11", "save": "0", "time_run": "0", "wx": "0", "move": "stick", "at": "60,40", "traffic": "0"})
	root.add_child(main)
	for i in 60:
		await process_frame
	main._stick_id = 99
	var rv = main.rover
	var mid := Vector2(40.0, 60.0)
	while not _open(mid):
		mid.x += 7.0
	print("  she stands at ", mid)
	rv.position = Vector3(mid.x, main.ground.height_at(mid.x, mid.y), mid.y)
	rv.heading = 0.0
	for side in [["her back", Vector2(-1, 0)], ["her nose", Vector2(1, 0)], ["her left", Vector2(0, -1)], ["her right", Vector2(0, 1)]]:
		var from: Vector2 = mid + side[1] * 6.5
		var to: Vector2 = mid - side[1] * 6.5
		main.captain.global_position = Vector3(from.x, main.ground.height_at(from.x, from.y), from.y)
		var n := 0
		while n < 600:
			var c := Vector2(main.captain.global_position.x, main.captain.global_position.z)
			if c.distance_to(to) < 1.0:
				break
			var w := (to - c).normalized()
			var cam: Basis = main.rig.camera.global_basis
			main._stick = Vector2(w.dot(Vector2(cam.x.x, cam.x.z).normalized()), w.dot(Vector2(-cam.z.x, -cam.z.z).normalized())).normalized() * 0.8
			await process_frame
			n += 1
		main._stick = Vector2.ZERO
		fails += 0 if n < 600 else 1
		print("PASS " if n < 600 else "FAIL ", "from ", side[0], " round to the other side (", snappedf(n / 30.0, 0.1), " s)")
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
