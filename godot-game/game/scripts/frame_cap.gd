class_name FrameCap
extends Node
## Quick FPS win 1 (2026-12-18, Grigor: "steady 30 fps"): on phones the picture is drawn at most 30 times a second.
## The game logic keeps running every frame (smooth movement, input), only the drawing is skipped on the frames in between,
## so a 60 Hz phone draws every other frame and a 120 Hz phone every fourth. Engine.max_fps does nothing in a web page
## (the browser sets the pace), so this switches the render loop off for the frames that are not needed.
## Phones: on by default. Link option fps=N sets another cap (fps=0 = off, e.g. fps=30 to try it on a computer).
## Tests and headless runs: never capped unless fps=N is given.
## The quality governor reads `render_dt` (seconds between two DRAWN frames) so it still sees the real picture speed.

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
var _acc := 0.0
var _last_draw_t := 0.0


func setup(opt: String, phone: bool) -> void:
	if opt != "" and opt.is_valid_float():
		cap_fps = maxf(float(opt), 0.0)
	elif (phone or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())) and DisplayServer.get_name() != "headless":
		cap_fps = 30.0
	if cap_fps <= 0.0:
		set_process(false)
	process_priority = 1000          # after everything else, so the choice holds for this frame's draw


func _process(delta: float) -> void:
	_last_draw_t += delta
	_acc += delta
	var step := 1.0 / cap_fps
	if _acc >= step - 0.0035:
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
