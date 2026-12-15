extends SceneTree
## Stills of each cave check spot: godot -s res://tests/cave_spot_shots.gd -- out=/tmp/s.png spots=cave_climb,cave_ladder walk=40 frames=25
## walk = frames of pushing the stick the way he faces after arriving (into the obstacle), then frames more before the still
var main
var spots: Array = ["cave_inside", "cave_climb", "cave_haul", "cave_gap", "cave_ladder", "cave_pitch", "cave_squeeze", "cave_crawl", "cave_knee"]
var out := "/tmp/spot.png"
var walk := 0
var settle := 25
var i := -1
var f := 0
var stage := 0
var press := ""
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() < 2: continue
		if kv[0] == "out": out = kv[1]
		if kv[0] == "spots": spots = Array(kv[1].split(","))
		if kv[0] == "walk": walk = int(kv[1])
		if kv[0] == "frames": settle = int(kv[1])
		if kv[0] == "press": press = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f < 6:
		return false
	if stage == 0:
		i += 1
		if i >= spots.size():
			return true
		main.go_to_cave_spot(spots[i])
		stage = 1
		f = 6
		return false
	var c = main.captain
	if stage == 1 and f >= 6 + walk:
		stage = 2
	if stage == 1 and walk > 0 and c.mode == "cave":
		var t = main.cave.trav
		var fw: Vector2 = main.cave.dir_to_world(Vector2(cos(t.face), sin(t.face)))
		var yaw: float = c.camera_rig.yaw if c.camera_rig else 0.0
		var loc := Vector3(fw.x, 0, fw.y).rotated(Vector3.UP, -yaw)
		main.cave.trav.auto = false
		_push(Vector2(loc.x, loc.z))
	if stage == 2 and press != "" and f == 6 + walk + 2:
		main.cave.press("cave_" + press)
	if stage == 2 and f >= 6 + walk + settle:
		_release()
		var o: String = out.replace(".png", "_" + spots[i] + ".png")
		root.get_viewport().get_texture().get_image().save_png(o)
		var t = main.cave.trav
		print("saved ", o, " ", t.mode, "/", t.posture, " act=", t.act.get("kind", ""), " lab=", t.act_label, " z=", snappedf(t.z, 0.01), " cm=", c.sprite.cave_move)
		stage = 0
	return false
func _push(v: Vector2):
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
	if v.x > 0.3: Input.action_press("move_right", v.x)
	if v.x < -0.3: Input.action_press("move_left", -v.x)
	if v.y > 0.3: Input.action_press("move_back", v.y)
	if v.y < -0.3: Input.action_press("move_forward", -v.y)
func _release():
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
