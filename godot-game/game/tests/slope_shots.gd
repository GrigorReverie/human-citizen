extends SceneTree
## Stills of the captain on steep ground in Tarrow Vale (round 9):
## xvfb-run -a godot --rendering-driver opengl3 --path . -s res://tests/slope_shots.gd -- out=/tmp/slope zoom=14
## Writes out_1_climb.png, out_2_slip.png, out_3_fall.png, out_4_slide.png, out_5_getup.png, out_6_back.png
var main
var out := "/tmp/slope"
var shots := {}
var step := 0
var t := 0
var f0 := 0
var s0 := 0


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
	main = load("res://forest.tscn").instantiate()
	root.add_child(main)


## a 27-31 deg slope above the trees (open, not snow, not water), facing up it
func open_steep() -> void:
	var pl: ForestValley = main.place
	for x in range(ForestValley.X0 + 20, ForestValley.X0 + ForestValley.SIZE - 20, 4):
		for z in range(ForestValley.Z0 + 20, ForestValley.Z0 + ForestValley.SIZE - 20, 4):
			var a := pl.slope_at(x, z)
			var h := pl.height_at(x, z)
			if a < 27.0 or a > 31.0 or h < pl.treeline_at(x, z) + 4.0 or pl.mask_at(x, z).b > 0.2:
				continue
			var ok := true
			for k: float in [1.5, 3.0, 4.5]:
				var n := pl.normal_at(x, z)
				var q := Vector2(x, z) - Vector2(n.x, n.z).normalized() * k
				var aq := pl.slope_at(q.x, q.y)
				ok = ok and aq > 25.0 and aq < 32.0 and pl.mask_at(q.x, q.y).b < 0.2
			if ok:
				var n := pl.normal_at(x, z)
				main.captain.place_world(Vector3(x, h + 0.05, z))
				main.captain.facing = -Vector2(n.x, n.z).normalized()
				main.rig.snap()
				return
	main.go_to("steep")


func walk(dir: Vector2, k := 0.6) -> void:
	var v := Vector3(dir.x, 0, dir.y).rotated(Vector3.UP, -main.rig.yaw)
	main.touch.stick = Vector2(v.x, v.z).normalized() * k if dir.length() > 0.0 else Vector2.ZERO


func snap(name: String) -> void:
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, name])
	print("saved ", name, " move ", main.captain.sprite._once, "/", main.captain.sprite.move, " at ", main.captain.global_position)


func _process(_d):
	t += 1
	var cap = main.captain
	var sg: SlopeGrip = cap.state.slope
	var sp: CaptainSprite = cap.sprite
	match step:
		0:
			if t == 5:
				open_steep()
				walk(cap.facing)
			if t > 5 and sp.move == "slope_up" and t > 60:
				snap("1_climb")
				step = 1
				t = 0
		1:
			# half-wet litter on the steep spot: keep climbing until his feet go once and he catches himself
			main.fx.wet = 0.5
			if t == 1:
				open_steep()
				s0 = sg.slips
			walk(cap.facing if not sg.holding() else Vector2.ZERO)
			if sp._once == "slope_slip" and sp._t > 7.0:
				snap("2_slip")
				step = 2
				t = 0
			elif t > 1800:
				print("no slip")
				step = 2
				t = 0
		2:
			main.fx.wet = 1.0
			if t == 1:
				main.go_to("cliff")
				f0 = sg.falls
				walk(cap.facing)
			if sg.falls > f0:
				walk(Vector2.ZERO)
			if sp._once == "fall_fwd" and sp._t > 9.0 and not shots.has("3"):
				snap("3_fall")
				shots["3"] = true
			if sp.move == "slide_fwd" and sp._once == "" and sg.sliding and not shots.has("4"):
				snap("4_slide")
				shots["4"] = true
			if sp._once == "getup_fwd" and sp._t > 6.0 and not shots.has("5"):
				snap("5_getup")
				shots["5"] = true
			if shots.has("5") or t > 900:
				step = 3
				t = 0
		3:
			main.fx.wet = 1.0
			if t == 1:
				main.go_to("cliff")
				var c: Vector3 = cap.global_position
				cap.global_position = c - Vector3(cap.facing.x, 0, cap.facing.y) * -1.0
				cap.facing = -cap.facing
				f0 = sg.falls
				walk(cap.facing)
			if sg.falls > f0:
				walk(Vector2.ZERO)
			if sp.move == "slide_back" and sp._once == "" and sg.sliding:
				snap("6_back")
				quit()
			if t > 900:
				print("no back slide")
				quit()
	return false
