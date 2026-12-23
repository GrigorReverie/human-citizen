extends SceneTree
## Gemini pieces next to the game's own Blender pieces, same light, same spot (look check, no game change).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/gem_lineup_shots.gd -- out=/tmp/gl t=16.5 rows=a,b,c|d,e,f [gap=6.5 rgap=10 (m between pieces / rows)]
var out := "/tmp/gl"
var rows := ["boulder_a,rock_cluster,slab_low,sage_bush,yucca,dead_tree", "nat_boulders,nat_slabs,nat_spike,nat_saltbush,dsr_agave,nat_dead"]
var t := "16.5"
var zoom := "34"
var at := Vector2(-52, 112)
var name_ := "lineup"
var main: Node
var f := 0
var wait := 90
var gap := 6.5
var rgap := 10.0
var extra := {}

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("t="): t = a.substr(2)
		if a.begins_with("zoom="): zoom = a.substr(5)
		if a.begins_with("name="): name_ = a.substr(5)
		if a.begins_with("rows="): rows = Array(a.substr(5).split("|"))
		if a.begins_with("gap="): gap = float(a.substr(4))
		if a.begins_with("rgap="): rgap = float(a.substr(5))
		if a.begins_with("mkt="): extra["mkt"] = a.substr(4)
		if a.begins_with("at="):
			var p := a.substr(3).split(",")
			at = Vector2(float(p[0]), float(p[1]))
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": t, "at": "%f,%f" % [at.x, at.y], "zoom": zoom, "time_run": "0", "hud": "0"}.merged(extra, true))
	root.add_child(main)

func _process(_d):
	f += 1
	if f == 12:
		var p: PixelPieces = main.pieces
		p.begin_chunk("gem_lineup")
		var r: Vector3 = p.right_axis
		var u := Vector3(r.z, 0, -r.x)     # screen up on the ground
		var c := Vector3(at.x, 0, at.y)
		for ri in rows.size():
			var ids: PackedStringArray = str(rows[ri]).split(",")
			for j in ids.size():
				var id: String = ids[j]
				if not p.has(id):
					print("missing ", id)
					continue
				var q: Vector3 = c + r * ((j - (ids.size() - 1) * 0.5) * gap) + u * ((rows.size() - 1 - ri) * rgap + 4.0)
				p.add(id, Vector3(q.x, main.ground.height_at(q.x, q.z), q.z), 1.0)
		var n := p.end_chunk()
		print("LINEUP right ", p.right_axis, " n ", p.obs.get("gem_lineup", []).size(), " cap ", main.captain.global_position, " cam ", main.get_viewport().get_camera_3d().global_position)
		if n and n.get_parent() == null:
			p.add_child(n)
		if main.hf.has_method("mark_added"):
			main.hf.mark_added()
	if f == wait:
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
		quit()
	return false
