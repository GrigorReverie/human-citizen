class_name PlanetSights
extends RefCounted
## The rivers of a planet and the sights its land has to show (01-01, Grigor: "There should be more unique geological
## places like waterfalls, volcanic places, winding rivers, canyons", "And a lot more. And not just giant wonders. Small
## regular ones too"). Same sums as pixel/planet/sights.gdshaderinc: change both.
##
## Small sights are dealt, not placed: the land is cut into squares of CELL metres, and each square's own number says
## whether something stands there, what (pixel/sights/sights.json: which land has which) and where in it lies the levellest
## spot. Another planet has others without anybody setting them out. Great wonders stand where PlanetRecipe.WORLDS says.
## What a sight looks like is one picture of heights, water and ground (blender/pixel_sights/sights.py makes them); they
## ride in packs of their own, and until those are here the land is plain.

const CELL := 512.0
const ROUND := 1408                              # squares once round the planet (Planet.D / CELL)
const TAB := 32                                  # the table the shader reads: squares each way
const LAYERS := 37
const WONDER_L := 3
const SLOT_L := 19
const SLOTS := LAYERS - SLOT_L
const N := 256
const H0 := -128.0
const HQ := 64.0
const DEEP := 12.0
const DRY := 24.0
const RV_W := 20.0
const CK_W := 6.0
const SEE := 11                                  # squares each way that are worked out round him
const DIR := "res://pixel/sights/"
const PACK := "sights"
## what may stand in a sight's hollows (3 bits for the shader)
const LIQUIDS := ["water", "lava", "spring", "ice", "brine", "mud", "milk", "dry"]

var pl: Planet
var tex: Texture2DArray
var book := {}                                   # sights.json: id -> entry
var wonders := []                                # [{id, name, at (latitude, longitude), size ...}] of this planet
var wonder := {}                                 # the one that is near ({} = none): plus x, z, foot
var on := true
var ready := false
var wild := false                                # he is out on the planet: the pictures are kept ready
const HOME_R := 6000.0                           # metres from home within which no sight can be seen
var changed: Array = []                          # [middle, radius] of land that looks different now: set out again
var _rv := PackedByteArray()                     # rivers, creeks: RG each, N x N
var _ck := PackedByteArray()
var _rv_near := PackedByteArray()                # 1 where any river comes near a texel
var _ck_near := PackedByteArray()
var _cells := {}                                 # true square -> entry ({} = plain)
var _tiles := {}                                 # kind -> its picture's bytes
var _wt := PackedByteArray()                     # the wonder's
var _slot := {}                                  # kind -> layer
var _tab := PackedByteArray()
var _tab_has := {}                               # square in today's numbers -> true: it is in the table
var _dirty := false
var _mid := Vector2i(1 << 30, 0)
var _was := Vector2i.ZERO                        # Planet.origin the table was written for
var _by_land := {}                               # land id -> [[kind, weight] ...]
var _city: Array[Vector2] = []


func _init(planet: Planet) -> void:
	pl = planet
	var im := Image.new()
	im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://pixel/planet/rivers.bin"))
	im.convert(Image.FORMAT_RGB8)
	var b := im.get_data()
	_rv.resize(N * N * 2)
	_ck.resize(N * N * 2)
	for j in N:
		for i in N:
			var o := (j * N * 2 + i) * 3
			var k := (j * N + i) * 2
			_rv[k] = b[o]
			_rv[k + 1] = b[o + 1]
			_ck[k] = b[o + N * 3]
			_ck[k + 1] = b[o + N * 3 + 1]
	_rv_near = _near(_rv)
	_ck_near = _near(_ck)
	_tab.resize(N * N * 4)
	if FileAccess.file_exists(DIR + "sights.json"):
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "sights.json"))
		book = all["sights"]
		for w in PlanetRecipe.WORLDS[pl.id].get("wonders", []):
			if all.get("wonders", {}).has(w["id"]):
				var e: Dictionary = all["wonders"][w["id"]].duplicate()
				e.merge(w, true)
				wonders.append(e)
	for id in book:
		for l in book[id].get("lands", {}):
			if not _by_land.has(l):
				_by_land[l] = []
			_by_land[l].append([id, float(book[id]["lands"][l])])
	for c in PlanetRecipe.WORLDS[pl.id].get("cities", []):
		_city.append(c["at"])
	_book_shelf(false)


## room for the pictures: all of it (9 MB) out in the wild, only the rivers' while he is at home, where no sight stands
func _book_shelf(full: bool) -> void:
	wild = full
	var ims: Array[Image] = []
	for i in LAYERS if full else WONDER_L:
		ims.append(Image.create(N, N, false, Image.FORMAT_RGBA8))
	ims[1] = _rgba(_rv)
	ims[2] = _creeks()
	GroundSheets.lay(ims)                     # (the ground's painted covers ride behind them: 16 pictures is all a phone takes)
	tex = Texture2DArray.new()
	tex.create_from_images(ims)
	RenderingServer.global_shader_parameter_set("smap", tex)
	RenderingServer.global_shader_parameter_set("wonder_at", Vector4.ZERO)
	_slot.clear()
	_tab_has.clear()
	_tab.fill(0)
	wonder = {}
	_wt = PackedByteArray()
	_tiles.clear()
	_mid = Vector2i(1 << 30, 0)


