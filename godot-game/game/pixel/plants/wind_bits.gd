class_name WindBits
extends MultiMeshInstance3D
## What the wind carries past (01-01, Grigor: "I don't see leaves flying around ... There needs to be a bit more things going
## around if it is because of the wind"): leaves come off the very trees in the picture when a gust goes through them, in those
## trees' colours; sand runs over the desert, powder over the snow, straw and seeds over the grass. What a land has is LAND,
## what a tree sheds is TREE. The harder it blows, the more there is and the faster it goes; the same gusts bend the trees
## (shaders/tree_sway.gdshaderinc). Here only: when and where the next one starts. Link bits=0 = none.

## 01-01, Grigor, once it was in: "wind effects are a little too large and too many": about half as many as at first, two thirds the size
const MOST := 320
const VIEW := Vector2(95.0, 130.0)          # seen from higher up (m of view) they thin out and are gone

## what a tree lets go: its leaves' two colours; "needle" = thin ones, "powder" = snow off its branches. None = nothing
const TREE := {
	"birch": ["8f9a4e", "c2a748"], "spruce": ["6b5a3c", "53604a", "needle"], "pine": ["7d6440", "62684c", "needle"],
	"acacia": ["929464", "b39c52"], "de_ironwood": ["8a9255", "a89553"], "cn_juniper": ["5e6c4e", "7a6a48", "needle"],
	"hi_rowan": ["7d8a45", "b8642e"], "fo_oak": ["6f8a3a", "b08a3c"], "fo_rust": ["b46f2e", "d08a3a"],
	"fo_fir": ["4f6d4a", "6e5d40", "needle"], "fo_sapling": ["7c9a45", "a7a04a"], "gr_umbrella": ["7f8740", "a8964a"],
	"gr_baobab": ["8d8a55", "a8894f"], "we_cypress": ["63774a", "9a8a4c"], "we_willow": ["8a9a4c", "b5a850"],
	"co_palm": ["7c9140", "a89a55", "needle"], "co_palm_short": ["7c9140", "a89a55", "needle"],
	"ju_kapok": ["6f9540", "a3a444"], "ju_broad": ["5f8f38", "93a83e"], "ju_bamboo": ["8ba048", "b8a850", "needle"],
	"ju_treefern": ["6f9a40", "93a83e"], "ju_banana": ["7fa843", "b0a84a"],
	"sno_spruce_a": ["dfeaf6", "f2f7fc", "powder"], "sno_spruce_b": ["dfeaf6", "f2f7fc", "powder"], "sno_spruce_c": ["dfeaf6", "f2f7fc", "powder"],
	"sno_birch_a": ["dfeaf6", "f2f7fc", "powder"], "sno_birch_b": ["dfeaf6", "f2f7fc", "powder"], "sno_sapling": ["dfeaf6", "f2f7fc", "powder"],
}
## what runs or floats over the open ground of a land: [what, colours, how much]. run = along the ground in threads,
## straw = thin dry bits, seed = a pale dot afloat ("home" is the desert round Halden)
const LAND := {
	"home": [["run", ["f8deae", "f0cc94"], 1.0], ["straw", ["cdb06a", "a88a50"], 0.35]],
	"desert": [["run", ["f8deae", "f0cc94"], 1.0], ["straw", ["cdb06a", "a88a50"], 0.35]],
	"dunes": [["run", ["f4d7a2", "e9c48a"], 1.5]],
	"canyon": [["run", ["dd9a68", "cc8454"], 1.0], ["straw", ["c79a5c", "9c7448"], 0.3]],
	"salt": [["run", ["f6f3ec", "e6e4de"], 1.1]],
	"coast": [["run", ["f0dcb0", "e2c996"], 0.7]],
	"snow": [["run", ["f4f9ff", "dce9f6"], 1.5], ["seed", ["f6faff", "e2edf8"], 0.5]],
	"high": [["straw", ["b9ad6a", "94925a"], 0.6], ["seed", ["dcd6b4", "c8c49c"], 0.3]],
	"grass": [["straw", ["dcc26a", "b8a050"], 0.8], ["seed", ["dcd4ac", "ccc490"], 0.35]],
	"forest": [["seed", ["ccd0a0", "b8c488"], 0.2]],
	"jungle": [["seed", ["d8dcae", "c2d494"], 0.2]],
	"wetland": [["seed", ["d4d2b4", "c0c49c"], 0.5]],
	"lava": [["seed", ["4a4446", "6a6264"], 1.4], ["run", ["5c5254", "463e40"], 0.6]],
}

