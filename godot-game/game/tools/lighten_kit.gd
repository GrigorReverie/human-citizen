extends SceneTree
## Build step (2026-12-13, Grigor asked what lags: plants were half the frame, mostly triangles).
## Writes halden_kit_lite.res: the same kit, but heavy plants and trees keep only KEEP of their small leaf cards,
## each kept leaf grown so the crown covers about the same area (painted look stays the same at game zoom).
## Branches, trunks, flowers, rocks, cliffs and light meshes are copied unchanged.
## godot --headless --path . -s res://tools/lighten_kit.gd
const KEEP := 0.35
const MIN_TRIS := 1200
const LEAF_MAX := 16             # a connected piece this small is a leaf card / leaf cluster

func _initialize() -> void:
	var lib: MeshLibrary = load("res://places/halden/kit/halden_kit.res")
	var out := MeshLibrary.new()
	var before := 0
	var after := 0
	var grow := sqrt(1.0 / KEEP)
	for id in lib.get_item_list():
		var nm := lib.get_item_name(id)
		var mesh: Mesh = lib.get_item_mesh(id)
		var res: Mesh = mesh
		var a: Array = mesh.surface_get_arrays(0)
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(pv.size()))
		var nt := idx.size() / 3
		before += nt
		var plant := not (nm.begins_with("rock") or nm.begins_with("boulder") or nm.begins_with("cliff") or nm.begins_with("clutter"))
		if plant and nt > MIN_TRIS and mesh.get_surface_count() == 1:
			# weld by position, then group triangles into connected pieces
			var weld := {}
			var vid := PackedInt32Array()
			vid.resize(pv.size())
			for i in pv.size():
				var k := Vector3i(roundi(pv[i].x * 2000.0), roundi(pv[i].y * 2000.0), roundi(pv[i].z * 2000.0))
				if not weld.has(k):
					weld[k] = weld.size()
				vid[i] = weld[k]
			var parent := PackedInt32Array()
			parent.resize(weld.size())
			for i in parent.size():
				parent[i] = i
			for t in nt:
				var r0 := _find(parent, vid[idx[t * 3]])
				for k in [1, 2]:
					var r1 := _find(parent, vid[idx[t * 3 + k]])
					if r1 != r0:
						parent[r1] = r0
			var cv: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var comp_leaf := {}             # vertex alpha = leafiness: only leafy pieces thin out, twigs stay
			var comp_tris := {}
			var comp_c := {}
			var tri_comp := PackedInt32Array()
			tri_comp.resize(nt)
			for t in nt:
				var c := _find(parent, vid[idx[t * 3]])
				tri_comp[t] = c
				comp_tris[c] = comp_tris.get(c, 0) + 1
				comp_c[c] = comp_c.get(c, Vector3.ZERO) + pv[idx[t * 3]] + pv[idx[t * 3 + 1]] + pv[idx[t * 3 + 2]]
				comp_leaf[c] = comp_leaf.get(c, 0.0) + cv[idx[t * 3]].a
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(nm)
			var keep := {}
			for c in comp_tris:
				keep[c] = comp_tris[c] > LEAF_MAX or comp_leaf[c] / comp_tris[c] < 0.4 or rng.randf() < KEEP
			var npv := PackedVector3Array(pv)
			var oi := PackedInt32Array()
			for t in nt:
				var c := tri_comp[t]
				if not keep[c]:
					continue
				for k in 3:
					oi.append(idx[t * 3 + k])
				if comp_tris[c] <= LEAF_MAX and comp_leaf[c] / comp_tris[c] >= 0.4:
					var cen: Vector3 = comp_c[c] / float(comp_tris[c] * 3)
					for k in 3:
						var v := idx[t * 3 + k]
						npv[v] = cen + (pv[v] - cen) * grow
			# keep only the vertices still used (smaller file and download)
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var remap := {}
			var cp := PackedVector3Array()
			var cn := PackedVector3Array()
			var cc := PackedColorArray()
			var ci := PackedInt32Array()
			for v in oi:
				if not remap.has(v):
					remap[v] = cp.size()
					cp.append(npv[v])
					cn.append(nn[v])
					cc.append(cv[v])
				ci.append(remap[v])
			var na := []
			na.resize(Mesh.ARRAY_MAX)
			na[Mesh.ARRAY_VERTEX] = cp
			na[Mesh.ARRAY_NORMAL] = cn
			na[Mesh.ARRAY_COLOR] = cc
			na[Mesh.ARRAY_INDEX] = ci
			oi = ci
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na, [], {}, mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			am.resource_name = mesh.resource_name
			res = am
			print("%-26s %6d -> %6d (%d pieces)" % [nm, nt, oi.size() / 3, comp_tris.size()])
			nt = oi.size() / 3
		after += nt
		out.create_item(id)
		out.set_item_name(id, nm)
		out.set_item_mesh(id, res)
	print("kit tris %d -> %d" % [before, after])
	ResourceSaver.save(out, "res://places/halden/kit/halden_kit_lite.res")
	quit()


static func _find(p: PackedInt32Array, i: int) -> int:
	while p[i] != i:
		p[i] = p[p[i]]
		i = p[i]
	return i
