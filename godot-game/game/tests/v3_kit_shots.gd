extends SceneTree
## stills of KIT look A: ME, then each store's inside (crate, locker, hold, rover box). Writes /tmp/kitshot_<n>.png
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_kit_shots.gd
var main
var hud
var f := 0

func snap(n: String) -> void:
	root.get_texture().get_image().save_png("/tmp/kitshot_%s.png" % n)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11"})
	root.add_child(main)

func _process(_d):
	f += 1
	if hud == null and main.get("hud"):
		hud = main.hud
	if hud == null or main.get("play") == null:
		return false
	var kit = main.play.kit
	match f:
		30:
			var rp: Vector3 = kit.ramp()
			main.captain.position = Vector3(rp.x, main.captain.position.y, rp.z)
			kit.store("brask_locker").items["filter"] = 2
			kit.store("brask_locker").items["sealant"] = 1
			kit.store("pack").items["lamp"] = 1
			kit.equip_item("sidearm")
			kit.equip_item("lamp")
			hud.device.open("kit")
			hud.device.kit_focus = "me"
		40:
			snap("1_me")
			hud.device.kit_focus = "brask_supplies"
		44:
			snap("2_crate")
			hud.device.kit_focus = "brask_locker"
		48:
			snap("3_locker")
			hud.device.kit_focus = "brask_hold"
		52:
			snap("4_hold")
			var r = main.rover
			main.captain.position = r.global_position + Vector3(3.5, 0, 0)
			kit.rover_box.items["o2can"] = 1
			kit.rover_box.items["scrap"] = 2
			hud.device.kit_focus = "rover"
		58:
			snap("5_rover")
			quit(0)
	return false
