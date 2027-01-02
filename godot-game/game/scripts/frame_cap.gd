class_name FrameCap
extends Node
## Quick FPS win 1 (2026-12-18, Grigor: "steady 30 fps"): on phones the picture is drawn at most 30 times a second.
## The game logic keeps running every frame (smooth movement, input), only the drawing is skipped on the frames in between,
## so a 60 Hz phone draws every other frame and a 120 Hz phone every fourth. (12-19: Engine.max_fps DOES work on the web,
## the whole main loop then runs at the cap, see setup) and this also switches the render loop off between drawn frames.
## Phones: on by default. Link option fps=N sets another cap (fps=0 = off, e.g. fps=30 to try it on a computer).
## Tests and headless runs: never capped unless fps=N is given.
## The quality governor reads `render_dt` (seconds between two DRAWN frames) so it still sees the real picture speed.

## Speed round 1 (Grigor 12-18, pixel art for FPS): when nothing moves (no touch, the camera and the captain still, not
## flying) the picture is drawn 20 times a second instead of 30. At art-pixel size the slow things that still move then
## (swaying plants, drifting dust, a breathing captain) shift less than one art pixel per frame, so the picture looks the
## same and the phone does a third less drawing while he stands and looks. Any touch, step or camera move brings 30 back
## at once. Link option idle=0 turns it off, idle=N sets the idle rate.
const IDLE_FPS := 20.0
const IDLE_AFTER := 0.8            # s of calm before the idle rate starts
static var idle := false            # true while the idle rate is on (the quality governor does not judge these frames)
static var idle_fps := IDLE_FPS
var main: Node
var _calm := 0.0
var _cam_key := Vector4.ZERO
static var render_dt := 0.033      # seconds between the last two drawn frames
static var drawn := 0              # counts drawn frames
static var cap_fps := 0.0          # 0 = off
static var _smooth_dt := 0.033


## the pictures drawn per second. With the cap on, the game logic still runs every frame, so Engine.get_frames_per_second()
## would say 60 on a phone that draws 30: the readouts use this instead.
static func picture_fps() -> float:
	if cap_fps <= 0.0:
		return Engine.get_frames_per_second()
	return 1.0 / maxf(_smooth_dt, 0.001)

## 01-01 (Grigor: "consistently have at least 30 FPS, if not even 60 FPS"): the app aims at 60. A phone that can't hold that
## (a heavy place, a hot phone slowing itself down) would show an uneven 40 to 50, which looks worse than an even 30: two bad
## stretches in a row (5 s) bring it down to 30 for a while, then it tries again, each time after a longer wait.
const STEADY := 30.0
const WAIT := 45.0
static var held := false           # true while it stays at 30 for that reason
var tends := false                 # does it step back at all: the app, tests
var _bad := 0
var _good := 0
var _new := 0
var _held_t := 0.0
var _wait := WAIT


## pictures a second it aims at now
static func rate() -> float:
	return minf(cap_fps, STEADY) if held else cap_fps


## after each 150 pictures: how many of them came late
func judge(late: float) -> void:
	if not tends or held or cap_fps <= STEADY + 10.0:
		_bad = 0
		return
	if late > 0.25:
		_good = 0
		_bad += 1
		if _bad >= 2:
			_bad = 0
			held = true
			_held_t = _wait
			_wait = minf(_wait * 2.0, 360.0)
			_gaps.clear()
	else:
		_bad = 0
		_good += 1
		if _good >= 24:                # (a minute of an even 60: the next wait is a short one again)
			_wait = WAIT


func rest(delta: float) -> void:
	if held:
		_held_t -= delta
		if _held_t <= 0.0 or cap_fps <= STEADY:
			held = false
			_gaps.clear()
			_awake = 0.0


var _acc := 0.0
var _last_draw_t := 0.0


func setup(opt: String, phone: bool, m: Node = null, idle_opt := "") -> void:
	main = m
	idle = false
	held = false
	tends = OS.has_feature("ios")
	if AppBuild.on():
		idle_fps = 30.0                # 01-01 the app: standing still is as smooth as walking (settings "Cooler phone" still rests)
	if idle_opt != "" and idle_opt.is_valid_float():
		idle_fps = maxf(float(idle_opt), 0.0)
	if opt != "" and opt.is_valid_float():
		cap_fps = maxf(float(opt), 0.0)
	elif (phone or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())) and DisplayServer.get_name() != "headless":
		cap_fps = 30.0
	if cap_fps <= 0.0:
		set_process(false)
	elif OS.has_feature("web") or OS.has_feature("ios"):
		# V3 heat fix (Grigor 12-19 "my phone got really hot"): the web build DOES honour Engine.max_fps (web_main.cpp
		# skips whole main-loop iterations), so the game logic now also runs only 30 (idle: 20) times a second instead
		# of the phone's 60/120 Hz: about half (or a quarter) of the CPU work, not just the drawing
		Engine.max_fps = int(cap_fps)
	process_priority = 1000          # after everything else, so the choice holds for this frame's draw


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventKey \
			or (event is InputEventMouseMotion and event.button_mask != 0):
		_wake()


