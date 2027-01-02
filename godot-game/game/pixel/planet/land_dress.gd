class_name LandDress
extends RefCounted
## Sets out one 128 m square of the planet from LandKits (WideLand.dress hands it over). The same square always gets the
## same things, also after the game's numbers have jumped (Planet.jump), and where two lands meet their plants mix the way
## the colours of their ground do. Trees stand in the groves the ground and the far canopy draw too (Planet.grove).

const BIG := 260                       # tries for trees and rocks, as in the valley
const TINY := 900                      # and for what grows underfoot
const BEACH := 3.2                     # metres above the sea that are beach
const DRIFT := 32.0                    # the small plants of one kind keep company over this many metres (a share of 65536)

var g: PixelGround
var p: PixelPieces
var roads_clear: Callable              # (x, z, room) -> bool: nothing else stands or runs there
var _gone: Array = []                  # the atlases that are not here while this square is set out: their things wait
var _lava := false                     # its rivers and streams of lava may run through this square
var late := {}                         # squares set out while a land's pictures were still on their way


## the squares whose missing pictures have come: they are set out again
func arrived(busy: Variant = null) -> Array:
	var out := []
	for k in late:
		if busy is Vector2i and k == busy:
			continue                       # (still being set out: when it stands)
		var all := true
		for a in late[k]:
			all = p.art_here(a) and all        # (each is asked, so they come in side by side)
		if all:
			out.append(k)
	for k in out:
		late.erase(k)
	return out