static func _near(t: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(N * N)
	for j in N:
		for i in N:
			if t[(j * N + i) * 2 + 1] > 1:
				for b in range(-2, 2):
					for a in range(-2, 2):
						out[((j + b) & 255) * N + ((i + a) & 255)] = 1
	return out


## the forest's groves and glades share the creeks' picture, in its blue (ground.gdshader: 16 pictures is all a phone takes)
var _grove := PackedByteArray()
func set_grove(im: Image) -> void:
	im.resize(N, N, Image.INTERPOLATE_BILINEAR)
	im.convert(Image.FORMAT_R8)
	_grove = im.get_data()
	tex.update_layer(_creeks(), 2)


func _creeks() -> Image:
	if _grove.is_empty():
		return _rgba(_ck)
	var b := PackedByteArray()
	b.resize(N * N * 4)
	for i in N * N:
		b[i * 4] = _ck[i * 2]
		b[i * 4 + 1] = _ck[i * 2 + 1]
		b[i * 4 + 2] = _grove[i]
		b[i * 4 + 3] = 255
	return Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, b)


static func _rgba(t: PackedByteArray) -> Image:
	var im := Image.create_from_data(N, N, false, Image.FORMAT_RG8, t)
	im.convert(Image.FORMAT_RGBA8)
	return im


# ------------------------------------------------------------------ rivers
## how far the middle of the nearest river (or creek) of a picture runs, signed; its width 0..1; which way its far side lies
func line(x: float, z: float, creek: bool) -> Vector4:
	var texel := 32.0 if creek else 64.0
	var t := _ck if creek else _rv
	var u := x / texel - 0.5
	var v := z / texel - 0.5
	var i := floori(u)
	var j := floori(v)
	if (_ck_near if creek else _rv_near)[(j & 255) * N + (i & 255)] == 0:
		return Vector4.ZERO
	var f := u - i
	var g := 1.0 - f
	var wx := [g * g * g / 6.0, (3.0 * f * f * f - 6.0 * f * f + 4.0) / 6.0, (3.0 * g * g * g - 6.0 * g * g + 4.0) / 6.0, f * f * f / 6.0]
	var dx := [-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f]
	f = v - j
	g = 1.0 - f
	var wy := [g * g * g / 6.0, (3.0 * f * f * f - 6.0 * f * f + 4.0) / 6.0, (3.0 * g * g * g - 6.0 * g * g + 4.0) / 6.0, f * f * f / 6.0]
	var dy := [-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f]
	var d := 0.0
	var w := 0.0
	var gx := 0.0
	var gy := 0.0
	for b in 4:
		var row := ((j + b - 1) & 255) * N
		var r := 0.0
		var rw := 0.0
		var rd := 0.0
		for a in 4:
			var k := (row + ((i + a - 1) & 255)) * 2
			r += t[k] * wx[a]
			rd += t[k] * dx[a]
			rw += t[k + 1] * wx[a]
		d += r * wy[b]
		gx += rd * wy[b]
		gy += r * dy[b]
		w += rw * wy[b]
	var l := maxf(sqrt(gx * gx + gy * gy), 1e-5)
	return Vector4((d - 128.0) / 127.0 * (80.0 if creek else 160.0), w / 255.0, gx / l, gy / l)


## the water's own way there, m/s along x and z (rivers only), and how near its middle that is
func flow(x: float, z: float) -> Vector2:
	var r := line(x, z, false)
	var hw := r.y * RV_W
	var v := 1.3
	if r.y < 0.05 or absf(r.x) > hw:
		r = line(x, z, true)
		hw = r.y * CK_W
		v = 0.8
		if r.y < 0.05 or absf(r.x) > hw:
			return Vector2.ZERO
	return Vector2(r.w, -r.z) * v * (1.0 - smoothstep(0.35, 1.0, absf(r.x) / hw))


## lays a river into the land (rv_cut): o = height, rise x, rise z, water level; p = Planet.river_of
static func cut(o: Vector4, r: Vector4, half_w: float, p: Vector4, deep: float, reach: float) -> Vector4:
	var k := smoothstep(0.04, 0.14, r.y) * p.y
	if k <= 0.0:
		return o
	var e := absf(r.x) - half_w * r.y
	var s := clampf((e - 2.0) / reach, 0.0, 1.0)
	var ss := s * s * (3.0 - 2.0 * s)
	deep *= clampf(r.y / 0.3, 0.3, 1.0)
	var a := p.x + 0.10 * e if e > 0.0 else p.x - deep * (1.0 - exp(e / 2.5))
	if o.x > a:
		var y := lerpf(a, o.x, ss)
		var de := 0.10 * (1.0 - ss) + (o.x - a) * 6.0 * s * (1.0 - s) / reach if e > 0.0 else deep * exp(e / 2.5) / 2.5
		var sg := signf(r.x) * de
		o.y = lerpf(o.y, o.y * ss + r.z * sg, k)
		o.z = lerpf(o.z, o.z * ss + r.w * sg, k)
		o.x = lerpf(o.x, y, k)
	o.w = lerpf(o.w, p.x - (1.0 - p.z) * (deep + 0.5), smoothstep(0.0, 0.25, k * (1.0 - ss)))
	return o


