extends Node
class_name TrailMap
## Grigor 12-20 (iPhone): "I don't see tracks from the rover", brush the rover runs over should go down "and it restores
## over time". One small picture of the ground round the captain (0.25 m texels, 128 m square) remembers WHEN each
## texel was pressed, and the shaders fade it by its age (pixel_common.gdshaderinc trail_track / trail_trample), so the
## CPU only writes stamps, never fades anything:
##   R = time a track was laid (seconds mod 256), G = how deep     -> ground.gdshader darkens pressed sand
##   B = time plants were run over,              A = how hard      -> piece_body.gdshaderinc lays swaying plants flat
## Old stamps are cleared before their time code wraps (a list of what was written, checked every few seconds).
## The square re-centres on the captain in 16 m steps (the picture is shifted, stamps that fall off are dropped).
## Grigor 12-23 ("make the footprints less simple and with more effect, since pixel dot doesn't do it for me"): a boot
## print is no longer a dark texel. A second picture of the same square (pimg) says, for a texel holding a print, where
## in the texel the print sits (R, G), its heading (B) and which foot (A: 0.5 left, 1 right); its age and depth stay in
## the first picture. pixel_common trail_prints_at() draws a boot sole pressed in with a pushed-up rim, and each ground
## material says how it shows (soft in dry sand, crisp in mud, pressed blades in grass).

const SIZE := 512                 # texels
const TEXEL := 0.25               # metres
const STEP := 16.0                # re-centre in steps of this many metres (the edge stays >= 48 m from him)
const FADE := Vector2(34.0, 46.0)  # tracks fade out between these distances from him (never cut at the square's edge)
const LIFE := 245.0               # seconds a stamp is kept (track gone by 230 s, plants back by 95 s)

var img: Image
var tex: ImageTexture
var pimg: Image                   # boot prints: R, G where in the texel, B heading (0..1 = 0..360 deg), A whose and into what: boot(), hooves(), roll()
var ptex: ImageTexture
var origin := Vector2(-64, -64)   # world x, z of texel 0,0
var now := 0.0
var _dirty := false
var _upload_t := 0.0
var _sweep_t := 0.0
var _log: Array = []              # one per stamp: [centre x, y (texels), radius (texels), time written, 0 track / 1 plants]
var _head := 0
var stamps := 0                   # for tests
var _tex_origin := Vector2(-64, -64)   # the origin of the picture the GPU has now (moves only when it is uploaded)
var _at := Vector2.ZERO           # the point the square follows (the fade centre)
var plants: PlantField = null      # whoever leaves prints also brushes through the plants
var steps: V3Steps = null          # says what each print is pressed into, and throws the dust (pixel/play/v3_steps.gd)
var _feet: Dictionary = {}        # walker key -> [last point, metres since a print, side]
## 12-29 speed: which 2 m tiles of the square hold any track or print (one texel each, a margin included). Most ground
## holds none, and there the shaders ask this once instead of reading the two pictures ~23 times a pixel (same look)
const TILE := 8
var any: Image
var any_tex: ImageTexture


func _ready() -> void:
	img = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("trail_map", tex)
	pimg = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	pimg.fill(Color(0, 0, 0, 0))
	ptex = ImageTexture.create_from_image(pimg)
	RenderingServer.global_shader_parameter_set("trail_prints", ptex)
	any = Image.create_empty(SIZE / TILE, SIZE / TILE, false, Image.FORMAT_RG8)
	any_tex = ImageTexture.create_from_image(any)
	RenderingServer.global_shader_parameter_set("trail_any", any_tex)
	_globals()


## mark the tiles a track stamp (texels) reaches: its brush, plus what the shader reads round a point (a print's
## neighbour texel and its 0.4 m reach, a rut's slope 0.22 m)
func _mark(x: float, y: float, r: float) -> void:
	var m := r + 3.0
	for j in range(maxi(floori((y - m) / TILE), 0), mini(floori((y + m) / TILE), SIZE / TILE - 1) + 1):
		for i in range(maxi(floori((x - m) / TILE), 0), mini(floori((x + m) / TILE), SIZE / TILE - 1) + 1):
			any.set_pixel(i, j, Color(1, 0, 0))


func _remark() -> void:
	any.fill(Color(0, 0, 0))
	for i in range(_head, _log.size()):
		var e: Array = _log[i]
		if e[4] == 0:
			_mark(e[0], e[1], e[2])
	for w in ways:
		_mark_way(w)


