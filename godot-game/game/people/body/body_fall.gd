class_name BodyFall
extends RefCounted
## Falling: for a moment he is only weight. Fifteen points held together at his own measures drop, hit the ground, steps
## and crates as they are, and the joints follow them, so no two falls look alike.

const N := ["head", "neck01", "spine01", "root", "upperarm01.L", "lowerarm01.L", "wrist.L", "upperarm01.R", "lowerarm01.R", "wrist.R",
	"upperleg01.L", "lowerleg01.L", "foot.L", "upperleg01.R", "lowerleg01.R", "foot.R"]
const R := [0.11, 0.07, 0.15, 0.13, 0.08, 0.055, 0.045, 0.08, 0.055, 0.045, 0.10, 0.07, 0.055, 0.10, 0.07, 0.055]
const LINKS := [[0, 1], [1, 2], [2, 3], [2, 4], [2, 7], [4, 7], [1, 4], [1, 7], [4, 5], [5, 6], [7, 8], [8, 9], [3, 10], [3, 13], [10, 13], [10, 11], [11, 12], [13, 14], [14, 15], [2, 10], [2, 13], [4, 10], [7, 13], [0, 2], [4, 13], [7, 10]]
## never nearer than this (a knee or an elbow does not fold through, the legs do not cross into each other)
const APART := [[10, 12, 0.42], [13, 15, 0.42], [4, 6, 0.22], [7, 9, 0.22], [11, 14, 0.16], [12, 15, 0.15], [6, 3, 0.20], [9, 3, 0.20], [0, 3, 0.52], [11, 2, 0.36], [14, 2, 0.36]]

var still := 0.0
var _p := PackedVector3Array()
var _o := PackedVector3Array()
var _len := PackedFloat32Array()
var _rel := {}
var _dir0 := {}
var _b: LiveBody
var _age := 0.0
var _g0: Array = []


func start(b: LiveBody, v: Vector3) -> void:
	_b = b
	for i in N.size():
		_p.append(b._at + b._to_world(b._P[BodyData.ix[N[i]]]))
	for l in LINKS:
		_len.append((_p[l[0]] - _p[l[1]]).length())
	var q := Quaternion(Vector3.UP, b._yaw)
	for g in b._G:
		_g0.append(q * (g as Quaternion))
	_rel["hip"] = _hip_frame().inverse()
	_rel["chest"] = _chest_frame().inverse()
	for s in _segs():
		_dir0[s[0]] = _p[s[2]] - _p[s[1]]
	# the push takes the top of him, his feet stay behind
	for i in _p.size():
		var h := clampf((_p[i].y - b._at.y) / 1.6, 0.0, 1.1)
		var jit := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.5
		_o.append(_p[i] - (v * (0.25 + 0.95 * h) + jit) * (1.0 / 60.0))


func kick(v: Vector3) -> void:
	still = 0.0
	for i in _p.size():
		_o[i] -= v * randf_range(0.6, 1.1) / 60.0


func _segs() -> Array:
	return [["a0", 4, 5], ["b0", 5, 6], ["a1", 7, 8], ["b1", 8, 9], ["t0", 10, 11], ["s0", 11, 12], ["t1", 13, 14], ["s1", 14, 15], ["h", 1, 0]]


func _hip_frame() -> Quaternion:
	var x := (_p[10] - _p[13]).normalized()
	var y := (_p[2] - _p[3]).normalized()
	var z := x.cross(y).normalized()
	return Basis(y.cross(z).normalized(), y, z).orthonormalized().get_rotation_quaternion()


func _chest_frame() -> Quaternion:
	var x := (_p[4] - _p[7]).normalized()
	var y := (_p[1] - _p[3]).normalized()
	var z := x.cross(y).normalized()
	return Basis(y.cross(z).normalized(), y, z).orthonormalized().get_rotation_quaternion()


func on_back() -> bool:
	return (_chest_frame() * Vector3(0, 0, 1)).y > 0.0


