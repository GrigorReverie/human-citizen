extends SceneTree
## Kaia's scan beacon (Grigor 12-25 15:53Z NOTE): planted on the ground, the ping runs about 4 s out to the range,
## lifting it removes it (nothing stays in the world).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/scan_beacon_test.gd
var main
var f := 0
var fails := 0
var b: Node3D
var pinged := -1
var done_f := -1
var lift_f := -1

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "10.5", "time_run": "0", "at": "-30,60"})
	root.add_child(main)

func _process(_d: float) -> bool:
	f += 1
	if main.get("play") == null or f < 40:
		return false
	if b == null and pinged < 0:
		ok(main.has_method("scan_beacon") and main.has_method("scan_ping") and main.has_method("scan_beacon_lift"), "valley_main has the three beacon calls")
		var p := Vector3(-27, 50, 62)
		b = main.scan_beacon(p)
		ok(b != null and b.is_inside_tree(), "beacon planted")
		ok(absf(b.global_position.y - main.ground.height_at(-27, 62)) < 0.01, "beacon stands on the ground (y %.2f)" % b.global_position.y)
		b.ping_done.connect(func(): done_f = f)
		pinged = f + 30
		return false
	if f == pinged:
		main.scan_ping(Vector3(-27, 0, 62), 120.0)
	if done_f > 0 and lift_f < 0:
		var secs := (done_f - pinged) / 30.0
		ok(secs > 3.6 and secs < 4.4, "ping lasts about 4 s (%.2f s)" % secs)
		main.scan_beacon_lift(b)
		lift_f = f
	if lift_f > 0 and f == lift_f + 40:
		ok(not is_instance_valid(b), "lifted beacon is gone after it folds")
		var left := 0
		for c in main.get_children():
			if String(c.name).begins_with("ScanBeacon"):
				left += 1
		ok(left == 0, "nothing left in the world")
		print("scan_beacon fails=%d" % fails)
		quit(1 if fails else 0)
	if f > 600:
		ok(false, "timed out (ping never finished)")
		quit(1)
	return false
