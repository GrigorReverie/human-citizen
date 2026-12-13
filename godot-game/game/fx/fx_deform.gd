class_name FxDeform
extends RefCounted
## Ground pressed and ploughed by walkers (deep snow): one depth map around the captain that every
## track is carved into. Carving keeps the deepest value, so paths that cross, turn and loop merge into
## one clean shape instead of stacking marks. Ground shaders that include fx_deform.gdshaderinc look into
## it from the camera (see Fx.register_ground). Snowfall and time slowly fill the tracks back in.
##
## Map: 1024 x 1024 px at 2.5 cm (25.6 m square), depth in two bytes per pixel (R high, G low; 0..MAX_DEPTH m),
## so steep hole walls shade smoothly, and B = snow pushed up above the surface (0..PILE_MAX m): the berms
## beside a deep path and the bow pushed ahead of a body wading through it.
## It slides with the captain in whole pixels; what slides out is forgotten.

const RES := 1024
const PX := 0.025                      # metres per pixel
const MAX_DEPTH := 1.3                 # a little above the waist
const PILE_MAX := 0.3
const SHIFT_AT := 5.0                  # re-centre once the focus is this far from the centre (m)

var image: Image
var texture: ImageTexture
var origin := Vector2(-RES * PX * 0.5, -RES * PX * 0.5)   # world x, z of pixel (0, 0)
var dirty := false
var stamps := 0                        # carves made (tests)
var _fill := 0.0                       # fill owed (fraction of depth), applied in steps
var _mats: Array[ShaderMaterial] = []


func _init() -> void:
	image = Image.create_empty(RES, RES, false, Image.FORMAT_RGB8)
	texture = ImageTexture.create_from_image(image)


func size() -> float:
	return RES * PX


func register(mat: ShaderMaterial) -> void:
	if not _mats.has(mat):
		_mats.append(mat)
	_push_window()


func _push_window() -> void:
	for m in _mats:
		m.set_shader_parameter("fx_def_tex", texture)
		m.set_shader_parameter("fx_def_win", Vector4(origin.x, origin.y, size(), 1.0))


## Keep the map centred near p (world). Moves the content by whole pixels.
func follow(p: Vector3) -> void:
	var c := origin + Vector2.ONE * size() * 0.5
	if absf(p.x - c.x) < SHIFT_AT and absf(p.z - c.y) < SHIFT_AT:
		return
	var want := Vector2(p.x, p.z) - Vector2.ONE * size() * 0.5
	var shift := Vector2i(roundi((want.x - origin.x) / PX), roundi((want.y - origin.y) / PX))
	var moved := Image.create_empty(RES, RES, false, Image.FORMAT_RGB8)
	moved.blit_rect(image, Rect2i(shift, Vector2i(RES, RES)), Vector2i.ZERO)
	image = moved
	origin += Vector2(shift) * PX
	texture.update(image)
	_push_window()


## Depth carved at world point p (m).
func depth_at(p: Vector3) -> float:
	var q := (Vector2(p.x, p.z) - origin) / PX
	var x := int(q.x)
	var y := int(q.y)
	if x < 0 or y < 0 or x >= RES or y >= RES:
		return 0.0
	return _px_get(x, y) * MAX_DEPTH


func _px_get(x: int, y: int) -> float:
	var c := image.get_pixel(x, y)
	return (roundf(c.r * 255.0) * 256.0 + roundf(c.g * 255.0)) / 65535.0


func _px_set(x: int, y: int, v: float, pile := -1.0) -> void:
	var q := int(roundf(clampf(v, 0.0, 1.0) * 65535.0))
	var b := image.get_pixel(x, y).b if pile < 0.0 else clampf(pile, 0.0, 1.0)
	image.set_pixel(x, y, Color(float(q >> 8) / 255.0, float(q & 255) / 255.0, b))


## Snow pushed up at world point p (m).
func pile_at(p: Vector3) -> float:
	var q := (Vector2(p.x, p.z) - origin) / PX
	var x := int(q.x)
	var y := int(q.y)
	if x < 0 or y < 0 or x >= RES or y >= RES:
		return 0.0
	return image.get_pixel(x, y).b * PILE_MAX


