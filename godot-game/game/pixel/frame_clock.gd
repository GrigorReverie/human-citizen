extends Node
## 12-24 (his flight video, 21-24 fps over the forest): times the game's own code each frame. Two of these run, the
## first and the last of every node's _process (process_priority), so the gap between them is all the scripts' time in
## that frame; the readout's "game N ms" shows whether a slow phone frame waits on the code or on the drawing.
var first := true
static var _t0 := 0
var ms := 0.0


func _process(_d: float) -> void:
	if first:
		_t0 = Time.get_ticks_usec()
	else:
		ms = lerpf(ms, (Time.get_ticks_usec() - _t0) / 1000.0, 0.05)
