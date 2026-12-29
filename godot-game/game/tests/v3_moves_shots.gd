extends SceneTree
## Stills of the earlier versions' moves in Version 3 (12-29), captain and NPCs alike.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 786x900 --fixed-fps 30 --path . -s res://tests/v3_moves_shots.gd -- out=/tmp/mv/shots only=talk
var NAMES := ["talk", "hill", "hill_down", "down", "limp", "gestures", "rest", "carry", "rope", "crawl", "town"]
var face := Vector2(1, 0.2)
const OPT := {"talk": {"at": "-70,70", "zoom": "9"}, "gestures": {"at": "-70,70", "zoom": "9"}, "hill": {"zoom": "11"}, "hill_down": {"zoom": "11"}, "down": {"at": "-70,70", "zoom": "9"},
		"limp": {"time_run": "1", "at": "-70,70", "zoom": "9"}, "rest": {"at": "-70,70", "zoom": "9"}, "carry": {"at": "-70,70", "zoom": "9"}, "rope": {"zoom": "13"}, "crawl": {"zoom": "9"}, "town": {"at": "24,8", "zoom": "10"}}
var out := "/tmp/mv/shots"
var i := 0
var f := 0
var main
var mark := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			NAMES = Array(a.substr(5).split(","))
		if a.begins_with("ang="):
			face = Vector2.from_angle(deg_to_rad(float(a.substr(4))))
	DirAccess.make_dir_recursive_absolute(out)
	_next()


func _next() -> void:
	if main != null:
		main.queue_free()
	if i >= NAMES.size():
		quit()
		return
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o: Dictionary = {"save": "0", "new": "1", "time_run": "0", "hud": "0", "t": "15"}
	o.merge(OPT[NAMES[i]], true)
	main.set_meta("opts", o)
	root.add_child(main)
	mark = {}
	f = 0


func go(d: Vector2, k := 0.7) -> void:
	main._stick_id = 99
	if d == Vector2.ZERO:
		main._stick = d
		return
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	main._stick = Vector2(d.dot(r), d.dot(u)).normalized() * k


func at(p: Vector3) -> Vector3:
	return Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)


func crew(n: String, off: Vector2, face: Vector2) -> CaptainSprite:
	var c: Dictionary = main.play.crew.members()[n]
	main.play.crew.orders[n] = "hold"
	var p: Vector3 = at(main.captain.position + Vector3(off.x, 0, off.y))
	main.play.crew._hold_at[n] = p
	c["node"].global_position = p
	c["node"].visible = true
	c["cs"].facing = face.normalized()
	return c["cs"]


func bank(lo: float, hi: float, run: int) -> Array:
	var mv = main.play.moves
	for z in range(-360, -230, 3):
		for x in range(-420, 420, 6):
			var p := Vector3(x, 0, z)
			var g: Vector2 = mv._grad(p)
			var u := g.normalized()
			var good := true
			for k in range(-run, run + 1):
				var q: Vector3 = p + Vector3(u.x, 0, u.y) * k
				var b := rad_to_deg(atan(mv._grad(q).length()))
				good = good and b > lo and b < hi and not main._solid(q) and main.ground.kinds_at(q.x, q.z).g <= 0.0
			if good:
				return [p, u]
	return []


