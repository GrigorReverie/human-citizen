extends SceneTree
## Stills of a planet window: xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/planet_shots.gd -- biome=forest out=/tmp/a.png frames=60
## biome = home|desert|canyon|forest|salt_pan|cold_desert|scrub  (finds a landing of that biome on map seed 7), or ax=,az= map metres
var main
var f := 0
var frames := 4000
var out := "/tmp/pshot.png"
var zoom := 0.0
var idle_at := -1
var cpos := Vector2(0, 40)
var kind := "town"
var nth := 0
var mapshot := false
var seltap := -1
var tz := 1.0
var into := ""
func _initialize():
	var biome := "home"
	var ax := INF
	var az := 0.0
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "frames": frames = int(kv[1])
		if kv.size() == 2 and kv[0] == "kind": kind = kv[1]
		if kv.size() == 2 and kv[0] == "nth": nth = int(kv[1])
		if kv.size() == 2 and kv[0] == "map": mapshot = true
		if kv.size() == 2 and kv[0] == "sel": seltap = int(kv[1])
		if kv.size() == 2 and kv[0] == "tz": tz = float(kv[1])
		if kv.size() == 2 and kv[0] == "into": into = kv[1]
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
		if kv.size() == 2 and kv[0] == "zoom": zoom = float(kv[1])
		if kv.size() == 2 and kv[0] == "biome": biome = kv[1]
		if kv.size() == 2 and kv[0] == "ax": ax = float(kv[1])
		if kv.size() == 2 and kv[0] == "az": az = float(kv[1])
		if kv.size() == 2 and kv[0] == "cx": cpos.x = float(kv[1])
		if kv.size() == 2 and kv[0] == "cz": cpos.y = float(kv[1])
	var map := PlanetMap.new(7)
	var anchor := Vector2.ZERO
	var list: Array = map.places_of(kind)
	var pick: Dictionary = list[nth % list.size()]
	anchor = pick["pos"]
	print("place ", pick)
	if into != "":
		var pl := TownPlan.make("village" if kind == "town" else String(pick["size"]), int(pick.get("n", 1)), TownPlan.loc_of(map.biome(pick["pos"].x, pick["pos"].y)))
		for pp in pl["parts"]:
			if TownPlan.enterable(pp["k"]) and (TownPlan.room_type(pp["k"]) == into or pp["k"] == into):
				cpos = TownPlan.centre_m(pl, pp)
				print("into ", pp["k"], " at ", cpos)
				break
	print("anchor ", anchor, " biome ", map.biome(anchor.x, anchor.y))
	PlanetMain.next_anchor = anchor
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if f == 8:
		main.captain.global_position = Vector3(cpos.x, main.place.height_at(cpos.x, cpos.y) + 0.05, cpos.y)
		if zoom > 0.0:
			main.rig._goal = zoom
		main.rig.snap()
	if f > 8 and (idle_at < 0 or f < idle_at + 10) and (cpos != Vector2(0, 40)):
		main.captain.global_position = Vector3(cpos.x, main.place.height_at(cpos.x, cpos.y) + 0.3, cpos.y)
	if f > 90 and idle_at < 0 and main.place.idle():
		idle_at = f
	if idle_at > 0 and f == idle_at + (90 if mapshot else 40) and f < frames:
		frames = f
	if mapshot and idle_at > 0 and f == idle_at + 10:
		main.mobiglas.open("map")
	if mapshot and idle_at > 0 and f == idle_at + 30:
		var am = main.mobiglas.apps["map"] if main.mobiglas.get("apps") != null else null
		if am != null:
			am.set_range(1)
			am.town_on = true
			am._show_range()
	if mapshot and seltap >= 0 and idle_at > 0 and f == idle_at + 50:
		var am2 = main.mobiglas.apps["map"]
		am2.town_view.sel = seltap
		am2.town_view.zoom_k = tz
		am2.town_view.pan = Vector2(0, -60) * (tz - 1.0)
		am2.town_view.queue_redraw()
	if idle_at > 0 and f == idle_at + 5:
		for st in main.place.settlements:
			var cnt := 0
			var st_nodes: Array = [st["node"]]
			while not st_nodes.is_empty():
				var nd: Node = st_nodes.pop_back()
				for ch in nd.get_children():
					st_nodes.append(ch)
					if ch is MeshInstance3D:
						cnt += 1
			print("settlement ", st["size"], " parts ", st["plan"]["parts"].size(), " meshes in its chunk ", cnt)
	if idle_at > 0 and f == idle_at + 6:
		for st in main.place.settlements:
			var pl: Dictionary = st["plan"]
			var pc: Vector2 = st["q"] + TownPlan.centre_m(pl, pl["pad"])
			var half: float = pl["pad"]["w"] * TownPlan.CELL * 0.5
			var lo := 1.0e9
			var hi := -1.0e9
			for i in 9:
				for j in 9:
					var hh: float = main.place.height_at(pc.x + (i / 4.0 - 1.0) * half, pc.y + (j / 4.0 - 1.0) * half)
					lo = minf(lo, hh)
					hi = maxf(hi, hh)
			print("pad captain ", main.captain.global_position, " q ", st["q"], " centre ", pc, " ground min ", lo, " max ", hi, " flats ", main.place._flats.size())
	if f == frames:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out, " fps ", Engine.get_frames_per_second())
		return true
	return false