func _globals() -> void:
	# Grigor 12-21 "the rover tracks flicker while travelling": the square re-centred at once but the picture was
	# uploaded up to 0.2 s later, so for a few frames every track was drawn 32 m out of place. The shader now gets the
	# origin of the picture it actually has, and a re-centre uploads in the same frame.
	RenderingServer.global_shader_parameter_set("trail_rect", Vector4(_tex_origin.x, _tex_origin.y, SIZE * TEXEL, fmod(now, 256.0)))
	RenderingServer.global_shader_parameter_set("trail_c", Vector4(_at.x, _at.y, FADE.x, FADE.y))


## keep the square round this point (the captain or whatever he drives)
func follow(p: Vector2) -> void:
	_at = p
	var c := origin + Vector2.ONE * SIZE * TEXEL * 0.5
	var d := p - c
	if absf(d.x) < STEP and absf(d.y) < STEP:
		return
	var sh := Vector2i(int(round(d.x / STEP)) * int(STEP / TEXEL), int(round(d.y / STEP)) * int(STEP / TEXEL))
	var n := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	n.fill(Color(0, 0, 0, 0))
	n.blit_rect(img, Rect2i(sh, Vector2i(SIZE, SIZE)), Vector2i.ZERO)
	img = n
	var pn := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	pn.fill(Color(0, 0, 0, 0))
	pn.blit_rect(pimg, Rect2i(sh, Vector2i(SIZE, SIZE)), Vector2i.ZERO)
	pimg = pn
	origin += Vector2(sh) * TEXEL
	if not _sn.is_empty():
		var old := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RG8, _sn)
		var nw := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RG8)
		nw.blit_rect(old, Rect2i(sh, Vector2i(SIZE, SIZE)), Vector2i.ZERO)
		_sn = nw.get_data()
		_redo()                       # (what lay outside and is inside now is drawn again)
	var keep: Array = []
	for i in range(_head, _log.size()):
		var e: Array = _log[i]
		var x: float = e[0] - sh.x
		var y: float = e[1] - sh.y
		if x > -e[2] and y > -e[2] and x < SIZE + e[2] and y < SIZE + e[2]:
			keep.append([x, y, e[2], e[3], e[4]])
	_log = keep
	_head = 0
	_remark()
	_dirty = true
	_upload_t = 0.0


## boot prints for anyone on foot (crew, townsfolk): call every frame with where they stand; left, right every 0.75 m,
## nothing while they are off the ground (on a deck, in the air), nothing across a jump
func feet(key: String, p: Vector3, ground_y: float, on := true) -> void:
	var f: Array = _feet.get(key, [Vector2.INF, 0.0, 1.0])
	var q := Vector2(p.x, p.z)
	if not on or p.y > ground_y + 0.3:
		f[0] = Vector2.INF
		_feet[key] = f
		return
	if plants != null:
		plants.walker(key, q)
	var last: Vector2 = f[0]
	f[0] = q
	_feet[key] = f
	if last == Vector2.INF:
		return
	var d := q - last
	if d.length() > 3.0 or d.length() < 0.001:
		return
	f[1] = float(f[1]) + d.length()
	# (how fast they go: from the last print to this one)
	var v := float(f[1]) / maxf(now - float(f[3]), 0.05) if f.size() > 3 else 1.5
	if float(f[1]) < stride(v):
		return
	f[1] = 0.0
	f[2] = -float(f[2])
	if f.size() < 4:
		f.append(now)
	f[3] = now
	boot(q, d, float(f[2]), 0.5, key, running(v))
	trample(q, 1.0, 0.3)


## metres from one print to the next, and how much of a run it is, at v m/s
static func stride(v: float) -> float:
	return lerpf(0.75, 1.15, running(v))


static func running(v: float) -> float:
	return smoothstep(2.2, 3.6, v)


