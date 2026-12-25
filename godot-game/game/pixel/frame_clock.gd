extends Node
## 12-24 (his flight video, 21-24 fps over the forest): times the game's own code each frame. Two of these run, the
## first and the last of every node's _process (process_priority), so the gap between them is all the scripts' time in
## that frame; the readout's "game N ms" shows whether a slow phone frame waits on the code or on the drawing.
## ms = the mean of the last 30 frames (12-25: a smoothed value kept one long load at start in the figure for a minute)
var first := true
static var _t0 := 0
var ms := 0.0
var _last := PackedFloat32Array()
var _i := 0


func _process(_d: float) -> void:
	if first:
		_t0 = Time.get_ticks_usec()
		return
	var v := (Time.get_ticks_usec() - _t0) / 1000.0
	if _last.size() < 30:
		_last.append(v)
	else:
		_last[_i] = v
		_i = (_i + 1) % 30
	var s := 0.0
	for x in _last:
		s += x
	ms = s / _last.size()
