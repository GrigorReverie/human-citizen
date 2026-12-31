extends SceneTree
## The wrist map at each size of the land (12 frames each). out=/tmp/m
var main: Node
var f := 0
var out := "/tmp/m"
var k := 0
const V := [["3", 3300.0], ["6", 6800.0], ["12", 13500.0], ["24", 27000.0], ["24", 9000.0], ["24", 900.0]]

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "15", "save": "0", "time_run": "0", "land": "24"})
	root.add_child(main)

func _process(_d):
	f += 1
	if f == 20:
		main.play.world._mark_seen(Vector2(2500, 300), 1500.0)
		main.play.world._mark_seen(Vector2(-3000, 1400), 1700.0)
		main.play.world._mark_seen(Vector2(2000, 4500), 1200.0)
		main.play.world._mark_seen(Vector2(1500, -2000), 1500.0)
		main.hud.device.toggle()
	if f >= 30 and (f - 30) % 24 == 0:
		if k > 0:
			root.get_texture().get_image().save_png("%s/m%d_%s_%d.png" % [out, k, V[k - 1][0], int(V[k - 1][1])])
		if k >= V.size():
			quit()
			return true
		print(main.land.pick(V[k][0]))
		main.hud.device.span = V[k][1]
		k += 1
	return false