func dress(key: Vector2i, small: bool, s: ValleyScatter = null) -> void:
	var pl := g.planet
	var ch := ValleyScatter.CH
	var x0 := key.x * ch
	var z0 := key.y * ch
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x + pl.origin.x / 128, key.y + pl.origin.y / 128, 77))
	var ground := pl.sheet(x0, z0, ch)
	var whole := g.planet_w(x0 + ch * 0.5, z0 + ch * 0.5) >= 1.0 and g.planet_w(x0, z0) >= 1.0 and g.planet_w(x0 + ch, z0 + ch) >= 1.0
	var only := pl.only_land(x0, z0, ch)
	var snow := PlanetRecipe.land_ix("snow")
	var kits := {}
	var missing := []
	var here := {}
	if only >= 0:
		here[only] = true
	else:
		for j in 5:
			for i in 5:
				for r in [0.1, 0.4, 0.6, 0.9]:
					here[pl.land_for(x0 + i * ch * 0.25, z0 + j * ch * 0.25, r)] = true
	var sea := false
	for j in ground.n:
		for i in ground.n:
			var k: int = j * ground.n + i
			sea = sea or ground.lv[k] <= PlanetRecipe.SEA_Y and ground.v[k].x < PlanetRecipe.SEA_Y + 8.0
	if sea:
		here[PlanetRecipe.land_ix("coast")] = true
	for l in here:
		var id: String = PlanetRecipe.LANDS[l]["id"]
		for a in LandKits.atlases(id, p.lib):
			if not p.art_here(a):
				missing.append(a)
		kits[l] = LandKits.KITS[id]
	var si := pl.sights
	var own := si.pieces_in(x0, z0, ch)          # what belongs to a sight that stands here (PlanetSights)
	var seen := si.in_square(x0, z0, ch)
	for e in own:
		if p.has(e[0]) and not missing.has(p.piece(e[0])["atlas"]) and not p.art_here(p.piece(e[0])["atlas"]):
			missing.append(p.piece(e[0])["atlas"])
	_gone = missing
	_lava = here.has(PlanetRecipe.land_ix("lava"))
	if missing.is_empty():
		late.erase(key)
	else:
		late[key] = missing
	var coast: Dictionary = LandKits.KITS["coast"]
	var stood: Array[Vector3] = []             # x, z, room of the big things
	for e in own:
		if p.has(e[0]) and not _gone.has(p.piece(e[0])["atlas"]):
			stood.append(Vector3(e[1], e[2], float(p.piece(e[0])["footprint_r"]) * e[3] * 1.3 + 0.5))
			p.add(e[0], Vector3(e[1], ground.at(e[1], e[2]).x if whole else g.height_at(e[1], e[2]), e[2]), e[3], e[4])
	# one of the great rocks, in this land's stone: on level ground, in the middle of its square so no neighbour grows into it
	if AppBuild.on():
		var gr := RandomNumberGenerator.new()
		gr.seed = hash(Vector3i(key.x + pl.origin.x / 128, key.y + pl.origin.y / 128, 4711))
		var x := x0 + ch * gr.randf_range(0.34, 0.66)
		var z := z0 + ch * gr.randf_range(0.34, 0.66)
		var kit: Dictionary = kits.get(only if only >= 0 else pl.land_for(x, z, 0.5), {})
		if gr.randf() < float(kit.get("great_n", 0.0)) and not sea and not seen and not here.has(snow):
			var pick: Array = _pick_row(gr, kit["great"])
			var r := 21.0 if pick[0] == "rock_arch" else float(p.piece(pick[0]).get("footprint_r", 8.0))
			var mid := ground.at(x, z)
			var flat := mid.w < -0.3
			for q in 8:
				var e := ground.at(x + cos(q * TAU / 8.0) * r, z + sin(q * TAU / 8.0) * r)
				flat = flat and absf(e.x - mid.x) < 0.5 + 0.06 * r and e.w < -0.2
			if flat and p.has(pick[0]) and roads_clear.call(x, z, r + 8.0) and not _gone.has(p.piece(pick[0])["atlas"]):
				stood.append(Vector3(x, z, r * 1.25 + 1.0))
				p.add(pick[0], Vector3(x, mid.x if whole else g.height_at(x, z), z), gr.randf_range(0.85, 1.1), gr.randf() < 0.5, 1.0, pick[2])
	# single things to steer by: a stack, a great tree, a wreck of ribs in the sand
	for i in 3:
		var x := x0 + rng.randf() * ch
		var z := z0 + rng.randf() * ch
		var kit: Dictionary = kits.get(only if only >= 0 else pl.land_for(x, z, rng.randf()), {})
		var roll := rng.randf()
		var w := ground.at(x, z)
		if seen and si.room_at(x, z).w > 0.0:
			continue
		if kit.is_empty() or roll > float(kit["lone_n"]) / 3.0 or w.w > -0.3 or absf(w.y) + absf(w.z) > 0.30 or here.has(snow) and pl.snow_at(x, z) > 0.3:
			continue
		_big(_pick(rng, kit["lone"]), x, z, w, rng, stood, 5.0, whole)
	for i in BIG:
		if s != null and i & 7 == 0:
			await s.breath()
		var x := x0 + rng.randf() * ch
		var z := z0 + rng.randf() * ch
		var roll := rng.randf()
		var kit: Dictionary = kits.get(only if only >= 0 else pl.land_for(x, z, rng.randf()), {})
		if kit.is_empty() or here.has(snow) and pl.snow_at(x, z) > 0.3:      # (nothing of another land stands in the snow: SnowDress)
			continue
		var w := ground.at(x, z)
		if w.w > float(kit.get("wade", -0.25)):
			continue
		if seen:
			var rm := si.room_at(x, z)
			if rm.x > 0.5 or rm.y > 0.2 or rm.z > -2.0:
				continue
		if sea and _beach(w) and kit["shore"] != "":
			if w.w > -1.0:
				continue
			if kit["shore"] != "palm" or w.w > -1.6:
				if roll < 0.02:
					_big("co_tiderock", x, z, w, rng, stood, 3.0, whole)
				continue
			kit = coast
		var gv := pl.grove(x, z)
		var slope := 1.0 - 1.0 / sqrt(1.0 + w.y * w.y + w.z * w.z)
		var want := lerpf(float(kit["open"]), float(kit["tree"]), gv.x)
		var gap: float = kit["gap"]
		if roll < want * 2.4 and slope < 0.16:
			# 01-01 (Grigor from the ship: "the terrain looks repetitive"): trees at even distances read as a pattern, so they
			# keep company: thick in some stretches of a few hundred metres, next to none in others, some nearly touching
			var herd := clampf((gap - 6.0) / 12.0, 0.0, 0.9)      # (a closed wood stays one: the far canopy draws the same groves)
			var far := pl.grove((x + pl.origin.x) * 0.17 + 311.0, (z + pl.origin.y) * 0.17 + 97.0)
			want *= lerpf(1.0, 2.4 * smoothstep(0.42, 0.72, far.y), herd)
			gap *= lerpf(1.0, 0.3 + 1.1 * rng.randf() * rng.randf(), herd)
		if roll < want and slope < 0.16:
			_big(_pick(rng, kit["trees"]), x, z, w, rng, stood, gap, whole)
			continue
		roll = rng.randf()
		if slope > 0.13:
			if roll < 0.13 and not (kit["steep"] as Array).is_empty():
				_big(_pick(rng, kit["steep"]), x, z, w, rng, stood, 3.0, whole)
		elif roll < float(kit["rock"]) * 2.4 * smoothstep(0.52, 0.80, gv.y):
			_big(_pick(rng, kit["rocks"]), x, z, w, rng, stood, 2.4, whole)
		elif kit.has("edge") and roll > 1.0 - float(kit["edge_n"]) * (1.0 - absf(gv.x * 2.0 - 1.0)) * 2.0:
			_big(_pick(rng, kit["edge"]), x, z, w, rng, stood, 2.2, whole)
	if not small:
		return
	for i in TINY:
		if s != null and i & 7 == 0:
			await s.breath()
		var x := x0 + rng.randf() * ch
		var z := z0 + rng.randf() * ch
		var roll := rng.randf()
		var deal := rng.randf()
		if roll > 0.5:
			continue
		var kit: Dictionary = kits.get(only if only >= 0 else pl.land_for(x, z, rng.randf()), {})
		if kit.is_empty() or here.has(snow) and pl.snow_at(x, z) > 0.3:      # (nothing of another land stands in the snow: SnowDress)
			continue
		var w := ground.at(x, z)
		if sea and _beach(w) and kit["shore"] != "":
			kit = coast
		if w.w > -1.1 and kit.has("wet") and not (seen and si.liquid(x, z)[0] not in ["", "water"]):
			if roll < float(kit["wet_n"]):
				var fits: Array = (kit["wet"] as Array).filter(func(e): return w.w > e[2] and w.w < e[3])
				if not fits.is_empty():
					_small(_pick(rng, fits), x, z, w, rng, whole)
					continue
		if seen:
			var rm := si.room_at(x, z)
			if rm.y > 0.2 or rm.z > -0.4:
				continue
		if w.w > -0.12 or w.y * w.y + w.z * w.z > 0.36:
			continue
		var gv := pl.grove(x, z)
		var table: Array = kit["small"]
		var dens: float = kit["small_n"]
		if kit.has("under") and deal < gv.x:
			table = kit["under"]
			dens = kit["under_n"]
		if kit.has("tufts"):                  # (thinly grown lands: their plants stand together, the rest is bare)
			dens *= lerpf(1.0, 3.2 * smoothstep(0.45, 0.85, gv.y), kit["tufts"])
		if roll > dens or table.is_empty():
			continue
		var id := _pick(rng, table)
		if deal > 0.45:                       # most of them keep to the kind that grows in this patch
			var r2 := RandomNumberGenerator.new()
			r2.seed = hash(Vector3i(posmod(floori(x / DRIFT), 2048), posmod(floori(z / DRIFT), 2048), table.size()))
			id = _pick(r2, table)
		_small(id, x, z, w, rng, whole)


