extends SceneTree
## Stills of the ship shadow LOD (round 17): the Brask held at an altitude, camera on the ship.
## xvfb-run godot --rendering-driver opengl3 --resolution 1170x540 -s res://tests/ship_shadow_shots.gd -- out=/tmp/a.png alt=20 zoom=72 frames=60
##   alt=N  metres above the pad (0 = parked)   zoom=N  screen height (m)   look=ground  camera on the shadow
##   maps=1 also save the ship shadow levels to <out>_L<i>.png
var main
var f := 0
var frames := 60
var out := "/tmp/shot.png"
var opts := {}
var _t0 := 0
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	frames = int(opts.get("frames", "60"))
	out = opts.get("out", out)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	var alt := float(opts.get("alt", "0"))
	var fl: Flight = main.flight
	if f == 2:
		main.rig.target = main.ship
		if opts.has("zoom"):
			main.rig._goal = float(opts["zoom"])
		main.rig.snap()
	if f >= 2 and alt > 0.0:
		fl.phase = "air"
		fl.kneel = 0.0
		fl.ramp = 0.0
		fl.alt = alt
		fl.vz_v = 0.0
		fl._climb = 0.0
		main.ship.gear = 1.0 if alt < 30.0 else 0.0
	if opts.get("look", "") == "ground" and f >= 3:
		var L: Vector3 = main.sun_vector()
		var p: Vector3 = main.ship.global_position
		var t := alt / maxf(L.y, 0.26)
		main.rig.target = null
		main.rig._focus = Vector3(p.x - L.x * t, 1.0, p.z - L.z * t)
	if f == frames - 30:
		_t0 = Time.get_ticks_usec()
	if f == frames:
		print("ms/frame ", (Time.get_ticks_usec() - _t0) / 30000.0)
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		var ss: ShipShadow = main.ship_shadow
		print("saved ", out, " alt ", fl.alt, " ship y ", main.ship.global_position.y, " level ", ss.level, " strength ", ss.strength, " active ", ss.active, " mask bakes ", main.hf.mask_bakes)
		if opts.has("maps"):
			for i in ss.vps.size():
				ss.vps[i].get_texture().get_image().save_png(out.replace(".png", "_L%d.png" % i))
		return true
	return false
