extends SceneTree
## Stills through a cave move (run with --fixed-fps 30 so a slow renderer still steps 1/30 s a frame):
## godot --fixed-fps 30 -s res://tests/cave_move_seq.gd -- spot=cave_gap out=/tmp/s n=8 every=5 [back=1]
## Pushes the stick the way he faces after GO THERE (back=1: the other way) and saves every `every` frames once a move runs.
var main
var spot := "cave_gap"
var out := "/tmp/seq"
var n := 8
var every := 5
var back := false
var f := 0
var shots := 0
var started := -1
var push := Vector2.ZERO
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() < 2: continue
		match kv[0]:
			"spot": spot = kv[1]
			"out": out = kv[1]
			"n": n = int(kv[1])
			"every": every = int(kv[1])
			"back": back = kv[1] == "1"
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 6:
		main.go_to_cave_spot(spot)
		var t = main.cave.trav
		var fw: Vector2 = main.cave.dir_to_world(Vector2(cos(t.face), sin(t.face))) * (-1.0 if back else 1.0)
		var c = main.captain
		var yaw: float = c.camera_rig.yaw if c.camera_rig else 0.0
		var loc := Vector3(fw.x, 0, fw.y).rotated(Vector3.UP, -yaw)
		push = Vector2(loc.x, loc.z)
	if f < 8:
		return false
	var t = main.cave.trav
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
	if push.x > 0.3: Input.action_press("move_right", push.x)
	if push.x < -0.3: Input.action_press("move_left", -push.x)
	if push.y > 0.3: Input.action_press("move_back", push.y)
	if push.y < -0.3: Input.action_press("move_forward", -push.y)
	if started < 0 and (t.mode == "act" or t.mode == "ladder"):
		started = f
	if started >= 0 and (f - started) % every == 0 and shots < n:
		var o := "%s_%02d.png" % [out, shots]
		root.get_viewport().get_texture().get_image().save_png(o)
		print("shot ", o, " ", t.mode, " ", t.act.get("mv", t.act.get("kind", "")), " u=", snappedf(t.act.get("t", 0.0), 0.01), " z=", snappedf(t.z, 0.01), " ladt=", snappedf(t.lad.get("t", -1.0), 0.01))
		shots += 1
	return shots >= n or f > 4000
