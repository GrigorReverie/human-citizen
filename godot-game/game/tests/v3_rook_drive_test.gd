extends SceneTree
## Grigor NOTE 12-24 03:55Z: "When Rook is driving, I want him to be pro and be very good at avoiding obstacles and not
## hit them." Trips through Halden and the open valley: bumps (nose stopped dead), scrapes (a corner inside something),
## time taken.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_rook_drive_test.gd [-- shot]
var main
var rv
var f := 0
var fails := 0
var trip := -1
var t0 := 0
var scrapes := 0
var bumps0 := 0
var tot := {"bumps": 0, "scrapes": 0, "arrived": 0}
const TRIPS := [[Vector2(40, 12), Vector2(150, -50)], [Vector2(330, -31), Vector2(430, -31)], [Vector2(430, -25), Vector2(330, -36)], [Vector2(150, -50), Vector2(62, -58)], [Vector2(100, -30), Vector2(-12, 38)],
	[Vector2(200, -40), Vector2(380, -40)], [Vector2(380, -40), Vector2(300, 40)], [Vector2(345, -42), Vector2(250, -120)],
	[Vector2(163, -3), Vector2(70, -20)], [Vector2(200, -30), Vector2(614, 24)]]

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-12,38", "move": "tap"})
	root.add_child(main)

func _start(i: int) -> void:
	trip = i
	t0 = f
	scrapes = 0
	bumps0 = rv.bumps
	var a: Vector2 = TRIPS[i][0]
	var b: Vector2 = TRIPS[i][1]
	rv.position = Vector3(a.x, main.ground.height_at(a.x, a.y), a.y)
	rv.heading = atan2(-(b.y - a.y), b.x - a.x)
	rv.speed = 0.0
	rv.drive_to(b)

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null:
		return false
	rv = main.rover
	if f == 40:
		rv.position.z += 6.0
		for n in rv.crew:
			(rv.crew[n]["node"] as Node3D).global_position = rv.position + Vector3(randf_range(-3, 3), 0, 4)
		rv.mount_up()
	if f == 300:
		rv.get_in(true)
		rv.rook_drives()
		_start(0)
	if trip < 0:
		return false
	# a corner of her inside something
	if rv.auto_to != null and absf(rv.speed) > 0.3:
		var fw := Vector3(cos(rv.heading), 0, -sin(rv.heading))
		var sd := Vector3(-fw.z, 0, fw.x)
		for c in [fw * 3.2 + sd * 1.1, fw * 3.2 - sd * 1.1]:
			if rv._hits(rv.position + c + Vector3(0, 0.5, 0)):
				scrapes += 1
				if scrapes % 25 == 1:
					print("    scrape at %.1f,%.1f h %.2f v %.1f pick %s" % [rv.position.x, rv.position.z, rv.heading, rv.speed, str(rv._pick)])
				break
	if OS.get_cmdline_user_args().has("say") and (f - t0) % 30 == 0 and trip == 0 and (f - t0) < 30 * 30:
		print("    t%d pos %.1f,%.1f h %.2f v %.1f back %.1f tries %d pick %s path0 %s" % [(f - t0) / 30, rv.position.x, rv.position.z, rv.heading, rv.speed, rv._back_t, rv._tries, str(rv._pick), str(rv._path[0]) if rv._path.size() > 0 else "-"])
	var b: Vector2 = TRIPS[trip][1]
	var left := Vector2(rv.position.x, rv.position.z).distance_to(b)
	if rv.auto_to == null or f - t0 > 30 * 150:
		var bm: int = rv.bumps - bumps0
		print("  trip %d %s -> %s: %s in %.0f s, %d bumps, %d scrape frames, %.0f m left" % [trip, TRIPS[trip][0], b, "there" if left < 12 else "NOT there", (f - t0) / 30.0, bm, scrapes, left])
		tot["bumps"] += bm
		tot["scrapes"] += scrapes
		if left < 12.0:
			tot["arrived"] += 1
		if OS.get_cmdline_user_args().has("shot"):
			root.get_texture().get_image().save_png("/tmp/rookdrive_%d.png" % trip)
		if trip + 1 < TRIPS.size():
			_start(trip + 1)
		else:
			print("  TOTAL %s" % str(tot))
			ok(tot["arrived"] == TRIPS.size(), "he gets there every time (%d of %d)" % [tot["arrived"], TRIPS.size()])
			ok(tot["bumps"] == 0, "no bumps (%d)" % tot["bumps"])
			ok(tot["scrapes"] <= 3, "no scraping past things (%d frames)" % tot["scrapes"])
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