func _wake() -> void:
	_calm = 0.0
	if idle:
		idle = false
		_acc = 1.0                     # draw this frame


## calm = nothing he would see move by a whole art pixel: no touch, camera still, captain still, not flying
func _tend_idle(delta: float) -> void:
	if idle_fps <= 0.0 or idle_fps >= rate() or main == null:
		idle = false
		return
	var moving := Input.is_anything_pressed()
	var rig = main.get("rig")
	if rig != null and rig.camera != null:
		var p: Vector3 = rig.camera.global_position
		var k := Vector4(p.x, p.y, p.z, rig.camera.size)
		if not k.is_equal_approx(_cam_key):
			moving = true
		_cam_key = k
	var cap = main.get("captain")
	if cap != null and cap is CharacterBody3D and (cap as CharacterBody3D).velocity.length() > 0.05:
		moving = true
	var fl = main.get("flight")
	if fl != null and fl.get("phase") != null and not (str(fl.phase) in ["parked", "ground"]):
		moving = true
	# 12-29 (Grigor's play notes read 19-20 fps at the river and the wreck: he was standing still, so this rate was on,
	# while his squad walked past and the creek ran): Version 3 says when something on screen moves fast enough to show it
	if not moving and main.has_method("picture_moving") and main.picture_moving():
		moving = true
	if moving:
		_wake()
		return
	_calm += delta
	idle = _calm > IDLE_AFTER


## 12-29: what the phone really does while the full rate is on: the longest gap between two frames and the share of
## late ones (over 1.5 frames) in the last ~5 s. Resting frames and the second after them don't count.
var _gaps := PackedFloat32Array()
var _gap_i := 0
var _gap_t := 0
var _awake := 0.0


func _watch() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _gap_t) / 1000.0
	_gap_t = now
	if idle or ms > 1000.0:               # (over a second = the page was in the background)
		_awake = 0.0
		return
	_awake += ms / 1000.0
	if _awake < 1.0:
		return
	if _gaps.size() < 150:
		_gaps.append(ms)
	else:
		_gaps[_gap_i] = ms
		_gap_i = (_gap_i + 1) % 150
	_new += 1
	if _new >= 150:
		_new = 0
		judge(late_share())


## at the full rate for a second or more: its speed can be judged
func settled() -> bool:
	return not idle and _awake >= 1.0


func worst_ms() -> float:
	var w := 0.0
	for g in _gaps:
		w = maxf(w, g)
	return w


func late_share() -> float:
	var n := 0
	for g in _gaps:
		if g > 1500.0 / maxf(rate(), 1.0):
			n += 1
	return float(n) / maxf(_gaps.size(), 1.0)


func _process(delta: float) -> void:
	_watch()
	# real time: a slowed world (squad Command, Engine.time_scale 0.25) must not slow the picture with it. Scaled
	# delta drew one frame in four there (Grigor 12-22 22:55Z: "activating the squad commanding mode, the fps drop")
	delta /= maxf(Engine.time_scale, 0.01)
	_last_draw_t += delta
	_acc += delta
	rest(delta)
	_tend_idle(delta)
	var want := idle_fps if idle else rate()
	if (OS.has_feature("web") or OS.has_feature("ios")) and Engine.max_fps != int(want):
		Engine.max_fps = int(want)
	var step := 1.0 / want
	if _acc >= step - 0.0035 or OS.has_feature("ios"):      # (the app's loop already runs at the cap: a picture skipped there was one lost)
		_acc = minf(_acc - step, step)   # keep the rhythm, never a backlog
		if _acc < 0.0:
			_acc = 0.0
		RenderingServer.render_loop_enabled = true
		render_dt = _last_draw_t
		_smooth_dt = lerpf(_smooth_dt, minf(_last_draw_t, 0.5), 0.25)
		_last_draw_t = 0.0
		drawn += 1
	else:
		RenderingServer.render_loop_enabled = false


func _exit_tree() -> void:
	RenderingServer.render_loop_enabled = true