# ------------------------------------------------------------------ sights
## the sight of a square in today's numbers, {} = plain land. Dealt once, then remembered
func cell(cx: int, cz: int) -> Dictionary:
	var key := Vector2i(posmod(cx + pl.origin.x / 512, ROUND), posmod(cz + pl.origin.y / 512, ROUND))
	if _cells.has(key):
		return _cells[key]
	var e := {}
	_cells[key] = e                                # (asked again while it looks for level ground: plain)
	if ready:
		e = _deal(key, cx, cz)
		_cells[key] = e
	return e


## how much there is to see in this stretch of country, 0..1: busy stretches and wide empty ones (Grigor 12-31)
static func plenty(key: Vector2i) -> float:
	var u := key.x / 7.0
	var v := key.y / 7.0
	var i := floori(u)
	var j := floori(v)
	u = smoothstep(0.0, 1.0, u - i)
	v = smoothstep(0.0, 1.0, v - j)
	var h := func(a: int, b: int) -> float: return float(hash(Vector3i(a, b, 91)) & 1023) / 1023.0
	return lerpf(lerpf(h.call(i, j), h.call(i + 1, j), u), lerpf(h.call(i, j + 1), h.call(i + 1, j + 1), u), v)


func _deal(key: Vector2i, cx: int, cz: int) -> Dictionary:
	var x0 := cx * CELL
	var z0 := cz * CELL
	if Planet.weight(x0 + 256.0, z0 + 256.0) < 1.0 or Planet.weight(x0, z0) < 1.0 or Planet.weight(x0 + CELL, z0 + CELL) < 1.0:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, 5))
	if rng.randf() > lerpf(0.10, 0.95, smoothstep(0.25, 0.70, plenty(key))):
		return {}
	var land: String = pl.land_at(x0 + 256.0, z0 + 256.0)["id"]
	var table: Array = _by_land.get(land, [])
	if table.is_empty():
		return {}
	var id := ""
	var tot := 0.0
	for e in table:
		tot += e[1]
	var roll := rng.randf() * tot
	for e in table:
		roll -= e[1]
		if roll <= 0.0:
			id = e[0]
			break
	if id == "":
		return {}
	var k: Dictionary = book[id]
	var size := float(k["size"]) * (1.0 + (rng.randf() - 0.5) * 2.0 * float(k.get("vary", 0.12)))
	size = minf(floorf(size / 2.0) * 2.0, 500.0)
	var half := size * 0.5
	var ll := pl.lat_lon(x0 + 256.0, z0 + 256.0)
	for c in _city:
		if absf(c.x - ll.x) < 1.2 and absf(wrapf(c.y - ll.y, -180.0, 180.0)) * cos(deg_to_rad(c.x)) < 1.2:
			return {}
	for w in wonders:
		var at := pl.here_of(w["at"], Vector2(x0, z0))
		if at.distance_to(Vector2(x0 + 256.0, z0 + 256.0)) < float(w["size"]) * 0.5 + 420.0:
			return {}
	var best := INF
	var out := {}
	for t in 5:
		var ox := floorf((half + 3.0 + rng.randf() * (CELL - size - 6.0)) * 0.5) * 2.0
		var oz := floorf((half + 3.0 + rng.randf() * (CELL - size - 6.0)) * 0.5) * 2.0
		var x := x0 + ox
		var z := z0 + oz
		if not k.get("by_river", false):
			var r := line(x, z, false)
			if r.y > 0.04 and absf(r.x) < r.y * RV_W + half * 0.8:
				continue
			r = line(x, z, true)
			if r.y > 0.04 and absf(r.x) < minf(r.y * CK_W + half * 0.7, 70.0):
				continue
		var lo := INF
		var hi := -INF
		var sum := 0.0
		var wet := false
		for q in 7:
			var a := Vector2(x, z) + (Vector2(half * 0.8, 0).rotated(q * TAU / 6.0) if q < 6 else Vector2.ZERO)
			pl.plain(a.x, a.y)
			lo = minf(lo, pl._o.x)
			hi = maxf(hi, pl._o.x)
			sum += pl._o.x
			wet = wet or pl._lv > pl._o.x - 0.2
		if wet and not k.get("wet", false):
			continue
		if hi - lo < best and hi - lo < float(k.get("rough", 16.0)):
			best = hi - lo
			out = {"id": id, "ox": ox, "oz": oz, "size": size, "foot": floorf((sum / 7.0 - H0) * HQ) / HQ + H0, "mirror": rng.randf() < 0.5, "flat": roundf(float(k.get("flat", 1.0)) * 15.0) / 15.0, "key": key}
	return out


## the sight a spot lies in: [entry, offset from its middle as its picture has it, offset in the world] or []
func at(x: float, z: float) -> Array:
	if not ready:
		return []
	var cx := floori(x / CELL)
	var cz := floori(z / CELL)
	if maxi(absi(cx - _mid.x), absi(cz - _mid.y)) > 3 and _mid.x < 1 << 30 and _late(cx, cz):
		return []
	var e := cell(cx, cz)
	if e.is_empty():
		return []
	var t := Vector2(x - cx * CELL - e["ox"], z - cz * CELL - e["oz"])
	if t.length_squared() > e["size"] * e["size"] * 0.25:
		return []
	return [e, Vector2(-t.y, -t.x) if e["mirror"] else t, t]