## Push snow up in a berm along a..b: a smooth ridge from r_in out to r_out (peak height h), the snow a
## wading body shoves aside, level with the body (nothing heaps up ahead of it).
## Never inside a carved track; the highest ridge wins where they overlap.
func berm(a: Vector2, b: Vector2, r_in: float, r_out: float, h: float, allow := Callable()) -> void:
	var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * r_out - origin) / PX
	var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * r_out - origin) / PX
	var x0 := maxi(int(lo.x), 0)
	var y0 := maxi(int(lo.y), 0)
	var x1 := mini(int(hi.x) + 1, RES - 1)
	var y1 := mini(int(hi.y) + 1, RES - 1)
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 1e-8)
	var changed := false
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var w := origin + Vector2(x + 0.5, y + 0.5) * PX
			var t_raw := (w - a).dot(ab) / l2
			var d := (w - (a + ab * clampf(t_raw, 0.0, 1.0))).length()
			if d <= r_in or d >= r_out:
				continue
			var u := (d - r_in) / (r_out - r_in)
			var bump := sin(PI * pow(u, 0.7))
			var hh := h
			if t_raw > 1.0:
				# sides only: the bank tapers off at the body instead of a bow running out ahead of it
				hh *= 1.0 - smoothstep(0.0, 0.2, (w - b).dot(ab) / sqrt(l2))
			var v := clampf(hh * bump * bump / PILE_MAX, 0.0, 1.0)
			var col := image.get_pixel(x, y)
			var carved := (roundf(col.r * 255.0) * 256.0 + roundf(col.g * 255.0)) / 65535.0 * MAX_DEPTH
			if v <= col.b + 0.004 or carved > 0.03:
				continue
			if allow.is_valid() and not allow.call(Vector3(w.x, 0, w.y)):
				continue
			col.b = v
			image.set_pixel(x, y, col)
			changed = true
	if changed:
		dirty = true


## Carve a tapered capsule from a (radius ra) to b (radius rb), depth da at a and db at b,
## with soft shoulders `soft` metres wide. `allow` (optional): Callable(world Vector3) -> bool,
## only pixels it allows are carved (so tracks stop at the edge of the snow).
func carve(a: Vector2, b: Vector2, ra: float, rb: float, da: float, db: float, soft: float, allow := Callable(), front := INF, slope := 0.0, back := true) -> void:
	var apron := soft * 0.6                 # the slope runs out past the radius: no hard rim
	if slope > 0.0:
		# a body-wide path: flat floor out to r, then walls that lean back at `slope` (rise per metre),
		# so the camera sees down into it (his legs show) instead of a shaft
		apron = maxf(apron, maxf(da, db) / slope)
	var rmax := maxf(ra, rb) + apron
	var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * rmax - origin) / PX
	var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * rmax - origin) / PX
	var x0 := maxi(int(lo.x), 0)
	var y0 := maxi(int(lo.y), 0)
	var x1 := mini(int(hi.x) + 1, RES - 1)
	var y1 := mini(int(hi.y) + 1, RES - 1)
	if x1 < x0 or y1 < y0:
		return
	# only test the ground per pixel where the corners disagree (an edge of the snow runs through)
	var check := false
	if allow.is_valid():
		var corners := [Vector2(x0, y0), Vector2(x1, y0), Vector2(x0, y1), Vector2(x1, y1)]
		var n_in := 0
		for c in corners:
			var w: Vector2 = origin + c * PX
			if allow.call(Vector3(w.x, 0, w.y)):
				n_in += 1
		if n_in == 0:
			var mid := (a + b) * 0.5
			if not allow.call(Vector3(mid.x, 0, mid.y)):
				return
			check = true
		elif n_in < 4:
			check = true
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 1e-8)
	var changed := false
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var w := origin + Vector2(x + 0.5, y + 0.5) * PX
			var t_raw := (w - a).dot(ab) / l2
			if t_raw < 0.0 and not back:
				continue                    # the last segment already cut behind this one
			if t_raw > 1.0 and (t_raw - 1.0) * sqrt(l2) >= front:
				continue
			var t := clampf(t_raw, 0.0, 1.0)
			var r := lerpf(ra, rb, t)
			var d := (w - (a + ab * t)).length()
			if d >= r + apron:
				continue
			var e: float
			if slope > 0.0:
				var lin := clampf(1.0 - (d - r) / apron, 0.0, 1.0)
				e = lerpf(lin, lin * lin * (3.0 - 2.0 * lin), 0.5)
			else:
				e = 1.0 - smoothstep(r - soft, r + apron, d)
			if t_raw > 1.0 and front < INF:
				# a wading body: the cut stops at its front instead of running a round end ahead of it
				var along := (w - b).dot(ab) / sqrt(l2)
				if along >= front:
					continue
				e *= 1.0 - smoothstep(front * 0.4, front, along)
			var depth := lerpf(da, db, t) * (e if slope > 0.0 else e * e * (3.0 - 2.0 * e))
			var v := clampf(depth / MAX_DEPTH, 0.0, 1.0)
			var old := _px_get(x, y)
			if v <= old + 0.002:
				continue
			if check and not allow.call(Vector3(w.x, 0, w.y)):
				continue
			# carving through a mound flattens it
			_px_set(x, y, v, image.get_pixel(x, y).b * (1.0 - e))
			changed = true
	if changed:
		dirty = true
		stamps += 1


## Tracks fill back in: `amount` = share of their depth lost (snowfall, wind, time).
func fill(amount: float) -> void:
	_fill += amount
	if _fill < 0.03:
		return
	image.adjust_bcs(1.0 - _fill, 1.0, 1.0)
	_fill = 0.0
	dirty = true


## Upload changes (once a frame at most).
func flush() -> void:
	if dirty:
		dirty = false
		texture.update(image)


func clear() -> void:
	image.fill(Color(0, 0, 0))
	dirty = true
