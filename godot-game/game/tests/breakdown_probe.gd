extends SceneTree
## Pixel pivot step 0: where do the objects, textures and draws come from in today's game?
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/breakdown_probe.gd -- tag=pad [game options]
## Prints totals, then per source (each subtree under the main scene, two levels deep): nodes, meshes,
## texture MB (raw estimate, shared textures counted once at first owner) and draws measured by hiding that subtree.
var main
var f := 0
var tag := "pad"
var wait := 360
var out := {}
var zoom := 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := String(a).split("=", true, 1)
		if kv.size() == 2 and kv[0] == "tag":
			tag = kv[1]
		if kv.size() == 2 and kv[0] == "zoom":
			zoom = float(kv[1])
		if kv.size() == 2 and kv[0] == "wait":
			wait = int(kv[1])
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)


func mon(m) -> float:
	return Performance.get_monitor(m)


func _tex(t, seen: Dictionary) -> float:
	if t is Texture2D and not seen.has(t.get_rid()):
		var mb: float = t.get_width() * t.get_height() * 4.0 / 1048576.0
		if t.has_method("has_mipmaps") and t.has_mipmaps():
			mb *= 1.33
		seen[t.get_rid()] = mb
		return mb
	if t is Texture3D and not seen.has(t.get_rid()):
		var mb3: float = t.get_width() * t.get_height() * t.get_depth() * 4.0 / 1048576.0
		seen[t.get_rid()] = mb3
		return mb3
	return 0.0


func _mat(m, seen: Dictionary) -> float:
	if m == null:
		return 0.0
	var s := 0.0
	if m is ShaderMaterial and m.shader:
		for u in m.shader.get_shader_uniform_list():
			s += _tex(m.get_shader_parameter(u["name"]), seen)
	elif m is BaseMaterial3D:
		for p in ["albedo_texture", "normal_texture", "roughness_texture", "emission_texture"]:
			s += _tex(m.get(p), seen)
	if m.next_pass:
		s += _mat(m.next_pass, seen)
	return s


func _count(n: Node, seen: Dictionary, acc: Dictionary) -> void:
	acc["nodes"] += 1
	acc["cls"][n.get_class()] = acc["cls"].get(n.get_class(), 0) + 1
	if n is GeometryInstance3D:
		acc["tex"] += _mat(n.material_override, seen)
		if n is MeshInstance3D and n.mesh:
			acc["meshes"] += 1
			for i in n.mesh.get_surface_count():
				acc["tex"] += _mat(n.mesh.surface_get_material(i), seen)
				acc["tex"] += _mat(n.get_surface_override_material(i), seen)
		if n is MultiMeshInstance3D and n.multimesh:
			acc["mm_inst"] += n.multimesh.instance_count
			if n.multimesh.mesh:
				for i in n.multimesh.mesh.get_surface_count():
					acc["tex"] += _mat(n.multimesh.mesh.surface_get_material(i), seen)
		if n is SpriteBase3D:
			acc["tex"] += _tex(n.texture, seen)
	if n is CollisionObject3D or n is CollisionShape3D:
		acc["phys"] += 1
	if n is CanvasItem:
		acc["tex"] += _mat(n.material, seen)
		var t = n.get("texture")
		if t != null:
			acc["tex"] += _tex(t, seen)
	for c in n.get_children():
		_count(c, seen, acc)


func _sources() -> Array:
	var lst := []
	for c in main.get_children():
		if c.get_child_count() > 6 and not (c is CanvasLayer):
			for g in c.get_children():
				lst.append(g)
		else:
			lst.append(c)
	return lst


func _process(_d: float) -> bool:
	f += 1
	if zoom > 0.0 and f > 10 and f < wait and main.get("rig") and main.rig.get("_goal") != null:
		main.rig._goal = zoom
	if f == wait:
		var seen := {}
		var total := {"nodes": 0, "meshes": 0, "tex": 0.0, "phys": 0, "mm_inst": 0, "cls": {}}
		_count(root, seen, total)
		print("== %s ==" % tag)
		root.get_viewport().get_texture().get_image().save_png("/tmp/bd_%s.png" % tag)
		print("TOTAL objects=%d nodes=%d resources=%d orphans=%d | draws=%d objects_in_frame=%d prims=%d | vid=%.0fMB tex=%.0fMB buf=%.0fMB | scene meshes=%d multimesh_instances=%d physics=%d tex_est=%.0fMB" % [
			mon(Performance.OBJECT_COUNT), mon(Performance.OBJECT_NODE_COUNT), mon(Performance.OBJECT_RESOURCE_COUNT), mon(Performance.OBJECT_ORPHAN_NODE_COUNT),
			mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), mon(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), mon(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			mon(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, mon(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, mon(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
			total["meshes"], total["mm_inst"], total["phys"], total["tex"]])
		var cl: Array = total["cls"].keys()
		cl.sort_custom(func(a, b): return total["cls"][a] > total["cls"][b])
		var top := []
		for i in mini(14, cl.size()):
			top.append("%s %d" % [cl[i], total["cls"][cl[i]]])
		print("NODE CLASSES: " + ", ".join(top))
		var seen2 := {}
		var rows := []
		for s in _sources():
			var acc := {"nodes": 0, "meshes": 0, "tex": 0.0, "phys": 0, "mm_inst": 0, "cls": {}}
			_count(s, seen2, acc)
			rows.append([s, acc])
		rows.sort_custom(func(a, b): return a[1]["nodes"] > b[1]["nodes"])
		out["rows"] = rows
		out["i"] = 0
		out["base"] = mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	# measure draws per source by hiding each one for 3 frames
	if f > wait and out.has("rows"):
		var k: int = (f - wait - 1)
		var i: int = k / 4
		var rows: Array = out["rows"]
		if i >= rows.size() or i >= 24:
			print("SOURCE (nodes / meshes / multimesh inst / physics / texture MB / draws when shown)")
			for r in rows.slice(0, 24):
				var a: Dictionary = r[1]
				print("  %-34s %6d n %5d m %7d mm %5d ph %7.1f MB %6s dr" % [str(r[0].get_path()).trim_prefix("/root/"), a["nodes"], a["meshes"], a["mm_inst"], a["phys"], a["tex"], str(a.get("dr", "-"))])
			quit()
			return true
		var n = rows[i][0]
		var step: int = k % 4
		if step == 0:
			out["vis"] = n.get("visible")
			if n.get("visible") != null:
				n.set("visible", false)
		elif step == 3:
			if out["vis"] != null:
				rows[i][1]["dr"] = int(out["base"] - mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				n.set("visible", out["vis"])
	return false
