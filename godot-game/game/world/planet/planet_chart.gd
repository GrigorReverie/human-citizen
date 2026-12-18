class_name PlanetChart
extends RefCounted
## Paints the chart of a PlanetMap: biome colours, soft hill shade, faint contour lines (thin every MINOR m,
## darker every MAJOR m), lake shores, and the three discovery states (never seen = black, seen before =
## washed out, in sight now = full colour). Rows are painted a few at a time so a phone never stalls.

const MINOR := 100.0
const MAJOR := 500.0
const SEEN_CELL := 4000.0       # discovery grid cell, metres (250 x 250 cells)

var map: PlanetMap
var px := 512
var image: Image
var _row := 0
var _hgrid := PackedFloat32Array()   # (px+2)^2 heights incl. a 1 px border for shading
var counts := {}
## discovery
var seen := PackedByteArray()        # 0 never, 1 seen before
var now_pos := Vector2.INF
var now_r := 0.0
var fog := true
## a window chart (the zoomed-in repaint): paints `span` metres from `org`; the default is the whole map
var org := Vector2(-PlanetMap.HALF, -PlanetMap.HALF)
var span := PlanetMap.SIZE
var minor := MINOR              # contour spacing; a close window uses 10 m / 50 m (the forest valley's rule)
var major := MAJOR



