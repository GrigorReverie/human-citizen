extends SceneTree
## The rover in water (01-02, Grigor: "the tire tracks don't make sense, it doesn't go deeper and doesn't float like a boat"):
## him at the wheel, out over the seep pool from the west bank and up the other side.
## xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --disable-render-loop --path . -s res://tests/v3_rover_water_test.gd
const POOL := Vector2(-560, 250)
var main
var rv
var f := 0
var t := 0.0
var bad := 0
var phase := "dry"
var log_t := 0.0
var loud := false
var d := {}


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		bad += 1


func _initialize() -> void:
	loud = "loud=1" in OS.get_cmdline_user_args()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0", "at": "-628,262"})
	root.add_child(main)


func next(p: String) -> void:
	phase = p
	t = 0.0


func way(p: Vector2, tol := 0.35) -> void:          # the stick towards a point
	var cam: Camera3D = main.rig.camera
	var r := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
	var u := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
	var w := (p - Vector2(rv.position.x, rv.position.z)).normalized()
	main._stick = Vector2(w.dot(r), w.dot(u))


func worn(x: float, z: float) -> float:            # how hard the ground there was rolled over
	var tm = main.trail
	var q := Vector2i(((Vector2(x, z) - tm.origin) / tm.TEXEL).floor())
	var most := 0.0
	for i in range(-6, 7):
		for j in range(-6, 7):
			most = maxf(most, tm.pimg.get_pixelv(q + Vector2i(i, j)).a)
	return most


