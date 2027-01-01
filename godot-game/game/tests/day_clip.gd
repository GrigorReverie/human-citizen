extends SceneTree
## A place through the day, frame by frame, with the still shadows baked afresh for every frame (for looking at the light).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 --fixed-fps 60 --path . -s res://tests/day_clip.gd --
##   out=/tmp/c at=x,z zoom=30 from=5.5 to=22.5 n=160 part=0/4 [opts=k:v;k:v]
var a := {"out": "/tmp/c", "at": "100,-20", "zoom": "33", "from": "5.5", "to": "22.5", "n": "160", "part": "0/1", "opts": "", "ticks": "9"}
var o := {"time_run": "0", "save": "0", "hud": "0", "fps": "0", "readout": "0", "welcome": "0", "wx": "0", "rich": "1", "bake": "1", "sunfade": "0"}
var main
var f := 0
var i := 0
var wait := 0


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	for kv in String(a["opts"]).split(";", false):
		o[kv.get_slice(":", 0)] = kv.substr(kv.find(":") + 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	seed(7)
	i = int(a["part"].get_slice("/", 0))
	o.merge({"at": a["at"], "zoom": a["zoom"], "t": str(_hour())}, true)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)


func _hour() -> float:
	return lerpf(float(a["from"]), float(a["to"]), float(i) / (float(a["n"]) - 1.0))


func _process(_d) -> bool:
	f += 1
	if f < 300:
		RenderingServer.render_loop_enabled = f < 6 or f > 240 or (f > 60 and f % 12 < 3)      # (settling is not drawn; needs --fixed-fps)
		if f == 245:
			main.hf.mark_dirty()       # the height pictures asked for while nothing was drawn never came: top and underside would not match
		return false
	wait += 1
	if wait == 1:
		main.hour = _hour()
	elif wait == int(a["ticks"]):
		root.get_texture().get_image().save_png("%s/%04d.png" % [a["out"], i])
		i += int(a["part"].get_slice("/", 1))
		wait = 0
		if i >= int(a["n"]):
			print("CLIP done ", a["part"])
			quit()
	return false
