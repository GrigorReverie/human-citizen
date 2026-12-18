class_name PlanetStream
extends PlanetWindow
## The generated map as endless ground (planet round 3a): 255 m chunks are built round the captain as he walks and
## dropped behind him, always from the same PlanetMap functions as the chart, so a lake, forest or canyon on the chart
## is what he stands in. Local (0, 0) stays the landing spot (pad, Brask, crew); map metres = anchor + local metres.
##   FINE chunks (within FINE_R of him): 2.5 m ground, collision, its own Foliage (plants, firs, rocks), its own cover map.
##   COARSE chunks (out to COARSE_R): 8.5 m ground in the biome colours, nothing on it, so the edge never shows when zoomed out.
## Builds are coroutines on a frame budget (no threads in the web build), one chunk at a time; the first chunk
## under the pad is built before the first frame. A far walk (HOP_M from the landing spot) re-anchors: the scene
## restarts there, because float precision thins out far from the origin (planet_main does that).
## Same seed + anchor = same chunks, every time (per-chunk scatter seed).

const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const CH := 255.0                 # chunk side (m): 102 cells of 2.5 m
const FN := 103                   # fine vertices per side
const FSTEP := 2.5
const CN := 31                    # coarse vertices per side
const CSTEP := 8.5
const FINE_R := 300.0
const COARSE_R := 1100.0
const SKIRT := 3.0
## Grigor 12-17 ("should be seamless"): the re-anchor restarts the scene, which felt like a teleport the moment he left the seat far from the
## start (the ring built at once there). float32 is still 4 mm fine at 40 km, so the restart waits until then; the stream builds the detail
## around the ship as it flies instead (catch-up budget + look-ahead below).
const HOP_M := 1.0e12                # never: landing never restarts the world (Grigor 12-18); only the map TRAVEL button re-anchors
const CATCH_BUDGET_US := 14000    # frame budget for chunk builds while the ground right round the ship is still missing its detail
const LOOK_AHEAD_S := 2.5         # the plan also covers where the ship will be this many seconds from now (capped)
## MID chunks (Grigor 12-17: "the further I fly the less detail, it needs to be progressive as I fly and as I gain or lose altitude"):
## the 8.5 m ground of a coarse chunk plus the plants, bushes and rocks of a fine one (pixel rule: cards, melting to the ground tint),
## no collision. About a quarter of a fine chunk's build cost, so a phone can keep up while flying; they fill the ring between the
## fine chunks and the painted coarse ground, as wide as the plants can still be seen at the current zoom.
const MID_R_MAX := 520.0

var chunks := {}                  # Vector2i -> {node, fine, mat, foliage, hm}
var focus: Node3D
var _vel := Vector2.ZERO          # the focus' velocity (m/s, smoothed): the plan looks ahead along it
var catching_up := false          # true while the ground near the ship waits for its detail (the build budget is raised)
var _speed := 0.0                 # how fast the focus moves (m/s, smoothed): fast = wide view, so fewer of the expensive 2.5 m chunks
var _last_fp := Vector2(1.0e9, 1.0e9)
var _poll_dt := 0.0
var alt := 0.0                    # the flying ship's height above the ground (0 on foot): detail thins as it climbs
var detail_k := 1.0               # quality governor (round B): 1 = full reach, lower = the ground detail ends sooner
var fine_r := FINE_R
var mid_r := 0.0
var mid_k := 1.0                  # 0 = no mid ring (tests, A/B)
var loaded_mid := 0
var _mid := false                 # true while a MID chunk is being scatter-built (no solids, no small clutter)
var _lod_i := 0
var coarse_r := COARSE_R
var sfoliage: StreamFoliage
var budget_us := 5000
var loaded_fine := 0
var loaded_coarse := 0
var chunk_builds := 0
var _queue := {}                  # Vector2i -> fine (bool), what still has to be built
var _drop_q := {}                 # Vector2i -> true, far chunks waiting to be dropped, DROPS_PER_FRAME at a time (round C: no 500 ms hitch at 3 km)
const DROPS_PER_FRAME := 2
var _busy := false
var _t0 := 0
var _poll := 0.0
var _pool: Array = []             # fine ground materials of dropped chunks (fx keeps a list of them, so they are reused)
var _coarse_mat: ShaderMaterial
var _cur: Node3D                  # the chunk node being scatter-built (solids go there)
var _root: Node3D
var _hf_dirty := false
var _sheet_mat: StandardMaterial3D
var settlements: Array = []                # {q: Vector2 local centre, size, n, name, node} of the towns/outposts built now
var cave_lips: Array = []                 # {lip: Vector3 (local), id: String, name} of the cave rocks that are built now
var _roofs: Array = []                    # {mi, rect}: roofs that fade while the captain is under them
var _flats: Dictionary = {}               # town number -> Vector3(x, z, y): level ground under a town (pad + buildings)
var _clear: Array = []                    # Vector3(x, z, r): town ground, kept free of plants


func _init() -> void:
	super._init()


# ------------------------------------------------------------------ plumbing
func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x + CH * 0.5) / CH), floori((z + CH * 0.5) / CH))


func cell_dist(cell: Vector2i, p: Vector2) -> float:
	var dx := maxf(absf(p.x - cell.x * CH) - CH * 0.5, 0.0)
	var dz := maxf(absf(p.y - cell.y * CH) - CH * 0.5, 0.0)
	return sqrt(dx * dx + dz * dz)


## set when this stream leaves the tree (a travel reloads the scene): the chunk builds that were mid-await stop at the next
## slice instead of running on against a dead tree (thousands of errors, and the page froze on the phone)
var _dead := false


func _exit_tree() -> void:
	_dead = true


func _slice() -> void:
	if _dead or not is_inside_tree():
		_dead = true
		return
	if Time.get_ticks_usec() - _t0 > budget_us:
		await get_tree().process_frame
		_t0 = Time.get_ticks_usec()


func build_ground() -> void:
	top = 120.0
	_root = Node3D.new()
	_root.name = "Chunks"
	add_child(_root)
	_coarse_mat = _new_mat(false)
	_coarse_mat.set_shader_parameter("veg_on", 1.0)       # painted bushes on the ground that has no 3D plants (no edge against the detailed patch)


