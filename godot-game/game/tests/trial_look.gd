extends SceneTree
## Stills of the live body's trial in Halden. Run: godot --fixed-fps 60 --script tests/trial_look.gd -- out=DIR "do=steps@90,shove@20" [zoom=] [noui=1]
## Each step of do= is a button's id, "open:tab" or "-" and the frames to wait before the still.
var given := {"out": "/tmp", "do": "-@20"}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		given[kv[0]] = kv[1]
	_go.call_deferred()
func _go() -> void:
	var main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"new": "1", "fly": "0", "trial": "1"}
	for k in given:
		if k not in ["out", "do"]:
			o[k] = given[k]
	main.set_meta("opts", o)
	root.add_child(main)
	for i in 50:
		RenderingServer.render_loop_enabled = i < 2 or i > 34
		await process_frame
	main.trial.ui.visible = given.get("noui", "0") == "0"
	var n := 0
	for s in str(given["do"]).split(","):
		var id := s.get_slice("@", 0)
		if id.begins_with("open:"):
			main.trial.ui.open = id.substr(5)
		elif id != "-":
			main.trial.ui.press(id)
		var w := int(s.get_slice("@", 1))
		for i in w:
			RenderingServer.render_loop_enabled = i > w - 3
			await process_frame
		root.get_texture().get_image().save_png("%s/t%02d.png" % [given["out"], n])
		print("t%02d %s %s facing %s down %s" % [n, id, main.captain.global_position - TrialYard.AT, main.cs.facing, main.cs.live.down])
		n += 1
	quit()
