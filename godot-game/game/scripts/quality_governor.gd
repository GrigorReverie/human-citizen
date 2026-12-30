class_name QualityGovernor
extends Node
## Performance round B (2026-12-15, Grigor: "beauty and fps matter most; low quality must still be pretty; effects are important").
## No menu: the game watches its own frame time and steps detail down one level when it falls under ~27 fps, and back up when
## there is room. Aim: a steady 30 fps. What gives way first is what he can least see:
##   1  far detail: painted plant cards come closer (card_px x1.8) and the streamed ground reaches 20% less far
##   2  shadows: the soft shadow filter drops one step
##   3  sharpness: the 3D picture renders at 85% (the paint and outline stay clean at that size)
##   4  sharpness: 72%
## Effects are never touched. Link option q=auto (default) | q=0..4 (fixed level) | q=off.

const STEP_DOWN_MS := 37.0         # smoothed frame time over this for DOWN_AFTER s: one level down
const STEP_UP_MS := 27.0           # under this for UP_AFTER s: one level up
const DOWN_AFTER := 1.5
const UP_AFTER := 10.0
const LOCK_AFTER_DOWN := 15.0      # no step up this long after a step down (no flicker)
const START_AFTER := 8.0           # the first seconds are loading, not play
const CARD_K := [1.0, 1.8, 1.8, 1.8, 1.8]
## the mid ring's reach per level
const MID_K := [1.0, 0.55, 0.25, 0.0, 0.0]
const DETAIL_K := [1.0, 0.8, 0.8, 0.8, 0.8]
const SHADOW_Q := [2, 2, 0, 0, 0]  # RenderingServer soft shadow filter quality (2 = the project's setting)
const RES_K := [1.0, 1.0, 1.0, 0.85, 0.72]
const MAX_LEVEL := 4
## quick wins 3, 4, 6 (2026-12-18): the shadow work, the scatter and the off-screen work shrink with the level. Level 0 = as before.
##   shadow_caps: people that cast a capsule shadow besides the captain (was 7)
##   lamp_max:    moving lamps that cast a beam shadow (was 4)
##   hf_max:      widest shadow square in metres (was 512)
##   scatter_keep: share of plants/rocks kept in the mid ring and past 150 m in the fine ring (new chunks only)
##   sleep_k:     off-screen people update this many times slower
const SHADOW_CAPS := [7, 3, 3, 2, 2]
const LAMP_MAX := [4, 2, 2, 2, 2]
const HF_MAX := [512.0, 384.0, 384.0, 320.0, 320.0]
const SCATTER_KEEP := [1.0, 0.6, 0.6, 0.5, 0.5]
const SLEEP_EVERY := [1, 4, 4, 4, 4]
static var shadow_caps := 7
static var lamp_max := 4
static var hf_max := 512.0
static var scatter_keep := 1.0
static var sleep_every := 1

var main: Node
var level := 0
var auto := true
var ema_ms := 33.0
var _t := 0.0
var _slow := 0.0
var _fast := 0.0
var _lock := 0.0
var _base_scale := 1.0
var _outline_w := 1.0
var _seen_drawn := 0


func setup(m: Node, opt := "auto") -> void:
	main = m
	_base_scale = get_viewport().scaling_3d_scale
	var o = main.outline.material_override.get_shader_parameter("width") if main.get("outline") else 1.0
	_outline_w = float(o) if o != null else 1.0
	if opt == "off":
		auto = false
		set_process(false)
	elif opt.is_valid_int():
		auto = false
		apply(clampi(int(opt), 0, MAX_LEVEL))
	elif main.get("phone") == true:
		apply(1)                    # quick win 8: a phone STARTS at the "Phone" level; the governor steps up when there is room


func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.01)      # real time (Command slows the world to a quarter)
	_t += delta
	if not auto or _t < START_AFTER or delta > 0.25:
		return                      # loading hitches and pauses do not count
	if FrameCap.idle:
		_slow = 0.0                 # the idle rate (nothing moving) is slow on purpose: not a reason to step down
		return
	if FrameCap.cap_fps > 0.0:
		# frames the cap skipped are not slow, they are not drawn: judge the time between DRAWN frames
		if FrameCap.drawn == _seen_drawn:
			return
		_seen_drawn = FrameCap.drawn
		delta = FrameCap.render_dt
		if delta > 0.25:
			return
	ema_ms = lerpf(ema_ms, delta * 1000.0, minf(delta * 3.0, 1.0))
	_lock = maxf(_lock - delta, 0.0)
	if ema_ms > STEP_DOWN_MS:
		_slow += delta
		_fast = 0.0
		if _slow > DOWN_AFTER and level < MAX_LEVEL:
			apply(level + 1)
			_slow = 0.0
			_lock = LOCK_AFTER_DOWN
	elif ema_ms < STEP_UP_MS:
		_fast += delta
		_slow = 0.0
		if _fast > UP_AFTER and level > 0 and _lock <= 0.0:
			apply(level - 1)
			_fast = 0.0
	else:
		_slow = 0.0
		_fast = 0.0


func apply(l: int) -> void:
	level = l
	Foliage.quality_k = CARD_K[l]
	if main != null and main.get("place") != null and main.place.get("detail_k") != null:
		main.place.detail_k = DETAIL_K[l]
		if main.place.get("mid_k") != null:
			main.place.mid_k = MID_K[l]               # the mid ring (plants + rocks beyond the fine ground) is the first far detail to give way
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_Q[l])
	shadow_caps = SHADOW_CAPS[l]
	lamp_max = LAMP_MAX[l]
	hf_max = HF_MAX[l]
	scatter_keep = SCATTER_KEEP[l]
	sleep_every = SLEEP_EVERY[l]
	var vp := get_viewport()
	vp.scaling_3d_scale = _base_scale * RES_K[l]
	if main != null and main.get("outline") != null:
		main.outline.material_override.set_shader_parameter("width", maxf(1.0, roundf(_outline_w * RES_K[l])))


func readout() -> String:
	return "quality level %d of %d%s  (%.0f ms smoothed, 3D at %.0f%%)" % [level, MAX_LEVEL, "" if auto else " (fixed)", ema_ms, get_viewport().scaling_3d_scale * 100.0]
