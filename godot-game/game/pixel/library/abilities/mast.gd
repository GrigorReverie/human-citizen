class_name MastPart
extends RefCounted
## A scanning mast any vehicle or camp can put up: up only while it stands still, and it folds before it rolls (Grigor 12-30:
## "deploy the mast just for scanning and then retract it"). How far a scan reaches with it up is the scan's own business.

var secs := 2.6                      # s it takes, up or down
var k := 0.0                         # 0 down .. 1 up
var want := false


func up() -> bool:
	return k >= 0.999


## up or down. What she says when it can't go up ("" = done)
func ask(on: bool, rolling: bool, roof: bool) -> String:
	if on and rolling:
		return "Stop her first, then the mast goes up."
	if on and roof:
		return "No room for the mast in here."
	want = on
	return ""


## busy = something keeps it down (a roof over her, the camp's own mast)
func step(delta: float, busy: bool) -> void:
	if busy:
		want = false
	k = move_toward(k, 1.0 if want else 0.0, delta / secs)


## she wants to roll: it folds first. True while she has to wait; told = say so (once)
func holds(rolling: bool, told: Callable) -> bool:
	if k > 0.0 and rolling:
		if want:
			told.call()
		want = false
	return k > 0.0