var main
var mat: ShaderMaterial
var shares := {}                     # the lands round here and their shares (V3Mood.lands); empty = by itself
var _next := 0
var _ends := PackedFloat32Array()
var _trees := {}                     # a chunk of pieces -> its trees: [id, x, y, z, height]
var _of := {}                        # ... and which laying of it that was
var _near: Array = []
var _look_t := 0.0
var _due_tree := 0.0
var _due_land := 0.0
var _last := 0.0
var _rng := RandomNumberGenerator.new()


func setup(m) -> void:
	main = m
	name = "WindBits"
	mat = ShaderMaterial.new()
	mat.shader = load("res://pixel/plants/wind_bits.gdshader")
	mat.render_priority = 108                 # with the long grass: after his ghost, under the storm
	material_override = mat
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
		st.set_uv(Vector2(c.x, 1.0 - c.y))
		st.add_vertex(Vector3(c.x - 0.5, c.y - 0.5, 0.0))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = st.commit()
	multimesh.instance_count = MOST
	_ends.resize(MOST)
	_ends.fill(-1.0)
	for i in MOST:
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-150000, -500, -150000), Vector3(300000, 3000, 300000))


## how many are on their way
func alive() -> int:
	var n := 0
	for e in _ends:
		n += 1 if e > _last else 0
	return n


## as wind_gust in shaders/tree_sway.gdshaderinc (change both)
static func gust(x: float, z: float, t: float, dir: Vector2) -> float:
	var along := x * dir.x + z * dir.y
	var over := z * dir.x - x * dir.y
	return smoothstep(-0.25, 1.0, sin(along * 0.17 - t * 1.5 + 1.5 * sin(over * 0.08 + t * 0.19) + 0.7 * sin(along * 0.05 - t * 0.31)))


## every picture: focus = the ground point in its middle, view = metres of its height, aspect = width / height; wind as the
## plants have it, t = the wind's clock; busy = nothing blows here (a cave, a ship's rooms); flying = seen from the ship: no
## new ones start, those on their way end (01-02, Grigor, over the forest: "Don’t need to see leafs flying around")
func follow(focus: Vector2, view: float, aspect: float, wind: Vector4, t: float, delta: float, busy: bool, flying := false) -> void:
	if t < _last:
		_ends.fill(-1.0)               # (the clock began again)
	_last = t
	var thin := 1.0 - smoothstep(VIEW.x, VIEW.y, view)
	visible = not busy and thin > 0.0
	if not visible or flying:
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.6
		_look(focus, view, aspect)
	var k := clampf((wind.z - 0.12) / 0.9, 0.0, 1.0)             # 0 still .. 1 a storm
	var wide := clampf(view / 40.0, 0.5, 1.8)                     # (more land in the picture, more of it)
	var dir := Vector2(wind.x, wind.y)
	_due_tree = minf(_due_tree + delta * thin * lerpf(12.0, 46.0, k) * minf(_near.size() / 5.0, 1.0) * wide, 6.0)
	_due_land = minf(_due_land + delta * thin * lerpf(9.0, 20.0, k) * wide, 4.0)
	while _due_tree >= 1.0:
		_due_tree -= 1.0
		for go in 5:                            # a gust is asked for: between gusts few come down
			var e: Array = _near[_rng.randi() % _near.size()]
			if _rng.randf() < 0.06 + 0.94 * gust(e[1], e[3], t, dir):
				_leaf(e, wind, t)
				break
	while _due_land >= 1.0:
		_due_land -= 1.0
		var p := focus + _spot(view, aspect) - dir * 4.0
		if _rng.randf() < 0.05 + 0.95 * gust(p.x, p.y, t, dir):
			_open(p, wind, t, k)


## a place in the picture, as far from its middle on the ground
func _spot(view: float, aspect: float) -> Vector2:
	return LongGrass.RIGHT * _rng.randf_range(-0.6, 0.6) * view * aspect + LongGrass.UP * _rng.randf_range(-0.6, 0.6) * view / 0.82


## the trees in and just outside the picture (each chunk of pieces is gone through once, two at most at a time)
func _look(focus: Vector2, view: float, aspect: float) -> void:
	var obs: Dictionary = main.pieces.obs
	var fresh := 2
	for key in _trees.keys():
		if not obs.has(key):
			_trees.erase(key)
			_of.erase(key)
	_near.clear()
	var wx := view * aspect * 0.5 + 9.0
	var wy := view / 0.82 * 0.5 + 9.0
	for key in obs:
		if key is Vector2i and ((Vector2(key) + Vector2(0.5, 0.5)) * ValleyScatter.CH).distance_to(focus) > view + ValleyScatter.CH:
			continue
		var list: Array = obs[key]
		if not _of.has(key) or _of[key] != list.size():
			if fresh <= 0:
				continue
			fresh -= 1
			_of[key] = list.size()
			var mine := []
			for o in list:
				if TREE.has(o[0]):
					mine.append([o[0], o[1].x, o[1].y, o[1].z, float(main.pieces.piece(o[0]).get("height_m", 8.0)) * float(o[2])])
			_trees[key] = mine
		for e in _trees[key]:
			var d := Vector2(e[1], e[3]) - focus
			if absf(d.dot(LongGrass.RIGHT)) < wx and absf(d.dot(LongGrass.UP) + e[4] * 0.35) < wy:
				_near.append(e)


