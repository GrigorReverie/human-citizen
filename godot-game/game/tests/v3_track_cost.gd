extends SceneTree
## What the rover's tracks cost to draw (12-30): the same view of the sand with a loop of tracks across it, in ms a
## frame (software renderer: only the difference between two versions means anything).
var main
var f := 0
var t0 := 0
func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0", "at": "-64,59", "zoom": "26", "t": "15", "idle": "0"})
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	var rv = main.rover
	if f > 8 and f < 160:
		RenderingServer.render_loop_enabled = false
		var a := f * 0.08
		var p := Vector2(-64, 59) + Vector2(cos(a), sin(a)) * (3.0 + 1.0 * floorf(a / TAU) * 2.4)
		rv.heading = -(a + PI * 0.5)
		rv.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
		rv.speed = 8.0
		rv._effects(1.0 / 30.0, main.ground.kinds_at(p.x, p.y), 0.0)
		rv.speed = 0.0
	if f == 160:
		rv.position = Vector3(-90, 0, 90)
		RenderingServer.render_loop_enabled = true
	if f >= 190 and f < 250:                        # every frame drawn anew: the view slides a little
		main.captain.position.x += 0.02
		if f == 190:
			t0 = Time.get_ticks_usec()
	if f == 250:
		print("tracks: %.1f ms a frame, %d stamps" % [(Time.get_ticks_usec() - t0) / 60000.0, main.trail.stamps])
		root.get_texture().get_image().save_png("/tmp/cost.png")
		quit()
	return false
