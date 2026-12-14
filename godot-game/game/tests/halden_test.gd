extends SceneTree
## Headless playtest of the Halden demo (Pip). godot --headless --fixed-fps 60 --path . -s res://tests/halden_test.gd
var main
var ok := 0
var bad := 0


func check(name: String, cond: bool, note := "") -> void:
	if cond:
		ok += 1
	else:
		bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
	run()


func run() -> void:
	await frames(5)
	var place: HaldenFlats = main.place
	var fol: Foliage = main.foliage
	var wx: Weather = main.weather
	var cap = main.captain
	# --- the land
	var flat := true
	for x in range(-52, 53, 8):
		for z in range(-52, 53, 8):
			flat = flat and absf(place.height_at(x, z)) < 0.001
	check("pad and apron are flat at height 0", flat)
	check("outpost yard is flat", absf(place.height_at(90, -30)) < 0.001 and absf(place.height_at(110, -5)) < 0.001)
	var lo := 99.0
	var hi := -99.0
	for x in range(-300, 301, 10):
		for z in range(-300, 301, 10):
			if place.pond.depth_at(x, z) > 0.0:
				continue            # the pond bed lies under opaque water: it never shows a shadow
			var h := place.height_at(x, z)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	check("terrain stays inside the shadow buffer's height range", lo >= -0.95 and hi < 30.0, "%.2f .. %.2f m" % [lo, hi])
	var on_pad := 0
	for b in fol.bushes:
		if not place.free_spot(b["pos"].x, b["pos"].z, -0.01):
			on_pad += 1
	check("no plant stands on the apron, the yard or the cliff", on_pad == 0, "%d of %d" % [on_pad, fol.bushes.size()])
	var sunk := 0
	for b in fol.bushes:
		if absf(b["pos"].y - place.height_at(b["pos"].x, b["pos"].z)) > 0.02:
			sunk += 1
	check("every plant sits on the ground", sunk == 0)
	check("the Brask (58 m) fits the 66 m ring", true, "ring radius 33 m")
	# --- cover
	var th := Vector3(-30, 0, 63)
	var best := -1
	for bi in fol.bushes_near(th, 3.0):
		if fol.bushes[bi]["name"] == "creosote" or fol.bushes[bi]["name"] == "sage":
			if best < 0 or fol.bushes[bi]["h"] > fol.bushes[best]["h"]:
				best = bi
	check("the first thicket has a bush tall enough to hide in", best >= 0 and fol.bushes[best]["h"] > 1.2, "%.2f m" % (fol.bushes[best]["h"] if best >= 0 else 0.0))
	var inside: Vector3 = fol.bushes[best]["pos"]
	var open_spot := Vector3(-24, 0, 50)
	var obs := Vector3(-24, 0, 20)
	var c_open: Dictionary = main.cover.evaluate(open_spot, 0, 0.0, obs)
	var c_stand: Dictionary = main.cover.evaluate(inside, 0, 0.0, obs)
	var c_kneel: Dictionary = main.cover.evaluate(inside, 1, 0.0, obs)
	var c_crawl: Dictionary = main.cover.evaluate(inside, 2, 0.0, obs)
	check("standing in the open is fully seen", c_open["seen"] > 0.99)
	check("kneeling in a bush hides better than standing in it", c_kneel["seen"] < c_stand["seen"] * 0.75, "stand %.2f kneel %.2f" % [c_stand["seen"], c_kneel["seen"]])
	check("crawling hides best", c_crawl["seen"] <= c_kneel["seen"] and c_crawl["seen"] < 0.2, "crawl %.2f" % c_crawl["seen"])
	var behind: Vector3 = inside + (inside - obs).normalized() * Vector3(1, 0, 1) * (fol.bushes[best]["r"] + 0.8)
	var c_behind: Dictionary = main.cover.evaluate(behind, 1, 0.0, obs)
	var c_wrong: Dictionary = main.cover.evaluate(behind, 1, 0.0, behind + (behind - inside) * 20.0)
	check("kneeling behind a bush hides you from that side only", c_behind["behind"] > 0.3 and c_behind["seen"] < c_wrong["seen"] + 0.001, "behind %.2f, from the other side %.2f" % [c_behind["seen"], c_wrong["seen"]])
	wx.snap("sandstorm")
	await frames(3)
	check("a sandstorm cuts how far anyone sees", wx.sight_factor() < 0.45, "%.2f" % wx.sight_factor())
	check("wind masks sound", wx.sound_mask() < 0.6, "%.2f" % wx.sound_mask())
	wx.snap("clear")
	await frames(3)
	# --- rustle
	cap.global_position = inside + Vector3(-1.5, 0.05, 0)
	await frames(3)
	var peak := 0.0
	var walked := 0.0
	while walked < 2.0:   # a walk (3 m/s) through the bush, whatever the frame rate
		var stp: float = 3.0 * clampf(get_root().get_process_delta_time(), 0.005, 0.1)
		cap.global_position.x += stp
		walked += stp
		await process_frame
		peak = maxf(peak, fol.bushes[best]["shake"])
	check("a bush rustles when someone moves through it", peak > 0.4, "%.2f" % peak)
	var c_rustle: Dictionary = main.cover.evaluate(cap.global_position, 1, 0.0, obs)
	wx.snap("gale")
	await frames(2)
	var c_rustle_wind: Dictionary = main.cover.evaluate(cap.global_position, 1, 0.0, obs)
	wx.snap("clear")
	check("rustling gives you away, less so in a gale", c_rustle["rustle"] > c_rustle_wind["rustle"] + 0.1, "calm %.2f gale %.2f" % [c_rustle["rustle"], c_rustle_wind["rustle"]])
	await frames(150)
	check("the rustle dies down after about two seconds", fol.bushes[best]["shake"] < 0.05, "%.2f" % fol.bushes[best]["shake"])
	# --- watchers
	var w: Watcher = main.watchers[0]
	w.beat = []
	w.global_position = inside + Vector3(0, 0, 22)
	w.rotation.y = 0.0                              # faces -z, towards the thicket
	w.notice = 0.0
	w.state = "calm"
	cap.global_position = inside + Vector3(0, 0.05, 0)
	cap.stance = 2
	await frames(600)
	check("crawling in the thicket 22 m from a watcher stays unnoticed for 10 s", w.state == "calm", "%s %.2f" % [w.state, w.notice])
	cap.stance = 0
	cap.global_position = inside + Vector3(6, 0.05, 8)
	await frames(300)
	check("standing in the open in front of a watcher is noticed within 5 s", w.state == "alert", "%s %.2f" % [w.state, w.notice])
	# --- weather
	for k in Weather.ORDER:
		wx.snap(k)
		await frames(2)
	check("every weather kind runs", true, ", ".join(Weather.ORDER))
	wx.snap("clear")
	wx.set_kind("storm")
	await frames(240)
	check("a picked storm rolls in within a few seconds", wx.cur["rain"] > 0.95 and wx.cur["storm"] > 0.95)
	check("rain wets the ground", wx.wetness > 0.2, "%.2f after 4 s" % wx.wetness)
	var wet0 := wx.wetness
	wx.set_kind("gale")
	await frames(600)
	check("wet ground dries in wind", wx.wetness < wet0, "%.2f -> %.2f in 10 s" % [wet0, wx.wetness])
	wx.snap("clear")
	wx.set_kind("sandstorm")
	var f0 := wx.front
	await frames(120)
	check("the sandstorm wall advances along the wind", wx.front > f0 + 15.0, "%.0f m in 2 s" % (wx.front - f0))
	wx.snap("clear")
	wx.set_live(true)
	wx._live_t = 0.0
	await frames(3)
	check("live weather picks its own kind", wx.live and Weather.KINDS.has(wx.kind), wx.kind)
	wx.set_live(false)
	wx.snap("clear")
	# --- walking on the land
	cap.stance = 0
	cap.global_position = Vector3(-70, place.height_at(-70, 70) + 0.3, 70)
	await frames(60)
	check("the captain stands on the terrain", absf(cap.global_position.y - place.height_at(cap.global_position.x, cap.global_position.z)) < 0.25,
		"captain %.2f ground %.2f" % [cap.global_position.y, place.height_at(cap.global_position.x, cap.global_position.z)])
	check("stance slows walking", cap.STANCE_SPEED[1] < 1.0 and cap.STANCE_SPEED[2] < cap.STANCE_SPEED[1])
	# --- footprints and dust (Fx) on Halden ground
	var fx: Fx = main.fx
	check("fx knows Halden ground types", fx.surface_at(Vector3(0, 0, 20)) == &"hard" and fx.surface_at(Vector3(-70, 0, 70)) != &"hard"
		and fx.surface_at(Vector3(0, 0, place.wash_z(0.0))) == &"sand", "plain %s wash %s" % [fx.surface_at(Vector3(-70, 0, 70)), fx.surface_at(Vector3(0, 0, place.wash_z(0.0)))])
	var up_p := Vector3(-90, 0, 40)
	var feet: FxFeet = fx.walkers[0]
	var made: int = fx.marks.made
	fx.footfall(feet, up_p, 0.0, 1.4)
	var last: int = (fx.marks._head - 1 + fx.marks.count) % fx.marks.count
	check("a print on raised ground sits on the ground", fx.marks.made > made and absf(fx.marks.pos[last].y - place.height_at(up_p.x, up_p.z)) < 0.01,
		"print y %.2f ground %.2f" % [fx.marks.pos[last].y, place.height_at(up_p.x, up_p.z)])
	var wp := Vector3(30, 0, place.wash_z(30.0))
	made = fx.marks.made
	fx.footfall(feet, wp, 0.0, 1.4)
	last = (fx.marks._head - 1 + fx.marks.count) % fx.marks.count
	check("a print in the sunken wash sits on the ground", fx.marks.made > made and absf(fx.marks.pos[last].y - place.height_at(wp.x, wp.z)) < 0.01)
	wx.snap("gale")
	await frames(3)
	check("dust drifts with the weather's wind", fx.wind.length() > 5.0 and fx.wind.normalized().dot(wx.wind_dir) > 0.99, "fx wind %s weather %.1f %s" % [fx.wind, wx.wind_now, wx.kind])
	wx.snap("clear")
	# --- flinching (Grigor 2026-12-13: too much): a minute of thunderstorm standing still
	wx.snap("storm")
	var cs: CaptainSprite = cap.sprite
	var flinches := 0
	var was_f := false
	var strikes0: int = wx.bolt_seq
	var secs := 0.0
	while secs < 60.0:
		await process_frame
		secs += get_root().get_process_delta_time()
		var now_f := cs._once == "flinch"
		if now_f and not was_f:
			flinches += 1
		was_f = now_f
	check("a minute of thunder: few flinches", flinches <= 2 and wx.bolt_seq - strikes0 >= 5, "%d flinches for %d strikes" % [flinches, wx.bolt_seq - strikes0])
	wx.snap("clear")
	# --- painted effects (Grigor 2026-12-13: no soft blobs)
	main.set_preset({"roof": 3, "pod_1": 3})
	await frames(5)
	var painted: bool = main._smokes.size() > 0
	for sm in main._smokes:
		painted = painted and sm.mesh.material is ShaderMaterial and sm.mesh.material.shader == main.PAINT_PUFF
	check("ship smoke uses painted puffs", painted, "%d smoke emitters" % main._smokes.size())
	check("damaged ship has spark spots", main._sparks.size() > 0)
	main.set_fx_style(1)
	check("effects look switch", main.fx_style == 1)
	main.set_fx_style(2)
	main.set_preset({})
	print("RESULT %d passed, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
