class_name PlantField
extends Node
## Plants that give way and swing back (12-30, Grigor: "The bushes and stuff don't move much when I walk through").
## A wrapped square of N x N cells, CELL metres each, follows the view. Whoever moves (captain, squad, townsfolk, animals,
## the rover) says where it is each frame; the cells it touches lean out of its way and along with it, and once it has
## gone every cell is a spring that swings back a few times and settles. The shaders (pixel/plants/plants.gdshaderinc)
## read one texel per plant, so it costs the same however many people walk. Only moving cells are worked on.

const N := 128
const CELL := 0.5
const REACH := 30.0                # plants further than this from the view's focus don't answer
const MAX := 1.4                   # the biggest lean (PLANT_MAX in the shader)
const K := 165.0                   # the spring: about two swings a second
const DAMP := 4.2                  # ... that die out over a second and a half
const HOLD_K := 260.0              # while someone is in it: led quickly to where they push it
const HOLD_D := 24.0
const MAX_ACTIVE := 700

var on := true
var tex: ImageTexture
var img: Image
var at := Vector2.ZERO
var active := PackedInt32Array()
var _px := PackedFloat32Array()    # lean x, z and its speed, per cell
var _pz := PackedFloat32Array()
var _vx := PackedFloat32Array()
var _vz := PackedFloat32Array()
var _tx := PackedFloat32Array()    # where a body pushes it this frame
var _tz := PackedFloat32Array()
var _held := PackedByteArray()
var _in := PackedByteArray()       # 1 = in `active`
var _bytes := PackedByteArray()
var _last := {}                    # who -> [last point, smoothed speed (m/s), time seen]
var _clock := 0.0


func _ready() -> void:
	name = "PlantField"
	for a in ["_px", "_pz", "_vx", "_vz", "_tx", "_tz"]:
		var f := PackedFloat32Array()
		f.resize(N * N)
		set(a, f)
	_held.resize(N * N)
	_in.resize(N * N)
	_bytes.resize(N * N * 4)
	for i in N * N:
		_bytes[i * 4] = 128
		_bytes[i * 4 + 1] = 128
	img = Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, _bytes)
	tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("plant_field", tex)
	follow(at)


func follow(p: Vector2) -> void:
	at = p
	RenderingServer.global_shader_parameter_set("plant_c", Vector4(p.x, p.y, REACH, 1.0 if on else 0.0))


## somebody on foot (or hoof) is here; call every frame. r = how wide they brush, amp = how hard they push
func walker(who: String, p: Vector2, r := 0.85, amp := 1.0) -> void:
	if not on or p.distance_squared_to(at) > REACH * REACH:
		_last.erase(who)
		return
	var l: Array = _last.get(who, [p, Vector2.ZERO, _clock])
	var dt: float = _clock - float(l[2])
	var v: Vector2 = l[1]
	if dt > 0.0:
		var d: Vector2 = p - l[0]
		if d.length() > 3.0:                 # set down somewhere else
			d = Vector2.ZERO
		v = v.lerp(d / dt, clampf(dt * 12.0, 0.0, 1.0))
	_last[who] = [p, v, _clock]
	touch(p, v, r, amp)


## push the plants round p: outwards, and along with the way it moves (v, m/s)
func touch(p: Vector2, v: Vector2, r: float, amp: float) -> void:
	if not on or p.distance_squared_to(at) > REACH * REACH:
		return
	var sp := v.length()
	var drag := v / sp * minf(sp / 3.5, 1.0) * 0.55 if sp > 0.05 else Vector2.ZERO
	var x0 := floori((p.x - r) / CELL)
	var x1 := floori((p.x + r) / CELL)
	var z0 := floori((p.y - r) / CELL)
	var z1 := floori((p.y + r) / CELL)
	for j in range(z0, z1 + 1):
		for i in range(x0, x1 + 1):
			var d := Vector2((i + 0.5) * CELL, (j + 0.5) * CELL) - p
			var l := d.length()
			if l >= r:
				continue
			var k := amp * minf(1.0, 1.6 * (1.0 - l / r))
			var t := (d / maxf(l, 0.05) * minf(l / 0.25, 1.0) + drag) * k
			var c := (posmod(j, N)) * N + posmod(i, N)
			if _held[c] == 1:                # two people in one bush: the harder push wins
				if t.length_squared() < _tx[c] * _tx[c] + _tz[c] * _tz[c]:
					continue
			_held[c] = 1
			_tx[c] = t.x
			_tz[c] = t.y
			if _in[c] == 0:
				if active.size() >= MAX_ACTIVE:
					_held[c] = 0
					return
				_in[c] = 1
				active.append(c)


func lean_at(p: Vector2) -> Vector2:
	var c := posmod(floori(p.y / CELL), N) * N + posmod(floori(p.x / CELL), N)
	return Vector2(_px[c], _pz[c])


func _process(delta: float) -> void:
	_clock += delta
	if active.is_empty():
		return
	var steps := 2 if delta > 0.022 else 1
	var dt := minf(delta, 0.066) / steps
	var keep := PackedInt32Array()
	for c in active:
		var x := _px[c]
		var z := _pz[c]
		var vx := _vx[c]
		var vz := _vz[c]
		if _held[c] == 1:
			_held[c] = 0
			var tx := _tx[c]
			var tz := _tz[c]
			for s in steps:
				vx += ((tx - x) * HOLD_K - vx * HOLD_D) * dt
				vz += ((tz - z) * HOLD_K - vz * HOLD_D) * dt
				x += vx * dt
				z += vz * dt
			keep.append(c)
		else:
			for s in steps:
				vx += (-x * K - vx * DAMP) * dt
				vz += (-z * K - vz * DAMP) * dt
				x += vx * dt
				z += vz * dt
			if absf(x) + absf(z) < 0.012 and absf(vx) + absf(vz) < 0.12:
				x = 0.0
				z = 0.0
				vx = 0.0
				vz = 0.0
				_in[c] = 0
			else:
				keep.append(c)
		_px[c] = x
		_pz[c] = z
		_vx[c] = vx
		_vz[c] = vz
		var b := c * 4
		_bytes[b] = 128 + int(clampf(x / MAX, -1.0, 1.0) * 127.0)
		_bytes[b + 1] = 128 + int(clampf(z / MAX, -1.0, 1.0) * 127.0)
		_bytes[b + 2] = int(minf((absf(vx) + absf(vz)) * 0.1, 1.0) * 255.0)
	active = keep
	img.set_data(N, N, false, Image.FORMAT_RGBA8, _bytes)
	tex.update(img)
	if _last.size() > 60:
		for w in _last.keys():
			if _clock - float(_last[w][2]) > 5.0:
				_last.erase(w)