## a far square nobody has asked about yet, and this picture's time for such is used up: plain for now (a far jump at
## height asked for 150 of them at once, 30 ms)
var _far_f := -1
var _far_n := 0
func _late(cx: int, cz: int) -> bool:
	if _cells.has(Vector2i(posmod(cx + pl.origin.x / 512, ROUND), posmod(cz + pl.origin.y / 512, ROUND))):
		return false
	var f := Engine.get_process_frames()
	if f != _far_f:
		_far_f = f
		_far_n = 0
	_far_n += 1
	return _far_n > 12


func _tile(id: String) -> PackedByteArray:
	if not _tiles.has(id):
		_tiles[id] = load_pic(DIR + id + ".bin")
	return _tiles[id]


static func load_pic(path: String) -> PackedByteArray:
	var im := Image.new()
	im.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
	im.convert(Image.FORMAT_RGBA8)
	return im.get_data()


## puts what stands here on the land (sg_land): o = height, rise x, rise z, water level
func lay(x: float, z: float, o: Vector4) -> Vector4:
	if not wonder.is_empty():
		var t := Vector2(x - wonder["x"], z - wonder["z"])
		if t.length_squared() < wonder["size"] * wonder["size"] * 0.25:
			return _lay(o, t, t, _wt, 1024, wonder["size"], wonder["foot"], wonder["flat"], false)
	var a := at(x, z)
	if a.is_empty():
		return o
	var e: Dictionary = a[0]
	return _lay(o, a[1], a[2], _tile(e["id"]), N, e["size"], e["foot"], e["flat"], e["mirror"])


static func _lay(o: Vector4, t: Vector2, tt: Vector2, b: PackedByteArray, n: int, size: float, foot: float, flat: float, flip: bool) -> Vector4:
	var texel := size / n
	var u := (t.x / size + 0.5) * n - 0.5
	var v := (t.y / size + 0.5) * n - 0.5
	var i := floori(u)
	var j := floori(v)
	var f := u - i
	var g := 1.0 - f
	var wx := Vector4(g * g * g, 3.0 * f * f * f - 6.0 * f * f + 4.0, 3.0 * g * g * g - 6.0 * g * g + 4.0, f * f * f) / 6.0
	var dx := Vector4(-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f)
	f = v - j
	g = 1.0 - f
	var wy := Vector4(g * g * g, 3.0 * f * f * f - 6.0 * f * f + 4.0, 3.0 * g * g * g - 6.0 * g * g + 4.0, f * f * f) / 6.0
	var dy := Vector4(-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f)
	var h := 0.0
	var gx := 0.0
	var gz := 0.0
	var wet := 0.0
	for q in 4:
		var row := clampi(j + q - 1, 0, n - 1) * n
		var r := 0.0
		var rd := 0.0
		var rw := 0.0
		for p in 4:
			var k := (row + clampi(i + p - 1, 0, n - 1)) * 4
			var y := b[k] * 256.0 + b[k + 1]
			r += y * wx[p]
			rd += y * dx[p]
			rw += b[k + 2] * wx[p]
		h += r * wy[q]
		gx += rd * wy[q]
		gz += r * dy[q]
		wet += rw * wy[q]
	h = H0 + h / HQ
	gx /= HQ * texel
	gz /= HQ * texel
	if flip:
		var sw := gx
		gx = -gz
		gz = -sw
	var l := tt.length()
	var s := clampf((l / (size * 0.5) - 0.78) / 0.20, 0.0, 1.0)
	var m := 1.0 - s * s * (3.0 - 2.0 * s)
	var dm := -6.0 * s * (1.0 - s) / (0.20 * size * 0.5) / maxf(l, 0.01)
	wet = (wet - 128.0) / 127.0
	var deep := maxf(wet, 0.0) * DEEP
	var over := deep if wet > 0.0 else wet * DRY * 0.15
	var to := lerpf(o.x, foot, flat) + h - deep
	var y := lerpf(o.x, to, m)
	return Vector4(y, lerpf(o.y, o.y * (1.0 - flat) + gx, m) + (to - o.x) * dm * tt.x, lerpf(o.z, o.z * (1.0 - flat) + gz, m) + (to - o.x) * dm * tt.y,
			y + lerpf(o.w - o.x, over, smoothstep(0.35, 0.75, m)))


## what lies in the hollow here: "" = nothing of a sight's, else one of LIQUIDS, and how deep (under 0: metres to its shore)
func liquid(x: float, z: float) -> Array:
	if not wonder.is_empty():
		var t := Vector2(x - wonder["x"], z - wonder["z"])
		if t.length_squared() < wonder["size"] * wonder["size"] * 0.25:
			return [wonder["liquid"], _wet(_wt, 1024, t, wonder["size"])]
	var a := at(x, z)
	return ["", -99.0] if a.is_empty() else [book[a[0]["id"]].get("liquid", "water"), _wet(_tile(a[0]["id"]), N, a[1], a[0]["size"])]


