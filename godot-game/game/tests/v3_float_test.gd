extends SceneTree
## The floating sums by themselves (pixel/library/float_body.gd, hull_kind.gd): no game, no picture, a second or two.
## godot --headless --path . -s res://tests/v3_float_test.gd
const DT := 1.0 / 60.0
var bad := 0


func ok(c: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if c else "FAIL", what])
	if not c:
		bad += 1


## a tank: `d` metres deep everywhere, running at `f`
func tank(d: float, f := Vector2.ZERO) -> Callable:
	return func(_x, _z): return Vector4(0.0, -d, f.x, f.y)


func still(n: String, d: float, secs := 12.0, load := 0.0) -> FloatBody:
	var b := FloatBody.new(HullKind.named(n))
	b.load = load
	for i in int(secs / DT):
		b.sail(DT, 0.0, 0.0, tank(d))
	return b


func _initialize() -> void:
	# --- how deep she sits, how much of her is still on her wheels
	var line := ""
	var was := 1.1
	var falls := true
	for d in [0.1, 0.3, 0.5, 0.7, 0.86, 1.0, 1.5, 4.0]:
		var b := still("outrider", d)
		line += "%.2f m: sits %.2f, wheels %.0f%%  " % [d, b.sunk, b.wheels * 100.0]
		falls = falls and b.wheels <= was + 0.02
		was = b.wheels
	print(line)
	ok(falls, "the deeper the water, the less she weighs on her wheels")
	var a := still("outrider", 0.5)
	ok(absf(a.sunk - 0.5) < 0.04 and a.wheels > 0.4, "in half a metre she stands on the bottom (sits %.2f)" % a.sunk)
	a = still("outrider", 3.0)
	ok(a.afloat() and absf(a.sunk - 0.80) < 0.06, "in three metres she floats, in to half a wheel (%.2f)" % a.sunk)
	ok(still("outrider", 3.0, 12.0, 1500.0).sunk > a.sunk + 0.05, "a ton and a half aboard and she sits deeper")
	var br := FloatBody.new(HullKind.named("outrider"))
	br.dense = 1.2
	for i in 720:
		br.sail(DT, 0.0, 0.0, tank(3.0))
	ok(br.sunk < a.sunk - 0.05, "brine carries her higher (%.2f)" % br.sunk)
	# --- dropped in: she bobs and comes to rest
	var b := FloatBody.new(HullKind.named("outrider"))
	b.look(Vector2.ZERO, 0.0, tank(4.0))
	b.settle(-0.2, 0.1, 0.06)
	var ups := 0
	var dv := 0.0
	var late := 0.0
	for i in 600:
		b.sail(DT, 0.0, 0.0, tank(4.0))
		if signf(b.vy) != signf(dv) and i < 360:
			ups += 1
		dv = b.vy
		if i > 480:
			late = maxf(late, maxf(absf(b.vy), absf(b.pitch)))
	ok(ups >= 4 and late < 0.09, "set down hard she bobs (%d turns) and comes to rest (%.3f)" % [ups, late])
	# --- under way
	b = still("outrider", 4.0)
	for i in 900:
		b.sail(DT, 1.0, 0.0, tank(4.0))
	ok(absf(b.vel.length() - 3.4) < 0.35, "full ahead afloat: %.2f m/s" % b.vel.length())
	var x := 0.0
	var from := b.at
	for i in 180:
		b.sail(DT, 0.0, 0.0, tank(4.0))
	x = b.at.distance_to(from)
	ok(x > 4.0 and b.vel.length() > 0.5, "let go and she coasts: %.1f m in 3 s, still %.1f m/s" % [x, b.vel.length()])
	b = still("outrider", 4.0)
	for i in 600:
		b.sail(DT, 1.0, 0.0, tank(4.0))
	var h0 := b.heading
	var slid := 0.0
	for i in 240:
		b.sail(DT, 1.0, 1.0, tank(4.0))
		slid = maxf(slid, absf(b.vel.dot(Vector2(sin(b.heading), cos(b.heading)))))
	ok(b.spin > 0.2 and slid > 0.15, "helm over: she comes round slowly (%.2f rad/s, %.0f deg in 4 s) and slides through it (%.2f m/s)" % [b.spin, rad_to_deg(angle_difference(h0, b.heading)), slid])
	b = still("outrider", 4.0)
	for i in 600:
		b.sail(DT, -1.0, 0.0, tank(4.0))
	ok(b.vel.length() > 1.2 and b.vel.length() < 2.2 and b.vel.x < 0.0, "astern: %.2f m/s" % b.vel.length())
	# --- the current takes what floats, not what stands
	b = still("outrider", 4.0)
	for i in 1200:
		b.sail(DT, 0.0, 0.0, tank(4.0, Vector2(0.0, 1.2)))
	ok(b.vel.y > 0.8, "a current of 1.2 takes her along (%.2f m/s)" % b.vel.y)
	b = still("outrider", 0.5)
	for i in 600:
		b.sail(DT, 0.0, 0.0, tank(0.5, Vector2(0.0, 1.2)))
	ok(b.vel.length() < 0.02, "on her wheels in half a metre she holds")
	# --- the others
	var t := still("truck", 1.6, 20.0)
	ok(t.wheels > 0.05 and t.drowned, "a truck in 1.6 m stays on the bottom and its engine drowns")
	var c := still("car", 2.0, 4.0)
	var up := c.sunk
	ok(up < 1.0, "a car floats at first (sits %.2f)" % up)
	for i in int(50.0 / DT):
		c.sail(DT, 0.0, 0.0, tank(2.0))
	ok(c.flood > 0.9 and c.wheels > 0.2 and c.drowned, "then it fills and lies on the bottom (sits %.2f, full %.1f)" % [c.sunk, c.flood])
	for n in ["rowboat", "skiff", "barge"]:
		b = still(n, 5.0)
		var s := b.sunk
		for i in 3600:
			b.sail(DT, 1.0, 0.0, tank(5.0))
		ok(b.afloat() and absf(s - b.hull.draught) < 0.06 and absf(b.vel.length() - b.hull.top) < b.hull.top * 0.15 and b.flood == 0.0,
				"%s: sits %.2f, makes %.1f m/s" % [b.hull.title, s, b.vel.length()])
	# --- however slow the phone, the same ride
	var q := FloatBody.new(HullKind.named("outrider"))
	for i in 200:
		q.sail(0.05, 1.0, 0.0, tank(4.0))
	ok(absf(q.sunk - 0.80) < 0.1 and absf(q.vel.length() - 3.2) < 0.4, "at 20 pictures a second she rides the same")
	print("DONE %d failed" % bad)
	quit(mini(bad, 1))