func _init(m: PlanetMap, size_px: int = 512) -> void:
	map = m
	px = size_px
	image = Image.create(px, px, false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	var n := int(PlanetMap.SIZE / SEEN_CELL)
	seen.resize(n * n)
	seen.fill(0)


func metres_per_px() -> float:
	return span / float(px)


func world_to_px(p: Vector2) -> Vector2:
	return (p - org) / metres_per_px()


func px_to_world(v: Vector2) -> Vector2:
	return v * metres_per_px() + org


func done() -> bool:
	return _row >= px


## Paint up to `rows` more rows of terrain. Returns true while there is more to do.
func step(rows: int = 8) -> bool:
	if _hgrid.is_empty():
		_hgrid.resize((px + 2) * (px + 2))
		_hgrid.fill(NAN)
	var mpp := metres_per_px()
	var r1 := mini(_row + rows, px)
	while _row < r1:
		var y := _row
		for xx in range(-1, px + 1):
			_hgrid[(y + 1) * (px + 2) + xx + 1] = map.height((xx + 0.5) * mpp + org.x, (y + 0.5) * mpp + org.y)
		if y > 0:
			_paint_row(y - 1)
		_row += 1
	if _row >= px:
		# last row needs the row below
		for xx in range(-1, px + 1):
			_hgrid[(px + 1) * (px + 2) + xx + 1] = map.height((xx + 0.5) * mpp + org.x, (px + 0.5) * mpp + org.y)
		_paint_row(px - 1)
		return false
	return true


func _hg(xx: int, y: int) -> float:
	return _hgrid[(y + 1) * (px + 2) + xx + 1]


func _paint_row(y: int) -> void:
	var mpp := metres_per_px()
	var sun := Vector3(-0.5, 0.75, -0.45).normalized()   # light from the upper left, like the game
	if y == 0:
		# row -1 (the border above) was filled when y = -1 would have been; copy row 0 for shading only
		for xx in range(-1, px + 1):
			_hgrid[xx + 1] = _hgrid[(px + 2) + xx + 1]
	for xx in px:
		var h := _hg(xx, y)
		var wx := (xx + 0.5) * mpp + org.x
		var wz := (y + 0.5) * mpp + org.y
		var b := map.biome(wx, wz, h)
		counts[b] = int(counts.get(b, 0)) + 1
		var c := map.colour(b)
		# hill shade
		var dx := (_hg(xx + 1, y) - _hg(xx - 1, y)) / (2.0 * mpp)
		var dz := (_hg(xx, y + 1) - _hg(xx, y - 1)) / (2.0 * mpp)
		var nrm := Vector3(-dx * 4.0, 1.0, -dz * 4.0).normalized()
		var lit := clampf(nrm.dot(sun), 0.0, 1.0)
		c = c.darkened(0.28 * (1.0 - lit)).lightened(0.08 * lit)
		if h < 0.0:
			var depth := clampf(-h / 300.0, 0.0, 1.0)
			c = map.colour(&"lake").darkened(0.25 * depth)
		else:
			# contour lines: a cell where the height crosses a multiple of MINOR / MAJOR
			var hm := _hg(xx + 1, y)
			var hd := _hg(xx, y + 1)
			if floorf(h / minor) != floorf(hm / minor) or floorf(h / minor) != floorf(hd / minor):
				var major := floorf(h / major) != floorf(hm / major) or floorf(h / major) != floorf(hd / major)
				c = c.darkened(0.26 if major else 0.1)
		image.set_pixel(xx, y, _fogged(c, wx, wz))


func _fogged(c: Color, wx: float, wz: float) -> Color:
	if not fog:
		return c
	if now_pos != Vector2.INF and Vector2(wx, wz).distance_to(now_pos) < now_r:
		return c
	var n := int(PlanetMap.SIZE / SEEN_CELL)
	var ix := clampi(int((wx + PlanetMap.HALF) / SEEN_CELL), 0, n - 1)
	var iz := clampi(int((wz + PlanetMap.HALF) / SEEN_CELL), 0, n - 1)
	if seen[iz * n + ix] == 0:
		return Color.BLACK
	var g := c.get_luminance()
	return c.lerp(Color(g, g, g), 0.55).darkened(0.1)


## Walk the captain / ship: mark cells in sight as seen and remember where "now" is. sight_m = how far he sees.
func reveal(p: Vector2, sight_m: float) -> void:
	now_pos = p
	now_r = sight_m
	var n := int(PlanetMap.SIZE / SEEN_CELL)
	var cr := int(ceil(sight_m / SEEN_CELL))
	var cx := int((p.x + PlanetMap.HALF) / SEEN_CELL)
	var cz := int((p.y + PlanetMap.HALF) / SEEN_CELL)
	for iz in range(maxi(cz - cr, 0), mini(cz + cr + 1, n)):
		for ix in range(maxi(cx - cr, 0), mini(cx + cr + 1, n)):
			var cp := Vector2((ix + 0.5) * SEEN_CELL - PlanetMap.HALF, (iz + 0.5) * SEEN_CELL - PlanetMap.HALF)
			if cp.distance_to(p) <= sight_m:
				seen[iz * n + ix] = 1


## Repaint from the stored heights (after fog changes). Cheap enough: no noise sampling.
func repaint() -> void:
	if _hgrid.is_empty() or _row < px:
		return          # still painting: the new fog shows when the rows come
	for y in px:
		_paint_row(y)


## A copy of the image with place markers on top (home, towns, caves, marker, you).
## hide = {"town"/"outpost"/"enemy"/"cave": true} leaves that kind out; big_dots false = the big places are drawn as icons by the view
func with_markers(marker: Vector2 = Vector2.INF, you: Vector2 = Vector2.INF, hide: Dictionary = {}, big_dots := true) -> Image:
	var im := image.duplicate() as Image
	for p in (map.places() if big_dots else []):
		if hide.has(p["kind"]):
			continue
		var q := world_to_px(p["pos"])
		var seen_it: bool = (not fog) or _is_known(p["pos"]) or p["kind"] != "cave"
		if not seen_it:
			continue
		match p["kind"]:
			"home": _dot(im, q, 4, Color("f5c451"))
			"town": _dot(im, q, 3, Color("f2ede0"))
			"cave": _dot(im, q, 2, Color("2b2118"))
	for p in map.minor_places():
		var q2 := world_to_px(p["pos"])
		if fog and not PlanetMap.shown(p):
			continue
		if p.get("hostile", false):
			if not hide.has("enemy"):
				_dot(im, q2, 2, Color("c2402f"))
		elif p["kind"] == "outpost":
			if not hide.has("outpost"):
				_dot(im, q2, 1, Color("e8dcc0"))
		elif hide.has("cave"):
			continue
		elif (not fog) or _is_known(p["pos"]):
			_dot(im, q2, 1, Color("2b2118"))
	if marker != Vector2.INF:
		_ring(im, world_to_px(marker), 6, Color("e8603c"))
	if you != Vector2.INF:
		_dot(im, world_to_px(you), 3, Color("5ec8e8"))
	return im


func _is_known(p: Vector2) -> bool:
	var n := int(PlanetMap.SIZE / SEEN_CELL)
	var ix := clampi(int((p.x + PlanetMap.HALF) / SEEN_CELL), 0, n - 1)
	var iz := clampi(int((p.y + PlanetMap.HALF) / SEEN_CELL), 0, n - 1)
	return seen[iz * n + ix] == 1


static func _dot(im: Image, q: Vector2, r: int, c: Color) -> void:
	for dy in range(-r - 1, r + 2):
		for dx in range(-r - 1, r + 2):
			var d := sqrt(float(dx * dx + dy * dy))
			var x := int(q.x) + dx
			var y := int(q.y) + dy
			if x < 0 or y < 0 or x >= im.get_width() or y >= im.get_height():
				continue
			if d <= r:
				im.set_pixel(x, y, c)
			elif d <= r + 1.2:
				im.set_pixel(x, y, Color(0.08, 0.06, 0.05))


static func _ring(im: Image, q: Vector2, r: int, c: Color) -> void:
	for a in 48:
		var ang := a * TAU / 48.0
		var x := int(q.x + cos(ang) * r)
		var y := int(q.y + sin(ang) * r)
		if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
			im.set_pixel(x, y, c)
