class_name SpeedCheck
extends Node
## The phone times its own picture, part by part (Health round 2, 01-01; YOU, Testing, World, "Speed check"). The computer
## the game is built on has no graphics chip and calls a far place as quick as the pad, where the phone draws half as
## many pictures: only the phone can say which part is dear there. It draws as fast as it can for 1.5 s with one part left
## out at a time; the difference to the whole picture is that part's price. The numbers go out as one report.

const SKIP := 0.5                  # s after each change that don't count (programs and buffers settle)
const TAKE := 1.0
const PARTS := ["all", "code", "grass", "ground", "pieces", "sky", "shadows", "half", "old look", "big dots", "all2"]
const ROVER := {"rover drawn": "pictures", "rover 3D": "solid"}      # the trial of 01-01, timed only where she is in view

var main
var done: Callable                 # told a line to show when it is over
var at := -1
var parts: Array = PARTS.duplicate()
var _look := ""                    # how the rover was drawn before
var _extra := 0                    # how coarse the art pixels were (PixelLook.extra)
var got := {}                      # part -> [ms between pictures (on average), slowest, ms of the game's own code]
var _t := 0.0
var _last := 0
var _ms: Array = []
var _code := 0.0
var _hid: Array = []               # [node, its layers]


static func start(m, said: Callable) -> void:
	if m.has_node("SpeedCheck"):
		return
	var s := SpeedCheck.new()
	s.name = "SpeedCheck"
	s.main = m
	s.done = said
	s.process_priority = 200000     # after everything else has set up the picture
	m.add_child(s)


func _ready() -> void:
	_extra = main.pixel.extra
	main.frame_cap.set_process(false)
	FrameCap.idle = false
	if main.rover is OutriderRover and main.rover.visible and main.get_viewport().get_visible_rect().has_point(main.rig.camera.unproject_position(main.rover.global_position)):
		_look = main.rover.look
		parts.append_array(ROVER.keys())
	_next()


func _exit_tree() -> void:
	_show()
	_rich(true)
	main.pixel.extra = _extra
	if _look != "" and is_instance_valid(main.rover):
		main.rover.set_look(_look)
	RenderingServer.render_loop_enabled = true
	Engine.max_fps = int(FrameCap.cap_fps)
	if main.frame_cap != null and FrameCap.cap_fps > 0.0:
		main.frame_cap.set_process(true)


func _next() -> void:
	_show()
	_rich(true)
	main.pixel.extra = mini(_extra, 0)     # (all but "big dots" are timed with the small ones)
	at += 1
	_t = 0.0
	_ms = []
	_code = 0.0
	if at >= parts.size():
		_over()
		return
	match parts[at]:
		"grass": _hide(main.grass)
		"ground":
			_hide(main.ground.near)
			_hide(main.ground.far)
		"pieces": _hide(main.pieces)
		"sky": _hide(main.storm)
		"old look": _rich(false)
		"big dots": main.pixel.extra = -1
		"rover drawn", "rover 3D": main.rover.set_look(ROVER[parts[at]])


## the richer light and exact shadows of 01-01 off: the shaders run their older way
func _rich(on: bool) -> void:
	if main.rich != null:
		main.rich.on = on


## (by their layers: whether a thing is visible is set anew each frame by whoever owns it)
func _hide(n) -> void:
	if n == null:
		return
	if n is VisualInstance3D and n.layers & 1:
		_hid.append([n, n.layers])
		n.layers &= ~1
	for c in n.get_children():
		_hide(c)


func _show() -> void:
	for h in _hid:
		if is_instance_valid(h[0]):
			h[0].layers = h[1]
	_hid = []


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	Engine.max_fps = 0
	main.pixel._slow = 0.0             # (and the picture doesn't grow coarser by itself meanwhile)
	var part: String = parts[at]
	RenderingServer.render_loop_enabled = part != "code"
	if part == "half":
		get_viewport().scaling_3d_scale *= 0.7071
	elif part == "shadows":
		main.hf.mark_added()           # (what it costs while he walks: the shadow pictures drawn anew each frame)
	_t += minf(ms, 250.0) / 1000.0
	if _t > SKIP:
		_ms.append(ms)
		_code += float(main._clock_b.ms)
	if _t > SKIP + TAKE and _ms.size() >= 3:
		_code /= _ms.size()
		_ms.sort()
		var sum := 0.0                 # (the phone shows a picture only every 16.7 ms: the middle one alone jumps between 16.7 and 33.3)
		for v in _ms:
			sum += v
		got[part] = [snappedf(sum / _ms.size(), 0.1), snappedf(_ms[-1], 0.1), snappedf(_code, 0.1)]
		_next()


func _over() -> void:
	var l := PackedStringArray()
	for p in got:
		l.append("%s %s" % [p, "/".join(got[p].map(func(v): return str(v)))])
	print("SPEED CHECK ", AppGraphics.way(), " ", ", ".join(l))
	if main.feedback != null and main.feedback.get("health") != null:
		main.feedback.health.speed(str(Vector2i(main.where().x, main.where().z)), got)
	BugReports.tell("speed check", "%s: %s" % [str(Vector2i(main.where().x, main.where().z)), ", ".join(l)], {"parts": got, "low": str(main.pixel.low_size()), "graphics": AppGraphics.way(), "memory": MemTally.take(get_tree().root)})
	var ms: float = (float(got["all"][0]) + float(got["all2"][0])) * 0.5
	set_process(false)
	queue_free()
	if done.is_valid():
		done.call("Speed check done: %d pictures a second here at full speed. %s" % [roundi(1000.0 / maxf(ms, 1.0)), "The numbers are in YOU, How the app runs." if AppBuild.on() else "The numbers are on their way."])