func _process(delta) -> bool:
	f += 1
	t += delta
	if f < 6:
		return false
	if f == 6:
		rv = main.rover
		rv.position = Vector3(-632, main.ground.height_at(-632, 250), 250)
		rv.heading = 0.0
		rv._body_y = rv.position.y
		rv.get_in(true)
		main._stick_id = 99
		ok(rv.ride != null and not rv.ride.on, "she stands dry on the bank")
		d = {"stood": 0.0, "grips": [], "steep": 0.0, "was": rv.position, "jump": 0.0, "track": 0, "spin": 0.0}
		next("in")
		return false
	var b: FloatBody = rv.ride.body
	var here := Vector2(rv.position.x, rv.position.z)
	var surf: float = main.ground.height_at(here.x, here.y)
	d["jump"] = maxf(d["jump"], absf(rv.position.y - d["was"].y) / maxf(delta, 0.001))
	d["was"] = rv.position
	if loud and t - log_t > 1.0 or t < log_t:
		log_t = t
		print("%s %.1f at %.1f %.1f v %.2f deep %.2f sunk %.2f grip %.2f tuck %.2f pitch %.2f roll %.2f spin %.2f side %.2f wake %d" % [phase, t, here.x, here.y, rv.speed, b.deep, b.sunk, rv.ride.grip, rv.ride.tuck, rv._pitch, rv._roll, rv.ride.spin, rv.ride.side, rv.ride.wake.shown()])
	match phase:
		"in":
			way(Vector2(-560, 250))
			main._stick *= 0.45 if here.x > -622.0 else 0.8      # (gently: fast off this bank she leaps in)
			if rv.ride.on and b.deep > 0.25 and b.deep < 0.7:
				d["grips"].append([b.deep, surf - rv.position.y, rv.ride.grip, rv.speed])
			if rv.ride.afloat() or t > 40.0:
				ok(rv.ride.afloat(), "she drives in and comes off her wheels (%.1f s, %.1f m deep)" % [t, b.deep])
				var g: Array = d["grips"]
				ok(g.size() > 3 and g[-1][1] > 0.3 and g.all(func(e): return absf(e[1] - e[0]) < 0.3), "before that she goes down with the bed (%d looks, last %s)" % [g.size(), g[-1] if g.size() else []])
				ok(g.size() > 3 and g[-1][2] < g[0][2], "and gets lighter on her wheels")
				ok(rv.ride.splashes > 0, "she goes in with a splash")
				next("out")
		"out":
			way(Vector2(-545, 250))
			if t > 8.0:
				ok(absf(b.sunk - 0.80) < 0.12 and b.deep > 1.5, "afloat she sits in to half a wheel (%.2f)" % b.sunk)
				ok(rv.speed > 2.2 and rv.speed < 4.2, "and makes %.1f m/s" % rv.speed)
				ok(rv.ride.tuck > 0.9 and (rv.sprite.low as float) > 0.8, "her body is down in the water, wheels up")
				ok(rv.ride.wake.shown() > 8, "a wake behind her (%d)" % rv.ride.wake.shown())
				var wet_marks := 0
				for i in 12:
					var x := here.x - 4.0 - i
					if main.ground.kinds_at(x, here.y).g > 0.05:
						for s in [-2.1, 2.1]:
							if worn(x, here.y + s) > 0.05:
								wet_marks += 1
				ok(wet_marks == 0, "no tyre tracks on the water (%d)" % wet_marks)
				ok(rv.sprite.water.y > 0.5 and absf(rv.sprite.water.x - surf) < 0.05, "her pictures end at the waterline")
				main._stick = Vector2.ZERO
				d["at"] = here
				d["v"] = rv.speed
				next("coast")
		"coast":
			main._stick = Vector2.ZERO
			if t > 2.0:
				ok(here.distance_to(d["at"]) > 2.5 and rv.speed > 0.2, "let go and she glides on (%.1f m in 2 s, still %.1f m/s)" % [here.distance_to(d["at"]), rv.speed])
				# the crew and the ramp
				rv.dismount()
				rv.set_camp(true)
				ok(not rv.camp and not rv._camp_wait, "no camp out here")
				ok(rv.ramp_button().is_empty(), "no ramp button either")
				d["h"] = rv.heading
				d["side"] = 0.0
				next("turn")
		"turn":
			way(here + Vector2(0, -20))                       # hard left, towards the north
			d["spin"] = maxf(d["spin"], absf(rv.ride.spin))
			d["side"] = maxf(d["side"], absf(rv.ride.side))
			var left: float = angle_difference(rv.heading, PI * 0.5)
			if absf(left) < 0.25 or t > 20.0:
				ok(t > 2.5 and t < 15.0 and d["spin"] < 0.6, "a quarter turn takes her %.1f s (%.2f rad/s at most)" % [t, d["spin"]])
				ok(d["side"] > 0.1, "and she slides through it (%.2f m/s)" % d["side"])
				next("land")
		"land":
			way(Vector2(-560, 190))
			if not rv.ride.on and here.y < 216.0 or t > 50.0:
				ok(not rv.ride.on and here.y < 222.0, "she climbs out on the other bank (%.1f s, at %s)" % [t, here.round()])
				ok(rv.ride.wet_k > 0.7 and rv.ride.wet_to > 0.8, "wet up to %.1f m" % rv.ride.wet_to)
				d["land"] = here
				next("dry")
		"dry":
			way(Vector2(-560, 150))
			if here.distance_to(d["land"]) > 14.0 or t > 12.0:
				var q: Vector2 = d["land"] + (here - d["land"]) * 0.3
				ok(maxf(worn(q.x - 2.1, q.y), worn(q.x + 2.1, q.y)) > 0.05, "her tracks begin again on the bank")
				ok(rv.ride.grip == 1.0 and rv.speed > 3.0, "on her wheels again (%.1f m/s)" % rv.speed)
				ok(d["jump"] < 5.0, "never a jump up or down (%.1f m/s at most)" % d["jump"])
				# --- nobody sails into deep water by accident: Rook goes round, unless there is no way but over
				rv.driving = false
				rv.position = Vector3(-612, main.ground.height_at(-612, 250), 250)
				rv.heading = 0.0
				rv.speed = 0.0
				rv._body_y = rv.position.y
				rv.drive_to(Vector2(-488, 250))
				var dry := true
				for p in rv._path:
					dry = dry and main.ground.kinds_at(p.x, p.y).g * 2.0 <= rv.WADE_MAX
				ok(not rv._path.is_empty() and dry and not rv._swim_ok, "Rook goes round the pool (%d points)" % rv._path.size())
				rv.drive_to(Vector2(-560, 250))
				ok(not rv._path.is_empty() and rv._swim_ok, "sent into the middle of it he swims her there")
				next("rook")
		"rook":
			main._stick = Vector2.ZERO
			if rv.auto_to == null or t > 70.0:
				ok(here.distance_to(POOL) < 10.0 and rv.ride.afloat(), "and gets there (%.0f m off, %.0f s)" % [here.distance_to(POOL), t])
				rv.get_out()
				next("adrift")
		"adrift":
			if t > 9.0:
				ok(absf(rv.speed) < 0.6, "she lies there, bobbing (%.2f m/s)" % rv.speed)
				var st: Array = rv.board_steps(true)
				ok(st.size() == 3, "he can climb back aboard from the water")
				print("DONE %d failed" % bad)
				quit(mini(bad, 1))
				return true
	return false