## one boot print: q where the walker is, d the way they walk, foot -1 left / 1 right (set 0.13 m to that side), key whose,
## run 0..1. What it is pressed into goes into the print itself (A = 96 + 80 for a right foot + 8 x GroundKind + load 0..7:
## how much of a run it was, on hard ground what the boots brought along), so it looks the same however the ground is seen
func boot(q: Vector2, d: Vector2, foot: float, depth: float, key := "", run := 0.0) -> void:
	var kind := GroundKind.PACK if absf(q.x) > 37.0 or absf(q.y) > 37.0 else -1
	var load := 0
	if steps != null:
		var st := steps.step(key, q, d, run)
		kind = st[0]
		load = st[1]
		depth = maxf(depth, st[2]) if kind != GroundKind.HARD else st[2]
	if kind < 0:
		return
	if snow_at.is_valid() and float(snow_at.call(q.x, q.y)) > PRINT_MAX:
		return                                    # too deep for a sole: wade() digs the hole
	var dn := d.normalized()
	var at := q + Vector2(-dn.y, dn.x) * 0.13 * foot
	var c := ((at - origin) / TEXEL)
	var xy := Vector2i(c.floor())
	if xy.x < 0 or xy.y < 0 or xy.x >= SIZE or xy.y >= SIZE or _in_rut(xy.x, xy.y):
		return
	_stamp(at, 0.1, depth, 0)                     # (one texel: its age and depth)
	var ang := fposmod(atan2(dn.y, dn.x), TAU) / TAU
	pimg.set_pixel(xy.x, xy.y, Color(c.x - xy.x, c.y - xy.y, ang, (96 + (0 if foot < 0.0 else 80) + kind * 8 + load) / 255.0))


## a track (tyre or boot) at world point p, r metres across, depth 0..1
func track(p: Vector2, r: float, depth: float) -> void:
	_stamp(p, r, depth, 0)


## a tyre rolling from a to b (12-30, Grigor: "Tracks should be adapting to the terrain and surface"). Every texel near its
## line keeps where the line runs (prints image: R = metres to the side of it, B = the way it rolls, A = where in the
## tread's repeat), so the ground draws a smooth edge and a tread that follows curves, and what the tyre brings with it
## (G: sand, mud, water), so each surface can take the mark its own way (ground.gdshader).
## depth 0..1 on ground that gives, scuff 0..1 on ground that doesn't; odo = metres rolled at a
const TYRE_REACH := 0.36
const LUG := 0.34                 # metres between two lugs (pixel_common tyre_at)

func roll(a: Vector2, b: Vector2, odo: float, depth: float, dust := 0.0, mud := 0.0, water := 0.0) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.01 or len > 3.0:                  # (a jump: no track across the gap)
		return
	d /= len
	var side := Vector2(-d.y, d.x)
	var t := fmod(now, 256.0)
	var code := (int(t) & 255) / 255.0
	var ang := fposmod(atan2(d.y, d.x), TAU) / TAU
	var load := ((roundi(clampf(dust, 0.0, 1.0) * 7.0) << 5) | (roundi(clampf(mud, 0.0, 1.0) * 7.0) << 2) | roundi(clampf(water, 0.0, 1.0) * 3.0)) / 255.0
	var lo := ((a.min(b) - Vector2.ONE * TYRE_REACH - origin) / TEXEL).floor()
	var hi := ((a.max(b) + Vector2.ONE * TYRE_REACH - origin) / TEXEL).floor()
	if hi.x < 0 or hi.y < 0 or lo.x >= SIZE or lo.y >= SIZE:
		return
	for y in range(maxi(int(lo.y), 0), mini(int(hi.y), SIZE - 1) + 1):
		for x in range(maxi(int(lo.x), 0), mini(int(hi.x), SIZE - 1) + 1):
			var c := origin + Vector2(x + 0.5, y + 0.5) * TEXEL - a
			var along := c.dot(d)
			var off := c.dot(side)
			if absf(off) > TYRE_REACH or along < -0.13 or along > len + 0.13:
				continue
			var was := pimg.get_pixel(x, y)
			if was.a > 0.0 and absf(off) > 0.2:
				# the edge of this track: a print or another wheel's line that is nearer stays as it is
				if was.a > 0.2 or absf(was.r - 0.5) < absf(off) - 0.02 and _fresh(img.get_pixel(x, y).r8, t):
					continue
			var m := img.get_pixel(x, y)
			m.r = code
			m.g = maxf(depth, 0.02)
			img.set_pixel(x, y, m)
			var ph := fposmod((odo + along) / LUG, 1.0)
			pimg.set_pixel(x, y, Color(off + 0.5, load, ang, (14 + int(ph * 32.0)) / 255.0))
	var mid := ((a + b) * 0.5 - origin) / TEXEL
	var rr := (len * 0.5 + TYRE_REACH) / TEXEL + 1.0
	_log.append([mid.x, mid.y, rr, now, 0])
	_mark(mid.x, mid.y, rr)
	stamps += 1
	_dirty = true


