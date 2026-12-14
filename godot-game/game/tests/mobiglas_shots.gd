extends SceneTree
## Stills of the mobiGlas round 1, phone sized (iPhone 14 Pro = 852 x 393 points; dpr=2 for quick looks):
## xvfb-run godot --rendering-driver opengl3 --resolution 1704x786 -s res://tests/mobiglas_shots.gd -- out=/tmp/a.png \
##     dpr=2 safe=0,59,21,59 [mg=home|body|tac|comms|map] [squad=rook,kaia] [vit=low] [near=wenna] [say=wenna] \
##     [radio=ines] [far=kaia] [frames=N] [walk=x,z]
##   near=ID   puts that person 2.6 m from the captain;  say=ID  they say a line (a bubble);  radio=ID  a radio line
##   far=ID    sends that squad member 70 m away (out of sight: a dashed face at the last radio fix in Tactical)
var main
var f := 0
var frames := 140
var out := "/tmp/shot.png"
var opts := {}


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	frames = int(opts.get("frames", "140"))
	out = opts.get("out", out)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 4:
		if opts.has("near"):
			var p: Person = main.people.by_id[opts["near"]]
			var c: Vector3 = main.captain.global_position
			p.place("world", Vector2(c.x + 2.2, c.z - 1.4))
			p.order = "hold"
			p.dwell = 999.0
		if opts.has("far"):
			for id in opts["far"].split(","):
				var p: Person = main.people.by_id[id]
				p.place("world", Vector2(-80.0, 20.0 + randf() * 10.0))
				p.order = "hold"
				p.path.clear()
				main.intel.radio_fix(p)
		main.intel.finish_ground()
	if f == 20 and opts.has("far"):
		# a radio line from the far one gives a fix; the scanner pings
		main.intel.scan_from(SquadIntel.flat(main.ship.global_position), 250.0)
	if f == frames - 24 and opts.has("say"):
		main.people.say(main.people.by_id[opts["say"]], "Pump's dry again. Want me to look at it?")
	if f == frames - 20 and opts.has("radio"):
		main.people.say(main.people.by_id[opts["radio"]], "Captain, the hold is secure. Standing by.")
	if f == 70 and opts.has("send"):
		var p: Person = main.people.by_id[opts["send"]]
		p.set_meta("sel", true)
		main.people.send("world", Vector2(-40, 30))
	if f == frames:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " ", img.get_size(), " ts ", Engine.time_scale)
		return true
	return false
