class_name SeePast
extends RefCounted
## Grigor 12-31, behind a block on the city street: "When I go behind a building like this, the building should go away so I
## can see the alley and road", and later: "I want them to only become transparent when I'm behind them, not when I'm in the
## alley or anything like that. It's just when they're obstructing the captain". So a building gives way only while it stands
## between him and the camera, never for what is round him: it dissolves down to a low line of wall, so its plan still reads
## on the ground, and comes back as soon as all of him is in view. Its shadow stays, and it stays solid.
## Any street or town can use it: add() each building, tick() every frame, mats = the materials its pictures are drawn with.

const MOST := 6                     # as many as the shader takes (piece_body, gone)
const OPEN_S := 0.35
var stub := 0.45                    # m of wall left standing (0 where the place lays the opened house down itself, AlleyKit.cut)
var lean := 0.0                     # m left standing of what leans on its walls (0 = it all stays, as in a town without alleys)
const WAIST := 0.55                 # covered up to here he is hidden, and what covers him gives way ...
const PARAPET := 0.45               # the low wall round a flat roof
const HUT := 3.5                     # m above its roof that something on it can still reach
const BODY := [Vector2(0, 0.15), Vector2(0, 1.0), Vector2(0, 1.75), Vector2(-0.35, 1.0), Vector2(0.35, 1.0)]     # ... until it covers none of these (m to his side as the camera sees him, m up): no flicker at a corner

var mats: Array = []
var boxes: Array = []               # [x0, z0, x1, z1, y0, y1, px, pz, k]
var off := false
var _tops: Array = []               # with each box: [picture, m at full white, m wide and deep] or null
var _imgs := {}
var _t := 0.0
var _want := {}
var _live := false


## h = its roof (a wall of PARAPET round it). top = the piece's height picture (its "top"), so the hut on the roof counts too, and an open roof does not
func add(p: Vector3, w: float, d: float, h: float, top := {}) -> void:
	boxes.append([p.x - w * 0.5, p.z - d * 0.5, p.x + w * 0.5, p.z + d * 0.5, p.y, p.y + h + PARAPET, p.x, p.z, 0.0])
	if top.is_empty():
		_tops.append(null)
		return
	var path: String = top["img"]
	if not _imgs.has(path):
		var im := (load(path) as Texture2D).get_image()
		im.convert(Image.FORMAT_RGB8)
		_imgs[path] = im
	_tops.append([_imgs[path], float(top["range"]), Vector2(top["size"][0], top["size"][1])])


## does this building stand between a and the camera?
func covers(i: int, a: Vector3, c: Vector3) -> bool:
	if hides(boxes[i], a, c):
		return true
	if _tops[i] == null:
		return false
	# over its roof: through the hut, the tank ... a wire or a pole is not enough
	var b: Array = boxes[i]
	var im: Image = _tops[i][0]
	var up: float = c.y / maxf(Vector2(c.x, c.z).length(), 0.01)
	var way := Vector2(c.x, c.z).normalized()
	var n := 0
	var t := maxf((b[5] - a.y) / maxf(up, 0.05), 0.0)
	var end := t + HUT / maxf(up, 0.05)
	while t < end:
		var x := a.x + way.x * t
		var z := a.z + way.y * t
		if x > b[0] and x < b[2] and z > b[1] and z < b[3]:
			var px := Vector2i(int(((x - b[6]) / _tops[i][2].x + 0.5) * im.get_width()), int(((z - b[7]) / _tops[i][2].y + 0.5) * im.get_height()))
			if b[4] + im.get_pixel(clampi(px.x, 0, im.get_width() - 1), clampi(px.y, 0, im.get_height() - 1)).r * float(_tops[i][1]) > a.y + up * t:
				n += 1
				if n > 3:
					return true
		t += 0.2
	return false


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


func _any(i: int, at: Vector3, to_cam: Vector3) -> bool:
	var side := Vector3(to_cam.z, 0.0, -to_cam.x).normalized()
	return BODY.any(func(q): return covers(i, at + side * q.x + Vector3(0, q.y, 0), to_cam))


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
				if covers(i, at + Vector3(0, WAIST, 0), to_cam) or boxes[i][8] > 0.0 and _any(i, at, to_cam):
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
