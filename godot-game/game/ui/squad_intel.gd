class_name SquadIntel
extends Node
## What the Tactical window knows (Grigor 2026-12-13: only what the captain and squad see, ground already
## discovered, and recent ship scanner contacts; the rest stays blank).
##  - discovered ground: 4 m cells, marked inside everyone's sight (40 m x weather sight) as they move; the landing
##    pad area is known from the start (you were handed the pad map on landing)
##  - ground sketch: a 2 m-per-pixel picture of the place (pad, paths, wash, pond, cliffs, rocks, bushes, solid
##    props), drawn once; the window shows it only where the ground is discovered
##  - scanner: the Brask pings every 20 s (250 m); people nobody in the squad can see come back as fuzzy blips at
##    a rough spot that fade over 30 s
##  - radio fixes: a squad member out of sight shows where they were at their last radio fix (each line they say
##    by radio, and a quiet check-in every 15 s)

const CELL := 4.0
const SPAN := 384.0                     # metres across the known square, centred on the pad
const GN := int(SPAN / CELL)            # 96 discovery cells per side
const PX := 2.0                         # ground sketch: metres per pixel
const IN := int(SPAN / PX)              # 192 px
const SIGHT := 40.0
const SCAN_EVERY := 20.0
const SCAN_RANGE := 250.0
const BLIP_LIFE := 30.0
const FIX_EVERY := 15.0

var main: Node3D
var seen := PackedByteArray()
var ground: Image                       # IN x IN, RGBA8 categories as colours (see _paint)
var ground_rows := 0                    # rows painted so far (painted a few per frame, after a short wait)
var ground_tex: ImageTexture            # null until painted
var mask_img: Image                     # GN x GN, white = discovered
var mask_tex: ImageTexture
var dirty := true
var _mask_t := 0.0
var _paint_wait := 2.5
var blips: Array = []                   # {pos: Vector2, t: age, who: id}
var fixes := {}                         # person id -> {pos: Vector2, t: age}
var scan_t := 4.0
var _fix_t := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	seen.resize(GN * GN)
	ground = Image.create(IN, IN, false, Image.FORMAT_RGBA8)
	mask_img = Image.create(GN, GN, false, Image.FORMAT_L8)
	mask_tex = ImageTexture.create_from_image(mask_img)
	# the landing pad and apron: known from the start
	reveal(Vector2.ZERO, 62.0)


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x + SPAN * 0.5) / CELL), floori((p.y + SPAN * 0.5) / CELL))


func is_seen(p: Vector2) -> bool:
	var c := _cell(p)
	if c.x < 0 or c.y < 0 or c.x >= GN or c.y >= GN:
		return false
	return seen[c.y * GN + c.x] != 0


func reveal(centre: Vector2, r: float) -> void:
	var c0 := _cell(centre - Vector2(r, r))
	var c1 := _cell(centre + Vector2(r, r))
	for z in range(maxi(0, c0.y), mini(GN, c1.y + 1)):
		for x in range(maxi(0, c0.x), mini(GN, c1.x + 1)):
			var mid := Vector2((x + 0.5) * CELL - SPAN * 0.5, (z + 0.5) * CELL - SPAN * 0.5)
			if mid.distance_to(centre) <= r and seen[z * GN + x] == 0:
				seen[z * GN + x] = 1
				mask_img.set_pixel(x, z, Color.WHITE)
				dirty = true


func sight() -> float:
	var wx = main.get("weather")
	return SIGHT * (wx.sight_factor() if wx else 1.0)


## the captain and every squad member, as [id, world x z, is captain]
func eyes() -> Array:
	var out := [["you", flat(main.captain.global_position), true]]
	for p in main.people.squad:
		if p.visible and p.mode == "world":
			out.append([p.id, flat(p.world_pos()), false])
	return out


static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## can someone in the squad (or the captain) see this spot right now; not_by = a person id whose own eyes don't
## count (a squad member always knows where they are, but you only see them if someone else does)
func in_sight(p: Vector2, not_by := "") -> bool:
	var r := sight()
	for e in eyes():
		if e[0] != not_by and e[1].distance_to(p) <= r:
			return true
	return false


func _process(delta: float) -> void:
	if main == null or main.people == null:
		return
	_paint_wait -= delta
	if ground_rows < IN and _paint_wait <= 0.0:
		_paint_rows(6)
	var r := sight()
	for e in eyes():
		reveal(e[1], r)
	# radio fixes for the squad out of sight
	for p in main.people.squad:
		var pos := flat(p.world_pos())
		if in_sight(pos, p.id):
			fixes[p.id] = {"pos": pos, "t": 0.0, "live": true}
			continue
		var f: Dictionary = fixes.get(p.id, {"pos": pos, "t": 0.0})
		f["live"] = false
		f["t"] = float(f["t"]) + delta
		_fix_t[p.id] = float(_fix_t.get(p.id, 0.0)) + delta
		if _fix_t[p.id] >= FIX_EVERY:
			_fix_t[p.id] = 0.0
			f["pos"] = pos
			f["t"] = 0.0
		fixes[p.id] = f
	# the ship's scanner
	scan_t -= delta
	if scan_t <= 0.0:
		scan_t = SCAN_EVERY
		scan_from(flat(main.ship.global_position), SCAN_RANGE)
	for b in blips:
		b["t"] = float(b["t"]) + delta
	blips = blips.filter(func(b): return float(b["t"]) < BLIP_LIFE)
	_mask_t -= delta
	if dirty and _mask_t <= 0.0:
		_mask_t = 0.25
		dirty = false
		mask_tex.update(mask_img)


