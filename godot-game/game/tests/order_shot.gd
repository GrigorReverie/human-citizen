extends SceneTree
## Still of the staged order panel: xvfb-run godot --rendering-driver opengl3 --resolution 393x852 -s res://tests/order_shot.gd -- out=/tmp/o.png
var main
var f := 0
var out := "/tmp/order.png"


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out":
			out = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 30:
		for id in ["rook", "kaia", "mira"]:
			main.people.join_squad(main.people.by_id[id])
		var c: Vector3 = main.captain.global_position
		main.people.by_id["rook"].place("world", Vector2(c.x + 2, c.z + 3))
		main.people.by_id["kaia"].place("world", Vector2(c.x - 2, c.z + 3))
		main.people.by_id["mira"].place("world", Vector2(c.x, c.z + 4))
		main.hud._team_tap("ALL", main.hud._squad)
	if f == 40:
		var c2: Vector3 = main.captain.global_position
		OrderPanel.form = "wedge"
		main.hud.order_panel.open("world", Vector2(c2.x + 8, c2.z - 3), Vector2(1, 0), 2.0)
		main.hud.order_panel.P["act"] = "guard"
		main.hud.order_panel._build()
	if f == 60:
		root.get_viewport().get_texture().get_image().save_png(out)
		main.hud.order_panel.cancel()
		main.hud._team_hold("ALL", main.hud._squad)
	if f == 80:
		root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "-list.png"))
		quit()
	return false
