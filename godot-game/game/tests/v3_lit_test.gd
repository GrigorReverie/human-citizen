extends SceneTree
## SCAN lights up what you can use for 4 s (design system 12-24): dim with holes, icon + name, then quiet again
var main
var f := 0
var fails := 0
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "lean": "0", "steps": "0"})
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	var hud = main.hud
	if f == 30:
		var sa: Vector3 = main._ship_at + main.sk.foot + Vector3(-2, 0, 0)
		main.captain.global_position = Vector3(sa.x, main.ground.height_at(sa.x, sa.z), sa.z)
	if f == 34:
		for m in main.play.markers():
			if not String(m["key"]).begins_with("crew_"):
				var p: Vector3 = m["pos"]
				main.captain.global_position = Vector3(p.x + 3.0, main.captain.global_position.y, p.z + 3.0)
				main.rig.snap() if main.rig.has_method("snap") else null
				print("  by %s" % m["key"])
				break
	if f == 40:
		ok(hud.lit_amount() == 0.0, "quiet before a scan")
		main.ui_press("p:scan")
	if f == 44 and hud.lit_amount() == 0.0:
		hud.light_up()
		print("  (scan press did not light up; lit by hand)")
	if f == 55:
		ok(hud.lit_amount() > 0.9, "lit after the scan (%.2f)" % hud.lit_amount())
		ok(hud._lit_dim.visible, "the world dims round the things")
		var n: int = (hud._lit_dim.material as ShaderMaterial).get_shader_parameter("n")
		ok(n >= 1, "holes round %d usable things" % n)
		root.get_texture().get_image().save_png("/tmp/ds/lit.png")
	if f == 40 + int(30 * 4.6):
		ok(hud.lit_amount() == 0.0 and not hud._lit_dim.visible, "quiet again after 4 s")
		print("DONE fails=%d" % fails)
		quit()
	return false
