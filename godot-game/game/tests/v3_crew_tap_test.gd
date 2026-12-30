extends SceneTree
## Tap any crew member near him to pick and move them (like Rook); their options only on a long press (Grigor NOTE 12-25 07:28Z)
var main
var hud
var f := 0
var t0 := 0
var stage := "start"
var fails := 0
var who := ""
var goal := Vector3.ZERO
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "steps": "1", "move": "tap", "at": "-60,40"})
	root.add_child(main)
func _go(s: String) -> void:
	stage = s
	t0 = f
func _mark() -> Array:
	for m in hud._marks_drawn:
		if String(m[0]).begins_with("crew_") and m[3] and String(m[0]) != "crew_Rook":
			return m
	return []
func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	hud = main.hud
	var el := f - t0
	match stage:
		"start":
			main.play.press("crew_all:follow")
			_go("wait")
		"wait":
			if el > 60 and not _mark().is_empty() or el > 400:
				var m := _mark()
				ok(not m.is_empty(), "a crew member other than Rook is close enough to wear a mark")
				if m.is_empty():
					_go("end")
					return false
				who = String(m[0]).substr(5)
				hud._down(0, m[1])
				hud._up(0, m[1])
				ok(hud.squad.live_pick == who and not hud.ring_open, "tap %s: picked, no options ring (pick %s, ring %s)" % [who, hud.squad.live_pick, hud.ring_open])
				for off in [Vector3(8, 0, -5), Vector3(-8, 0, 5), Vector3(8, 0, 5), Vector3(-8, 0, -5), Vector3(0, 0, 9)]:
					goal = main.captain.global_position + off
					var clear := true
					for e in main.play.crew.squad():
						if e.get("node") != null and main.rig.camera.unproject_position(goal).distance_to(main.rig.camera.unproject_position((e["node"] as Node3D).global_position + Vector3(0, 0.9, 0))) < V3Style.pt(40):
							clear = false
					if clear:
						break
				main.ui_tap(main.rig.camera.unproject_position(goal))
				ok(hud.squad.live_pick == "" and main.play.crew.orders.get(who, "") != "follow", "tap the land: %s sent (%s, pick now %s)" % [who, main.play.crew.orders.get(who, ""), hud.squad.live_pick])
				_go("walk")
		"walk":
			if el == 30 * 6:
				var rp: Vector3 = main.play.crew.node_of(who).global_position
				ok(Vector2(rp.x - goal.x, rp.z - goal.z).length() < 3.0, "%s got there (%.1f m)" % [who, Vector2(rp.x - goal.x, rp.z - goal.z).length()])
				main.play.press("crew_all:follow")
				_go("back")
		"back":
			var m2 := _mark()
			if el > 60 and not m2.is_empty():
				hud._down(1, m2[1])
				_go("hold")
			elif el > 400:
				ok(false, "a mark to hold")
				_go("end")
		"hold":
			if el == 20:
				ok(hud.ring_open, "hold a crew member: their options ring opens")
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit()
	return false