## dry ground just above the sea
static func _beach(w: Vector4) -> bool:
	return w.w <= 0.0 and w.w > -BEACH and w.x + w.w < PlanetRecipe.SEA_Y + 0.01


func _big(id: String, x: float, z: float, w: Vector4, rng: RandomNumberGenerator, stood: Array[Vector3], gap: float, whole: bool) -> void:
	var k := rng.randf_range(0.8, 1.2)
	var flip := rng.randf() < 0.5
	if id == "" or not p.has(id):
		return
	var room := maxf(gap, float(p.piece(id)["footprint_r"]) * 1.6 + 1.0)
	for q in stood:
		var d := maxf(room, q.z) if gap > 3.0 else room * 0.5 + q.z * 0.4
		if (q.x - x) * (q.x - x) + (q.y - z) * (q.y - z) < d * d:
			return
	if not roads_clear.call(x, z, 5.0) or _lava and g.planet.sights.lava(x, z).x > -2.0:
		return
	stood.append(Vector3(x, z, room))
	if not _gone.is_empty() and _gone.has(p.piece(id)["atlas"]):
		return
	p.add(id, Vector3(x, w.x if whole else g.height_at(x, z), z), k, flip)


func _small(id: String, x: float, z: float, w: Vector4, rng: RandomNumberGenerator, whole: bool) -> void:
	var k := rng.randf_range(0.75, 1.2)
	var flip := rng.randf() < 0.5
	if id != "" and p.has(id) and not (_lava and g.planet.sights.lava(x, z).x > -1.2) and roads_clear.call(x, z, -4.0) and not (not _gone.is_empty() and _gone.has(p.piece(id)["atlas"])):
		p.add(id, Vector3(x, w.x if whole else g.height_at(x, z), z), k, flip)


static func _pick_row(rng: RandomNumberGenerator, table: Array) -> Array:
	var sum := 0.0
	for e in table:
		sum += e[1]
	var r := rng.randf() * sum
	for e in table:
		r -= e[1]
		if r <= 0.0:
			return e
	return table[-1]


static func _pick(rng: RandomNumberGenerator, table: Array) -> String:
	var tot := 0.0
	for e in table:
		tot += e[1]
	var r := rng.randf() * tot
	for e in table:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return table[0][0] if not table.is_empty() else ""
