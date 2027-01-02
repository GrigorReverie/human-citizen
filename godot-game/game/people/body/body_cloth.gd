class_name BodyCloth
extends RefCounted
## The loose part of a coat or a cape: ten strips of three joints that hang, swing with his steps, fly with the wind,
## and rest on his legs and arms instead of going through them.

var kind := ""
var rest: Array = []
var out_p := PackedVector3Array()
var out_q: Array = []
var _p: Array = []                     # world
var _o: Array = []
var _seg: Array = []
var _t := 0.0


func _init(strips: Array, k: String) -> void:
	rest = strips
	kind = k
	out_p.resize(strips.size() * 3)
	for s in strips:
		for j in 3:
			out_q.append(Quaternion.IDENTITY)
		_seg.append([(s[1] - s[0]).length(), (s[2] - s[1]).length(), (s[3] - s[2]).length()])


func step(dt: float, b: LiveBody) -> void:
	_t += dt
	var hub: int = BodyData.ix["spine05" if kind == "tl" else "spine01"]
	var g: Quaternion = b._G[hub]
	var r0: Transform3D = BodyData.rest_g[hub]
	var turn := Basis(Quaternion(Vector3.UP, b._yaw)) * Basis(g) * r0.basis.inverse()
	var at := b._at + b._to_world(b._P[hub])
	var fresh := _p.is_empty()
	var caps := _capsules(b)
	var w := b.wind * (0.85 + 0.35 * sin(_t * 3.1) + 0.2 * sin(_t * 7.7)) - b._vel * 0.9
	var flow := w.length()
	var back := Basis(Vector3.UP, -b._yaw)
	for i in rest.size():
		var s: PackedVector3Array = rest[i]
		var home := PackedVector3Array()
		for j in 4:
			home.append(at + turn * (s[j] - r0.origin))
		if fresh:
			_p.append(home.duplicate())
			_o.append(home.duplicate())
		var p: PackedVector3Array = _p[i]
		var o: PackedVector3Array = _o[i]
		if (p[0] - home[0]).length() > 1.5:
			p = home.duplicate()
			o = home.duplicate()
		p[0] = home[0]
		var out := (home[3] - at)
		out.y = 0.0
		out = out.normalized()
		for j in range(1, 4):
			var v := (p[j] - o[j]) * 0.90
			o[j] = p[j]
			# wind pushes what faces it and lifts what trails; a flutter runs down the cloth
			var side := out.dot(w / maxf(flow, 0.01))
			var push := w * (0.35 + 0.65 * absf(side)) * 1.9
			push.y += flow * flow * 0.035 * maxf(side, 0.0)
			push += out * sin(_t * (9.0 + flow * 0.5) - j * 1.3 + i * 2.1) * flow * 0.45
			p[j] += v + (push.limit_length(34.0) + Vector3(0, -9.8, 0)) * dt * dt
			p[j] = p[j].lerp(home[j], 1.0 - exp(-dt * (2.2 if kind == "tl" else 3.0) / j))      # the cut of the cloth
		for it in 3:
			for j in range(1, 4):
				var d := p[j] - p[j - 1]
				p[j] = p[j - 1] + d.normalized() * _seg[i][j - 1]
				for c in caps:
					var a: Vector3 = c[0]
					var ab: Vector3 = c[1]
					var q := a + ab * clampf((p[j] - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
					var e := p[j] - q
					var l := e.length()
					if l < float(c[2]) and l > 0.0001:
						p[j] = q + e / l * float(c[2])
				var gy := b.height(p[j].x, p[j].z) + 0.03
				if p[j].y < gy:
					p[j].y = gy
		_p[i] = p
		_o[i] = o
		for j in 3:
			var was := turn * (s[j + 1] - s[j])
			var q2 := b._arc(was, p[j + 1] - p[j])
			out_p[i * 3 + j] = back * (p[j] - b._at)
			out_q[i * 3 + j] = (Quaternion(back) * q2 * Quaternion(turn.orthonormalized())).normalized()


func _capsules(b: LiveBody) -> Array:
	var c := []
	var pad := 0.035
	if kind == "tl":
		for l in b._leg:
			c.append(_cap(b, l[0], l[2], 0.100 + pad))
			c.append(_cap(b, l[2], l[4], 0.075 + pad))
	else:
		for a in b._arm:
			c.append(_cap(b, a[1], a[3], 0.085 + pad))
			c.append(_cap(b, a[3], a[5], 0.065 + pad))
		c.append(_cap(b, b._sp[0], b._sp[3], 0.17 + pad))
	return c


func _cap(b: LiveBody, i: int, j: int, r: float) -> Array:
	var p := b._at + b._to_world(b._P[i])
	return [p, b._at + b._to_world(b._P[j]) - p, r]
