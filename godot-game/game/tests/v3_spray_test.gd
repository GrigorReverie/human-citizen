extends SceneTree
## What the rover's tyres throw up takes the ground's way (12-30): the right stuff on each surface, nothing off clean
## tyres on the pad, the grains keep to the land and the whole thing is hidden (no draw) when nothing flies.
## xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --disable-render-loop --path . -s res://tests/v3_spray_test.gd
const G := 0
const CLOD := 1
const BLADE := 2
const DROP := 3
const SMOKE := 4
var main
var rv
var sp
var f := 0
var fails := 0


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0", "at": "-12,38"})
	root.add_child(main)


## a second of driving on the spot at 8 m/s: how many of each kind came off
func roll(x: float, z: float, o := {}) -> Array:
	rv.position = Vector3(x, main.ground.height_at(x, z), z)
	rv.heading = 0.0
	sp._seen = Vector2(INF, INF)
	sp.thrown = {}
	var l: Vector3 = o.get("load", Vector3.ZERO)
	for i in 30:
		sp.step(1.0 / 30.0, float(o.get("v", 8.0)), bool(o.get("wet", false)), float(o.get("bog", 0.0)), [l, l], float(o.get("skid", 0.0)), 0.0)
	return [0, 1, 2, 3, 4].map(func(k): return int(sp.thrown.get(k, 0)))


func _process(_d) -> bool:
	f += 1
	if f < 6:
		return false
	rv = main.rover
	sp = rv._spray
	ok(not sp.visible and sp.flying == 0, "parked: nothing flies, nothing is drawn")
	var sand := roll(-78, 56)
	ok(sand[G] > 250 and sand[CLOD] < 20 and sand[BLADE] + sand[DROP] + sand[SMOKE] == 0, "sand: many fine grains %s" % [sand])
	var c: Color = sp.multimesh.get_instance_color(3)
	ok(sp.visible and c.r > c.g and c.g > c.b, "sand coloured %s" % c)
	var slow := roll(-78, 56, {"v": 2.5})
	ok(slow[G] < sand[G] * 0.4 and slow[G] > 0, "slowly, only a little (%d)" % slow[G])
	# they fly behind her, near the land, and come down
	roll(-78, 56)
	var y0: float = main.ground.height_at(-81.0, 56.0)
	var n := 0
	var top := 0.0
	for i in sp.flying:
		var t: Transform3D = sp.multimesh.get_instance_transform(i)
		var b := t.basis
		if b.y.x > sp._t - 1.0 and (t.origin.y < y0 - 0.5 or t.origin.y > y0 + 1.0 or b.x.x > 0.2 or b.y.z > b.y.y + 0.001):
			n += 1
		top = maxf(top, b.x.y * b.x.y / 2.0 / b.z.x)
	ok(n == 0, "every grain starts at the tyre, flies back and lands before it goes (%d don't)" % n)
	ok(top < 4.0, "none is thrown higher than the cage could be hidden by (%.1f m)" % top)
	var town := roll(100, -15)
	ok(town[G] < sand[G] * 0.75 and town[G] > 40, "packed earth in town: thinner %s" % [town])
	var pad := roll(0, 20)
	ok(pad == [0, 0, 0, 0, 0], "clean tyres on the pad: nothing %s" % [pad])
	var ps := roll(0, 20, {"load": Vector3(1, 0, 0)})
	ok(ps[G] > 60 and ps[G] < sand[G] * 0.6, "sandy tyres on the pad: some sand %s" % [ps])
	var pm := roll(0, 20, {"load": Vector3(0, 1, 0)})
	ok(pm[CLOD] > 25 and pm[G] == 0, "muddy tyres on the pad: clods %s" % [pm])
	var pw := roll(0, 20, {"load": Vector3(0, 0, 1)})
	ok(pw[DROP] > 60 and pw[G] + pw[CLOD] == 0, "wet tyres on the pad: spray %s" % [pw])
	var sk := roll(0, 20, {"skid": 1.0})
	ok(sk[SMOKE] > 100, "a hard stop on the pad: rubber smoke %s" % [sk])
	var sks := roll(-78, 56, {"skid": 1.0})
	ok(sks[SMOKE] == 0 and sks[G] > sand[G], "on sand it throws more sand instead %s" % [sks])
	var fo := roll(1371, 322)
	ok(fo[BLADE] > 40 and fo[G] < 70, "forest: needles and crumbs, no cloud %s" % [fo])
	var me := roll(1896, 140)
	ok(me[BLADE] > 80 and me[G] < 40, "meadow: torn grass %s" % [me])
	var mud := roll(1064, 166, {"bog": 1.0})
	ok(mud[CLOD] > 120 and mud[G] < 20, "mud: heavy clods, no dust %s" % [mud])
	var wa := roll(300, 249, {"wet": true})
	ok(wa[DROP] > 200 and wa[G] + wa[CLOD] == 0, "water: spray %s" % [wa])
	roll(-5018, 2297)
	var sc: Color = sp.multimesh.get_instance_color(maxi(sp._head - 1, 0))
	roll(4682, 3297)
	var i0: int = sp._head
	var rs := 0.0
	var ss := 0.0
	for i in 40:
		var rc: Color = sp.multimesh.get_instance_color((i0 - 1 - i + sp.CAP) % sp.CAP)
		rs += rc.g / rc.r / 40.0
	ss = sc.g / sc.r
	ok(ss > 0.85 and rs < 0.72, "white on the salt, red on the red land (green/red %.2f, %.2f)" % [ss, rs])
	main.play.surface._soaked = 0.9
	var ra := roll(-78, 56)
	ok(ra[G] == 0 and ra[CLOD] > 50 and ra[DROP] > 20, "after rain: wet flecks, no dust %s" % [ra])
	main.play.surface._soaked = 0.0
	# back to rest
	for i in 90:
		sp.step(1.0 / 30.0, 0.0, false, 0.0, [Vector3.ZERO, Vector3.ZERO], 0.0, 0.0)
	ok(not sp.visible and sp.flying == 0, "three seconds after she stops: gone, no draw")
	var t0 := Time.get_ticks_usec()
	roll(-78, 56)
	print("cost: %.2f ms a frame in script" % ((Time.get_ticks_usec() - t0) / 30000.0))
	print("DONE fails=%d" % fails)
	quit(1 if fails else 0)
	return true
