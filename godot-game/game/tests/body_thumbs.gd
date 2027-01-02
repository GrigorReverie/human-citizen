extends SceneTree
## The clothes buttons' pictures, taken from the body itself: every look whole, every piece alone. Raw cells into out=DIR,
## then blender/live_body/thumbs.py lights and cuts them. Run again when a piece is added.
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var out := "/tmp/thumbs"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var cam := Basis(Vector3.RIGHT, deg_to_rad(-18.0))
	var jobs := []
	for l in Wardrobe.LOOKS: jobs.append(["look_" + l, Wardrobe.LOOKS[l], ""])
	for p in Wardrobe.SLOT: jobs.append(["piece_" + p, [p], p])
	for j in jobs:
		var b := LiveBody.new()
		root.add_child(b)
		b.wear(j[1])
		for i in 20:
			b.step(1.0 / 30.0, Vector3.ZERO, Vector2(0.45, 0.9).normalized() if j[2] not in ["rucksack", "lifepack"] else Vector2(0.5, -0.9).normalized(), "idle", 0.2, 0.0)
		for p in b._inst:
			b._inst[p].visible = j[2] == "" or p == j[2]
		b.aim(cam, Vector3.ZERO, 1.0 / 60.0 if j[2] == "" else 1.0 / 110.0)
		await process_frame
		await RenderingServer.frame_post_draw
		b.picture().get_image().save_png("%s/%s.png" % [out, j[0]])
		b.queue_free()
	quit()
