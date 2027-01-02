class_name BodyData
extends RefCounted
## The live body's data, read once and shared by everybody who wears it: the skeleton, every drawn move as joint
## angles, and the loose pieces of clothing (blender/live_body makes them, tools there pack them into data/).

const DIR := "res://people/body/data/"
const CHAINS := {"tl": 0, "cp": 30}          # coat tails round the hips, capes round the neck: 10 strips of 3 joints each
const STRIPS := 10

static var names: Array = []
static var ix := {}
static var parent := PackedInt32Array()
static var rest_p := PackedVector3Array()    # joint offsets from their parent
static var rest_q: Array = []
static var rest_g: Array = []                # standing with arms out, whole-body space
static var moves := {}
static var poses := PackedVector4Array()
static var root_at := PackedVector3Array()
static var pieces := {}
static var _mesh := {}
static var _skin := {}
static var n := 0


## its pack is here (in a browser it is fetched the first time somebody asks; everywhere else it always is)
static func here() -> bool:
	return n > 0 or OutfitPack.fetch("live_body", DIR + "body.json")


static func ready_up() -> void:
	if n > 0:
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "body.json"))
	for b in d["bones"]:
		var i := names.size()
		names.append(b["name"])
		ix[b["name"]] = i
		parent.append(int(b["parent"]))
		rest_p.append(Vector3(b["pos"][0], b["pos"][1], b["pos"][2]))
		var q: Array = b["rot"]
		rest_q.append(Quaternion(q[0], q[1], q[2], q[3]).normalized())
		var t := Transform3D(Basis(rest_q[i]), rest_p[i])
		rest_g.append(t if parent[i] < 0 else rest_g[parent[i]] * t)
	n = names.size()
	moves = d["moves"]
	pieces = d["pieces"]
	var r: Array = d["root"]
	for i in r.size() / 3:
		root_at.append(Vector3(r[i * 3], r[i * 3 + 1], r[i * 3 + 2]))
	poses = FileAccess.get_file_as_bytes(DIR + "poses.bin").decompress(int(d["pose_bytes"]), FileAccess.COMPRESSION_DEFLATE).to_vector4_array()


## a piece as a mesh, ready to hang on any skeleton built by LiveBody. `far` = its plain make, a quarter of the corners,
## for a crowd or the view zoomed out. `hide`, `top` = the parts something worn over it covers (Wardrobe.hidden): left out
static func mesh(piece: String, far := false, hide := 0, top := 0.0) -> ArrayMesh:
	var key := "%s%s_%x_%.2f" % [piece, "_far" if far else "", hide, top if hide != 0 else 0.0]
	if _mesh.has(key):
		return _mesh[key]
	var a := _arrays(piece, far)
	if hide != 0:
		var c: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
		var ix_: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var gone := PackedByteArray()
		gone.resize(c.size() / 4)
		for i in gone.size():
			gone[i] = 1 if (hide >> (int(round(c[i * 4 + 3] * 255.0)) / 16)) & 1 == 1 and c[i * 4 + 2] * 1.95 < top else 0
		var left := PackedInt32Array()
		for i in range(0, ix_.size(), 3):
			if gone[ix_[i]] + gone[ix_[i + 1]] + gone[ix_[i + 2]] < 3:
				left.append(ix_[i])
				left.append(ix_[i + 1])
				left.append(ix_[i + 2])
		if left.is_empty():
			left = PackedInt32Array([0, 0, 0])
		a = a.duplicate()
		a[Mesh.ARRAY_INDEX] = left
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	m.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	_mesh[key] = m
	return m


static func _arrays(piece: String, far: bool) -> Array:
	var v := int(pieces[piece]["far"][0] if far else pieces[piece]["verts"])
	var f := FileAccess.get_file_as_bytes(DIR + piece + ("_far" if far else "") + ".bin").decompress(int(pieces[piece]["far"][1] if far else pieces[piece]["bytes"]), FileAccess.COMPRESSION_DEFLATE)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var o := 0
	a[Mesh.ARRAY_VERTEX] = f.slice(o, o + v * 12).to_vector3_array()
	o += v * 12
	a[Mesh.ARRAY_NORMAL] = f.slice(o, o + v * 12).to_vector3_array()
	o += v * 12
	a[Mesh.ARRAY_CUSTOM0] = f.slice(o, o + v * 16).to_float32_array()
	o += v * 16
	a[Mesh.ARRAY_CUSTOM1] = f.slice(o, o + v * 16).to_float32_array()
	o += v * 16
	a[Mesh.ARRAY_BONES] = f.slice(o, o + v * 16).to_int32_array()
	o += v * 16
	a[Mesh.ARRAY_WEIGHTS] = f.slice(o, o + v * 16).to_float32_array()
	o += v * 16
	a[Mesh.ARRAY_INDEX] = f.slice(o).to_int32_array()
	return a


## where a piece's loose strips hang at rest: [strip][joint 0..3], or [] when nothing on it is loose
static func strips(piece: String, kind: String) -> Array:
	var c: Dictionary = pieces[piece].get("chains", {})
	if not c.has(kind):
		return []
	var out := []
	for s in c[kind]:
		var l := PackedVector3Array()
		for p in s:
			l.append(Vector3(p[0], p[1], p[2]))
		out.append(l)
	return out


static func skin(piece: String) -> Skin:
	if _skin.has(piece):
		return _skin[piece]
	var s := Skin.new()
	for i in n:
		s.add_bind(i, (rest_g[i] as Transform3D).affine_inverse())
	for kind in CHAINS:
		var c := strips(piece, kind)
		for i in STRIPS:
			for j in 3:
				s.add_bind(n + int(CHAINS[kind]) + i * 3 + j, Transform3D(Basis(), -c[i][j]) if not c.is_empty() else Transform3D())
	_skin[piece] = s
	return s
