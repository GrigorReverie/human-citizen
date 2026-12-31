class_name SeePast
extends RefCounted
## Grigor 12-31, behind a block on the city street: "When I go behind a building like this, the building should go away so I
## can see the alley and road". A building between him and the camera gives way: it dissolves down to a low line of wall,
## so its plan still reads on the ground, and comes back once he is out from behind it. The blocks beside it that hide the
## alley round him go with it. Its shadow stays, and it stays solid.
## Any street or town can use it: add() each building, tick() every frame, mats = the materials its pictures are drawn with.

const MOST := 6                     # as many as the shader takes (piece_body, gone)
const OPEN_S := 0.35
var stub := 0.45                    # m of wall left standing (0 where the place lays the opened house down itself, AlleyKit.cut)
var lean := 0.0                     # m left standing of what leans on its walls (0 = it all stays, as in a town without alleys)
const ROUND := [2.5, 5.0]           # m round him that should be in view too, once something hides him

var mats: Array = []
var boxes: Array = []               # [x0, z0, x1, z1, y0, y1, px, pz, k]
var off := false
var _t := 0.0
var _want := {}
var _live := false


func add(p: Vector3, w: float, d: float, h: float) -> void:
	boxes.append([p.x - w * 0.5, p.z - d * 0.5, p.x + w * 0.5, p.z + d * 0.5, p.y, p.y + h, p.x, p.z, 0.0])


## does the line from a towards the camera (c) pass through this box?
static func hides(b: Array, a: Vector3, c: Vector3, grow := 0.0) -> bool:
	var t0 := 0.0
	var t1 := 200.0
	for i in 3:
		var lo: float = [b[0], b[4], b[1]][i] - grow
		var hi: float = [b[2], b[5], b[3]][i] + grow
		var o: float = a[i]
		var d: float = c[i]
		if absf(d) < 0.0001:
			if o < lo or o > hi:
				return false
			continue
		var u := (lo - o) / d
		var v := (hi - o) / d
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	return t1 > t0


func _inside(x: float, z: float) -> bool:
	for b in boxes:
		if x > b[0] and x < b[2] and z > b[1] and z < b[3]:
			return true
	return false


## has what leans on a wall here (p) gone down with its house?
func leant(p: Vector3, him: Vector3) -> bool:
	for b in boxes:
		if b[8] > 0.4 and lean > 0.0 and p.x > b[0] - 1.2 and p.x < b[2] + 1.2 and p.z > b[1] - 1.2 and p.z < b[3] + 1.2:
			return Vector2(p.x - him.x, p.z - him.z).length() > 4.75
	return false


func tick(dt: float, at: Vector3, to_cam: Vector3, on := true) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 0.12
		_want.clear()
		if on and not off:
			for i in boxes.size():
				# (once it has gone he has to be a good step clear of it before it comes back: no flicker at a corner)
				if hides(boxes[i], at + Vector3(0, 0.6, 0), to_cam, 1.1 if boxes[i][8] > 0.0 else 0.35):
					_want[i] = true
			if not _want.is_empty():
				for r in ROUND:
					for k in 8:
						var q := at + Vector3(cos(k * PI / 4.0), 0.0, sin(k * PI / 4.0)) * float(r) + Vector3(0, 0.3, 0)
						if _inside(q.x, q.z):
							continue
						for i in boxes.size():
							if not _want.has(i) and hides(boxes[i], q, to_cam):
								_want[i] = true
	if _want.is_empty() and not _live:
		return
	var out: Array = []
	var half: Array = []
	for i in boxes.size():
		boxes[i][8] = move_toward(boxes[i][8], 1.05 if _want.has(i) else 0.0, dt / OPEN_S)
		if boxes[i][8] > 0.0 and out.size() < MOST:
			out.append(Vector4(boxes[i][6], boxes[i][7], boxes[i][8], stub))
			half.append(Vector4((boxes[i][2] - boxes[i][0]) * 0.5, (boxes[i][3] - boxes[i][1]) * 0.5, lean, 0.0))
	_live = not out.is_empty()
	while out.size() < MOST:
		out.append(Vector4.ZERO)
		half.append(Vector4.ZERO)
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("gone", PackedVector4Array(out))
		(m as ShaderMaterial).set_shader_parameter("gone_b", PackedVector4Array(half))
		(m as ShaderMaterial).set_shader_parameter("gone_him", Vector2(at.x, at.z))
