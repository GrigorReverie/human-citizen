extends SceneTree
## planet game: the MENU > PLAY tab has the world map button and no loose MAP button; still of the top-left mobiGlas icon
var main
var f := 0
func _initialize():
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	if f == 90:
		var loose := 0
		for c in main.chart_layer.get_children():
			if c is Button:
				loose += 1
		main.ui.show_panel(true)
		main.ui.tab = "PLAY"
		main.ui._rebuild()
		var has := false
		var st: Array = [main.ui._body]
		while st:
			var n: Node = st.pop_back()
			if n is Button and (n as Button).text == "OPEN THE WORLD MAP":
				has = true
			st.append_array(n.get_children())
		print("PLANET MENU: loose map buttons ", loose, " menu button ", has, " grip visible ", main.hud._grip.visible, " icon visible ", main.hud._char.visible)
	if f == 100:
		root.get_viewport().get_texture().get_image().save_png("/tmp/planet_menu.png")
		quit()
	return false