func _leaf(e: Array, wind: Vector4, t: float) -> void:
	var what: Array = TREE[e[0]]
	var high: float = e[4]
	var r := minf(high * 0.22, 4.5)
	var a := _rng.randf() * TAU
	var far := r * sqrt(_rng.randf())
	var h := high * _rng.randf_range(0.42, 0.88)
	var speed := lerpf(1.3, 7.0, clampf(wind.z, 0.0, 1.2) / 1.2) * _rng.randf_range(0.8, 1.25)
	var c := Color(what[0]).lerp(Color(what[1]), sqrt(_rng.randf())).lightened(0.16)
	# (on the side of the crown that is seen: what comes off behind it never shows)
	var at := Vector3(e[1] + cos(a) * far - LongGrass.UP.x * r * 1.3, e[2], e[3] + sin(a) * far - LongGrass.UP.y * r * 1.3)
	if what.size() > 2 and what[2] == "powder":
		for i in 2:
			_put(2.0, at + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)), h + _rng.randf_range(-0.5, 0.5), speed, _rng.randf_range(0.08, 0.16), _rng.randf_range(2.0, 3.4), c, wind, t)
		return
	_put(0.0, at, h, speed, _rng.randf_range(0.19, 0.30) * (0.75 if what.size() > 2 else 1.0), 2.6 + h / 1.9, c, wind, t)


func _open(p: Vector2, wind: Vector4, t: float, k: float) -> void:
	var all: Dictionary = shares if not shares.is_empty() else {"home": 1.0}
	var sum := 0.0
	for id in all:
		for w in LAND.get(id, []):
			sum += float(all[id]) * float(w[2])
	var whole := 0.0
	for id in all:
		whole += float(all[id])
	var roll := _rng.randf() * maxf(sum, whole)
	var what: Array = []
	for id in all:
		for w in LAND.get(id, []):
			roll -= float(all[id]) * float(w[2])
			if roll < 0.0 and what.is_empty():
				what = w
	if what.is_empty():
		return
	var kinds: Color = main.ground.kinds_at(p.x, p.y)
	if kinds.g > 0.02 or kinds.a > 0.5 and what[0] == "run" and k < 0.3:
		return                                  # (water: nothing runs over it)
	var c := Color(what[1][0]).lerp(Color(what[1][1]), _rng.randf())
	var at := Vector3(p.x, main.ground.land_at(p.x, p.y), p.y)
	match what[0]:
		"run":
			# a few threads together, one behind the other
			var speed := lerpf(3.2, 11.0, k)
			for i in 1 + int(k * 3.0) + _rng.randi() % 2:
				var q := at + Vector3(_rng.randf_range(-1.6, 1.6), 0, _rng.randf_range(-1.6, 1.6))
				_put(1.0, q, _rng.randf_range(0.03, 0.10 + 0.5 * k * k), speed * _rng.randf_range(0.85, 1.15), _rng.randf_range(0.6, 1.5 + 1.3 * k), _rng.randf_range(0.9, 1.9), c, wind, t)
		"straw":
			_put(0.0, at, _rng.randf_range(0.2, 0.9 + k), lerpf(1.6, 7.0, k), _rng.randf_range(0.20, 0.33), _rng.randf_range(2.5, 4.5), c, wind, t)
		"seed":
			_put(2.0, at, _rng.randf_range(0.4, 2.4), lerpf(0.8, 5.0, k), _rng.randf_range(0.05, 0.09), _rng.randf_range(3.5, 6.0), c, wind, t)


func _put(what: float, at: Vector3, h: float, speed: float, size: float, life: float, c: Color, wind: Vector4, t: float) -> void:
	if _ends[_next] > t:
		return                                  # (all on their way: the next one waits)
	var g = main.ground
	var way := Vector2(wind.x, wind.y) * speed * (life if what == 1.0 else life - 0.7)
	var mid: float = g.land_at(at.x + way.x * 0.5, at.z + way.y * 0.5) - at.y
	var end: float = g.land_at(at.x + way.x, at.z + way.y) - at.y
	multimesh.set_instance_transform(_next, Transform3D(Basis(Vector3(t, life, _rng.randf()), Vector3(h, speed, size), Vector3(mid, end, what)), at))
	multimesh.set_instance_color(_next, c)
	_ends[_next] = t + life
	_next = (_next + 1) % MOST
