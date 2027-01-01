class_name MemTally
extends RefCounted
## Where the video memory goes, counted from what the game holds right now (01-01: the phone said 273 MB in the far
## Grassland, where the computer the game is built on needs 157; only the phone can say what the rest is). Notes and bug
## reports carry it: groups of pictures in MB, the biggest single ones, and what the engine counts beyond all of them.

const BYTES := {Image.FORMAT_L8: 1.0, Image.FORMAT_R8: 1.0, Image.FORMAT_LA8: 2.0, Image.FORMAT_RG8: 2.0, Image.FORMAT_RGB8: 3.0,
	Image.FORMAT_RGBA4444: 2.0, Image.FORMAT_RF: 4.0, Image.FORMAT_RGBAF: 16.0, Image.FORMAT_RGBAH: 8.0, Image.FORMAT_RGH: 4.0, Image.FORMAT_RH: 2.0,
	Image.FORMAT_DXT1: 0.5, Image.FORMAT_DXT5: 1.0, Image.FORMAT_BPTC_RGBA: 1.0, Image.FORMAT_ETC2_RGB8: 0.5, Image.FORMAT_ETC2_RGBA8: 1.0, Image.FORMAT_ASTC_4x4: 1.0}

var _seen := {}
var _all := []                          # [MB, group, name]


static func take(root: Node) -> Dictionary:
	var t := MemTally.new()
	t._walk(root, "")
	for p in ProjectSettings.get_property_list():
		if String(p["name"]).begins_with("shader_globals/"):
			var d = ProjectSettings.get_setting(p["name"])
			if d is Dictionary and String(d.get("type", "")).begins_with("sampler") and d.get("value") is Texture2D:
				t._add(d["value"], "global")
	var groups := {}
	var sum := 0.0
	for e in t._all:
		groups[e[1]] = float(groups.get(e[1], 0.0)) + e[0]
		sum += e[0]
	t._all.sort_custom(func(a, b): return a[0] > b[0])
	var top := []
	for e in t._all.slice(0, 14):
		top.append("%s %.1f" % [e[2], e[0]])
	var small := 0.0
	for g in groups.keys():
		if groups[g] < 0.5:
			small += groups[g]
			groups.erase(g)
		else:
			groups[g] = snappedf(groups[g], 0.1)
	groups["small"] = snappedf(small, 0.1)
	var vid := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	return {"groups": groups, "top": top, "n": t._all.size(), "textures": roundi(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
			"buffers": roundi(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0), "other": roundi(vid - sum)}


func _add(t, who: String) -> void:
	if not (t is Texture2D) or not t.get_rid().is_valid() or _seen.has(t.get_rid()):
		return
	_seen[t.get_rid()] = true
	if t is AtlasTexture:
		_add(t.atlas, who)
		return
	var f: int = RenderingServer.texture_get_format(t.get_rid())
	var mb: float = t.get_width() * t.get_height() * float(BYTES.get(f, 4.0)) / 1048576.0
	var path: String = t.resource_path
	var g := who
	if path.begins_with("res://people"):
		g = "people"
	elif path.contains("/zoom/") or path.contains("_fine"):
		g = "close-up"
	elif path.contains("atlas") or path.contains("land"):
		g = "things"
	elif t is ViewportTexture:
		g = "drawn"
	_all.append([mb, g, path.trim_prefix("res://") if path != "" and not path.contains("::") else "%s %dx%d" % [who, t.get_width(), t.get_height()]])


func _mat(m, who: String) -> void:
	if m is ShaderMaterial and m.shader != null:
		for u in m.shader.get_shader_uniform_list():
			if u["type"] == TYPE_OBJECT:
				_add(m.get_shader_parameter(u["name"]), who)
	elif m is BaseMaterial3D:
		_add(m.albedo_texture, who)
		_add(m.normal_texture, who)


func _walk(n: Node, who: String) -> void:
	var w := String(n.name) if who == "" or n.get_parent() == n.get_tree().root else who
	if n is GeometryInstance3D:
		_mat(n.material_override, String(n.name))
		if n is MeshInstance3D and n.mesh != null:
			for i in n.mesh.get_surface_count():
				_mat(n.get_active_material(i), String(n.name))
		elif n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.mesh != null:
			for i in n.multimesh.mesh.get_surface_count():
				_mat(n.multimesh.mesh.surface_get_material(i), String(n.name))
	elif n is CanvasItem:
		_mat(n.material, String(n.name))
	elif n is Viewport and n != n.get_tree().root:
		_add(n.get_texture(), String(n.name))
	# what a script holds without showing it: sheets kept for the next step, pictures by name
	for p in n.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["type"] in [TYPE_NIL, TYPE_OBJECT, TYPE_DICTIONARY, TYPE_ARRAY]:
			_held(n.get(p["name"]), String(n.name), 0)
	for c in n.get_children(true):
		_walk(c, w)


func _held(v, who: String, deep: int) -> void:
	if v is Texture2D:
		_add(v, who)
	elif v is Material:
		_mat(v, who)
	elif deep < 2 and v is Dictionary and v.size() < 400:
		for k in v:
			_held(v[k], who, deep + 1)
	elif deep < 2 and v is Array and not v.is_typed() and v.size() < 64:
		for e in v:
			_held(e, who, deep + 1)
