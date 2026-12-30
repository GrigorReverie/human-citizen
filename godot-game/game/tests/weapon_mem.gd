extends SceneTree
## Phone memory of weapons: video memory in Halden with the whole away team out, before, during and after a fight.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/weapon_mem.gd [-- outfit=armour guns=0]
var main
var f := 0
var cb
var base := 0.0
var top := 0.0
var guns := true
var o := {"save": "0", "new": "1", "time_run": "0", "t": "16.5", "at": "60,-20", "hud": "0"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("outfit="):
			o["outfit"] = a.substr(7)
		guns = guns and a != "guns=0"
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)


func _mb() -> float:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0


func _process(_d) -> bool:
	f += 1
	if f == 20:
		cb = main.play.combat
		main.play.press("crew_all:come")
	if f < 20:
		return false
	main.play.body.hp = 1.0
	main.play.body.dead = false
	var t: float = f / 30.0
	main._stick_id = 99
	main._stick = Vector2.from_angle(t * 0.7) * (0.6 if int(t) % 6 < 3 else 0.0)
	if f == 300:
		base = _mb()
		print("MEM before the fight %.1f MB" % base)
		if guns:
			main.play.press("status:combat")
	if f > 300 and f < 700:
		cb._gave_up_said = true
		cb.fought = true
		cb.crew_hits.clear()
		cb.mag = 0 if f == 450 else cb.mag
		var i := 0
		for r in cb.raiders:
			r["hp"] = 99
			if guns:
				r["state"] = "alert"
				r["last"] = main.captain.global_position
				var p := Vector2(main.captain.position.x, main.captain.position.z) + Vector2.from_angle(i * 1.6 + 0.4) * 8.0
				(r["node"] as Node3D).position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
			i += 1
		top = maxf(top, _mb())
	if f == 700:
		print("MEM in the fight, peak %.1f MB (+%.1f)" % [top, top - base])
		for r in cb.raiders:
			r["state"] = "gone"
		main.play.press("status:relaxed")
	if f == 1500:
		print("MEM long after %.1f MB (+%.1f)" % [_mb(), _mb() - base])
		quit()
	return false