## is this point in a wheel's track (a print there would break its line)?
func _in_rut(x: int, y: int) -> bool:
	var p := pimg.get_pixel(x, y)
	return p.a > 0.05 and p.a < 0.2 and absf(p.r - 0.5) < 0.24


## an animal walking (Grigor 12-24: "animals should leave footprints"): a small cloven print every stride,
## left and right in turn (prints image A = 53 + 4 x GroundKind)
func hooves(key: String, p: Vector3, stride := 0.55) -> void:
	var f: Array = _feet.get(key, [Vector2.INF, 0.0, 1.0])
	var q := Vector2(p.x, p.z)
	if plants != null:
		plants.walker(key, q, 0.8)
	var last: Vector2 = f[0]
	f[0] = q
	_feet[key] = f
	if last == Vector2.INF:
		return
	var d := q - last
	if d.length() > 3.0 or d.length() < 0.001:
		return
	f[1] = float(f[1]) + d.length()
	if float(f[1]) < stride:
		return
	f[1] = 0.0
	f[2] = -float(f[2])
	var dn := d.normalized()
	var at := q + Vector2(-dn.y, dn.x) * 0.1 * float(f[2])
	var c := ((at - origin) / TEXEL)
	var xy := Vector2i(c.floor())
	if xy.x < 0 or xy.y < 0 or xy.x >= SIZE or xy.y >= SIZE or _in_rut(xy.x, xy.y):
		return
	var kind := GroundKind.PACK
	if steps != null:
		kind = steps.step(key, q, d, 0.0, 0.5)[0]
		if kind < 0 or kind == GroundKind.HARD:
			return
	_stamp(at, 0.1, 0.45, 0)
	pimg.set_pixel(xy.x, xy.y, Color(c.x - xy.x, c.y - xy.y, fposmod(atan2(dn.y, dn.x), TAU) / TAU, (53 + 4 * kind) / 255.0))


## plants run over round world point p (radius r metres), how hard 0..1
func trample(p: Vector2, r: float, hard: float) -> void:
	_stamp(p, r, hard, 1)


func _stamp(p: Vector2, r: float, v: float, ch: int) -> void:
	var t := fmod(now, 256.0)
	var tc := int(t) & 255
	var q := (p - origin) / TEXEL
	var rr := maxf(r / TEXEL * 0.5, 0.5)
	var cells := _cells(q, rr)
	if cells.is_empty():          # outside the square (a far walker): nothing to write, nothing to upload
		return
	for xy in cells:
		var c := img.get_pixel(xy.x, xy.y)
		if ch == 0:
			c.g = maxf(v, c.g if _fresh(c.r8, t) else 0.0)
			c.r = tc / 255.0
			if pimg.get_pixel(xy.x, xy.y).a > 0.0:     # a tyre or a new print over an old print: the old one is gone
				pimg.set_pixel(xy.x, xy.y, Color(0, 0, 0, 0))
		else:
			c.a = maxf(v, c.a if _fresh(c.b8, t) else 0.0)
			c.b = tc / 255.0
		img.set_pixel(xy.x, xy.y, c)
	_log.append([q.x, q.y, rr, now, ch])
	if ch == 0:
		_mark(q.x, q.y, rr)
	stamps += 1
	_dirty = true


## the texels a stamp covers (a round brush when it is more than a few texels across)
func _cells(q: Vector2, rr: float) -> Array:
	var out: Array = []
	var x0 := int(floor(q.x - rr + 0.5))
	var x1 := int(floor(q.x + rr - 0.5))
	var y0 := int(floor(q.y - rr + 0.5))
	var y1 := int(floor(q.y + rr - 0.5))
	for y in range(maxi(y0, 0), mini(y1, SIZE - 1) + 1):
		for x in range(maxi(x0, 0), mini(x1, SIZE - 1) + 1):
			if rr > 1.5 and Vector2(x + 0.5, y + 0.5).distance_to(q) > rr:
				continue
			out.append(Vector2i(x, y))
	return out


## was this texel pressed recently (so a new stamp adds to it rather than replacing it)?
func _fresh(code: int, t: float) -> bool:
	return fmod(t - code + 512.0, 256.0) < 20.0