## what a sight leaves for plants and stones (LandDress): x 1 where nothing tall stands, so that it can be seen, y how much
## of its own ground lies there, z its liquid's depth (under 0 metres to the shore), w 1 where anything of it is
func room_at(x: float, z: float) -> Vector4:
	var b := _wt
	var n := 1024
	var t := Vector2.ZERO
	var size := 0.0
	var k := wonder
	if not wonder.is_empty():
		t = Vector2(x - wonder["x"], z - wonder["z"])
		size = wonder["size"]
	if size <= 0.0 or t.length_squared() > size * size * 0.25:
		var a := at(x, z)
		if a.is_empty():
			return Vector4(0.0, 0.0, -99.0, 0.0)
		t = a[1]
		size = a[0]["size"]
		k = book[a[0]["id"]]
		b = _tile(a[0]["id"])
		n = N
	var u := t / size
	var p := (clampi(int((u.y + 0.5) * n), 0, n - 1) * n + clampi(int((u.x + 0.5) * n), 0, n - 1)) * 4
	var w := (b[p + 2] - 128.0) / 127.0
	var o: Array = k.get("open", [])
	return Vector4(1.0 if not o.is_empty() and Vector2(u.x - o[0], u.y - o[1]).length() < o[2] else 0.0,
			0.0 if k.get("grow", false) else b[p + 3] / 255.0, w * DEEP if w > 0.0 else w * DRY, 1.0)


## 0 where a hot spring or the like keeps the snow away, 1 elsewhere (the same rule in ground.gdshader)
func cold(x: float, z: float) -> float:
	var l: Array = liquid(x, z)
	if l[0] in ["", "water", "dry", "ice"]:
		return 1.0
	return 0.0 if l[1] > 0.0 else 1.0 - smoothstep(0.10, 0.35, room_at(x, z).y)


## true where a square touches a sight
func in_square(x0: float, z0: float, size: float) -> bool:
	if not wonder.is_empty() and Vector2(wonder["x"] - x0 - size * 0.5, wonder["z"] - z0 - size * 0.5).length() < wonder["size"] * 0.5 + size:
		return true
	return ready and not cell(floori((x0 + 1.0) / CELL), floori((z0 + 1.0) / CELL)).is_empty()


## the pieces that belong to the sights in a square: [[id, x, z, scale, flip]]
func pieces_in(x0: float, z0: float, size: float) -> Array:
	var out := []
	if not ready and wonder.is_empty():
		return out
	var box := Rect2(x0, z0, size, size)
	var add := func(k: Dictionary, mx: float, mz: float, s: float, flip: bool) -> void:
		for q in k.get("spots", []):
			var u := Vector2(-q[2], -q[1]) if flip else Vector2(q[1], q[2])
			var at := Vector2(mx, mz) + u * s
			if at.x >= x0 and at.y >= z0 and at.x < x0 + size and at.y < z0 + size:
				out.append([q[0], at.x, at.y, float(q[3]) if q.size() > 3 else 1.0, flip != (hash(Vector2(q[1], q[2])) & 1 == 1)])
	if not wonder.is_empty() and box.grow(wonder["size"] * 0.5).has_point(Vector2(wonder["x"], wonder["z"])):
		add.call(wonder, wonder["x"], wonder["z"], wonder["size"], false)
	if ready:
		for cz in range(floori(z0 / CELL), floori((z0 + size - 0.01) / CELL) + 1):
			for cx in range(floori(x0 / CELL), floori((x0 + size - 0.01) / CELL) + 1):
				var e := cell(cx, cz)
				if not e.is_empty():
					add.call(book[e["id"]], cx * CELL + e["ox"], cz * CELL + e["oz"], e["size"], e["mirror"])
	return out


## what rises from the sights near a spot (SightsAir): [[kind, x, z, metres across]]
func airs(c: Vector2, reach: float) -> Array:
	var out := []
	if not wonder.is_empty() and Vector2(wonder["x"], wonder["z"]).distance_to(c) < reach + wonder["size"] * 0.5:
		for q in wonder.get("fx", []):
			out.append([q[0], wonder["x"] + q[1] * wonder["size"], wonder["z"] + q[2] * wonder["size"], float(q[4])])
	if not ready or reach > 1500.0:
		return out
	for cz in range(floori((c.y - reach) / CELL), floori((c.y + reach) / CELL) + 1):
		for cx in range(floori((c.x - reach) / CELL), floori((c.x + reach) / CELL) + 1):
			var e := cell(cx, cz)
			if e.is_empty():
				continue
			for q in book[e["id"]].get("fx", []):
				var u := Vector2(-q[2], -q[1]) if e["mirror"] else Vector2(q[1], q[2])
				out.append([q[0], cx * CELL + e["ox"] + u.x * e["size"], cz * CELL + e["oz"] + u.y * e["size"], float(q[4])])
	return out


## (between four dots, as the shader reads it: a shore is where it is drawn, not up to a dot, 1.5 m, beside it)
static func _wet(b: PackedByteArray, n: int, t: Vector2, size: float) -> float:
	var u := clampf((t.x / size + 0.5) * n - 0.5, 0.0, n - 1.001)
	var v := clampf((t.y / size + 0.5) * n - 0.5, 0.0, n - 1.001)
	var i := int(u)
	var j := int(v)
	u -= i
	v -= j
	var k := (j * n + i) * 4 + 2
	var w := (lerpf(lerpf(b[k], b[k + 4], u), lerpf(b[k + n * 4], b[k + n * 4 + 4], u), v) - 128.0) / 127.0
	return w * DEEP if w > 0.0 else w * DRY