func _process(_d) -> bool:
	f += 1
	var end := 90
	var n: String = NAMES[i]
	var play = main.play
	if f > 6:
		var mv = play.moves
		match n:
			"talk":
				if f == 8:
					mark["k"] = crew("Kaia", Vector2(1.6, -0.6), Vector2(-1, 0.4))
					mark["o"] = crew("Odile", Vector2(-1.4, 1.2), Vector2(1, -1))
					mark["r"] = crew("Rook", Vector2(0.6, 2.2), Vector2(0, -1))
					main.cs.facing = Vector2(1, -0.2)
				if f == 60:
					for k in ["k", "o"]:
						mv.of(mark[k])["talk"] = 5.0
					mv.of(main.cs)["talk"] = 5.0
				end = 84
			"gestures":
				if f == 8:
					mark["k"] = crew("Kaia", Vector2(2.0, -1.4), Vector2(1, 0.4))
					mark["o"] = crew("Odile", Vector2(-2.0, 1.6), Vector2(1, 1))
					mark["r"] = crew("Rook", Vector2(1.4, 1.8), Vector2(1, 0))
				if f == 60:
					mv.once(mark["k"], "point")
					mv.once(mark["o"], "pickup")
					mv.once(mark["r"], "drink")
					main.cs.facing = Vector2(1, 0.3)
					mv.once(main.cs, "wave")
				end = 74
			"hill", "hill_down":
				if f == 8:
					mark["b"] = bank(20.5, 32.0, 4)
					if mark["b"].is_empty():
						print("NO BANK"); i += 1; _next(); return false
					var s: float = -4.0 if n == "hill" else 5.0
					var u: Vector2 = mark["b"][1]
					main.captain.position = at(mark["b"][0] + Vector3(u.x, 0, u.y) * s)
					main.cs.facing = u * (1.0 if n == "hill" else -1.0)
					main.captain.facing = main.cs.facing
				if f == 40:
					var u2: Vector2 = mark["b"][1]
					var sd := u2.orthogonal()
					var w := 1.0 if n == "hill" else -1.0
					for e in [["Rook", 1.7, -0.6], ["Kaia", -1.6, -1.0], ["Odile", 3.2, 0.4]]:
						crew(e[0], sd * e[1] + u2 * w * e[2], u2 * w)
						play.crew._hold_at[e[0]] = at(main.captain.position + Vector3((sd * e[1] + u2 * w * 7.0).x, 0, (sd * e[1] + u2 * w * 7.0).y))
						mv.of(play.crew.members()[e[0]]["cs"])["slip"] = 30.0
				if f > 40:
					mv.of(main.cs)["slip"] = 30.0
					go(mark["b"][1] * (1.0 if n == "hill" else -1.0))
				if n == "hill_down" and f == 62:
					mv.tumble(main.cs)
				end = 84
			"down":
				if f == 8:
					crew("Rook", Vector2(1.6, 0.4), Vector2(-1, 0.6))
					crew("Kaia", Vector2(-1.8, 1.2), Vector2(1, -0.4))
				if f == 20:
					play.combat._crew_goes_down("Rook")
					play.roles.task.erase("Sefu")
				if f == 60:
					main.cs.facing = Vector2(1, 0.3)
				end = 110
			"limp":
				if f == 8:
					for e in [["Rook", Vector2(1.6, 0.6), &"leg"], ["Kaia", Vector2(-0.4, 2.0), &"arm"]]:
						var c := crew(e[0], e[1], Vector2(1, 0))
						mv.of(c)
						play.combat.crew_hits[e[0]] = 1
						mark[e[0]] = e
				if f == 30:
					for k in ["Rook", "Kaia"]:
						mv.of(play.crew.members()[k]["cs"])["wound"] = mark[k][2]
						play.crew._hold_at[k] = at(main.captain.position + Vector3(9, 0, mark[k][1].y))
					main.play.body.injury = &"leg"
				if f > 30:
					go(Vector2(1, 0), 0.5)
				end = 70
			"rest":
				if f == 8:
					crew("Rook", Vector2(1.7, 0.4), Vector2(-1, 0.6))
					crew("Kaia", Vector2(-1.8, 1.2), Vector2(1, -0.4))
					crew("Odile", Vector2(0.4, -2.0), Vector2(0.1, 1))
				if f == 20:
					play.body.rest = 0.5
					play.body.start_rest()
				if f > 20:
					mv._cap_still = 99.0
					for k in ["Rook", "Odile"]:
						mv.of(play.crew.members()[k]["cs"])["still"] = 99.0
				end = 80
			"carry":
				if f == 8:
					play.cargo.start(2)
					play.cargo.crates[0]["s"] = "hand"
					play.cargo._dirty = true
					var c2 := crew("Odile", Vector2(1.8, 1.0), Vector2(1, 0.2))
					c2.set_meta("carrying", "x")
					play.crew._hold_at["Odile"] = at(main.captain.position + Vector3(9, 0, 1.0))
				if f > 30:
					go(face, 0.5)
				end = 60
			"rope":
				if f == 8:
					var cf: Vector2 = PixelPlay.cliff_foot()
					main.captain.position = at(Vector3(cf.x, 0, cf.y))
					play.kit.pack.add("rope", 1)
				if f > 8 and f < 400 and not mark.has("rig"):
					go(Vector2(0, 1))
					if play.ground.can_rig():
						print("RIG ", play.ground.rig())
						mark["rig"] = f
				if mark.has("rig"):
					go(Vector2(0, 1))
				end = int(mark.get("rig", 500)) + 150
			"town":
				if f == 60:
					var near := []
					for q in root.find_children("*", "Node3D", true, false):
						if q is CaptainSprite and q.has_meta("folk") and q.draws("talk"):
							near.append(q)
					near.sort_custom(func(a, b): return a.global_position.distance_to(main.captain.position) < b.global_position.distance_to(main.captain.position))
					print("FOLK ", near.size(), " ", near.slice(0, 6).map(func(q): return [q.get_meta("folk"), q.global_position.round(), q.shown]))
					if not near.is_empty():
						main.captain.position = at(near[0].global_position + Vector3(1.0, 0, 1.3))
						main.cs.facing = Vector2(-1, -0.7)
						mark["n"] = near.slice(0, 6)
				if f > 60 and mark.has("n"):
					for q in mark["n"]:
						mv.of(q)["talk"] = 3.0
				if f == 78 and mark.has("n"):
					mv.once(mark["n"][0], "wave")
				end = 104
			"crawl":
				if f == 8:
					var c3: Array = play.cave.crawl()
					print("CRAWL ", c3)
				end = 20
	RenderingServer.render_loop_enabled = f < 6 or f > end - 6
	if f >= end:
		var img := root.get_texture().get_image()
		img.save_png(out + "/" + n + ".png")
		print("SHOT ", n, " health=", main.cs.health, " inj=", main.play.body.injury, " spd=", main.captain.velocity.length() if "velocity" in main.captain else -1.0, " pack=", main.cs.has_move("limp"), " me=", main.cs._once, "/", main.cs.move, " slope ", main.cs.slope)
		i += 1
		_next()
	return false
