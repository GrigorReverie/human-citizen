extends SceneTree
## Still of the MENU panel on a narrow portrait phone (checks it fits the width):
## xvfb-run godot --rendering-driver opengl3 --resolution 786x1704 -s res://tests/menu_shot.gd -- out=/tmp/m.png tab=PLAY
var main
var f := 0
var out := "/tmp/menu.png"
var tab := "PLAY"


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			if kv[0] == "out":
				out = kv[1]
			elif kv[0] == "tab":
				tab = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 60:
		main.ui.show_panel(true)
		main.ui.tab = tab
		main.ui._rebuild()
	if f == 80:
		var p: Control = main.ui._panel
		var vs := root.get_visible_rect().size
		print("panel ", p.get_global_rect(), " screen ", vs, " fits ", p.get_global_rect().end.x <= vs.x + 0.5)
		root.get_viewport().get_texture().get_image().save_png(out)
		quit()
	return false