func _process(delta: float) -> void:
	now += delta
	_upload_t -= delta
	if _dirty and _upload_t <= 0.0:
		_upload_t = 0.2
		_dirty = false
		if tex.get_width() == SIZE:
			tex.update(img)
			ptex.update(pimg)
			_send_any()
		else:
			tex = ImageTexture.create_from_image(img)
			RenderingServer.global_shader_parameter_set("trail_map", tex)
		_tex_origin = origin
	_snow_step(delta)
	_sweep_t -= delta
	if _sweep_t <= 0.0:
		_sweep_t = 4.0
		_sweep()
	_globals()


## clear stamps older than LIFE (unless written again since), before their time code comes round again
func _sweep() -> void:
	var changed := false
	var t := fmod(now, 256.0)
	while _head < _log.size() and now - float(_log[_head][3]) > LIFE:
		var e: Array = _log[_head]
		_head += 1
		for xy in _cells(Vector2(e[0], e[1]), e[2]):
			var c := img.get_pixel(xy.x, xy.y)
			var code: int = c.r8 if e[4] == 0 else c.b8
			if fmod(t - code + 512.0, 256.0) > LIFE - 10.0:      # not pressed again since
				if e[4] == 0:
					c.g = 0.0
					pimg.set_pixel(xy.x, xy.y, Color(0, 0, 0, 0))
				else:
					c.a = 0.0
				img.set_pixel(xy.x, xy.y, c)
				changed = true
	if _head > 2048:
		_log = _log.slice(_head)
		_head = 0
	if changed:
		_remark()
		_dirty = true


# ------------------------------------------------------------------ ways through deep snow (12-31)
## Grigor on Version 2's snow, and now here: whoever walks digs a way that stays behind him, single holes where it is
## shallow, one open trench at the hips. Kept as distances to the edge (pixel/snow_path.gdshaderinc says how it is read),
## in the picture of the tiles, which grows from 64 x 64 to 512 x 576 the first time anybody steps into snow. The ways
## themselves are a list, so they are still there when he comes back, and fill in slowly, fast while it snows.
const PRINT_MAX := 0.22           # metres of snow a boot print shows in; deeper, the leg makes a hole
const WAY_LIFE := 1500.0          # seconds a way lies open in still air
const WAYS := 6000

var snow_at := Callable()         # (x, z) -> metres of snow lying there
var snowing := 0.0                # 0..1: how hard it snows: ways fill in ten times as fast
var ways: Array = []              # [a, b, half width, when (snow clock), 0 = a way / 1 = a hole], oldest first
var snow_t := 0.0                 # the clock they age by
var _sn := PackedByteArray()      # rows 0..511 of the picture: R holes, G ways
var _new := PackedByteArray()     # the next one, being drawn a little each frame as they age
var _new_i := -1
var _redo_t := 0.0
var _waders := {}                 # walker key -> [last place, metres since a hole, side]


## how much legs plough in snow this deep (snow_path.gdshaderinc snow_plough: change both)
static func plough(d: float) -> float:
	return smoothstep(0.30, 0.62, d)


static func way_r(d: float) -> float:
	return lerpf(0.17, 0.33, smoothstep(0.2, 0.95, d))


## somebody stands at q in d metres of snow: call every frame while he is in it, d = 0 when he is out of it
func wade(key: Variant, q: Vector2, d: float) -> void:
	if d <= PRINT_MAX:
		_waders.erase(key)
		return
	var w: Array = _waders.get(key, [])
	if w.is_empty() or (w[0] as Vector2).distance_to(q) > 3.0:
		_waders[key] = [q, 0.0, 1.0]
		_way([q, q, way_r(d) * 0.8, snow_t, 1])
		return
	var a: Vector2 = w[0]
	var go := q - a
	var l := go.length()
	if l < 0.28:
		return
	var dn := go / l
	w[0] = q
	_way([a, q, way_r(d), snow_t, 0])
	w[1] = float(w[1]) + l
	if float(w[1]) >= 0.52:
		w[1] = 0.0
		w[2] = -float(w[2])
		var at := q + Vector2(-dn.y, dn.x) * 0.12 * float(w[2])
		_way([at - dn * 0.12, at + dn * 0.08, 0.125, snow_t, 1])


func _way(w: Array) -> void:
	ways.append(w)
	if ways.size() > WAYS:
		ways = ways.slice(WAYS / 6)
		_new_i = -1
	if _sn.is_empty():
		_sn.resize(SIZE * SIZE * 2)
	_draw_way(_sn, w)
	if _new_i >= 0:
		_draw_way(_new, w)
	_mark_way(w)
	_dirty = true