func step(dt: float) -> void:
	_age += dt
	var h := 1.0 / 60.0
	var n := clampi(roundi(dt / h), 1, 3)
	var fast := 0.0
	for s in n:
		for i in _p.size():
			var v := (_p[i] - _o[i])
			v = v.limit_length(0.25) * 0.992
			_o[i] = _p[i]
			_p[i] += v + Vector3(0, -9.8 * h * h, 0)
		# he does not go down like a sack: arms come out, knees and hips stiffen a little while there is time
		if _age < 0.45:
			for k in [6, 9]:
				var out := _p[k] - _p[2]
				out.y = minf(out.y, 0.0) - 0.15
				_p[k] += out.normalized() * 0.010
		# the knees go first: nobody falls like a plank
		if _age < 0.5:
			var fw := _hip_frame() * Vector3(0, 0, 1)
			var give := 0.010 * (1.0 - _age / 0.5)
			for k in [11, 14]:
				_p[k] += fw * give * (1.0 if k == 11 else 0.7)
			_p[3].y -= give * 0.9
		for it in 5:
			for l in LINKS.size():
				var a: int = LINKS[l][0]
				var c: int = LINKS[l][1]
				var d := _p[c] - _p[a]
				var e := (d.length() - _len[l]) / maxf(d.length(), 0.001) * 0.5
				_p[a] += d * e
				_p[c] -= d * e
			for l in APART:
				var d := _p[l[1]] - _p[l[0]]
				var ln := maxf(d.length(), 0.001)
				if ln < float(l[2]):
					var e := (ln - float(l[2])) / ln * 0.5
					_p[l[0]] += d * e
					_p[l[1]] -= d * e
			# knees bend forward, elbows back
			var hz := _hip_frame() * Vector3(0, 0, 1)
			for k in [[10, 11, 12], [13, 14, 15]]:
				var mid := (_p[k[0]] + _p[k[2]]) * 0.5
				var s2 := (_p[k[1]] - mid).dot(hz)
				if s2 < 0.015:
					_p[k[1]] += hz * (0.015 - s2) * 0.6
					_p[k[0]] -= hz * (0.015 - s2) * 0.2
					_p[k[2]] -= hz * (0.015 - s2) * 0.2
			for i in _p.size():
				_meet(i)
		for i in _p.size():
			fast = maxf(fast, (_p[i] - _o[i]).length() / h)
	still = still + dt if fast < 0.55 or _age > 2.6 else 0.0


## the ground with its steps, and what stands on it
func _meet(i: int) -> void:
	var r: float = R[i]
	var p := _p[i]
	var gy := _b.height(p.x, p.z)
	if p.y < gy + r:
		var deep := gy + r - p.y
		var was := _o[i]
		var gw := _b.height(was.x, was.z)
		if deep > 0.16 and gy - gw > 0.12:            # the side of a step or a crate, not its top
			p.x = was.x
			p.z = was.z
			p.y = maxf(p.y, gw + r)
			_o[i] = Vector3(p.x, _o[i].y, p.z)
		else:
			p.y = gy + r
			var f := lerpf(0.55, 0.06, _b.slick)
			_o[i].x = lerpf(_o[i].x, p.x, f)
			_o[i].z = lerpf(_o[i].z, p.z, f)
			_o[i].y = lerpf(_o[i].y, p.y, 0.85)
		_p[i] = p
	if _b.near.is_valid() and (i == 0 or i == 2 or i == 3 or i == 12 or i == 15):
		for o in _b.near.call(Vector2(p.x, p.z), r + 0.02):
			if p.y < _b._at.y + float(o[1]):
				var q: Vector2 = o[0]
				var d := Vector2(p.x, p.z) - q
				if d.length() > 0.001 and d.length() < r:
					var k := q + d.normalized() * r
					_p[i].x = k.x
					_p[i].z = k.y


## the joints after the points
func pose(b: LiveBody) -> void:
	var inv := Quaternion(Vector3.UP, -b._yaw)
	var hip := _hip_frame() * (_rel["hip"] as Quaternion)
	var chest := _chest_frame() * (_rel["chest"] as Quaternion)
	var turn := {}
	for s in _segs():
		turn[s[0]] = b._arc(chest * (_dir0[s[0]] as Vector3) if s[0] in ["a0", "b0", "a1", "b1", "h"] else hip * (_dir0[s[0]] as Vector3), _p[s[2]] - _p[s[1]])
	var ix: Dictionary = BodyData.ix
	for i in BodyData.n:
		var nm: String = BodyData.names[i]
		var g: Quaternion = _g0[i]
		var side := "0" if nm.ends_with(".L") else "1"
		var q := chest
		if nm.begins_with("root") or nm.begins_with("pelvis"):
			q = hip
		elif nm.begins_with("spine"):
			q = hip.slerp(chest, clampf((5.0 - float(nm.substr(6, 1))) / 3.0, 0.0, 1.0))
		elif nm.begins_with("upperleg"):
			q = (turn["t" + side] as Quaternion) * hip
		elif nm.begins_with("lowerleg") or nm.begins_with("foot") or nm.begins_with("toe"):
			q = (turn["s" + side] as Quaternion) * hip
		elif nm.begins_with("upperarm"):
			q = (turn["a" + side] as Quaternion) * chest
		elif nm.begins_with("lowerarm") or nm.begins_with("wrist") or nm.begins_with("finger"):
			q = (turn["b" + side] as Quaternion) * chest
		elif nm.begins_with("neck") or nm.begins_with("head") or nm.begins_with("jaw"):
			q = (turn["h"] as Quaternion) * chest
		b._G[i] = (inv * q * g).normalized()
	b._root = inv * (_p[3] - b._at)
	for i in BodyData.n:
		var p := BodyData.parent[i]
		if p < 0:
			b._L[i] = b._G[i]
			b._P[i] = b._root
		else:
			b._L[i] = ((b._G[p] as Quaternion).inverse() * (b._G[i] as Quaternion)).normalized()
			b._P[i] = b._P[p] + (b._G[p] as Quaternion) * BodyData.rest_p[i]
	if ix.is_empty():
		pass
