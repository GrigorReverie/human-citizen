extends SceneTree
## The rover and the ground (01-02, Grigor: "maybe getting slower in mud or stuck sometimes. If they get stuck, it gets really slow and it
## really takes a while for it to get unstuck"): on good ground she drives as ever, mud slows her, stopping in it holds her, rocking helps.
##   godot --headless --fixed-fps 30 --path . -s res://tests/v3_rover_mud_test.gd
var fails := 0


func ok(good: bool, what: String) -> void:
	print("PASS " if good else "FAIL ", what)
	fails += 0 if good else 1


## secs of gas on one kind of ground from v0: [metres, speed at the end, most stuck, s until she was loose]
func go(row: String, v0: float, secs: float, gas: Callable) -> Array:
	var s := SteadyDrive.new()
	var v := v0
	var m := 0.0
	var most := 0.0
	var free := 0.0
	var dt := 1.0 / 30.0
	for i in int(secs / dt):
		var t := i * dt
		s.acc = 3.2
		s.brake = 7.0
		var g: float = gas.call(t)
		s.ground(dt, GoingKind.row(row), v, g)
		v = s.pull(v, g, 16.7 if g > 0.0 else -1.0, 0.9, dt)
		v = s.hold(clampf(v, -4.0, 16.7), dt)
		m += v * dt
		most = maxf(most, s.stuck)
		if most > 0.0 and s.stuck <= 0.0 and free == 0.0:
			free = t
	return [m, v, most, free, s.dig]


func _init() -> void:
	var on := func(_t): return 1.0
	var hard := go("hard", 0.0, 8.0, on)
	var sand := go("sand", 0.0, 8.0, on)
	ok(absf(hard[0] - sand[0]) < 0.5 and hard[1] > 16.5 and sand[2] == 0.0, "sand and concrete as ever: %.0f and %.0f m in 8 s, %.1f m/s" % [hard[0], sand[0], sand[1]])
	var thru := go("mud", 14.0, 6.0, on)
	ok(thru[1] < 7.0 and thru[1] > 4.0 and thru[2] == 0.0, "through mud without stopping: down to %.1f m/s, never held" % thru[1])
	var held := go("mud", 0.0, 40.0, on)
	ok(held[2] > 0.9 and held[3] > 7.0 and held[3] < 20.0 and held[1] > 4.0, "starting in it she digs in and is loose after %.0f s" % held[3])
	var rock := go("mud", 0.0, 40.0, func(t): return 1.0 if fmod(t, 2.4) < 1.2 or t > 9.0 else -1.0)
	ok(rock[3] > 3.0 and rock[3] < held[3] * 0.65, "rocking her to and fro: %.0f s" % rock[3])
	var snow := go("snow", 12.0, 3.0, func(_t): return 0.0)
	var dry := go("hard", 12.0, 3.0, func(_t): return 0.0)
	ok(snow[0] > dry[0] * 1.5, "snow: %.0f m to stop instead of %.0f" % [snow[0], dry[0]])
	print("ROVER MUD ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
