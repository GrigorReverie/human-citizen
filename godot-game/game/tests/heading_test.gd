extends SceneTree
## Both ships always end up facing their parking heading (the interior pictures are drawn at it):
## the T-20 is turned away in the air, then LAND: she lines up below 30 m, holds until lined up, parks at park_h.
## The Brask's own line-up + stand-up checks live in slice_test.gd.
## Run from the game folder:  godot --headless --fixed-fps 30 -s res://tests/heading_test.gd

var main
var f := 0
var fails := 0
var step := 0
var t := 0.0
var low_unaligned := INF


func ok(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(delta: float) -> bool:
	f += 1
	t += delta
	if f < 5:
		return false
	var t2: T20Ship = main.t20
	match step:
		0:
			main.go_to_t20()
			main.hud.press("t20_board")
			main.hud.press("t20_up")
			step = 1
			t = 0.0
		1:   # lift off, then turn her well away from her parking heading at 40 m (as if flown there)
			if t > 4.0:
				t2.core.y = main.ground_height(t2.pos.x, t2.pos.y) + 40.0
				t2.core.h = wrapf(t2.park_h + 2.3, -PI, PI)
				t2.core.yaw_rate = 0.0
				step = 2
				t = 0.0
		2:
			if t > 1.0:
				ok(absf(angle_difference(t2.h, t2.park_h)) > deg_to_rad(100.0), "T-20 at 40 m, turned away (%.0f deg off)" % rad_to_deg(angle_difference(t2.h, t2.park_h)))
				main.hud.press("t20_land")
				step = 3
				t = 0.0
		3:   # LAND: she lines up, holding low until she has
			var off := absf(angle_difference(t2.h, t2.park_h))
			if off > deg_to_rad(3.0):
				low_unaligned = minf(low_unaligned, t2.alt)
			if t2.phase == "parked" or t > 120.0:
				ok(low_unaligned > 4.5, "never below the line-up hold while still turning (lowest %.1f m)" % low_unaligned)
				ok(t2.phase == "parked", "T-20 landed (%.0f s)" % t)
				ok(absf(angle_difference(t2.h, t2.park_h)) < 0.001, "T-20 parked at her heading (%.2f deg off)" % rad_to_deg(angle_difference(t2.h, t2.park_h)))
				ok(t2.alt <= 0.02, "on the ground")
				print("RESULT %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
				return true
	return false
