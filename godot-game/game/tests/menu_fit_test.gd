extends SceneTree
## Every MENU tab fits a narrow portrait phone: the content is not wider than the panel.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 --fixed-fps 30 --path . -s res://tests/menu_fit_test.gd -- shots=/tmp/mf
var main
var f := 0
var idx := -1
var tabs: Array = []
var fails := 0
var shots := ""


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 40:
		main.ui.show_panel(true)
		tabs = main.ui.H_TABS.duplicate() if "H_TABS" in main.ui else []
		print("tabs ", tabs.size())
	if f > 40 and (f - 40) % 6 == 0:
		if idx >= 0 and idx < tabs.size():
			_check(tabs[idx])
		idx += 1
		if idx >= tabs.size():
			var wx = main.weather
			var n := 0
			for k in Weather.ORDER:
				wx.snap(k)
				n += 1
			wx.snap("snow")
			if not (wx.cur["snow"] > 0.5 and wx.cur["tempd"] < -20.0):
				fails += 1
				print("FAIL snow did not set snow + cold")
			wx.snap("hot")
			if not (wx.cur["tempd"] > 5.0 and wx.cur["snow"] == 0.0):
				fails += 1
				print("FAIL hot sun")
			print("weather kinds ", n)
			print("menu_fit_test: ", fails, " failed")
			quit()
			return false
		main.ui.tab = tabs[idx]
		main.ui._rebuild()
	return false


func _check(t: String) -> void:
	var u = main.ui
	var sw: float = u._scroll.size.x
	var bw: float = u._body.get_combined_minimum_size().x
	var over := 0
	var stack: Array = [u._body]
	var right: float = u._scroll.get_global_rect().end.x + 1.0
	while stack:
		var n: Node = stack.pop_back()
		if n is Control and (n as Control).is_visible_in_tree() and not (n is HSlider and false):
			if (n as Control).get_global_rect().end.x > right:
				over += 1
		stack.append_array(n.get_children())
	var vs := root.get_visible_rect().size
	var pe: float = u._panel.get_global_rect().end.x
	var ok: bool = bw <= sw + 0.5 and over == 0 and pe <= vs.x - 7.0
	if not ok:
		fails += 1
	print("%-8s panel-end %.0f of %.0f scroll %.0f body-min %.0f overflow %d %s" % [t, pe, vs.x, sw, bw, over, "ok" if ok else "FAIL"])
	if shots != "":
		root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [shots, t])
