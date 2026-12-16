class_name DayCycle
extends Node
## Day and night, ported from the old game's pAA_daynight: one clock, a Tessaly day lasts 32 minutes of play
## (dawn about 06:00, dusk about 18:00), the game starts at 08:30. Dawn and dusk paint everything warm and low;
## at night the land goes blue and dim under the moon (the same colours as TEST > Sun > NIGHT). main.night follows
## it 0..1, so lamps, engine glow and the cold read it. Link options: hour=14 sets the clock, daycycle=0 stops it
## (any sun= preset stops it too, and so does choosing a sun preset in TEST: that is a look test, he is in charge).

const DAY_SECONDS := 1920.0
const START_HOUR := 8.5
const STEP_HOURS := 0.12            # the sun direction moves in steps (each one refreshes the shadow mask)
const NIGHT_SUN := Color(0.2, 0.25, 0.4)
const NIGHT_SKY := Color(0.1, 0.12, 0.22)
const NIGHT_SHADE := Color(0.06, 0.07, 0.14)
const NIGHT_BOUNCE := Color(0.07, 0.06, 0.08)

var main: Node3D
var hour := START_HOUR
var enabled := true
var e := 1.0                         # sun height: 1 noon, 0 horizon, -1 midnight
var n := 0.0                         # how much of night it is
var gold := 0.0                      # dawn / dusk warmth
var days := 0
var _last_step := -99.0
var _last_preset := 2


func setup(m: Node3D) -> void:
	main = m
	var o: Dictionary = m.get("_opts") if m.get("_opts") != null else {}
	if o.has("hour"):
		hour = fposmod(float(o["hour"]), 24.0)
	if o.get("daycycle", "1") == "0" or o.has("sun"):
		enabled = false
	_last_preset = m.sun_preset
	_read()
	if enabled:
		_apply(true)


func _read() -> void:
	e = sin((hour - 6.0) / 12.0 * PI)
	n = 1.0 - smoothstep(-0.16, 0.06, e)
	gold = smoothstep(-0.14, 0.02, e) * (1.0 - smoothstep(0.1, 0.34, e))


func advance_hours(h: float) -> void:
	var before := hour
	hour = fposmod(hour + h, 24.0)
	if hour < before or h >= 24.0:
		days += 1
	_read()
	if enabled:
		_apply(true)


func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	_read()
	if enabled:
		_apply(true)


func abs_hours() -> float:
	return float(days) * 24.0 + hour


func clock_text() -> String:
	return "%02d:%02d" % [int(hour), int((hour - floor(hour)) * 60.0)]


func word() -> String:
	if n > 0.85:
		return "Night"
	if gold > 0.4:
		return "Dawn" if hour < 12.0 else "Dusk"
	if e < 0.35:
		return "Morning" if hour < 12.0 else "Evening"
	return "Day"


func _process(delta: float) -> void:
	var before := hour
	hour = fposmod(hour + delta * 24.0 / DAY_SECONDS, 24.0)
	if hour < before:
		days += 1
	_read()
	if not enabled:
		return
	if main.sun_preset != _last_preset:      # somebody picked a preset in TEST: hands off
		enabled = false
		return
	_apply(false)


func _apply(force: bool) -> void:
	var step_due := force or absf(hour - _last_step) >= STEP_HOURS or (hour < _last_step)
	if step_due:
		_last_step = hour
		var day_el := 15.0 + 57.0 * maxf(e, 0.0)
		var day_th := lerpf(-50.0, 40.0, clampf((hour - 6.0) / 12.0, 0.0, 1.0))
		var el := lerpf(day_el, 38.0, n)
		var th := lerpf(day_th, -20.0, n)
		main._set_sun(el, th)
	# colours blend every frame: cheap, shader globals only
	var low := 1.0 - smoothstep(15.0, 55.0, main._sun_el)
	var day_sun := Color(1.0, 0.93, 0.8).lerp(Color(1.0, 0.72, 0.5), low * 0.8) * (0.8 - low * 0.1)
	day_sun = day_sun.lerp(Color(1.0, 0.64, 0.38), gold * 0.35)
	var day_sky := Color(0.56, 0.6, 0.72).lerp(Color(0.48, 0.5, 0.68), low).lerp(Color(0.72, 0.58, 0.6), gold * 0.3)
	var c_sun := day_sun.lerp(NIGHT_SUN, n)
	var c_sky := day_sky.lerp(NIGHT_SKY, n)
	var c_shade := Color(0.42, 0.38, 0.56).lerp(NIGHT_SHADE, n)
	var c_bounce := Color(0.5, 0.41, 0.33).lerp(NIGHT_BOUNCE, n)
	var wx = main.get("weather")
	if wx:
		# the weather owns the final colours: the clock hands it the time-of-day base, the weather tints on top
		wx.base_sun = c_sun
		wx.base_sky = c_sky
		wx.base_shade = c_shade
		wx.base_bounce = c_bounce
	else:
		RenderingServer.global_shader_parameter_set("sun_color", c_sun)
		RenderingServer.global_shader_parameter_set("sky_color", c_sky)
		RenderingServer.global_shader_parameter_set("shade_color", c_shade)
		RenderingServer.global_shader_parameter_set("bounce_color", c_bounce)
	main.night = n
	if main._env:
		main._env.background_color = Color("d2c2a8").lerp(Color(0.05, 0.06, 0.1), n)
	_last_preset = main.sun_preset
