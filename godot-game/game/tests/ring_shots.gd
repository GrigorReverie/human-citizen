extends SceneTree
## Stills of the tap-and-hold menu styles on the crowded case (a squad member in Combat):
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 -s res://tests/ring_shots.gd -- style=ring|small|list out=/tmp/r.png
var main
var f := 0
var out := "/tmp/ring.png"
var style := "ring"
var what := "person"


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			if kv[0] == "out":
				out = kv[1]
			elif kv[0] == "style":
				style = kv[1]
			elif kv[0] == "what":
				what = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 30:
		for id in ["rook", "kaia"]:
			main.people.join_squad(main.people.by_id[id])
		main.set_status("combat")
		var c: Vector3 = main.captain.global_position
		main.people.by_id["rook"].place("world", Vector2(c.x + 2, c.z + 4))
		main.people.by_id["kaia"].place("world", Vector2(c.x - 2, c.z + 4))
	if f == 45:
		var p: Person = main.people.by_id["rook"]
		var items: Array = main.hud.person_items(p) if what == "person" else main.hud.ring_items(Vector2(196, 300))
		print("items: ", items.size())
		main.hud.open_ring_with(items, main.hud.screen_of(p.world_pos() + Vector3(0, 0.9, 0)) if what == "person" else Vector2(196, 300))
	if f == 52 and style == "branch":
		main.hud._ring_pick(2)         # tap the first group circle: its branch fans out
	if f == 60:
		root.get_viewport().get_texture().get_image().save_png(out)
		quit()
	return false
