extends SceneTree
## Stills of the weapon in the game: holster, draw, ready, on target with the flash, walking, reload, kneel, and a fight.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 786x786 --fixed-fps 30 --path . -s res://tests/weapon_shots.gd -- out=/tmp/gs [outfit=suit] [set=solo|fight|film]
var out := "/tmp/gs"
var which := "solo"
var outfit := ""
var main
var cs: CaptainSprite
var cb
var f := 0
var r: Dictionary = {}
var grab := ""
var n_fire := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("set="):
			which = a.substr(4)
		elif a.begins_with("outfit="):
			outfit = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"save": "0", "new": "1", "time_run": "0", "t": "16", "at": "-24,40", "zoom": "7", "hud": "0"}
	if which == "fight":
		o["at"] = "1177,-140"
		o["zoom"] = "15"
	if outfit != "":
		o["outfit"] = outfit
	main.set_meta("opts", o)
	root.add_child(main)


func _face(deg: float) -> void:
	main.captain.facing = Vector2.from_angle(deg_to_rad(deg))
	main.cs.facing = main.captain.facing


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")


func _process(_d) -> bool:
	f += 1
	if f == 20:
		cs = main.cs
		cb = main.play.combat
	if f < 30:
		return false
	main.play.body.hp = 1.0
	main.play.body.dead = false
	if which == "film" and f % 2 == 0 and f >= 40:
		_snap("film_%03d" % (f / 2))
	return _solo() if which == "solo" else _film() if which == "film" else _fight()


## one walk through every move, for a moving preview: walk, stop, draw, ready, shoot, walk aiming, reload, kneel, put away
func _film() -> bool:
	var cam: Basis = main.rig.camera.global_basis
	var rt := Vector2(cam.x.x, cam.x.z).normalized()
	if f == 30:
		main.captain.facing = rt
		cs.facing = rt
		for o in cb.raiders:
			o["state"] = "yield"
			o["wait"] = 999.0
		r = cb.raiders[0]
	if f >= 116 and f < 330:
		var a: float = {0: 0.0, 1: 0.55}[int(f >= 180)]
		var p := Vector2(main.captain.position.x, main.captain.position.z) + rt.rotated(a) * 9.0
		r["node"].position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
		r["state"] = "alert"
		r["hp"] = 99
		r["fire_cd"] = 9999.0
		r["cover"] = null
		r["cover_t"] = 9.0
		r["last"] = main.captain.global_position
		cb._gave_up_said = true
		cb.fought = true
	match f:
		32:
			main._stick_id = 99
			main._stick = Vector2(0.55, 0.0)
		70:
			main._stick = Vector2.ZERO
		80:
			main.play.press("status:combat")
		180:
			main._stick = Vector2(0.4, 0.12)
		240:
			main._stick = Vector2.ZERO
			cb.mag = 0
			cb._cap_cd = 0.0
		292:
			main.stance_pick = 1
		330:
			r["state"] = "yield"
			main.stance_pick = 0
			main.play.press("status:relaxed")
		372:
			quit()
	return false


func _solo() -> bool:
	match f:
		30:
			_face(75)
		60:
			_snap("1_holster_front")
			_face(-60)
		66:
			_snap("2_holster_back")
			_face(75)
			main._stick_id = 99
			main._stick = Vector2(0.45, 0.25)
		90:
			_snap("3_holster_walk")
			main._stick = Vector2.ZERO
		100:
			_face(100)
			main.play.press("status:combat")
		106:
			_snap("4_draw")
		130:
			_snap("5_ready")
			r = cb.raiders[0]
			for o in cb.raiders:
				o["state"] = "yield"
				o["wait"] = 999.0
			var p: Vector3 = main.captain.global_position + Vector3(7, 0, 1.5)
			r["node"].position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
			r["state"] = "alert"
			r["fire_cd"] = 9999.0
			cb._gave_up_said = true
			cb.fought = true
	if f > 130 and f < 240:
		r["hp"] = 99
		r["fire_cd"] = 9999.0
		r["last"] = main.captain.global_position
		if not cb.shots.is_empty() and float(cb.shots[-1]["t"]) > 0.1 and n_fire < 2:
			n_fire += 1
			_snap("6_fire_%d" % n_fire)
	match f:
		200:
			main._stick_id = 99
			main._stick = Vector2(0.3, 0.3)
		225:
			_snap("7_walk_aim")
			main._stick = Vector2.ZERO
			cb.mag = 0
			cb._cap_cd = 0.0
		252:
			_snap("8_reload")
			r["state"] = "yield"
		300:
			main.stance_pick = 1
		320:
			_snap("9_kneel")
			quit()
	return false


func _fight() -> bool:
	if f == 30:
		main.play.press("status:combat")
		_face(rad_to_deg((V3Combat.CAMP - Vector2(main.captain.position.x, main.captain.position.z)).angle()))
		cb.fought = true
		var at := Vector2(main.captain.position.x, main.captain.position.z)
		var i := 0
		for x in cb.raiders:
			var p := at + Vector2(6.0 + i % 2 * 1.5, -4.5 + i * 2.6)
			x["node"].position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
			x["state"] = "alert"
			x["fire_cd"] = 0.4 + i * 0.15
			i += 1
		i = 0
		for nm in main.play.crew.members():
			var c: Dictionary = main.play.crew.members()[nm]
			main.play.crew.orders[nm] = "hold"
			var q := at + Vector2(-1.6 - i % 2 * 1.4, -4.0 + i * 1.9)
			c["node"].visible = true
			c["node"].global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
			c["state"] = "order"
			main.play.crew._hold_at[nm] = c["node"].global_position
			i += 1
	for x in cb.raiders:
		x["hp"] = 99
		x["last"] = main.captain.global_position
		x["cover_t"] = 9.0
		x["cover"] = null
	cb.crew_hits.clear()
	cb._gave_up_said = true
	if not cb.shots.is_empty() and float(cb.shots[-1]["t"]) > 0.1 and n_fire < 5:
		n_fire += 1
		_snap("fight_%d" % n_fire)
	if f > 260 or n_fire >= 5 and f > 60:
		_snap("fight_end")
		quit()
	return false
