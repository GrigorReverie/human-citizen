extends SceneTree
## the game's own "no" is said by the nearest crew member, or thought by the captain when alone (design system 12-24)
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
	if f == 60:
		var who: String = main.hud.voice("Nothing else here, Captain.", "Nothing else to do here.")
		ok(who != "", "a crew member nearby says it (%s)" % who)
		var p: Vector3 = main.captain.global_position
		main.captain.global_position = p + Vector3(120, 0, 0)
	if f == 64:
		var who2: String = main.hud.voice("Nothing else here, Captain.", "Nothing else to do here.")
		ok(who2 == "", "alone: the captain thinks it")
		print("DONE fails=%d" % fails)
		quit()
	return false
