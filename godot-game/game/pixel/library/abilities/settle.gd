class_name SettlePart
extends RefCounted
## A body that comes down on its legs and then lets a ramp out: the body first, all the way, then the ramp; up again the other
## way round (Grigor 12-30: "Just make sure the ramp lowers after the body has lowered"). Any vehicle, lander or lift bed.

var lower_s := 1.9
var ramp_s := 1.2
var low_v := 3.5                     # m/s at which she can still ride low: faster, she comes down slower
var low := 0.0                       # 0 on her legs .. 1 down
var ramp := 0.0                      # 0 shut .. 1 out
var stay_low := false                # his to set
var want := false                    # he opened the ramp / he shut it, from outside
var shut := false


func down() -> bool:
	return ramp >= 0.999


## need = somebody has to get in or out; empty = nobody inside (open and empty she stays open); going = under way by herself
func step(delta: float, speed: float, need: bool, empty: bool, going: bool, driven: bool) -> void:
	if going:
		want = false
	if need or want:
		shut = false
	var open := need or want or empty and ramp > 0.0 and not shut
	if going and not need:
		open = false
	if open and absf(speed) < 0.15:
		low = move_toward(low, 1.0, delta / lower_s)
		if low >= 1.0:
			ramp = move_toward(ramp, 1.0, delta / ramp_s)
	elif not open:
		ramp = move_toward(ramp, 0.0, delta / ramp_s)
		if ramp <= 0.0:
			# (at speed she comes down gently, while the brakes take it off)
			low = move_toward(low, 1.0 if stay_low or not driven else 0.0, delta / lower_s * clampf(1.0 - (speed - low_v) / 9.0, 0.25, 1.0))
