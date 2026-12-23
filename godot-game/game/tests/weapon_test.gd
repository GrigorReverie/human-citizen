extends SceneTree
## Weapons in people's hands (Grigor 2026-12-23): the holster on every normal move, drawing, holding ready and on target,
## walking and kneeling with it, the kick, the reload, putting it away; shots leave from the end of the barrel; the
## crew and the Scour carry theirs too; the pictures are let go once it is away.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/weapon_test.gd
var main
var cs: CaptainSprite
var cb
var f := 0
var fails := 0
var seen := {}
var r: Dictionary = {}


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	_sheets()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "t": "11", "at": "-24,40"})
	root.add_child(main)


## every look: the barrel's end in the numbers is where the picture shows it, all frames, all eight sides
func _sheets() -> void:
	var looks := ["captain"] + CaptainSprite.OUTFITS + CaptainSprite.CREW_LOOKS
	var have := 0
	for o in looks:
		var d := "res://people/captain/" + WeaponBook.dir("kestrel", o)
		if not FileAccess.file_exists(d + "sprites.json"):
			print("  no weapon pictures yet: ", o)
			continue
		have += 1
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(d + "sprites.json"))
		var off := 0
		var n_all := 0
		for mv in ["g_fire", "g_kneel", "g_walk"]:
			var sh: Dictionary = all[mv]
			var img: Image = (load(d + mv + "_8_c.png") as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			var k := float(img.get_width()) / (float(sh["cw"]) * float(sh["n"]))
			var pxm := float(sh["pxm"])
			for i in int(sh["n"]):
				var m: Array = sh["muzzle"][i]
				for row in 8:
					var a := row * PI / 4.0
					# he looks along (sin a, cos a) on the picture's floor: x right, y towards the viewer
					var fwd := Vector2(-sin(a), cos(a))
					var side := Vector2(-fwd.y, fwd.x)
					var g := side * float(m[0]) + fwd * float(m[1])
					var x := float(sh["ax"]) + g.x * pxm
					var y := float(sh["ay"]) - (float(m[2]) * cos(deg_to_rad(35.0)) - g.y * sin(deg_to_rad(35.0))) * pxm
					var hit := false
					for dx in range(-2, 3):
						for dy in range(-2, 3):
							var q := Vector2i(int((i * float(sh["cw"]) + x) * k) + dx, int((row * float(sh["ch"]) + y) * k) + dy)
							if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
								hit = hit or img.get_pixelv(q).a > 0.5
					n_all += 1
					off += 0 if hit else 1
		ok(off <= n_all / 50, "%s: the barrel ends where the picture shows it (%d of %d off)" % [o, off, n_all])
		for mv in ["idle", "walk", "run", "crouch", "kneel"]:
			if not all.has("h_" + mv):
				ok(false, "%s: holster on %s" % [o, mv])
	ok(have > 0, "weapon pictures for %d of %d looks" % [have, looks.size()])


func _process(_d) -> bool:
	f += 1
	if f < 20:
		return false
	if f == 20:
		cs = main.cs
		cb = main.play.combat
		main.play.press("status:relaxed")
	if f > 60 and f < 700:
		seen[cs._name_of(cs._once if cs._once != "" else cs.move).get_file()] = true
	match f:
		40:
			ok(cs.weapon == "kestrel" and cs._hol.visible, "walking about: it sits in the holster (%s)" % cs.move)
			ok(not cs.gun_out(), "and stays there")
			main._stick_id = 99
			main._stick = Vector2(0.5, 0.1)
		55:
			ok(cs.move == "walk" and cs._hol.visible, "the holster walks with him (%s)" % cs.move)
			main._stick = Vector2.ZERO
		70:
			main.play.press("status:combat")
		74:
			ok(cs._once == "g_draw", "status combat: he draws (%s)" % cs._once)
		100:
			ok(cs.move == "g_ready" and cs._once == "" and not cs._hol.visible, "then holds it low and ready (%s)" % cs.move)
			r = cb.raiders[0]
			for o in cb.raiders:
				if o != r:
					o["state"] = "yield"
					o["wait"] = 999.0
			var p: Vector3 = main.captain.global_position + Vector3(6, 0, 2)
			r["node"].position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
			r["state"] = "alert"
			r["last"] = main.captain.global_position
			r["hp"] = 99
			cb._gave_up_said = true
			cb.fought = true
	if f > 100 and f < 700:
		main.play.body.hp = 1.0
		main.play.body.dead = false
		if not r.is_empty():
			r["hp"] = 99
			if r["state"] == "alert":
				r["last"] = main.captain.global_position
				seen["r_" + cs_of(r).move] = true
			for s in cb.shots:
				if s.has("tested"):
					continue
				s["tested"] = true
				var who: CaptainSprite = cs_of(r) if s["hostile"] else cs
				var flat := Vector2(s["a"].x - who.global_position.x, s["a"].z - who.global_position.z)
				seen["shot_" + ("r" if s["hostile"] else "c")] = flat.length() > 0.45 and s["a"].y - who.global_position.y > 0.7
	match f:
		230:
			ok(seen.has("g_fire") or seen.has("g_kneel"), "a raider in the open: up on target")
			ok(seen.get("shot_c", false), "his shot leaves from the end of the barrel")
			main._stick_id = 99
			main._stick = Vector2(0.35, -0.2)
		300:
			ok(seen.has("g_walk") or seen.has("g_rwalk"), "walks with it out (%s)" % str(seen.keys()))
			main._stick = Vector2.ZERO
			cb.mag = 0
		360:
			ok(seen.has("g_reload") or seen.has("g_kreload"), "an empty magazine: he swaps it")
		420:
			ok(cb.mag > 6, "and it is full again (%d)" % cb.mag)
			ok(seen.get("shot_r", false), "the raider's shot leaves his barrel too")
			ok(seen.has("r_g_fire") or seen.has("r_g_kneel"), "the raider aims his own")
			cb._yield(r)
		430:
			ok(cs_of(r).weapon == "", "giving up: he drops it")
			main.play.press("status:relaxed")
		433:
			ok(cs._once == "g_draw" and cs._rev, "danger over: puts it away (%s)" % cs._once)
		460:
			ok(cs.move == "idle" and cs._hol.visible, "back in the holster (%s)" % cs.move)
			for k in cs._used:
				cs._used[k] = -100.0
			cs._sweep = -10.0
		470:
			var left := cs._tex.keys().filter(func(k): return String(k).get_file().begins_with("g_"))
			ok(left.is_empty(), "the pictures are let go once it is away (%s)" % str(left))
			print("DONE fails=", fails)
			quit(1 if fails > 0 else 0)
	return false


func cs_of(rr: Dictionary) -> CaptainSprite:
	return rr["cs"]
