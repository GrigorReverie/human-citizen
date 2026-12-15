class_name StreamFoliage
extends Foliage
## One Foliage face for the streamed planet ground (planet round 3a). Every fine chunk owns a real Foliage (its own
## MultiMeshes, cover map, pixel rule); this node stands in for "the place's foliage" so Cover, Weather, the squad
## intel and the movers keep working unchanged: bushes / blockers are the chunks' records in one list, and the
## queries go to the chunks near the point.

var kids: Array = []                  # [{foliage, rect: Rect2}]
var _off := {}                        # Foliage -> first index of its bushes in `bushes`


func _init() -> void:
	pass                              # no kit load of its own: the chunks load it


func _process(_delta: float) -> void:
	pass


func attach(f: Foliage, rect: Rect2) -> void:
	f.camera = camera
	f.focus = focus
	for m in movers:
		f.add_mover(m)
	kids.append({"foliage": f, "rect": rect})
	_merge()


func detach(f: Foliage) -> void:
	for i in kids.size():
		if kids[i]["foliage"] == f:
			kids.remove_at(i)
			break
	_merge()


func set_view(cam: Camera3D, foc: Node3D) -> void:
	camera = cam
	focus = foc
	for k in kids:
		k["foliage"].camera = cam
		k["foliage"].focus = foc


func add_mover(n: Node3D) -> void:
	movers.append(n)
	for k in kids:
		k["foliage"].add_mover(n)


func _merge() -> void:
	bushes = []
	blockers = []
	_off.clear()
	for k in kids:
		var f: Foliage = k["foliage"]
		_off[f] = bushes.size()
		bushes.append_array(f.bushes)
		blockers.append_array(f.blockers)


func _near_kids(pos: Vector3, r: float) -> Array:
	var out := []
	for k in kids:
		if (k["rect"] as Rect2).grow(r + 3.0).has_point(Vector2(pos.x, pos.z)):
			out.append(k["foliage"])
	return out


func bushes_near(pos: Vector3, radius: float) -> Array:
	var out := []
	for f: Foliage in _near_kids(pos, radius):
		var o: int = _off[f]
		for bi in f.bushes_near(pos, radius):
			out.append(bi + o)
	return out


func shake_at(pos: Vector3, radius: float, amount: float, dir := Vector2.ZERO) -> void:
	for f: Foliage in _near_kids(pos, radius):
		f.shake_at(pos, radius, amount, dir)


func rustle_level(pos: Vector3) -> float:
	var r := 0.0
	for f: Foliage in _near_kids(pos, 0.6):
		r = maxf(r, f.rustle_level(pos))
	return r


func update_lod() -> void:
	pass


func lod_counts() -> Dictionary:
	var full := 0
	var sw := 0
	for k in kids:
		var c: Dictionary = k["foliage"].lod_counts()
		full += int(c["full"])
		sw += int(c["swapped"])
	return {"full": full, "swapped": sw, "ppm": pixels_per_metre()}
