extends SceneTree
## Pip (Grigor 12-18: ground cracks flicker at a distance): pan the view slowly over open ground and save the frames; a python
## script (tools/shimmer.py) scores the frame-to-frame sparkle. Lower = calmer ground.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/ground_shimmer_probe.gd -- biome=salt_pan zoom=120 out=/tmp/sh
var main
var f := 0
var out := "/tmp/sh"
var zoom := 120.0
var idle_at := -1
var n := 0
var cpos := Vector2(-60, 70)
var z1 := -1.0                    # zoom=a z1=b: sweep the zoom from a to b over the saved frames instead of panning
func _initialize():
	var biome := "salt_pan"
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
		if kv.size() == 2 and kv[0] == "zoom": zoom = float(kv[1])
		if kv.size() == 2 and kv[0] == "biome": biome = kv[1]
		if kv.size() == 2 and kv[0] == "z1": z1 = float(kv[1])
	var map := PlanetMap.new(7)
	var anchor := Vector2.ZERO
	if biome != "home":
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for t in 4000:
			var a := map.landing_near(Vector2(rng.randf_range(-480000, 480000), rng.randf_range(-480000, 480000)))
			if String(map.biome(a.x, a.y)) == biome and map._landable(a):
				anchor = a
				break
	PlanetMain.next_anchor = anchor
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	var c: Vector3
	if f >= 8:
		var k := 0.0 if idle_at < 0 else float(f - idle_at)
		var x := cpos.x + (k * 0.04 if z1 < 0.0 else 0.0)
		main.captain.global_position = Vector3(x, main.place.height_at(x, cpos.y) + 0.05, cpos.y)
		main.captain.velocity = Vector3.ZERO
		main.rig._goal = zoom if z1 < 0.0 else lerpf(zoom, z1, clampf((k - 20.0) / 24.0, 0.0, 1.0))
		main.rig.snap()
	if f > 90 and idle_at < 0 and main.place.idle():
		idle_at = f
	if idle_at > 0 and f > idle_at + 20:
		root.get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [out, n])
		n += 1
		if n >= 24:
			print("saved %d frames, ppm %.2f" % [n, RenderingServer.global_shader_parameter_get("lod_px").x])
			return true
	return false
