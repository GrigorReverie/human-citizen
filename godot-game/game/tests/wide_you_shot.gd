extends SceneTree
## The Map size row under YOU, open. out=/tmp/you.png
var main: Node
var f := 0
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "15", "save": "0", "time_run": "0"})
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 15:
		main.hud.device.toggle()
		main.hud.device.tab = "you"
		main.ui_device_press("t_land")
	if f == 20:                                 # scrolled down to the row
		main.hud.device._scroll["you"] = 900.0
		main.hud.device.queue_redraw()
	if f == 45:
		root.get_texture().get_image().save_png("/tmp/you.png")
		quit()
	return false
