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
var pimg: Image                   # boot prints: R, G where in the texel, B heading (0..1 = 0..360 deg), A foot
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
	any = Image.create_empty(SIZE / TILE, SIZE / TILE, false, Image.FORMAT_R8)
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
	if float(f[1]) < 0.75:
		return
	f[1] = 0.0
	f[2] = -float(f[2])
	if absf(p.x) > 37.0 or absf(p.z) > 37.0:     # not on the pad's concrete
		boot(q, d, float(f[2]), 0.5)
	trample(q, 1.0, 0.3)


## one boot print: q where the walker is, d the way they walk, foot -1 left / 1 right (set 0.13 m to that side)
func boot(q: Vector2, d: Vector2, foot: float, depth: float) -> void:
	var dn := d.normalized()
	var at := q + Vector2(-dn.y, dn.x) * 0.13 * foot
	var c := ((at - origin) / TEXEL)
	var xy := Vector2i(c.floor())
	if xy.x < 0 or xy.y < 0 or xy.x >= SIZE or xy.y >= SIZE or _in_rut(xy.x, xy.y):
		return
	_stamp(at, 0.1, depth, 0)                     # (one texel: its age and depth)
	var ang := fposmod(atan2(dn.y, dn.x), TAU) / TAU
	pimg.set_pixel(xy.x, xy.y, Color(c.x - xy.x, c.y - xy.y, ang, 0.5 if foot < 0.0 else 1.0))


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
## left and right in turn (prints image A = 0.3)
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
	_stamp(at, 0.1, 0.45, 0)
	pimg.set_pixel(xy.x, xy.y, Color(c.x - xy.x, c.y - xy.y, fposmod(atan2(dn.y, dn.x), TAU) / TAU, 0.3))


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
			any_tex.update(any)
		else:
			tex = ImageTexture.create_from_image(img)
			RenderingServer.global_shader_parameter_set("trail_map", tex)
		_tex_origin = origin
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
