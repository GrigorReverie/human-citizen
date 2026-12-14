extends SceneTree
## still of MENU > TESTS: godot -s res://tests/tests_panel_shot.gd -- out=/tmp/t.png
var main
var f := 0
var out := "/tmp/tests_panel.png"
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 10:
		main.ui.tab = "TESTS"
		main.ui.show_panel(true)
		main.ui._build_tabs()
		main.ui._rebuild()
	if f == 60:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
