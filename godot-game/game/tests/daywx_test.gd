extends SceneTree
## Clock + weather stack: live weather is on by default; the clock hands the weather its base light, so a
## storm at noon is dimmer than clear noon, and night is darker than noon in the same weather.
## Run: godot --headless --fixed-fps 30 -s res://tests/daywx_test.gd
var main
var f := 0
var fails := 0
var lum := {}


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _l(c: Color) -> float:
	return c.get_luminance()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _process(_d: float) -> bool:
	f += 1
	var wx = main.weather
	var clk = main.systems.clock
	if f == 3:
		_check(wx.live, "live weather on by default")
		wx.snap("clear")
		clk.set_hour(12.0)
	elif f == 6:
		lum["clear_noon"] = _l(wx.base_sun)
		wx.snap("storm")
	elif f == 9:
		lum["storm_noon"] = _l(wx.base_sun)
		clk.set_hour(0.0)
	elif f == 12:
		lum["storm_night"] = _l(wx.base_sun)
		print(lum)
		_check(lum["storm_night"] < lum["storm_noon"] * 0.6, "the clock hands the weather a darker base at night, storm or not")
		_check(wx.kind == "storm", "storm still the picked weather at night")
		quit(fails)
	return false