# ------------------------------------------------------------------ what the shader is told
## every picture (c: where he is). The table fills from him outwards, a little at a time
func step(c: Vector2, hurry := false) -> void:
	if GroundSheets.came():
		_book_shelf(wild)
	if not on:
		return
	var off := c - pl.home_at()
	var far := maxf(absf(off.x), absf(off.y))
	if far < HOME_R:
		if wild:
			_book_shelf(false)
		return
	if not wild:
		if far < HOME_R + 600.0:
			return
		_book_shelf(true)
	if not ready:
		if book.is_empty() or not OutfitPack.fetch(PACK, DIR + "here.tres"):
			return
		ready = true
		_cells.clear()
		changed.append([c, 9000.0])
	if pl.origin != _was:
		_was = pl.origin
		_tab_has.clear()
		_tab.fill(0)
		_mid = Vector2i(1 << 30, 0)
		if not wonder.is_empty():
			_place_wonder(c)
		_dirty = true
	var m := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
	if m != _mid:
		_mid = m
		_ring = 0
		_look_wonder(c)
		for k in _tab_has.keys():
			if maxi(absi(k.x - m.x), absi(k.y - m.y)) > TAB / 2 - 1:
				_tab_has.erase(k)
	elif _wait_w and Time.get_ticks_msec() > _ask_w:
		_ask_w = Time.get_ticks_msec() + 400
		_look_wonder(c)
	if _ring <= SEE:
		var t0 := Time.get_ticks_usec()
		while _ring <= SEE:
			var full := true
			for q in _ring_of(_ring):
				if _tab_has.has(m + q):
					continue
				_write(m + q)
				if not hurry and _ring > 1 and Time.get_ticks_usec() - t0 > 1500:
					full = false
					break
			if not full:
				break
			_ring += 1
			if hurry and _ring > 4:
				hurry = false
	if _dirty:
		_dirty = false
		tex.update_layer(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, _tab), 0)


var _ring := 0
static func _ring_of(r: int) -> Array:
	var out := []
	if r == 0:
		return [Vector2i.ZERO]
	for i in range(-r, r):
		out.append_array([Vector2i(i, -r), Vector2i(r, i), Vector2i(-i, r), Vector2i(-r, -i)])
	return out


func _write(c: Vector2i) -> void:
	_tab_has[c] = true
	var e := cell(c.x, c.y)
	var o := ((c.y & 31) * N + (c.x & 31) * 4) * 4
	if e.is_empty():
		if _tab[o + 3] != 0:
			_tab[o + 3] = 0
			_dirty = true
		return
	var k: Dictionary = book[e["id"]]
	var h := int(roundf((e["foot"] - H0) * HQ))
	var bytes := [int(e["ox"] / 2.0), int(e["oz"] / 2.0), ((c.x >> 5) & 15) | (((c.y >> 5) & 15) << 4), _slot_of(e["id"]),
		h >> 8, h & 255, (1 if e["mirror"] else 0) | (LIQUIDS.find(k.get("liquid", "water")) << 1) | (int(roundf(e["flat"] * 15.0)) << 4), int(e["size"] / 2.0)]
	bytes.append_array(_inks(k))
	for i in 16:
		_tab[o + i] = bytes[i]
	_dirty = true


static func _inks(k: Dictionary) -> Array:
	var c1 := Color(String(k.get("c1", "8a7a6a")))
	var c2 := Color(String(k.get("c2", "8a7a6a")))
	return [c1.r8, c1.g8, c1.b8, int(k.get("kind", 0)), c2.r8, c2.g8, c2.b8, int(float(k.get("k", 0.0)) * 255.0)]


## the layer a kind's picture lies in (0 = no room: then it isn't drawn and isn't there)
func _slot_of(id: String) -> int:
	if _slot.has(id):
		return _slot[id]
	if _slot.size() >= SLOTS:
		# the kind nobody near uses goes
		var used := {}
		for c in _tab_has:
			var e := cell(c.x, c.y)
			if not e.is_empty():
				used[e["id"]] = true
		for old in _slot:
			if not used.has(old):
				_slot[id] = _slot[old]
				_slot.erase(old)
				_tiles.erase(old)
				break
		if not _slot.has(id):
			return 0
	else:
		_slot[id] = SLOT_L + _slot.size()
	tex.update_layer(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, _tile(id)), _slot[id])
	return _slot[id]


var _wait_w := false                             # a great wonder is near and its pictures aren't here yet
var _ask_w := 0
func _look_wonder(c: Vector2) -> void:
	var near := {}
	var d := 14000.0
	for w in wonders:
		var at := pl.here_of(w["at"], c)
		if at.distance_to(c) < d:
			d = at.distance_to(c)
			near = w
	# (its pictures are sent for on the way there, and may come long after he does)
	_wait_w = not near.is_empty() and not OutfitPack.fetch("wonder_" + near["id"], DIR + "big/" + near["id"] + ".tres")
	if _wait_w or d > 9000.0:
		near = {}
	if near.is_empty():
		if not wonder.is_empty():
			wonder = {}
			_wt = PackedByteArray()
			RenderingServer.global_shader_parameter_set("wonder_at", Vector4.ZERO)
		return
	if wonder.get("id", "") == near["id"]:
		return
	wonder = {}
	_wt = load_pic(DIR + "big/" + near["id"] + ".bin")
	var im := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBA8, _wt)
	for i in 16:
		tex.update_layer(im.get_region(Rect2i((i % 4) * N, i / 4 * N, N, N)), WONDER_L + i)
	wonder = near.duplicate()
	_place_wonder(c)