func _mark_way(w: Array) -> void:
	var mid := (((w[0] as Vector2) + (w[1] as Vector2)) * 0.5 - origin) / TEXEL
	_mark(mid.x, mid.y, ((w[0] as Vector2).distance_to(w[1]) * 0.5 + float(w[2]) + 0.6) / TEXEL)      # (0.6: seen over the edge, and the thrown snow beside it)


## its distance to the edge into the picture, each texel keeping the deepest
func _draw_way(to: PackedByteArray, w: Array) -> void:
	var r: float = w[2]
	r -= (r + 0.1) * smoothstep(0.25, 1.0, (snow_t - float(w[3])) / WAY_LIFE)      # the sides slump and blow in
	if r <= 0.0:
		return
	var a: Vector2 = (w[0] - origin) / TEXEL
	var b: Vector2 = (w[1] - origin) / TEXEL
	var m := (r + 0.4) / TEXEL
	var x0 := maxi(floori(minf(a.x, b.x) - m), 0)
	var x1 := mini(ceili(maxf(a.x, b.x) + m), SIZE - 1)
	var y0 := maxi(floori(minf(a.y, b.y) - m), 0)
	var y1 := mini(ceili(maxf(a.y, b.y) + m), SIZE - 1)
	if x0 > x1 or y0 > y1:
		return
	var ab := b - a
	var ll := maxf(ab.length_squared(), 0.0001)
	var ch := 1 - int(w[4])
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x + 0.5, y + 0.5) - a
			var d := (p - ab * clampf(p.dot(ab) / ll, 0.0, 1.0)).length() * TEXEL
			var v := int(clampf(0.5 + (r - d) / 0.8, 0.0, 1.0) * 255.0)
			var i := (y * SIZE + x) * 2 + ch
			if v > to[i]:
				to[i] = v


func _redo() -> void:
	_new_i = 0
	_new = PackedByteArray()
	_new.resize(SIZE * SIZE * 2)


func _snow_step(dt: float) -> void:
	if ways.is_empty() and _sn.is_empty():
		return
	snow_t += dt * (1.0 + 9.0 * snowing)
	if _new_i >= 0:
		var n := mini(_new_i + 40, ways.size())
		while _new_i < n:
			_draw_way(_new, ways[_new_i])
			_new_i += 1
		if _new_i >= ways.size():
			_new_i = -1
			_sn = _new
			_new = PackedByteArray()
			_dirty = true
		return
	_redo_t += dt * (1.0 + 9.0 * snowing)
	if _redo_t > 60.0 and not ways.is_empty():
		_redo_t = 0.0
		var k := 0
		while k < ways.size() and snow_t - float(ways[k][3]) > WAY_LIFE:
			k += 1
		if k > 0:
			ways = ways.slice(k)
			_remark()
		_redo()


## 0..1: is this spot on a way that is still open (easier to walk)?
func way_at(q: Vector2) -> float:
	if _sn.is_empty():
		return 0.0
	var c := ((q - origin) / TEXEL).floor()
	if c.x < 0 or c.y < 0 or c.x >= SIZE or c.y >= SIZE:
		return 0.0
	return smoothstep(0.40, 0.56, _sn[(int(c.y) * SIZE + int(c.x)) * 2 + 1] / 255.0)


## the tiles alone, or with the ways over them
func _send_any() -> void:
	if _sn.is_empty():
		any_tex.update(any)
		return
	var n := SIZE / TILE
	var pic := Image.create_empty(SIZE, SIZE + n, false, Image.FORMAT_RG8)
	pic.blit_rect(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RG8, _sn), Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	pic.blit_rect(any, Rect2i(0, 0, n, n), Vector2i(0, SIZE))
	if any_tex.get_width() == SIZE:
		any_tex.update(pic)
	else:
		any_tex = ImageTexture.create_from_image(pic)
		RenderingServer.global_shader_parameter_set("trail_any", any_tex)


## the game's numbers jumped (valley_main._planet_step): the ground is the same, so everything moves along
func shift(d: Vector2) -> void:
	origin += d
	_tex_origin += d
	_at += d
	for w in ways:
		w[0] += d
		w[1] += d
	for k in _waders:
		_waders[k][0] += d
	if steps != null:
		steps.shift()
	_feet.clear()
	_globals()
