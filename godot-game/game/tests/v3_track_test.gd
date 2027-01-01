extends SceneTree
## The rover's tracks take the ground's way (12-30): what the tyres carry, what each texel keeps, prints and ruts.
## xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --disable-render-loop --path . -s res://tests/v3_track_test.gd
var main
var rv
var tm
var f := 0
var fails := 0
var p0 := Vector3.ZERO
var skid_max := 0.0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0", "at": "-12,38"})
	root.add_child(main)


func texel(p: Vector2) -> Color:
	return tm.pimg.get_pixelv(Vector2i(((p - tm.origin) / tm.TEXEL).floor()))


func press(p: Vector2) -> Color:
	return tm.img.get_pixelv(Vector2i(((p - tm.origin) / tm.TEXEL).floor()))


func put(x: float, z: float, h: float) -> void:
	rv.position = Vector3(x, main.ground.height_at(x, z), z)
	rv.heading = h


func _process(_d) -> bool:
	f += 1
	if f == 5:
		rv = main.rover
		tm = main.trail
		# a wheel's line, by hand
		var a: Vector2 = tm.origin + Vector2(20.03, 20.11)
		var d := Vector2(cos(0.4), sin(0.4))
		for i in 20:
			tm.roll(a + d * i * 0.3, a + d * (i + 1) * 0.3, i * 0.3, 0.9, 1.0, 0.43, 0.34)
		var worst := 0.0
		var n := 0
		for i in range(10, 180):
			var q: Vector2 = a + d * (i / 30.0) + Vector2(-d.y, d.x) * 0.1
			var t := texel(q)
			if t.a < 0.05 or t.a > 0.2:
				n += 1
				continue
			var c: Vector2 = tm.origin + (((q - tm.origin) / tm.TEXEL).floor() + Vector2(0.5, 0.5)) * tm.TEXEL
			var an := t.b * TAU
			worst = maxf(worst, absf((t.r - 128.0 / 255.0) + (q - c).dot(Vector2(-sin(an), cos(an))) - 0.1))
		ok(n == 0, "the line has no gaps (%d)" % n)
		ok(worst < 0.02, "every texel knows where the line runs (%.3f m off at most)" % worst)
		var g := texel(a + d * 2.0).g8
		ok(g >> 5 == 7 and (g >> 2) & 7 == 3 and g & 3 == 1, "sand, mud and water are kept apart (%d %d %d)" % [g >> 5, (g >> 2) & 7, g & 3])
		tm.boot(a + d * 3.0, d, 0.0, 0.5)
		ok(texel(a + d * 3.0).a < 0.2, "a boot print does not cut a hole in the rut")
		tm.boot(a + d * 3.0 + Vector2(0, 2.0), d, 0.0, 0.5)
		ok(texel(a + d * 3.0 + Vector2(0, 2.0)).a > 0.4, "beside it prints are laid as before")
	if f == 12:
		# over sand and onto the pad, driven as he drives her
		put(-20, 45, PI * 0.5 + 0.2)
		rv._load = [Vector3.ZERO, Vector3.ZERO]
		rv.get_in(true)
		rv.directional = false
		main._stick_id = 99
		main._stick = Vector2(0, 1)
	if f == 80:
		p0 = rv.position
		ok(absf(rv.speed) > 4.0, "she drives (%.1f m/s)" % rv.speed)
		ok(rv._load[0].x > 0.7 and rv._load[1].x > 0.7, "sand sticks to the tyres (%.2f)" % rv._load[0].x)
		var bt := Basis(Vector3.UP, rv.heading)
		var w: Vector3 = rv.position + bt * Vector3(-rv.RUT, 0, rv.TRACK)          # (whichever rover it is)
		ok(press(Vector2(w.x, w.z)).g > 0.8, "and she presses ruts into it (%.2f)" % press(Vector2(w.x, w.z)).g)
	if f == 81:
		put(-29, -27, 0.0)
		rv.speed = 9.0
	if f == 84:
		ok(rv.hard_at(rv.position, main.ground.kinds_at(-29, -27)) == 1.0, "the pad does not give")
	if f == 150:
		ok(rv._load[0].x < 0.45, "the sand wears off on the concrete (%.2f left)" % rv._load[0].x)
		ok(rv._skid < 0.05, "no rubber left while she just drives (%.2f)" % rv._skid)
	if f > 150 and f < 230:
		main._stick = Vector2(0, -1)
		skid_max = maxf(skid_max, rv._skid)
	if f == 230:
		ok(skid_max > 0.3, "a hard stop leaves rubber (%.2f)" % skid_max)
		main._stick = Vector2.ZERO
		rv.speed = 0.0
		# mud: heavy with it, then across the pad
		put(1050, 166.6, 0.0)
	if f == 232:
		rv.speed = 6.0
		main._stick = Vector2(0, 0.7)
	if f == 300:
		ok(maxf(rv._load[0].y, rv._load[1].y) > 0.4, "mud sticks to the tyres")
		main._stick = Vector2.ZERO
		var l := Vector3(1, 0, 0)
		for i in 100:
			l = rv._pick_up(l, 0.3, 1.0, Color(0, 0, 0, 0), false, 0.0)
		ok(l.x < 0.12, "clean again after 30 m of concrete (%.2f)" % l.x)
		l = rv._pick_up(Vector3(1, 0, 0), 0.3, 0.0, Color(0, 0.3, 0, 0), true, 0.0)
		ok(l.x == 0.0 and l.z == 1.0, "the creek washes them and leaves them wet")
		print("v3_track_test: DONE fails=%d" % fails)
		quit(1 if fails else 0)
	return false