func _place_wonder(c: Vector2) -> void:
	var at := pl.here_of(wonder["at"], c).round()
	wonder["x"] = at.x
	wonder["z"] = at.y
	if not wonder.has("foot"):                    # it stands as high as the land round it does
		var sum := 0.0
		for q in 24:
			var a := at + Vector2(float(wonder["size"]) * 0.47, 0.0).rotated(q * TAU / 24.0)
			pl.plain(a.x, a.y)
			sum += maxf(pl._o.x, pl._lv)
		wonder["foot"] = floorf(maxf(sum / 24.0, PlanetRecipe.SEA_Y + 5.0) * HQ) / HQ
	wonder["flat"] = float(wonder.get("flat", 1.0))
	var o := (40 * N + 1) * 4
	_tab[o + 2] = LIQUIDS.find(wonder.get("liquid", "water"))
	_tab[o + 3] = int(wonder["flat"] * 255.0)
	var k := _inks(wonder)
	for i in 8:
		_tab[o + 4 + i] = k[i]
	_dirty = true
	RenderingServer.global_shader_parameter_set("wonder_at", Vector4(at.x, at.y, wonder["size"], wonder["foot"]))
	changed.append([at, float(wonder["size"]) * 0.5])


## the nearest sight of every kind round a spot, for the testing menu and the tests: [{id, name, at}]
func near(c: Vector2, reach := 24) -> Array:
	var out := {}
	var m := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
	for r in reach:
		for q in _ring_of(r):
			var e := cell(m.x + q.x, m.y + q.y)
			if not e.is_empty() and not out.has(e["id"]):
				out[e["id"]] = {"id": e["id"], "name": book[e["id"]]["name"], "at": Vector2((m.x + q.x) * CELL + e["ox"], (m.y + q.y) * CELL + e["oz"]), "size": e["size"]}
	return out.values()


## the name of the sight a spot lies in, "" = none (a wonder's, or a small one's, within its own middle part)
func name_at(x: float, z: float) -> String:
	if not wonder.is_empty() and Vector2(x - wonder["x"], z - wonder["z"]).length() < float(wonder["size"]) * 0.45:
		return wonder["name"]
	var a := at(x, z)
	if a.is_empty() or (a[2] as Vector2).length() > float(a[0]["size"]) * 0.36:
		return ""
	return book[a[0]["id"]]["name"]


## the sights whose middle part comes within reach of a spot: [{id (the same for good), name, at, big}]
func in_view(c: Vector2, reach: float) -> Array:
	var out := []
	if not wonder.is_empty():
		var w := Vector2(wonder["x"], wonder["z"])
		if w.distance_to(c) < float(wonder["size"]) * 0.36 + reach:
			out.append({"id": "wonder_" + wonder["id"], "name": wonder["name"], "at": w, "big": true})
	if not ready:
		return out
	reach = minf(reach, CELL)
	for cz in range(floori((c.y - reach) / CELL), floori((c.y + reach) / CELL) + 1):
		for cx in range(floori((c.x - reach) / CELL), floori((c.x + reach) / CELL) + 1):
			var e := cell(cx, cz)
			if e.is_empty():
				continue
			var at := Vector2(cx * CELL + e["ox"], cz * CELL + e["oz"])
			if at.distance_to(c) < float(e["size"]) * 0.2 + reach:
				out.append({"id": "%s_%d_%d" % [e["id"], e["key"].x, e["key"].y], "name": book[e["id"]]["name"], "at": at, "big": false})
	return out


# ------------------------------------------------------------------ what it does to people (V3Surface, valley_main._solid)
const BATH := 38.0                               # C at a hot spring's rim, and in its blue middle
const SCALD := 74.0
const CINDER := 0.45                             # from here on (Planet.feel z) a river runs with lava, not water
const THIN := 1.6                                # half the width of a stream one can still get across
const CRUST := 3.2                               # half the width of a bridge of cold crust
const LAVA_END := 7.0                            # a sight's stream runs dry in a narrowing tongue, not in a straight cut
const RIM := 2.0                                 # metres beside lava that still count as lava for hands and flasks

