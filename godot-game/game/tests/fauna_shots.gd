extends SceneTree
## Stills of the animals of a land. xvfb-run -a godot --rendering-driver opengl3 --resolution 590x1278 --fixed-fps 30 --path . \
##   -s res://tests/fauna_shots.gd -- go=grass kind=drumback zoom=30 t=10 s=4 out=/tmp/s.png
## kind = walk to the nearest group of it, or set one down (n= how many, at= metres from him); state= what they are at;
## all=1: nothing is set down, as he would find it
var main
var f := 0
var o := {"save": "0", "time_run": "0", "t": "10", "fly": "0", "wx": "0", "welcome": "0", "s": "4", "zoom": "30", "at": "9,-8", "tame": "1"}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	var go := 30
	var n := go + int(float(o["s"]) * 30.0)
	RenderingServer.render_loop_enabled = f < 4 or f > n - int(o.get("draw", "12"))
	if f > n + 20 or main.get("fauna") == null:
		quit(1)
		return true
	if f == go:
		var c := Vector2(main.captain.global_position.x, main.captain.global_position.z)
		var mv := Vector2(float(o.get("walk", "-45,-25").get_slice(",", 0)), float(o.get("walk", "-45,-25").get_slice(",", 1)))
		c += mv                       # (clear of the ship)
		main.captain.global_position = Vector3(c.x, main.ground.height_at(c.x, c.y), c.y)
		if o.get("all", "0") == "0":
			main.fauna.groups.clear()
			main.fauna.him["p"] = c
			var first := Vector2.INF
			for k in String(o.get("kind", "drumback")).split(","):
				var p := c + Vector2(float(o["at"].get_slice(",", 0)), float(o["at"].get_slice(",", 1))) + Vector2(randf_range(-4, 4), randf_range(-4, 4))
				var where: String = FaunaKits.KINDS[k]["where"]
				if where in ["wet", "bank", "shore", "deep", "steep"]:
					var s: Vector2 = main.fauna._spot(where, c, 0.0, float(o.get("reach", "400")), 3000) if first == Vector2.INF else main.fauna._spot(where, first, 3.0, 14.0, 200)
					if first == Vector2.INF:
						for t in 60:             # (an open spot, no crowns over it)
							var s2: Vector2 = main.fauna._spot(where, c, 0.0, float(o.get("reach", "400")), 100)
							if s2 != Vector2.INF and main.land._clear(s2.x, s2.y, 14.0) and main.land._clear(s2.x - 14.0, s2.y, 10.0):
								s = s2
								break
						first = s
					if s != Vector2.INF:
						p = s
					if s != Vector2.INF and s == first and not o.has("stay"):   # (stay=1: he stays by the ship)
						main.captain.global_position = Vector3(s.x - 7, 0, s.y + 2)
						main.captain.global_position.y = main.ground.height_at(s.x - 7, s.y + 2)
				var g: Dictionary = main.fauna.add(k, p, int(o.get("n", "0")))
				g["cool"] = 1000.0
				g["t"] = 100.0
				if o.has("state"):
					g["state"] = o["state"]
		elif o.has("find"):
			for i in 40:
				main.fauna._crowd()
	if f == go + 1 and o.has("climb"):
		for g in main.fauna.groups:            # (put them at the foot of the nearest trunk)
			for e in main.play.props.near(main.fauna.him["p"], 60.0):
				if String(e.get("id", "")) in Fauna.CLIMBED:
					g["at"] = e["pos"]
					main.captain.global_position = Vector3(e["pos"].x - 5.0, 0.0, e["pos"].y + 3.0)
					main.captain.global_position.y = main.ground.height_at(e["pos"].x - 5.0, e["pos"].y + 3.0)
					for a in g["who"]:
						a["p"] = e["pos"] + Vector2.RIGHT.rotated(a["k0"] * TAU) * (3.0 + 3.0 * a["k0"])
						a["off"] = a["p"] - g["at"]
						if a["k0"] < 0.7:
							a["st"] = "tree"
							a["t"] = 12.0
					print("TRUNK ", e["id"], " ", e["pos"], " r ", e["r"])
					break
	if o.has("flush") and f == n - int(o["flush"]):
		main.fauna.scare(main.fauna.him["p"], 200.0)
	if f == n - 12 and o.get("hud", "0") == "0":
		for l in root.find_children("*", "CanvasLayer", true, false):
			if l.find_children("*", "Button", true, false).size() > 0 or l == main.hud:
				l.visible = false
	if f == n - 40 and o.has("up"):           # (a whale that comes up for air)
		for g in main.fauna.groups:
			for a in g["who"]:
				if a["mv"] == "swim":
					a["st"] = "swim"
					a["f"] = 2.0
	if f == n:
		if o.has("climb"):
			for g in main.fauna.groups:
				for a in g["who"]:
					if g["kind"] == "leaper":
						print("LEAPER ", a["p"], " h ", a["h"], " ", a["st"], " ", a.get("tree"), " in ", a["in"])
		root.get_texture().get_image().save_png(o.get("out", "/tmp/s.png"))
		var w := {}
		for g in main.fauna.groups:
			w[g["kind"]] = w.get(g["kind"], 0) + g["who"].size()
		print("SHOT ", o.get("out"), " at ", main.captain.global_position, " land ", main.fauna.land_id(main.fauna._focus), " busy ", main.fauna.busy(main.fauna._focus), " ", w, " art_m ", ZoomDetail.art_m(main), " MB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		quit()
	return false