## a radio line from a squad member out of sight: a fresh fix where they are
func radio_fix(p: Person) -> void:
	if p and main.people.squad.has(p):
		fixes[p.id] = {"pos": flat(p.world_pos()), "t": 0.0, "live": false}
		_fix_t[p.id] = 0.0


## people within range that nobody can see come back as rough blips
func scan_from(at: Vector2, rng: float) -> int:
	var n := 0
	var who := []
	for p in main.people.everyone:
		if p.visible and p.mode == "world" and not main.people.squad.has(p):
			who.append([p.id, flat(p.world_pos())])
	for w in main.get("watchers") if main.get("watchers") != null else []:
		who.append(["w_" + w.name, flat(w.global_position)])
	for x in who:
		var pos: Vector2 = x[1]
		if pos.distance_to(at) > rng or in_sight(pos):
			continue
		blips = blips.filter(func(b): return b["who"] != x[0])
		var off := Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-5.0, 5.0))
		blips.append({"pos": pos + off, "t": 0.0, "who": x[0]})
		n += 1
	return n


# ------------------------------------------------------------------ the ground sketch (colours are categories)
const C_GROUND := Color(0.937, 0.902, 0.831, 0.07)
const C_PAD := Color(0.937, 0.902, 0.831, 0.20)
const C_SAND := Color(0.85, 0.74, 0.55, 0.16)
const C_WATER := Color(0.48, 0.62, 0.74, 0.55)
const C_CLIFF := Color(0.937, 0.902, 0.831, 0.34)
const C_BUSH := Color(0.62, 0.70, 0.48, 0.34)
const C_ROCK := Color(0.937, 0.902, 0.831, 0.55)
const C_SOLID := Color(0.937, 0.902, 0.831, 0.62)


func _paint_rows(k: int) -> void:
	var place = main.get("place")
	for i in k:
		if ground_rows >= IN:
			break
		var z := (ground_rows + 0.5) * PX - SPAN * 0.5
		for xi in IN:
			var x := (xi + 0.5) * PX - SPAN * 0.5
			ground.set_pixel(xi, ground_rows, _cat(place, x, z))
		ground_rows += 1
	if ground_rows >= IN:
		ground_tex = ImageTexture.create_from_image(ground)


func _cat(place, x: float, z: float) -> Color:
	if place == null:
		return C_PAD if maxf(absf(x), absf(z)) < 52.5 else C_GROUND
	if main.nav and main.nav._static.has(Vector2i(floori(x), floori(z))):
		return C_SOLID
	if place.pond and place.pond.depth_at(x, z) > 0.05:
		return C_WATER
	var s: StringName = place.surface_at(Vector3(x, 0, z))
	if s == &"hard":
		if maxf(absf(x), absf(z)) < 52.5:
			return C_PAD
		return C_CLIFF
	if s == &"sand" or s == &"silt":
		return C_SAND
	if place.normal_at(x, z).y < 0.82:
		return C_CLIFF
	return C_GROUND


## bushes (cover) and rocks near a point, for the window to draw as clean shapes: [[pos, r, is_rock]]
func things_in(rect: Rect2) -> Array:
	var out := []
	var place = main.get("place")
	if place == null or place.foliage == null:
		return out
	for b in place.foliage.bushes:
		var p := flat(b["pos"])
		if rect.has_point(p) and is_seen(p):
			out.append([p, maxf(float(b["r"]), 0.8), false])
	for b in place.foliage.blockers:
		var p2 := flat(b["pos"])
		if rect.has_point(p2) and is_seen(p2):
			out.append([p2, maxf(float(b["r"]), 0.8), true])
	return out


func _stamp_things(place) -> void:
	if place == null or place.foliage == null:
		return
	for b in place.foliage.bushes:
		_disc(flat(b["pos"]), maxf(float(b["r"]), 1.0), C_BUSH)
	for b in place.foliage.blockers:
		_disc(flat(b["pos"]), maxf(float(b["r"]), 1.0), C_ROCK)


func _disc(c: Vector2, r: float, col: Color) -> void:
	var p0 := Vector2i(floori((c.x - r + SPAN * 0.5) / PX), floori((c.y - r + SPAN * 0.5) / PX))
	var p1 := Vector2i(floori((c.x + r + SPAN * 0.5) / PX), floori((c.y + r + SPAN * 0.5) / PX))
	for y in range(maxi(0, p0.y), mini(IN, p1.y + 1)):
		for x in range(maxi(0, p0.x), mini(IN, p1.x + 1)):
			var w := Vector2((x + 0.5) * PX - SPAN * 0.5, (y + 0.5) * PX - SPAN * 0.5)
			if w.distance_to(c) <= r:
				ground.set_pixel(x, y, col)


## paint the rest of the ground picture now (tests, or the first time the window opens before it is done)
func finish_ground() -> void:
	while ground_rows < IN:
		_paint_rows(16)


## world x z -> 0..1 on the ground picture
static func uv_of(p: Vector2) -> Vector2:
	return (p + Vector2(SPAN, SPAN) * 0.5) / SPAN
