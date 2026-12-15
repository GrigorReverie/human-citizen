extends SceneTree
## Planet speed probe (perf round A): xvfb-run godot --rendering-driver opengl3 --resolution 800x450 --fixed-fps 30 --path . -s res://tests/planet_perf.gd -- label=air8000 start=air alt=8000 x=0 z=0 hdg=150 speed=110 mode=flight [zoom=170] [hide=ship,t20]
## usage: -s planet_perf.gd -- label=x [start=air alt=.. x= z= hdg= speed= mode=flight] [zoom=72]
var main
var f := 0
var o := {}
var ms := []
var t_last := 0
var dc := 0.0
var pr := 0.0
var ob := 0.0
const WARM := 120
const N := 40
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: o[kv[0]] = kv[1]
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 3 and o.has("zoom"):
		main.rig._goal = float(o["zoom"]); main.rig.snap()
	if f == 3 and o.has("hide"):
		for h in o["hide"].split(","):
			var n = main.get(h)
			if n != null and n is Node3D: n.visible = false
	if f == 3 and o.has("nohcopy"):
		for n in main.ship.find_children("*", "MeshInstance3D", true, false):
			if n.layers == 2: n.visible = false
	var now := Time.get_ticks_usec()
	if f > WARM and f <= WARM + N:
		ms.append((now - t_last) / 1000.0)
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		ob += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	t_last = now
	if f == WARM + N:
		ms.sort()
		var avg := 0.0
		for m in ms: avg += m
		avg /= ms.size()
		var cnt := {}
		for n in main.get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var top = n
			var path := String(main.get_path_to(n)).split("/")[0]
			cnt[path] = cnt.get(path, 0) + 1
		print("SLEEP ", main.far_sleep.asleep_count, " ship_vis ", main.ship.visible, " t20_vis ", main.t20.visible)
		var pl = main.place
		print("RESULT %s avg %.0f ms p90 %.0f draws %.0f tris %.0fk objs %.0f fine %d coarse %d builds %d zoom %.0f" % [o.get("label","?"), avg, ms[int(ms.size()*0.9)], dc/N, pr/N/1000.0, ob/N, pl.loaded_fine, pl.loaded_coarse, pl.chunk_builds, main.rig.camera.size])
		if o.has("shot"):
			root.get_texture().get_image().save_png(o["shot"])
		return true
	return false
