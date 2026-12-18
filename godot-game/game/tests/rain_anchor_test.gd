extends SceneTree
## Rain/snow stay pinned to the ground while the captain walks: a fixed ground point's screen spot minus the
## rain shift must not move. xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/rain_anchor_test.gd
var main
var f := 0
var p0 := Vector3.ZERO
var start := Vector2.ZERO
var worst := 0.0
func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _pin() -> Vector2:
	var cam: Camera3D = main.rig.camera
	var vh: float = cam.get_viewport().get_visible_rect().size.y
	return cam.unproject_position(p0) / vh - main.weather._air_off
func _process(d):
	f += 1
	if f == 10:
		main.weather.set_live(false)
		main.weather.snap("downpour")
	if f == 30:
		p0 = main.captain.global_position + Vector3(4, 0, 3)
		start = _pin()
	if f > 30 and f < 150:
		var c = main.captain
		var p: Vector3 = c.global_position + Vector3(1, 0, 0.4).normalized() * 6.0 * d
		p.y = main.place.height_at(p.x, p.z)
		c.global_position = p
	if f > 34 and f < 150:
		var dd: Vector2 = _pin() - start
		dd = Vector2(fposmod(dd.x + 256.0, 512.0) - 256.0, fposmod(dd.y + 256.0, 512.0) - 256.0)
		worst = maxf(worst, dd.length())
	if f == 150:
		var o: Vector2 = main.weather._air_off
		var moved: float = Vector2(fposmod(o.x + 256.0, 512.0) - 256.0, fposmod(o.y + 256.0, 512.0) - 256.0).length()
		print("rain shift ", main.weather._air_off, " worst pin drift (screen heights) ", worst)
		print("PASS" if moved > 0.05 and worst < 0.01 else "FAIL", "  rain stays with the ground")
		root.get_viewport().get_texture().get_image().save_png("/tmp/rt/rain.png")
		return true
	return false