func _new_mat(register: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TERRAIN_SHADER
	m.set_shader_parameter("use_bt", 1.0)
	m.set_shader_parameter("shore_y", water_y)
	if anchor.length() >= 50.0:
		m.set_shader_parameter("apron_half", -1.0)        # no paving or landing ring away from Halden
	if register and main and main.get("fx") != null and main.fx:
		main.fx.register_ground(m)
	return m


func build_props() -> void:
	sfoliage = StreamFoliage.new()
	sfoliage.name = "Foliage"
	add_child(sfoliage)
	foliage = sfoliage
	if anchor.length() < 50.0:
		_pad_furniture()
	# the chunk under the pad first, all at once (no frame budget), then the ring round it
	var saved := budget_us
	budget_us = 1 << 60
	_t0 = Time.get_ticks_usec()
	_busy = true
	_build_fine(Vector2i.ZERO)
	_busy = false
	budget_us = saved
	_plan(Vector2.ZERO)
	set_process(true)


func _process(delta: float) -> void:
	if focus == null or not is_instance_valid(focus):
		return
	_roofs = _roofs.filter(func(r): return is_instance_valid(r["mi"]))
	var fp := Vector2(focus.global_position.x, focus.global_position.z)
	for r in _roofs:
		r["mi"].visible = not (r["rect"] as Rect2).has_point(fp)
	_poll -= delta
	_poll_dt += delta
	if _poll <= 0.0:
		_poll = 0.25
		var fpv := Vector2(focus.global_position.x, focus.global_position.z)
		if _last_fp.x < 1.0e8:
			var v := (fpv - _last_fp).length() / maxf(_poll_dt, 0.05)
			# nothing flies at 600 m/s here: a jump that big is a teleport / hop, and the new place wants its fine ring at once
			_speed = 0.0 if v > 600.0 else lerpf(_speed, minf(v, 400.0), 0.5)
			var vv: Vector2 = (fpv - _last_fp) / maxf(_poll_dt, 0.05)
			_vel = Vector2.ZERO if v > 600.0 else _vel.lerp(vv, 0.5)
		_last_fp = fpv
		_poll_dt = 0.0
		_plan(fpv)
	if not _busy and not _queue.is_empty():
		_run()
	var nd := 0
	for cell in _drop_q.keys():
		_drop(cell)
		_drop_q.erase(cell)
		nd += 1
		if nd >= DROPS_PER_FRAME:
			break
	if _hf_dirty and not _busy:
		_hf_dirty = false
		_update_hf_ground(Vector2(focus.global_position.x, focus.global_position.z))
	_tend_mid_lod()


## the pixel rule of the MID chunks' plants: a few chunks a frame, all within ~6 frames (their own Foliage does not process)
func _tend_mid_lod() -> void:
	if loaded_mid <= 0:
		return
	var n := 0
	var seen := 0
	for cell in chunks:
		var c: Dictionary = chunks[cell]
		if int(c["lvl"]) != 1:
			continue
		seen += 1
		if seen <= _lod_i:
			continue
		var f: Foliage = c["foliage"]
		f.lod_on = sfoliage.lod_on
		f.lod_card_px = sfoliage.lod_card_px
		f.update_lod()
		n += 1
		_lod_i = seen
		if n >= 6:
			return
	_lod_i = 0



## what should exist now round the captain p (local metres): queue what is missing, drop what is far
func _plan(p: Vector2) -> void:
	sfoliage.set_view(sfoliage.camera, sfoliage.focus)
	# detail follows what he can know from up there (Grigor 12-15): plants + 2.5 m ground go by ~350 m, the 8.5 m ground by ~3.5 km,
	# the baked far land (FarLand) carries everything beyond
	# speed (Grigor 12-16: out of the detailed radius everything was bare): a fine chunk costs ~150 ms to build, the 5 ms/frame budget
	# makes ~1 a second, so above ~40 m/s the fine ring cannot keep up (and the 8.5 m ring was starved behind it). Fast also means a wide
	# view where plants melt anyway, so the fine ring shrinks to the chunk under the ship and the cheap 8.5 m ring builds first.
	var fast := smoothstep(35.0, 90.0, _speed)
	fine_r = FINE_R * detail_k * (1.0 - smoothstep(60.0, 350.0, alt)) * lerpf(1.0, 0.35, fast)
	coarse_r = COARSE_R * detail_k * (1.0 - smoothstep(1200.0, 3500.0, alt))
	# how far the plants can still be seen: the view is `size` m tall, a ~1.2 m plant melts into the ground tint under ~1.5 px
	var vsz := 72.0
	var vpx := 450.0
	if sfoliage.camera != null and is_instance_valid(sfoliage.camera) and is_inside_tree() and get_viewport() != null:
		vsz = sfoliage.camera.size
		vpx = get_viewport().size.y * get_viewport().scaling_3d_scale
	var lim := maxf(vpx * 0.8, 120.0)
	mid_r = minf(MID_R_MAX, 1.3 * vsz) * detail_k * mid_k * (1.0 - smoothstep(0.8 * lim, 1.6 * lim, vsz)) * (1.0 - smoothstep(400.0, 1500.0, alt))
	mid_r = minf(mid_r, coarse_r)
	var c0 := cell_of(p.x - coarse_r, p.y - coarse_r)
	var c1 := cell_of(p.x + coarse_r, p.y + coarse_r)
	var want := {}
	var ahead := _vel * LOOK_AHEAD_S
	if ahead.length() > 220.0:
		ahead = ahead.normalized() * 220.0
	var pa := p + ahead
	var missing_near := false
	for j in range(c0.y, c1.y + 1):
		for i in range(c0.x, c1.x + 1):
			var cell := Vector2i(i, j)
			var d := minf(cell_dist(cell, p), cell_dist(cell, pa))
			if d < fine_r and cell_dist(cell, p) < 0.45 * fine_r and (not chunks.has(cell) or int(chunks[cell]["lvl"]) < 2):
				missing_near = true
			if d < fine_r:
				want[cell] = 2
			elif d < mid_r:
				want[cell] = 1
			elif d < coarse_r:
				want[cell] = 0
	# the ground right round the ship has no detail yet (he just arrived, or stopped after a fast run): raise the build budget until it has
	# (the quality governor keeps the last word: when the phone is struggling it only gets a smaller raise)
	catching_up = missing_near and _speed < 60.0
	var raise_us := CATCH_BUDGET_US if detail_k >= 0.99 else 7000
	budget_us = raise_us if catching_up else 5000
	for cell in want:
		_drop_q.erase(cell)
		var lvl: int = want[cell]
		var have: Dictionary = chunks.get(cell, {})
		if have.is_empty() or lvl > int(have["lvl"]):
			_queue[cell] = lvl
		elif lvl < int(have["lvl"]):
			var dd := cell_dist(cell, p)
			if (have["lvl"] == 2 and dd > fine_r + CH * 0.7) or (have["lvl"] == 1 and dd > mid_r + CH * 0.7):
				_drop(cell)
				_queue[cell] = lvl
	for cell in chunks.keys():
		if not want.has(cell) and cell_dist(cell, p) > coarse_r + CH * 0.7:
			_drop_q[cell] = true
	for cell in _queue.keys():
		if not want.has(cell):
			_queue.erase(cell)


## radius round `p` that is fully covered by built chunks (fine or coarse): the distance to the nearest wanted chunk that is not built yet.
## The far land leaves a hole only this wide, so ground that is still being streamed in (a fast flight, the first seconds after a
## travel hop) shows the far land, never an empty gap (Grigor 12-16: far places must look like the start).
func solid_r(p: Vector2) -> float:
	var best := coarse_r
	var c0 := cell_of(p.x - coarse_r, p.y - coarse_r)
	var c1 := cell_of(p.x + coarse_r, p.y + coarse_r)
	for j in range(c0.y, c1.y + 1):
		for i in range(c0.x, c1.x + 1):
			var cell := Vector2i(i, j)
			var d := cell_dist(cell, p)
			if d < best and not chunks.has(cell):
				best = d
	return best


func _drop(cell: Vector2i) -> void:
	var c: Dictionary = chunks.get(cell, {})
	if c.is_empty():
		return
	if int(c["lvl"]) == 1:
		loaded_mid -= 1
	elif c["fine"]:
		loaded_fine -= 1
		if c["foliage"]:
			sfoliage.detach(c["foliage"])
		if c.get("lake") != null:
			waters.remove(c["lake"])
		cave_lips = cave_lips.filter(func(e): return e["node"] != c["node"])
		settlements = settlements.filter(func(e): return e["node"] != c["node"])
		_pool.append(c["mat"])
	else:
		loaded_coarse -= 1
	c["node"].queue_free()
	chunks.erase(cell)
	_hf_dirty = true


func _run() -> void:
	_busy = true
	var p := Vector2(focus.global_position.x, focus.global_position.z)
	var best := Vector2i.ZERO
	var bd := 1.0e12
	for cell in _queue:
		# ground first (a cell with no chunk at all), then the plants of the mid ring, then fine chunks (not while fast)
		var lv: int = _queue[cell]
		var bias := 0.0
		if not chunks.has(cell):
			bias = 2000.0
		elif lv == 1:
			bias = 200.0
		elif lv == 2:
			bias = 400.0 * (1.0 - smoothstep(35.0, 90.0, _speed))
		var d := cell_dist(cell, p) - bias
		if d < bd:
			bd = d
			best = cell
	var lvl: int = _queue[best]
	_queue.erase(best)
	_t0 = Time.get_ticks_usec()
	if lvl == 2:
		await _build_fine(best)
	elif lvl == 1 and chunks.has(best):
		await _build_mid(best)
	else:
		await _build_coarse(best)          # (a mid cell with no ground yet gets the cheap ground first; _plan queues the upgrade)
	_busy = false


# ------------------------------------------------------------------ chunk ground
## builds the grid of n x n vertices (+1 margin each side) for a chunk: heights, normals, paint, biome colour
const FLAT_BLEND := 10.0


## level the ground under every settlement near a chunk BEFORE its mesh is made, so pads and floors sit on the ground.
## The level patch is the settlement's own plan (buildings + pad to the south) plus a margin, not a fixed square.
var _flat_rect: Dictionary = {}           # same keys as _flats: Rect2 of the level patch, metres from the settlement centre
func _flat_add(key, q: Vector2, size: String, n: int) -> void:
	var plan := TownKit.plan_for(self, q, size, n)
	var c: float = TownPlan.CELL
	var pd: Dictionary = plan["pad"]
	var top: float = -plan["cy"] * c
	var r := Rect2(-plan["cx"] * c, top, plan["W"] * c, (pd["y"] + pd["h"] - plan["cy"]) * c - top)
	r = r.grow(2.0)
	var sum := 0.0
	for i in 3:
		for j in 3:
			sum += super._base_height(q.x + r.position.x + r.size.x * i * 0.5, q.y + r.position.y + r.size.y * j * 0.5)
	_flats[key] = Vector3(q.x, q.y, sum / 9.0)
	_flat_rect[key] = r


func _ensure_flats(cell: Vector2i) -> void:
	var rect := Rect2(cell.x * CH - CH * 0.5 - 100.0, cell.y * CH - CH * 0.5 - 100.0, CH + 200.0, CH + 200.0)
	var tn := 0
	for p in map.places():
		if p["kind"] != "town":
			continue
		tn += 1
		var q: Vector2 = p["pos"] - anchor
		if _flats.has(tn) or not rect.has_point(q):
			continue
		_flat_add(tn, q, "village", int(p.get("n", tn)))
	for p in map.minor_in(Rect2(rect.position + anchor, rect.size)):
		if p["kind"] != "outpost":
			continue
		var key := "o%d" % int(p["n"] * 7 + absf(p["pos"].x) * 0.001)
		var q: Vector2 = p["pos"] - anchor
		if not _flats.has(key):
			_flat_add(key, q, String(p["size"]), int(p["n"]))


func _base_height(x: float, z: float) -> float:
	return _level(x, z, super._base_height(x, z))


## the ground height h at (x, z) after every settlement's level patch is blended in. The chunk meshes use this too
## (they sample the map once per vertex), so the ground you see is the ground you stand on and the floors sit on.
func _level(x: float, z: float, h: float) -> float:
	for k in _flats:
		var f: Vector3 = _flats[k]
		var fr: Rect2 = _flat_rect[k]
		var dx := maxf(maxf(fr.position.x - (x - f.x), (x - f.x) - fr.end.x), 0.0)
		var dz := maxf(maxf(fr.position.y - (z - f.y), (z - f.y) - fr.end.y), 0.0)
		var d := sqrt(dx * dx + dz * dz)
		if d < FLAT_BLEND:
			h = lerpf(f.z, h, smoothstep(0.0, FLAT_BLEND, d))
	return h


# ------------------------------------------------------------------ soft biome edges
## Where two biomes meet the ground used to flip colour inside one 2.5 m step. Now every biome edge is a 100 to 160 m ragged
## gradient: a 12 m lattice averages the biome colours of 9 samples (centre + 8 around it, each ring turned and stretched by its own
## hash, so the edge wanders instead of running straight), and the chunk meshes interpolate that lattice. Plants and rocks follow
## the same idea through biome_mix (each one asks the biome at a random point inside the blend radius).
const BLEND_R := 80.0
const BLEND_S := 12.0
## how dry the ground is per biome (drives cracked mud plates and dust in the ground shader)
const DRYNESS := {&"desert": 1.0, &"salt_pan": 1.0, &"canyon": 0.9, &"cold_desert": 0.4, &"scrub": 0.45, &"forest": 0.0, &"snow": 0.0, &"lake": 0.0}
var _lava_n: FastNoiseLite
var _bnodes: Dictionary = {}                 # Vector2i lattice node -> [Color ground, salt fraction, gravel fraction, dry fraction, forest fraction, lava, cold fraction]


func _node_hash(i: int, j: int, salt: int) -> float:
	var h := sin(float(i) * 127.1 + float(j) * 311.7 + float(salt) * 74.7) * 43758.5453
	return h - floorf(h)


func _blend_node(i: int, j: int) -> Array:
	if _lava_n == null:
		_lava_n = PlanetMap._mk(map.seed_value + 21, 90000.0, 2)
	var key := Vector2i(i, j)
	if _bnodes.has(key):
		return _bnodes[key]
	var x := i * BLEND_S
	var z := j * BLEND_S
	var a0 := _node_hash(i, j, 1) * TAU
	var rk := 0.55 + 0.45 * _node_hash(i, j, 2)
	var col := Color(0, 0, 0)
	var salt := 0.0
	var grav := 0.0
	var dry := 0.0
	var fore := 0.0
	var cold := 0.0
	var lava := 0.0
	var wsum := 0.0
	for s in 9:
		var wgt := 1.6 if s == 0 else 1.0
		var px := x
		var pz := z
		if s > 0:
			var a := a0 + (s - 1) * TAU / 8.0 + (_node_hash(i, j, 10 + s) - 0.5) * 0.7
			var r := BLEND_R * rk * (0.6 + 0.4 * _node_hash(i, j, 20 + s))
			px += cos(a) * r
			pz += sin(a) * r
		var b := map.biome(anchor.x + px, anchor.y + pz)
		var pal: Array = PALETTES[b] if PALETTES.has(b) else PALETTES[&"desert"]
		col += (pal[0] as Color) * wgt
		if b == &"salt_pan":
			salt += wgt
		elif b == &"canyon" or b == &"cold_desert":
			grav += wgt
		dry += wgt * DRYNESS.get(b, 1.0)
		if b == &"forest":
			fore += wgt
		if b == &"cold_desert" or b == &"snow":
			cold += wgt
		if s == 0 and b != &"forest" and b != &"snow" and b != &"lake" and b != &"salt_pan":
			# volcanic ground (old game's lava country): dark basalt fields on high dry land, none in the wet or the cold
			var hh := map.height(anchor.x + px, anchor.y + pz)
			lava = smoothstep(0.64, 0.78, map._n01(_lava_n, anchor.x + px, anchor.y + pz)) * smoothstep(120.0, 320.0, hh)
		wsum += wgt
	var res := [Color(col.r / wsum, col.g / wsum, col.b / wsum), salt / wsum, grav / wsum, dry / wsum, fore / wsum, lava, cold / wsum]
	if _bnodes.size() > 40000:
		_bnodes.clear()
	_bnodes[key] = res
	return res


## [ground colour, salt fraction, gravel fraction] at chunk-local (x, z), bilinear from the lattice
func _blend_at(x: float, z: float) -> Array:
	var fx := x / BLEND_S
	var fz := z / BLEND_S
	var i := floori(fx)
	var j := floori(fz)
	var tx := fx - i
	var tz := fz - j
	tx = tx * tx * (3.0 - 2.0 * tx)
	tz = tz * tz * (3.0 - 2.0 * tz)
	var a := _blend_node(i, j)
	var b := _blend_node(i + 1, j)
	var c := _blend_node(i, j + 1)
	var d := _blend_node(i + 1, j + 1)
	var col: Color = (a[0] as Color).lerp(b[0], tx).lerp((c[0] as Color).lerp(d[0], tx), tz)
	var salt := lerpf(lerpf(a[1], b[1], tx), lerpf(c[1], d[1], tx), tz)
	var grav := lerpf(lerpf(a[2], b[2], tx), lerpf(c[2], d[2], tx), tz)
	var dry := lerpf(lerpf(a[3], b[3], tx), lerpf(c[3], d[3], tx), tz)
	var fore := lerpf(lerpf(a[4], b[4], tx), lerpf(c[4], d[4], tx), tz)
	var lava := lerpf(lerpf(a[5], b[5], tx), lerpf(c[5], d[5], tx), tz)
	var cold := lerpf(lerpf(a[6], b[6], tx), lerpf(c[6], d[6], tx), tz)
	return [col, salt, grav, dry, fore, lava, cold]


## the biome that a plant or rock at (x, z) belongs to: the biome of a random point inside the blend radius, so near an edge the
## two plant sets mix (more of the far side the closer you are to it) instead of switching along a line
func biome_mix(x: float, z: float) -> StringName:
	var h := sin(x * 12.9898 + z * 78.233) * 43758.5453
	h -= floorf(h)
	var h2 := sin(x * 39.346 + z * 11.135) * 24634.6345
	h2 -= floorf(h2)
	var a := h * TAU
	var r := BLEND_R * h2
	return biome_at(x + cos(a) * r, z + sin(a) * r)


## what the ground under a foot is. The window's rule is one biome per point, so grass and forest floor threw sand dust. Here the
## soft-edge lattice decides: forest and grassy ground (scrub, or damp enough to carry grass) are needle/leaf litter, which takes a
## faint print and throws nothing up; only dry ground keeps dust.
func surface_at(p: Vector3) -> StringName:
	var r := super.surface_at(p)
	if r != &"dust":
		return r
	var bl := _blend_at(p.x, p.z)
	if bl[4] > 0.4:
		return &"litter"
	if bl[3] < 0.6 or (moisture(p.x, p.z) > 0.45 and bl[3] < 0.95):
		return &"litter"
	return r


## the ground colour under a foot, from the same soft-edge lattice the terrain is painted with (so dust at a biome edge is the
## mix the ground shows), darkened toward basalt on lava fields
func ground_colour(p: Vector3) -> Color:
	if surface_at(p) == &"hard":
		return Color(0, 0, 0, 0)
	var bl := _blend_at(p.x, p.z)
	var c: Color = bl[0]
	return c.lerp(Color(0.24, 0.22, 0.21), clampf(bl[5], 0.0, 1.0) * 0.8)


func _grid(cell: Vector2i, n: int, step: float) -> Dictionary:
	_ensure_flats(cell)
	var ox := cell.x * CH - CH * 0.5
	var oz := cell.y * CH - CH * 0.5
	var w := n + 2
	var hr := PackedFloat32Array()
	hr.resize(w * w)
	var mhs := PackedFloat32Array()
	mhs.resize(w * w)
	for j in range(-1, n + 1):
		for i in range(-1, n + 1):
			var x := ox + i * step
			var z := oz + j * step
			var mh := map.height(anchor.x + x, anchor.y + z)
			mhs[(j + 1) * w + i + 1] = mh
			hr[(j + 1) * w + i + 1] = _level(x, z, rel_height(x, z, mh))
		await _slice()
		if _dead:
			return {}
	return {"hr": hr, "mh": mhs, "ox": ox, "oz": oz, "w": w}


func _mesh(_cell: Vector2i, n: int, step: float, g: Dictionary) -> ArrayMesh:
	var hr: PackedFloat32Array = g["hr"]
	var mhs: PackedFloat32Array = g["mh"]
	var w: int = g["w"]
	var ox: float = g["ox"]
	var oz: float = g["oz"]
	var pv := PackedVector3Array()
	var nv := PackedVector3Array()
	var cv := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	pv.resize(n * n)
	nv.resize(n * n)
	cv.resize(n * n)
	uv.resize(n * n)
	uv2.resize(n * n)
	for j in n:
		for i in n:
			var k := j * n + i
			var gi := (j + 1) * w + i + 1
			var x := ox + i * step
			var z := oz + j * step
			var h := hr[gi]
			pv[k] = Vector3(x, h, z)
			var dx := hr[gi - 1] - hr[gi + 1]
			var dz := hr[gi - w] - hr[gi + w]
			nv[k] = Vector3(dx, 2.0 * step, dz).normalized()
			var sl := sqrt(dx * dx + dz * dz) / (2.0 * step)
			# soft biome edges: ground colour and paint come from a blended lattice (_blend_at), not one biome per vertex
			var bl := _blend_at(x, z)
			var sc: Color = bl[0]
			var pd := paint_for(&"desert", sl, x, z)
			var pc := paint_for(&"canyon", sl, x, z)
			var ck := 0.0
			if mhs[gi] > 40.0:
				ck = crater_hk(anchor.x + x, anchor.y + z).y
			# vertex colour on planet ground: r lava, g gravel, b crust, a real-crater shade (0.5 = none, 0 dark floor, 1 lit rim)
			cv[k] = Color(bl[5], lerpf(pd.g, pc.g, bl[2]), lerpf(pd.b, 0.9, bl[1]), 0.5 + 0.5 * ck)
			uv[k] = Vector2(sc.r, sc.g)
			uv2[k] = Vector2(sc.b, floorf(bl[3] * 15.0) + bl[6] * 0.99)     # dry in the whole part, cold in the fraction
		if j % 8 == 7:
			await _slice()
			if _dead:
				return null
	var idx := PackedInt32Array()
	idx.resize((n - 1) * (n - 1) * 6 + 4 * (n - 1) * 6)
	var q := 0
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx[q] = a
			idx[q + 1] = a + 1
			idx[q + 2] = a + n
			idx[q + 3] = a + 1
			idx[q + 4] = a + n + 1
			idx[q + 5] = a + n
			q += 6
	# skirts: the border vertices again, SKIRT m lower, so chunks of other resolutions never show a crack
	var border: Array = []
	var side0: Array = []
	var side1: Array = []
	var side2: Array = []
	var side3: Array = []
	for i in n:
		side0.append(i)                          # z min
		side1.append((n - 1) * n + i)            # z max
		side2.append(i * n)                      # x min
		side3.append(i * n + n - 1)              # x max
	border = [side0, side1, side2, side3]
	var base := pv.size()
	for s in 4:
		var list: Array = border[s]
		for t in list.size():
			var src: int = list[t]
			pv.append(pv[src] - Vector3(0, SKIRT, 0))
			nv.append(nv[src])
			cv.append(cv[src])
			uv.append(uv[src])
			uv2.append(uv2[src])
		for t in list.size() - 1:
			var a0: int = list[t]
			var a1: int = list[t + 1]
			var b0 := base + t
			var b1 := base + t + 1
			if s == 0 or s == 3:
				idx[q] = a0; idx[q + 1] = b0; idx[q + 2] = a1
				idx[q + 3] = a1; idx[q + 4] = b0; idx[q + 5] = b1
			else:
				idx[q] = a0; idx[q + 1] = a1; idx[q + 2] = b0
				idx[q + 3] = a1; idx[q + 4] = b1; idx[q + 5] = b0
			q += 6
		base += list.size()
	idx.resize(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = nv
	arr[Mesh.ARRAY_COLOR] = cv
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _build_coarse(cell: Vector2i) -> void:
	if chunks.has(cell):
		_drop(cell)
	var g: Dictionary = await _grid(cell, CN, CSTEP)
	if _dead:
		return
	var mesh: ArrayMesh = await _mesh(cell, CN, CSTEP, g)
	if _dead or mesh == null:
		return
	var node := Node3D.new()
	node.name = "C%d_%d" % [cell.x, cell.y]
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _coarse_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	_add_coarse_water(node, cell, g)
	_root.add_child(node)
	chunks[cell] = {"node": node, "fine": false, "lvl": 0, "mat": null, "foliage": null, "hm": PackedFloat32Array()}
	loaded_coarse += 1
	chunk_builds += 1


## a MID chunk: the 8.5 m ground of a coarse chunk with this chunk's plants and rocks (same seed as the fine one, so they do not
## change when the chunk later becomes fine), no collision, not in the place's bush list
func _build_mid(cell: Vector2i) -> void:
	var g: Dictionary = await _grid(cell, CN, CSTEP)
	if _dead:
		return
	var mesh: ArrayMesh = await _mesh(cell, CN, CSTEP, g)
	if _dead or mesh == null:
		return
	var node := Node3D.new()
	node.name = "M%d_%d" % [cell.x, cell.y]
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _coarse_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	_add_coarse_water(node, cell, g)
	await _slice()
	if _dead:
		return
	var f := Foliage.new()
	f.name = "Foliage"
	f.melt_rocks = true
	f.set_process(false)                     # the stream refreshes its pixel rule (and it must not touch the movers' shader globals)
	f.camera = sfoliage.camera
	f.focus = sfoliage.focus
	var rect := Rect2(cell.x * CH - CH * 0.5, cell.y * CH - CH * 0.5, CH, CH)
	node.add_child(f)
	_cur = node
	foliage = f
	_mid = true
	if f.mats.has("rock"):
		var rt: Vector4 = ROCK_TINT.get(biome_at(rect.get_center().x, rect.get_center().y), Vector4(1, 1, 1, 0))
		f.mats["rock"].set_shader_parameter("rock_tint", Vector3(rt.x, rt.y, rt.z))
		f.mats["rock"].set_shader_parameter("rock_mix", rt.w)
	f.set_plant_tint(PLANT_TINT.get(biome_at(rect.get_center().x, rect.get_center().y), Vector3.ONE))
	f.rock_biome = Callable(self, "biome_mix")     # each rock takes the colour of the land it stands on, not of the chunk centre
	f.rock_tints = ROCK_TINT
	if _wants_firs(cell):
		ForestKit.register_all(f)
		if tree_mat == null:
			tree_mat = ShaderMaterial.new()
			tree_mat.shader = TREE
		for nm in ForestKit.names:
			f.mesh_mats[nm] = tree_mat
	_clear_near(rect)
	await _scatter_chunk(cell, rect)
	_mid = false
	foliage = sfoliage
	_cur = null
	if _dead:
		return
	f.commit(main.hf)
	if chunks.has(cell):
		_drop(cell)                          # the plain coarse ground it replaces
	_root.add_child(node)
	f.update_lod()
	chunks[cell] = {"node": node, "fine": false, "lvl": 1, "mat": null, "foliage": f, "hm": PackedFloat32Array()}
	loaded_mid += 1
	chunk_builds += 1
	_hf_dirty = true


func _build_fine(cell: Vector2i) -> void:
	var old: Dictionary = chunks.get(cell, {})
	var g: Dictionary = await _grid(cell, FN, FSTEP)
	if _dead:
		return
	var mesh: ArrayMesh = await _mesh(cell, FN, FSTEP, g)
	if _dead or mesh == null:
		return
	var mat: ShaderMaterial = _pool.pop_back() if not _pool.is_empty() else _new_mat(true)
	var node := Node3D.new()
	node.name = "F%d_%d" % [cell.x, cell.y]
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	# collision: the chunk's own height grid (one regular 103 x 103 grid, 2.5 m apart) as a HeightMapShape3D. Building a trimesh from
	# 20k triangles cost ~23 ms a chunk, this costs almost nothing.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = FN
	shape.map_depth = FN
	var gh: PackedFloat32Array = g["hr"]
	var gw: int = g["w"]
	var hgrid := PackedFloat32Array()
	hgrid.resize(FN * FN)
	for j in FN:
		for i in FN:
			hgrid[j * FN + i] = gh[(j + 1) * gw + i + 1]
	shape.map_data = hgrid
	cs.shape = shape
	cs.scale = Vector3(FSTEP, 1.0, FSTEP)
	cs.position = Vector3(cell.x * CH, 0.0, cell.y * CH)
	body.add_child(cs)
	node.add_child(body)
	_root.add_child(node)
	await _slice()
	if _dead:
		return
	# plants, firs, rocks: this chunk's own Foliage
	var f := Foliage.new()
	f.name = "Foliage"
	var rect := Rect2(cell.x * CH - CH * 0.5, cell.y * CH - CH * 0.5, CH, CH)
	f.cover_rect = rect
	f.cover_material = mat
	node.add_child(f)
	_cur = node
	foliage = f
	if f.mats.has("rock"):
		var rt: Vector4 = ROCK_TINT.get(biome_at(rect.get_center().x, rect.get_center().y), Vector4(1, 1, 1, 0))
		f.mats["rock"].set_shader_parameter("rock_tint", Vector3(rt.x, rt.y, rt.z))
		f.mats["rock"].set_shader_parameter("rock_mix", rt.w)
	f.set_plant_tint(PLANT_TINT.get(biome_at(rect.get_center().x, rect.get_center().y), Vector3.ONE))
	f.rock_biome = Callable(self, "biome_mix")     # each rock takes the colour of the land it stands on, not of the chunk centre
	f.rock_tints = ROCK_TINT
	if _wants_firs(cell):
		ForestKit.register_all(f)
		if tree_mat == null:
			tree_mat = ShaderMaterial.new()
			tree_mat.shader = TREE
		for nm in ForestKit.names:
			f.mesh_mats[nm] = tree_mat
	_features(cell, rect)
	await _scatter_chunk(cell, rect)
	if _dead:
		return
	foliage = sfoliage
	f.commit(main.hf)
	_cur = null
	if not old.is_empty():
		_drop(cell)                  # the coarse version it replaces
	# keep the heights for the shadow ground texture
	var hm := PackedFloat32Array()
	hm.resize(FN * FN)
	var hr: PackedFloat32Array = g["hr"]
	var w: int = g["w"]
	var tmax := top
	for j in FN:
		for i in FN:
			var h := hr[(j + 1) * w + i + 1]
			hm[j * FN + i] = h
			tmax = maxf(tmax, h)
	top = tmax
	if main and main.get("hf") != null and main.hf:
		main.hf.min_top = maxf(main.hf.min_top, top + 20.0)
	var lake := _add_lake(node, cell, hm)
	chunks[cell] = {"node": node, "fine": true, "lvl": 2, "mat": mat, "foliage": f, "hm": hm, "lake": lake,
		"himg": Image.create_from_data(FN, FN, false, Image.FORMAT_RF, hm.to_byte_array())}
	sfoliage.attach(f, rect)
	loaded_fine += 1
	chunk_builds += 1
	_hf_dirty = true


## the shared painted water over a fine chunk that has any ground under the map's water line
func _add_lake(node: Node3D, cell: Vector2i, hm: PackedFloat32Array) -> MapLake:
	if not (water_y > -1.0e8):
		return null
	var lo := 1.0e9
	for h in hm:
		lo = minf(lo, h)
	if lo >= water_y - 0.02:
		return null
	var lake := MapLake.new()
	lake.name = "Lake"
	lake.build_from(hm, FN, FSTEP, Vector2(cell.x * CH - CH * 0.5, cell.y * CH - CH * 0.5), water_y, CH)
	node.add_child(lake)
	lake.build_water()
	waters.add(lake)
	if waters.fx:
		lake.hook_fx(waters.fx)
	return lake


func _add_coarse_water(node: Node3D, cell: Vector2i, g: Dictionary) -> void:
	if not (water_y > -1.0e8):
		return
	var hr: PackedFloat32Array = g["hr"]
	var w: int = g["w"]
	var hm := PackedFloat32Array()
	hm.resize(CN * CN)
	for j in CN:
		for i in CN:
			hm[j * CN + i] = hr[(j + 1) * w + i + 1]
	var m := MapLake.coarse_mesh(hm, CN, CSTEP, Vector2(g["ox"], g["oz"]), water_y)
	if m == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Sheet"
	mi.mesh = m
	if _sheet_mat == null:
		_sheet_mat = StandardMaterial3D.new()
		_sheet_mat.albedo_color = Color(0.25, 0.45, 0.5, 0.85)
		_sheet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sheet_mat.roughness = 0.4
	mi.material_override = _sheet_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


## MID chunks keep the plants and the big rocks only: grass tufts and small stones are specks from up there and cost draws.
## (The random draws still happen, so the same chunk later built as fine has every plant where this one had it.)
const MID_SKIP := ["rock:boulderS", "rock:slab", "rock:scree"]
func _put(key: String, x: float, z: float, scl: float, kind: String, dens := 0.0, block := false, sink := 0.0) -> void:
	if _mid and (kind == "grass" or MID_SKIP.has(key)):
		if not foliage.variants(key).is_empty():
			_rng.randi()
			_rng.randf()
		return
	# quick win 4 (2026-12-18): the quality level keeps only a share of the plants and rocks of the MID ring (everything past the fine
	# ground, ~150-300 m out). Fine chunks are never thinned: he walks into them and they must be full when he gets there. A position hash decides, so the same spot always keeps or drops the same plant (no flicker between
	# builds); blocking props (walls, trunks you bump into) are never dropped. Level 0 keeps everything.
	var keep := QualityGovernor.scatter_keep
	if keep < 1.0 and _mid and not block:
		var hsh := fposmod(sin(x * 12.9898 + z * 78.233) * 43758.5453, 1.0)
		if hsh > keep:
			if not foliage.variants(key).is_empty():
				_rng.randi()
				_rng.randf()
			return
	super(key, x, z, scl, kind, dens, block, sink)


func free_spot(x: float, z: float, margin := 0.0) -> bool:
	for c in _clear:
		if Vector2(x - c.x, z - c.y).length() < c.z + margin:
			return false
	# (PlanetWindow.free_spot also refuses everything beyond its 640 m window, which left every chunk more than ~300 m from the
	# landing spot bare: no plants, rocks or firs. The stream has no such edge.)
	if maxf(absf(x), absf(z)) < 55.5 + margin:
		return false
	if is_water(x, z) or height_at(x, z) < water_y + 0.6 + margin * 0.1:
		return false
	return slope_here(x, z) < 0.9


## rock colour by land (multiplies the sandstone paint): cave mouths and boulders belong to the ground they stand on
const ROCK_TINT := {&"canyon": Vector4(0.6, 0.45, 0.34, 0.8), &"desert": Vector4(1.0, 0.85, 0.65, 0.25), &"scrub": Vector4(0.92, 0.85, 0.65, 0.55),
	&"forest": Vector4(0.6, 0.66, 0.7, 0.85), &"snow": Vector4(0.78, 0.84, 0.92, 0.85), &"cold_desert": Vector4(0.62, 0.6, 0.55, 0.85),
	&"salt_pan": Vector4(1.0, 0.96, 0.9, 0.7)}
## plant colour by region, from the biome kit's own palettes (leaf, grass, yucca, cactus, wood means vs Halden, eased 70%)
const PLANT_TINT := {&"forest": Vector3(0.97, 1.0, 0.95), &"snow": Vector3(0.97, 1.0, 1.1), &"desert": Vector3(1.04, 1.0, 0.9), &"salt_pan": Vector3(1.06, 1.08, 1.23), &"canyon": Vector3(0.94, 0.92, 0.92), &"cold_desert": Vector3(0.95, 0.99, 1.2)}
const CAVE_SEEDS := ["deep_3", "deep_6", "deep_15", "medium_2", "medium_7", "medium_20", "small_2", "small_8", "small_14"]


## the map's towns and caves that lie in this chunk, at the spots the chart marks them
## where a ship that lands here (teleport, travel) sets down, metres from the window centre: the pad of the settlement the
## landing was aimed at, or a pad of its own at the centre when the landing is out in the open (then `_land_own` is true)
var _land_pad := Vector2.INF
var _land_own := false
var _land_built := false
func landing_pad() -> Vector2:
	if _land_pad != Vector2.INF:
		return _land_pad
	_land_pad = Vector2.ZERO
	_land_own = anchor.length() >= 50.0
	if not _land_own:
		return _land_pad
	var list: Array = []
	for p in map.places():
		if p["kind"] == "town":
			list.append(p)
	list.append_array(map.minor_in(Rect2(anchor - Vector2(40, 40), Vector2(80, 80))))
	var tn := 0
	for p in list:
		if p["kind"] != "town" and p["kind"] != "outpost":
			continue
		var q: Vector2 = p["pos"] - anchor
		if q.length() > 40.0:
			continue
		var plan := TownKit.plan_for(self, q, "village" if p["kind"] == "town" else String(p["size"]), int(p.get("n", 1)))
		_land_pad = q + TownPlan.centre_m(plan, plan["pad"])
		_land_own = false
		break
	return _land_pad


func _features(cell: Vector2i, rect: Rect2) -> void:
	_clear_near(rect)
	if rect.has_point(Vector2.ZERO) and landing_pad() == Vector2.ZERO and _land_own and not _land_built:
		_land_built = true
		TownKit._pad(self, Vector2.ZERO, 26.0, false)
		_clear.append(Vector3(0.0, 0.0, 22.0))
	var idx := 0
	var tn := 0
	for p in map.places():
		idx += 1
		if p["kind"] == "town":
			tn += 1
		if p["kind"] == "home":
			continue
		var q: Vector2 = p["pos"] - anchor
		if not rect.has_point(q) or is_water(q.x, q.y):
			continue
		if p["kind"] == "town":
			_town(q, int(p.get("n", tn)))
			settlements[-1]["name"] = p["name"]
		elif p["kind"] == "cave":
			_cave_rock(q, p, idx, cell)
	# camps, outposts and the extra caves close together
	for p in map.minor_in(Rect2(rect.position + anchor, rect.size)):
		idx += 1
		var q: Vector2 = p["pos"] - anchor
		if is_water(q.x, q.y):
			continue
		if p["kind"] == "outpost":
			var plan := TownKit.build_outpost(self, q, p)
			settlements.append({"q": q, "size": p["size"], "n": p["n"], "name": p["name"], "node": _cur, "plan": plan, "hostile": p.get("hostile", false), "pos": p["pos"]})
		else:
			_cave_rock(q, p, idx, cell)


## a settlement just over a chunk edge still keeps this chunk's plants and trees off its ground
var _clear_seen: Dictionary = {}
func _clear_near(rect: Rect2) -> void:
	var wr := Rect2(rect.position + anchor - Vector2(60, 60), rect.size + Vector2(120, 120))
	var list: Array = map.minor_in(wr)
	for p in map.places():
		if p["kind"] != "home" and wr.has_point(p["pos"]):
			list.append(p)
	for p in list:
		var k := Vector2i(int(p["pos"].x), int(p["pos"].y))
		if _clear_seen.has(k):
			continue
		var q: Vector2 = p["pos"] - anchor
		if not rect.has_point(q):
			_clear_seen[k] = true
			if p["kind"] == "cave":
				_clear.append(Vector3(q.x, q.y, 14.0))
			else:
				# a settlement just over the edge: keep off the plan's own footprint (site + pad), not a guess
				var plan := TownKit.plan_for(self, q, "village" if p["kind"] == "town" else String(p["size"]), int(p.get("n", 1)))
				_clear.append(Vector3(q.x, q.y, TownPlan.CELL * maxf(plan["W"], plan["H"]) * 0.55))
				var pd: Dictionary = plan["pad"]
				var pc := q + TownPlan.centre_m(plan, pd)
				_clear.append(Vector3(pc.x, pc.y, pd["w"] * TownPlan.CELL * 0.75))


func _blk(c: Vector3, size: Vector3, col: Color, solid := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size + Vector3(0, 0.8, 0)
	mi.mesh = bm
	mi.material_override = main.toon(col)
	mi.position = c + Vector3(0, size.y * 0.5 - 0.4, 0)
	_cur.add_child(mi)
	main.hf.add_caster(mi)
	if solid:
		CoverProps.add(mi, c, size)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bm.size
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	return mi


## a greybox town (world/planet/town_kit.gd): landing pad + two walk-in buildings of the four types
func _town(q: Vector2, idx: int) -> void:
	var plan := TownKit.build(self, q, idx)
	settlements.append({"q": q, "size": "town", "n": idx, "name": "", "node": _cur, "plan": plan})


## a cave rock like Halden's: mouth square to the camera, solid all round except the mouth; the lip is where the
## generated cave starts (planet_main loads the nearest one's cave)
func _cave_rock(q: Vector2, p: Dictionary, idx: int, cell: Vector2i) -> void:
	_clear.append(Vector3(q.x, q.y, 14.0))
	var toward := -HaldenFlats.UP
	var side := HaldenFlats.RIGHT
	var o := q
	var v: Array = foliage.variants("rock:outcrop")
	if not v.is_empty():
		foliage.add(v[0], Vector3(o.x, height_at(o.x, o.y) - 0.6, o.y), deg_to_rad(-90.0), 1.0, "rock", 0.0, true, true)
	_solid_cyl(Vector3(o.x, 0, o.y) - Vector3(toward.x, 0, toward.y) * 1.2, 8.0, 12.0)
	for sg in [-1.0, 1.0]:
		var c: Vector2 = o + toward * 6.6 + side * sg * 5.4
		_solid_cyl(Vector3(c.x, 0, c.y), 2.6, 12.0)
	var lip := o + toward * 8.4
	cave_lips.append({"lip": Vector3(lip.x, height_at(lip.x, lip.y), lip.y), "id": p.get("cave_seed", CAVE_SEEDS[idx % CAVE_SEEDS.size()]), "name": p["name"], "cell": cell, "node": _cur})


func _wants_firs(cell: Vector2i) -> bool:
	for j in 5:
		for i in 5:
			var x := cell.x * CH + (i - 2) * CH * 0.22
			var z := cell.y * CH + (j - 2) * CH * 0.22
			var b := biome_at(x, z)
			if b == &"forest" or b == &"snow" or b == &"cold_desert":
				return true
	return map.rain(anchor.x + cell.x * CH, anchor.y + cell.y * CH) > 0.4


## BIOME PLANT SETS (Grigor 12-16: far places must look and feel like the start): the Halden desert kit only suits the dry biomes.
## Forest gets ferns, berry shrubs and meadow tufts, cold desert and snow get dry brush, sage, stunted trees (krummholz) and alpine
## grass, no cacti; snow is mostly bare. Everything comes from kits we already have (ForestKit + the Halden kit); a key that the
## chunk did not register is simply skipped by _put.
func _bush(x: float, z: float, m: float, big := 1.0) -> void:
	var b := biome_mix(x, z)
	if b != &"forest" and b != &"snow" and b != &"cold_desert":
		super(x, z, m, big)
		return
	var r := _rng.randf()
	var s := _rng.randf_range(0.8, 1.35) * big
	if b == &"forest":
		if r < 0.38:
			_put("fr:shrub:fern", x, z, s, "bush", 0.55)
		elif r < 0.7:
			_put("fr:shrub:berry", x, z, s * 0.9, "bush", 0.8)
		elif r < 0.88:
			_put("plant:brush:live", x, z, s, "bush", 0.55)
		else:
			_put("plant:sage:live", x, z, s, "bush", 0.85)
		return
	if b == &"snow" and r > 0.25:
		return                                  # high snow is mostly bare
	r = _rng.randf()
	if r < 0.3:
		_put("plant:brush:dry", x, z, s, "bush", 0.5)
	elif r < 0.5:
		_put("plant:sage:dry", x, z, s * 0.9, "bush", 0.6)
	elif r < 0.6:
		_put("plant:sage:dead", x, z, s, "bush", 0.25)
	elif r < 0.8:
		# krummholz is the treeline's wind-stunted fir: it belongs on snow ground. Out on the dry cold desert flats it read as
		# a dark green blob that matched nothing (Grigor 2026-12-18), so there the slot is more dry brush and sage.
		if b == &"snow":
			_put("fr:krumm", x, z, s, "rock", 0.85)
		elif _rng.randf() < 0.5:
			_put("plant:brush:dry", x, z, s, "bush", 0.5)
		else:
			_put("plant:sage:dry", x, z, s * 0.9, "bush", 0.6)
	else:
		_put("fr:grass:alpine", x, z, _rng.randf_range(0.6, 1.0), "grass", 0.35)


func _grass(x: float, z: float, m: float) -> void:
	var b := biome_mix(x, z)
	if b == &"forest":
		_put("fr:grass:meadow", x, z, _rng.randf_range(0.65, 1.15), "grass", 0.4)
	elif b == &"snow" or b == &"cold_desert":
		if b == &"cold_desert" or _rng.randf() < 0.25:
			_put("fr:grass:alpine", x, z, _rng.randf_range(0.6, 1.0), "grass", 0.35)
	else:
		super(x, z, m)


## the scatter rules of PlanetWindow, for one chunk (about a sixth of the window's counts), sliced on the frame budget
func _scatter_chunk(cell: Vector2i, rect: Rect2) -> void:
	_rng.seed = int(absf(anchor.x) * 13.0 + absf(anchor.y) * 7.0) + cell.x * 73856093 + cell.y * 19349663 + 11
	var has_fir := foliage.variants("fr:fir:grown").size() > 0
	var x0 := rect.position.x
	var z0 := rect.position.y
	var placed := 0
	var tries := 0
	while placed < 26 and tries < 500:
		tries += 1
		var x := x0 + _rng.randf() * CH
		var z := z0 + _rng.randf() * CH
		if not free_spot(x, z, 2.0):
			continue
		var b := biome_mix(x, z)
		if b == &"salt_pan" or b == &"snow":
			continue
		var m := moisture(x, z)
		if _rng.randf() > 0.2 + 0.8 * m:
			continue
		_clump(x, z, 2 + int(_rng.randf() * (2.0 + 5.0 * m)), 2.0 + 2.5 * _rng.randf())
		placed += 1
		if tries % 6 == 0:
			await _slice()
			if _dead:
				return
	for i in 200:
		var x := x0 + _rng.randf() * CH
		var z := z0 + _rng.randf() * CH
		if free_spot(x, z) and biome_mix(x, z) != &"salt_pan":
			var m := moisture(x, z)
			if _rng.randf() < 0.25 + 0.7 * m:
				_grass(x, z, m)
		if i % 25 == 0:
			await _slice()
			if _dead:
				return
	for i in 34:
		var x := x0 + _rng.randf() * CH
		var z := z0 + _rng.randf() * CH
		if free_spot(x, z, 1.0) and biome_mix(x, z) != &"salt_pan":
			_bush(x, z, moisture(x, z))
	await _slice()
	if _dead:
		return
	if has_fir:
		for i in 150:
			var x := x0 + _rng.randf() * CH
			var z := z0 + _rng.randf() * CH
			var b := biome_mix(x, z)
			if not (b == &"forest" or (b == &"snow" and _rng.randf() < 0.15)):
				continue
			if not free_spot(x, z, 4.0) or slope_here(x, z) > 0.6:
				continue
			var key := "fr:fir:grown" if _rng.randf() < 0.55 else ("fr:fir:young" if _rng.randf() < 0.6 else "fr:fir:old")
			var v: Array = foliage.variants(key)
			if v.is_empty():
				continue
			var sc := _rng.randf_range(0.85, 1.25)
			foliage.add(v[_rng.randi() % v.size()], Vector3(x, height_at(x, z) - 0.1, z), _rng.randf() * TAU, sc, "tree")
			_solid_cyl(Vector3(x, 0, z), 0.35 * sc, 3.0)
			if i % 20 == 0:
				await _slice()
				if _dead:
					return
	if has_fir:
		# fallen logs (with their root plates) and stumps on the forest floor, from the forest kit
		for i in 22:
			var x := x0 + _rng.randf() * CH
			var z := z0 + _rng.randf() * CH
			var yaw := _rng.randf() * TAU
			var sc := _rng.randf_range(0.85, 1.15)
			var pick := _rng.randf()
			if biome_mix(x, z) != &"forest" or not free_spot(x, z, 3.0) or slope_here(x, z) > 0.45:
				continue
			if pick < 0.3:
				var v: Array = foliage.variants("fr:log")
				if not v.is_empty():
					foliage.add(v[_rng.randi() % v.size()], Vector3(x, height_at(x, z) - 0.15, z), yaw, sc, "rock", 0.0, true, true)
			elif pick < 0.75:
				var v: Array = foliage.variants("fr:stump")
				if not v.is_empty():
					foliage.add(v[_rng.randi() % v.size()], Vector3(x, height_at(x, z) - 0.1, z), yaw, sc, "tree")
	for i in 85:
		var x := x0 + _rng.randf() * CH
		var z := z0 + _rng.randf() * CH
		if not free_spot(x, z, 1.0):
			continue
		var b := biome_mix(x, z)
		if b == &"canyon" and _rng.randf() < 0.14:
			# red canyon: hoodoos and outcrops stand out of the dry ground
			var rr := _rng.randf()
			if rr < 0.5:
				_put("rock:hoodooS", x, z, _rng.randf_range(0.8, 1.3), "rock", 0.0, true, 0.2)
				_solid_cyl(Vector3(x, 0, z), 1.1, 3.0)
				_rubble(x, z, 2.4, 8)
			elif rr < 0.8:
				_put("rock:outcrop", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, true, 0.3)
				_rubble(x, z, 4.0, 10)
			else:
				_put("rock:hoodooL", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, true, 0.3)
				_solid_cyl(Vector3(x, 0, z), 1.8, 5.0)
				_rubble(x, z, 3.2, 12)
			continue
		var w := clampf(slope_here(x, z) * 1.6, 0.0, 1.0)
		if b == &"canyon" or b == &"cold_desert":
			w = maxf(w, 0.45)
		if _rng.randf() > 0.06 + 0.9 * w:
			continue
		var r := _rng.randf()
		if r < 0.5:
			_put("rock:boulderS", x, z, _rng.randf_range(0.7, 1.3), "rock", 0.0, false, 0.12)
			_rubble(x, z, 0.9, 3)
			_drift(x, z, b, 0.7)
		elif r < 0.72:
			_put("rock:boulderM", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, true, 0.25)
			_solid_cyl(Vector3(x, 0, z), 0.95, 1.4)
			_rubble(x, z, 1.7, 6)
			_drift(x, z, b, 1.2)
		elif r < 0.84:
			_put("rock:slab", x, z, _rng.randf_range(0.8, 1.3), "rock", 0.0, false, 0.1)
		elif r < 0.94:
			_put("rock:scree", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, false, 0.08)
		else:
			_put("rock:boulderL", x, z, _rng.randf_range(0.8, 1.15), "rock", 0.0, true, 0.45)
			_solid_cyl(Vector3(x, 0, z), 2.0, 2.6)
			_rubble(x, z, 3.0, 10)
			_drift(x, z, b, 2.2)
	await _slice()
	if _dead:
		return
	await _region_extras(x0, z0)
	await _slice()
	if _dead:
		return
	if _mid:
		return                                  # no twigs and pebbles on the mid ring: too small to see from there
	for i in 80:
		var cx := x0 + _rng.randf() * CH
		var cz := z0 + _rng.randf() * CH
		if free_spot(cx, cz):
			var k: String = ["clutter:twigs", "clutter:branch", "clutter:pebbles", "clutter:flatstones", "clutter:pebbles"][_rng.randi() % 5]
			_put(k, cx, cz, _rng.randf_range(0.7, 1.3), "clutter", 0.0, false, 0.01)


## RUBBLE RINGS (terrain library): loose chips and flat stones around a rock, count and ring width grow with the rock. The random
## draws always happen (so a chunk built mid and later fine keeps every rock where it was); the chips themselves are fine-only.
func _rubble(x: float, z: float, rad: float, n: int) -> void:
	var snowy := biome_mix(x, z) == &"snow"      # the pebble kit is brown: on snow it read as rust specks, the drift wedge does the job there
	for i in n:
		var a := _rng.randf() * TAU
		var r := rad * (0.7 + 0.9 * _rng.randf())
		var k: String = ["clutter:pebbles", "clutter:flatstones", "clutter:pebbles"][_rng.randi() % 3]
		var sc := _rng.randf_range(1.0, 2.0)
		if _mid or snowy:
			continue
		var px := x + cos(a) * r
		var pz := z + sin(a) * r
		if free_spot(px, pz):
			_put(k, px, pz, sc, "clutter", 0.0, false, 0.01)


## SNOW DRIFTS (terrain library): on snow ground a rock gets a wedge of snow banked behind it, downwind (+x toward the lee side of
## a steady wind from the west-south-west), long tail, short steep face upwind. Rock size scales it. The random draws always happen.
const WIND_DIR := Vector2(0.9, 0.44)
func _drift(x: float, z: float, b: StringName, size: float) -> void:
	var yaw := _rng.randf_range(-0.25, 0.25)
	var sc := size * _rng.randf_range(0.9, 1.3)
	if _mid or b != &"snow":
		return
	var v: Array = foliage.variants("fr:drift")
	if v.is_empty():
		return
	var ang := -atan2(WIND_DIR.y, WIND_DIR.x) + yaw
	var px := x + WIND_DIR.x * 0.5 * size
	var pz := z + WIND_DIR.y * 0.5 * size
	foliage.add(v[_rng.randi() % v.size()], Vector3(px, height_at(px, pz), pz), ang, sc, "rock", 0.0, false)


## REGION EXTRAS (Grigor 12-17: richer land): the moisture rules leave the dry regions nearly bare, so each gets its own thin cast
## from the same Halden kit pieces, not new art. Salt pan: scattered crust shrubs, dry tufts, bleached slabs. Red canyon: yucca, creosote,
## cactus and dry brush between the hoodoos. Cold desert: stones and dry tufts. A key the chunk did not register is skipped by _put.
func _region_extras(x0: float, z0: float) -> void:
	for i in 320:
		if i % 40 == 39:
			await _slice()
			if _dead:
				return
		var x := x0 + _rng.randf() * CH
		var z := z0 + _rng.randf() * CH
		var b := biome_mix(x, z)
		if b != &"salt_pan" and b != &"canyon" and b != &"cold_desert":
			continue
		if not free_spot(x, z, 1.0):
			continue
		if _rng.randf() > (0.4 if b == &"salt_pan" else 0.7):
			continue
		var r := _rng.randf()
		var sc := _rng.randf_range(0.7, 1.25)
		if b == &"salt_pan":
			if r < 0.3:
				_put("plant:brush:dry", x, z, sc, "bush", 0.5)
			elif r < 0.5:
				_put("plant:sage:dry", x, z, sc * 0.9, "bush", 0.6)
			elif r < 0.75:
				_put("plant:grass:dry", x, z, sc, "grass", 0.4)
			elif r < 0.9:
				_put("rock:slab", x, z, sc, "rock", 0.0, false, 0.1)
			else:
				_put("rock:scree", x, z, sc, "rock", 0.0, false, 0.08)
		elif b == &"canyon":
			if r < 0.25:
				_put("plant:yucca:live", x, z, sc, "bush", 0.5)
			elif r < 0.45:
				_put("plant:creosote:dry", x, z, sc, "bush", 0.7)
			elif r < 0.6:
				_put("plant:cactus:live", x, z, sc, "cactus", 0.3)
			elif r < 0.8:
				_put("plant:brush:dry", x, z, sc, "bush", 0.5)
			else:
				_put("plant:grass:dry", x, z, sc, "grass", 0.4)
		else:
			if r < 0.4:
				_put("plant:grass:dry", x, z, sc, "grass", 0.4)
			elif r < 0.7:
				_put("rock:boulderS", x, z, sc, "rock", 0.0, false, 0.12)
			else:
				_put("rock:scree", x, z, sc, "rock", 0.0, false, 0.08)


## solids (rocks, trunks) belong to the chunk being built, so they go when it goes
func _solid_cyl(base: Vector3, radius: float, height: float, force := false) -> void:
	if _mid:
		return
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height + 4.0
	cs.shape = sh
	body.add_child(cs)
	body.position = Vector3(base.x, height_at(base.x, base.z) + height * 0.5 - 1.0, base.z)
	(_cur if _cur else self).add_child(body)


# ------------------------------------------------------------------ shadows: the ground height under the height field
## the open-ground shadow reads a height texture; keep it centred on the captain from the fine chunks' own heights
func _update_hf_ground(p: Vector2) -> void:
	var c := cell_of(p.x, p.y)
	var span := 3
	var wpx := span * (FN - 1) + 1
	# (blit each chunk's cached height image: copying 9 x 10k floats in GDScript was a ~20 ms hitch after every chunk build)
	var img := Image.create(wpx, wpx, false, Image.FORMAT_RF)
	var any := false
	for cj in span:
		for ci in span:
			var cell := Vector2i(c.x - 1 + ci, c.y - 1 + cj)
			var ch: Dictionary = chunks.get(cell, {})
			if ch.is_empty() or not ch["fine"]:
				continue
			any = true
			img.blit_rect(ch["himg"], Rect2i(0, 0, FN, FN), Vector2i(ci * (FN - 1), cj * (FN - 1)))
	if not any:
		return
	var x0 := (c.x - 1) * CH - CH * 0.5
	var z0 := (c.y - 1) * CH - CH * 0.5
	RenderingServer.global_shader_parameter_set("hf_ground", ImageTexture.create_from_image(img))
	RenderingServer.global_shader_parameter_set("hf_ground_rect", Vector4(x0 - FSTEP * 0.5, z0 - FSTEP * 0.5, wpx * FSTEP, 1.0))


## fx keeps a list of ground materials: hand it every chunk material made before it existed
func register_all_ground(fx: Node) -> void:
	fx.register_ground(_coarse_mat)
	for c in chunks.values():
		if c["mat"]:
			fx.register_ground(c["mat"])


## true where the ground has collision (a fine chunk is built there). Elsewhere the captain is held on height_at by hand until it is
## (Grigor 12-18: stepping out of the T-20 on ground that had no fine chunk yet, he fell through the map)
func solid_at(x: float, z: float) -> bool:
	var c: Dictionary = chunks.get(cell_of(x, z), {})
	return not c.is_empty() and int(c["lvl"]) == 2 and c["fine"]


## true while chunks are still being built or queued (tests wait on this)
func idle() -> bool:
	return not _busy and _queue.is_empty()