## Lava (01-01, Grigor: "yellow would be ... glowing basically hot lava ... I should not be able to walk over it. Red should
## be like a little stream that I could have to find a way either to jump over or walk around"). One answer for everybody:
## x metres in from its edge (under 0: how far off it lies, -99 none near), y half its width. At most THIN wide: a red
## stream, that can be crossed by whoever is quick; wider: the yellow kind, that nobody crosses. The rivers and creeks of the
## lava land run with it, sights and great wonders hold it, and thin streams wind between them along a line of the grove
## picture (lv_at in lava.gdshaderinc: change both). Where such a line is cold it lies across the rivers as a bridge of crust.
func lava(x: float, z: float) -> Vector2:
	var none := Vector2(-99.0, 0.0)
	var share := 0.0
	var l: Array
	if not wonder.is_empty():
		var t := Vector2(x - wonder["x"], z - wonder["z"])
		var w: float = wonder["size"]
		if t.length_squared() < w * w * 0.25:
			share = 1.0 - smoothstep(0.78, 0.98, t.length() / (w * 0.5))
			l = [wonder["liquid"], _wet(_wt, 1024, t, w)]
	if share == 0.0:
		var a := at(x, z)
		if not a.is_empty():
			share = 1.0 - smoothstep(0.78, 0.98, (a[2] as Vector2).length() / (float(a[0]["size"]) * 0.5))
			l = [book[a[0]["id"]].get("liquid", "water"), _wet(_tile(a[0]["id"]), N, a[1], a[0]["size"])]
	if share > 0.5:
		return Vector2(l[1] - LAVA_END * (1.0 - smoothstep(0.5, 0.95, share)), 9.0) if l[0] == "lava" else none
	var w0 := Planet.weight(x, z)
	if w0 < 1.0:
		return none
	var cinder := pl.feel(x, z).z
	if cinder <= CINDER:
		return none
	# the thin streams
	var u := x / 32.0 - 0.5
	var v := z / 32.0 - 0.5
	var i := floori(u)
	var j := floori(v)
	u -= i
	v -= j
	var c := pl.grove_px(i, j)
	var cx := pl.grove_px(i + 1, j)
	var cz := pl.grove_px(i, j + 1)
	var cc := pl.grove_px(i + 1, j + 1)
	var g := c.lerp(cx, u).lerp(cz.lerp(cc, u), v)
	var rise := Vector2(lerpf(cx.y - c.y, cc.y - cz.y, v), lerpf(cz.y - c.y, cc.y - cx.y, u)) / 32.0
	var wig := pl.grove(x, z)
	var off := (g.y - 0.5) / maxf(rise.length(), 0.004) + (wig.y - 0.5) * 5.0
	var hw := 1.5 * smoothstep(0.52, 0.72, g.x) * smoothstep(0.5, 0.8, cinder) * (1.0 - share) * lerpf(0.55, 1.05, wig.x)
	var o := Vector2(hw - absf(off), hw) if hw > 0.15 else none
	# the rivers
	var ck := line(x, z, true)
	var mn := line(x, z, false)
	ck.y *= CK_W
	mn.y *= RV_W
	var r := mn if mn.y > 1.0 and absf(mn.x) - mn.y < absf(ck.x) - ck.y + 6.0 else ck
	if r.y > 0.3:
		var d := r.y - absf(r.x)
		if d > 0.0:
			var q := pl.ground(x, z)
			d = maxf(d, 0.05) if q.w > 0.0 and q.x > PlanetRecipe.SEA_Y + 0.6 else -0.5
		if g.x < 0.48:
			d = minf(d, absf(off) - CRUST)
		if d > o.x:
			o = Vector2(d, r.y)
	return o


## may nobody walk or drive here: deep lava, boiling mud
func barred(x: float, z: float) -> bool:
	var v := lava(x, z)
	if v.x > 0.04 and v.y > THIN:
		return true
	if v.y > 0.0:
		return false
	var l := liquid(x, z)
	return l[0] == "mud" and l[1] > 0.04


## a red stream lies here: it burns whoever stops on it
func scorch(x: float, z: float) -> bool:
	var v := lava(x, z)
	return v.x > 0.0 and v.y <= THIN


## how hot it is beside lava, 0..1 (1 at the edge of a wide one, 0 from 7 m on; a red stream warms the nearest steps)
func heat(x: float, z: float) -> float:
	var v := lava(x, z)
	if v.y <= 0.0 or v.x < -8.0:
		return 0.0
	return 1.0 - smoothstep(0.5, 7.0, -v.x) if v.y > THIN else (1.0 - smoothstep(0.0, 2.5, -v.x)) * 0.65


## what is in the pool or the river at this spot: one of LIQUIDS, "" = dry. Lava counts for RIM metres round it too
func liquid_at(x: float, z: float) -> String:
	var v := lava(x, z)
	if v.x > -CRUST - 0.5:
		return "lava" if v.x > -RIM else ""
	var l := liquid(x, z)
	if l[1] > 0.0:
		return "" if l[0] == "dry" else l[0]
	return "water" if pl.ground(x, z).w > 0.02 else ""


## how thick ash lies here, 0..1 (1: about ASH_DEEP metres of it; land_floor in ground.gdshader paints the same)
const ASH_DEEP := 0.06
func ash(x: float, z: float) -> float:
	if Planet.weight(x, z) < 1.0:
		return 0.0
	var f := pl.feel(x, z).z
	if f < 0.1:
		return 0.0
	return ash_of(f, pl.grove(x, z).y) if lava(x, z).x < 0.0 else 0.0


static func ash_of(cinder: float, patch_k: float) -> float:
	return smoothstep(0.1, 0.8, cinder) * lerpf(0.25, 1.0, smoothstep(0.28, 0.55, patch_k))


## the water of a sight, C: NAN = like any other there
func water_c(x: float, z: float) -> float:
	var l := liquid(x, z)
	match l[0]:
		"spring": return lerpf(BATH, SCALD, smoothstep(0.9, 3.0, l[1]))
		"milk": return 31.0
		"ice": return 1.0
	return NAN


## the current: the rivers' own, and down any sight's water that slopes (rapids and the lip of a fall)
func current(x: float, z: float) -> Vector2:
	var l := liquid(x, z)
	if l[1] <= 0.0:
		return flow(x, z)
	const E := 5.0
	var g := Vector2(pl.ground(x - E, z).x - pl.ground(x + E, z).x, pl.ground(x, z - E).x - pl.ground(x, z + E).x) / (2.0 * E)
	return g.normalized() * minf(g.length() * 14.0, 2.6) if g.length() > 0.004 else Vector2.ZERO
