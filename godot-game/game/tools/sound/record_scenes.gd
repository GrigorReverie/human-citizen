extends SceneTree
## Plays one place of the slice by itself so its real mix can be recorded (no sound card needed):
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 98x213 --fixed-fps 30 \
##     --write-movie /tmp/rec/river.avi --path . -s res://tools/sound/record_scenes.gd -- river
## shot=1 (without --write-movie, at 780x560) saves a picture of the place instead. It prints CLIP <from s> <to s>: cut that out of the film's sound. Used for the listening page.
const AT := {"halden": "104,-10", "valley": "430,40", "river": "700,%d", "forest": "1500,20", "rover": "-12,38",
	"brask": "-26,4", "cave": "414,-26", "buttons": "104,-10", "evening": "44,-30", "rain": "1500,20", "room": "140,-26",
	"grass": "450,250", "sand": "39.5,13"}
const MORE := {"evening": {"t": "20.6"}, "rain": {"rain": "1", "raint": "70"}, "room": {"t": "19.5"}}
var main
var scene := ""
var f := 0
var at0 := 0
var secs := 14.0
var legs: Array = []


func _initialize() -> void:
	var opts := {"save": "0", "t": "13", "time_run": "0", "move": "tap", "lever": "1", "steps": "1"}
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			scene = a
	opts.merge(MORE.get(scene, {}), true)
	opts["at"] = AT[scene] if scene != "river" else AT[scene] % int(ValleyMap.creek_z(700.0) - 10.0)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", opts)
	root.add_child(main)


func walk(list: Array, run := false) -> void:
	if list.is_empty():
		main._stick = Vector2.ZERO
		return
	var p: Vector3 = main.captain.global_position
	var d := Vector2(list[0].x - p.x, list[0].y - p.z)
	if d.length() < 0.8:
		list.pop_front()
		return
	main._stick_id = 99
	var cam: Basis = main.rig.camera.global_basis
	var r := Vector2(cam.x.x, cam.x.z).normalized()
	var u := Vector2(-cam.z.x, -cam.z.z).normalized()
	var w := d.normalized()
	main._stick = Vector2(w.dot(r), w.dot(u)).normalized() * (1.0 if run else 0.7)


func start() -> void:
	at0 = f
	print("CLIP %.2f %.2f" % [f / 30.0, f / 30.0 + secs])


func _process(_d) -> bool:
	f += 1
	var still: bool = main.get_meta("opts").has("shot") and at0 > 0 and f > at0 + int(secs * 13.0)
	RenderingServer.render_loop_enabled = f < 30 or still
	if still and f > at0 + int(secs * 13.0) + 8:
		root.get_texture().get_image().save_jpg("/tmp/rec/%s.jpg" % scene, 0.9)
		return true
	if f < 150:
		return false
	var c: Vector3 = main.captain.global_position
	match scene:
		"halden":
			if f == 330:
				start()
				legs = [Vector2(c.x + 8, c.z - 6), Vector2(c.x + 16, c.z - 2), Vector2(c.x + 6, c.z + 6), Vector2(c.x, c.z)]
			walk(legs)
		"valley":
			if f == 330:
				start()
				legs = [Vector2(c.x + 40, c.z + 30)]
			walk(legs)
		"river":
			if f == 330:
				start()
				var z := func(x): return ValleyMap.creek_z(x)
				legs = [Vector2(706, z.call(706.0) - 5), Vector2(712, z.call(712.0) - 0.5), Vector2(718, z.call(718.0)), Vector2(724, z.call(724.0) - 7), Vector2(734, z.call(734.0) - 9)]
			walk(legs)
		"evening":
			if f == 330:
				start()
				legs = [Vector2(c.x + 3, c.z + 1), Vector2(c.x + 12, c.z + 12), Vector2(c.x + 30, c.z + 14)]
			walk(legs)
		"room":
			if f == 160:
				var r: Rect2 = main.scatter.inside.filter(func(b): return b["id"] == "town_cantina")[0]["rect"]
				var q := r.get_center() + Vector2(0, r.size.y * 0.25)
				main.captain.position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
			if f == 330:
				start()
				legs = [Vector2(c.x + 1.5, c.z), Vector2(c.x - 1.5, c.z), Vector2(c.x, c.z)]
			walk(legs)
		"forest", "rain":
			if f == 330:
				start()
				legs = [Vector2(c.x + 16, c.z + 6), Vector2(c.x + 34, c.z + 2)]
			walk(legs, f > 330 + 30 * 8)
		"sand":                                     # the sand beside the landing pad: a walk, then a run
			if f == 330:
				start()
				legs = [Vector2(c.x + 14, c.z + 8), Vector2(c.x + 34, c.z + 20), Vector2(c.x + 1, c.z)]
			walk(legs, f > 330 + 30 * 8)
		"grass":                                    # long grass: a walk, then a run
			if f == 330:
				start()
				legs = [Vector2(c.x + 14, c.z), Vector2(c.x + 32, c.z + 2), Vector2(c.x, c.z)]
			walk(legs, f > 330 + 30 * 8)
		"rover":
			var rv = main.rover
			if f == 160:
				rv.position.z += 6.0
			if f == 290:
				secs = 16.0
				start()
			if f == 320:
				rv.get_in(true)
			if f > 390 and f < 290 + 30 * 12:
				rv.lever = 0.9
				main.hud.pedal = 0.9
			elif f >= 290 + 30 * 12:
				rv.lever = 0.0
				main.hud.pedal = 0.0
			if f == 290 + 30 * 14:
				main.ui_press("r_horn")
		"brask":                                    # up the ramp into the ship on the pad, and through her rooms
			if f == 160:
				var q: Vector3 = main._ship_at + main.sk.foot
				main.captain.position = Vector3(q.x, main.ground.height_at(q.x, q.z), q.z)
				if not main.ramp_open:
					main.ramp_toggle()
			if f == 330:
				start()
				var o: Vector3 = main._ship_at
				var h: Vector2 = main.sk.hold.get_center()
				legs = [Vector2(o.x + h.x, o.z + h.y)]
				for r in main.sk.rooms:
					legs.append(Vector2(o.x, o.z) + (r as Rect2).get_center())
			walk(legs)
		"cave":
			if f == 160:
				var q := V3Cave.pt(1, 16)
				main.captain.position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
			if f == 330:
				legs = [V3Cave.pt(3, 14.8), V3Cave.pt(0, 18), V3Cave.pt(-5, 23), V3Cave.pt(-9, 28)]
				var pc = main.play.cave
				print("cave at ", c, " inside ", pc.inside, " ", main.walk_in.cur)
				start()
			walk(legs)
	return at0 > 0 and f > at0 + int(secs * 30.0) + 20
