class_name V3Props
extends Node
## Rocks, trunks and brush as things, not just pictures (Grigor 2026-12-20: "the rocks in the desert ... should be
## collidable and used as cover when in combat ... some simple vegetation should be collidable ... if it is something
## the rover should be able to run over, you should be able to at least go through ... and it restores over time").
## Reads every placed piece from PixelPieces.obs (chunk key -> [id, ground point, scale, atlas, instance index]):
##   rock    boulders, slabs, clusters, rubble, hoodoos: stop him, the rover and everyone; cover in fights (by height)
##   trunk   trees, saguaros, dead trees, logs, stumps, cairns: a narrow solid trunk; thin cover
##   cactus  barrel cactus, prickly pear, yucca: he steps round them (spines), the rover drives over and flattens them
##   brush   sage, dead shrub, grass, reeds, ferns, berry bushes, tumbleweed: he walks through; the rover flattens them,
##           they spring back over RECOVER_H game hours; crouched in brush he is harder to see
## Landmarks (mesa, arches, cliff band) are left to the land itself. The flatten here is a plain squash of the
## piece's own picture (the world thread can give it a better look).

const CELL := 8.0
const RECOVER_H := 6.0              # game hours for flattened brush to stand up again
const FLAT := 0.22                  # how low a flattened plant lies (share of its height)
const BODY_R := 0.3                 # a person's own radius against a solid
const SKIP_KEYS := ["scour", "walkin", "ship", "camp", "cave_out"]      # these have their own solids already

## id -> [class, solid radius share of the footprint (or metres for trunks when < 0), cover height m]
const CLASS := {
	"boulder_a": ["rock", 0.8, 2.0], "boulder_cracked": ["rock", 0.8, 1.8], "boulder_banded": ["rock", 0.8, 1.8],
	"rock_cleft": ["rock", 0.75, 1.9], "rock_cluster": ["rock", 0.75, 1.5], "split_rock": ["rock", 0.75, 1.7],
	"granite_boulder": ["rock", 0.8, 1.7], "mossy_boulder": ["rock", 0.75, 1.5], "slab_stack": ["rock", 0.75, 1.3],
	"slab_low": ["rock", 0.7, 0.7], "flat_rock": ["rock", 0.7, 0.6], "rubble_pile": ["rock", 0.6, 0.8],
	"red_stump_rock": ["rock", 0.75, 2.4], "hoodoo": ["rock", 0.7, 4.0],
	"sno_spruce_a": ["trunk", -0.5, 3.0], "sno_spruce_b": ["trunk", -0.45, 3.0], "sno_spruce_c": ["trunk", -0.4, 3.0],
	"sno_ghost_a": ["trunk", -0.7, 3.0], "sno_ghost_b": ["trunk", -0.6, 3.0], "sno_birch_a": ["trunk", -0.25, 3.0], "sno_birch_b": ["trunk", -0.25, 3.0],
	"sno_snag": ["trunk", -0.25, 2.5], "sno_sapling": ["brush", 0.0, 0.0], "sno_shrub_a": ["brush", 0.0, 0.0], "sno_shrub_b": ["brush", 0.0, 0.0],
	"town_lamp": ["trunk", -0.09, 3.0],             # (a post: its arm and head hang 5.9 m over the road)
	"spruce": ["trunk", -0.4, 3.0], "pine": ["trunk", -0.45, 3.0], "birch": ["trunk", -0.25, 3.0],
	"acacia": ["trunk", -0.3, 2.5], "dead_tree": ["trunk", -0.25, 2.5], "saguaro": ["trunk", -0.35, 3.0],
	"mossy_log": ["trunk", -0.7, 0.6], "shelf_stump": ["trunk", -0.4, 0.6], "cairn": ["trunk", -0.45, 1.2],
	"barrel_cactus": ["cactus", -0.35, 0.0], "prickly_pear": ["cactus", -0.5, 0.0], "yucca": ["cactus", -0.3, 0.0],
	"sage_bush": ["brush", 0.0, 0.0], "dead_shrub": ["brush", 0.0, 0.0], "dry_grass": ["brush", 0.0, 0.0],
	"tumbleweed": ["brush", 0.0, 0.0], "berry_bush": ["brush", 0.0, 0.0], "fern": ["brush", 0.0, 0.0],
	"pampas": ["brush", 0.0, 0.0], "reeds_a": ["brush", 0.0, 0.0], "reeds_b": ["brush", 0.0, 0.0],
	"tall_grass_a": ["brush", 0.0, 0.0], "tall_grass_b": ["brush", 0.0, 0.0], "meadow_grass_a": ["brush", 0.0, 0.0],
	"meadow_grass_b": ["brush", 0.0, 0.0], "meadow_grass_c": ["brush", 0.0, 0.0], "meadow_flowers": ["brush", 0.0, 0.0],
	"clover": ["brush", 0.0, 0.0], "moss_mound": ["brush", 0.0, 0.0],
	# world round 9-10 kits (PC-rendered): desert nature, wreck site, forest camp, first-wave ruins
	"nat_hoodoo": ["rock", 0.6, 4.0], "nat_slabs": ["rock", 0.6, 1.2], "nat_boulders": ["rock", 0.7, 1.6],
	"nat_balanced": ["rock", 0.6, 2.5], "nat_dead": ["trunk", -0.3, 2.5], "nat_spike": ["trunk", -0.3, 2.5],
	"nat_cairn": ["trunk", -0.45, 1.2], "nat_barrelcacti": ["cactus", -0.5, 0.0], "nat_saltbush": ["brush", 0.0, 0.0],
	"nat_whips": ["brush", 0.0, 0.0],
	"wreck_pod": ["rock", 0.55, 2.0], "wreck_wing": ["rock", 0.4, 1.5], "wreck_cargo": ["rock", 0.55, 1.3],
	"wreck_plates": ["rock", 0.5, 0.8], "wreck_strut": ["trunk", -0.3, 1.0],
	"for_stump": ["trunk", -0.5, 0.6], "for_woodpile": ["rock", 0.55, 1.0], "for_stand": ["trunk", -0.45, 1.0],
	"ruin_wall": ["rock", 0.45, 2.4], "ruin_columns": ["rock", 0.45, 1.0], "ruin_tank": ["rock", 0.55, 1.5],
	"ruin_pylon": ["trunk", -0.6, 1.0], "ruin_plate": ["rock", 0.5, 1.0],
	"fn_fallen": ["rock", 0.35, 1.0], "fn_erratic": ["rock", 0.6, 4.0], "fn_snag": ["trunk", -0.35, 3.0],
	"fn_nest": ["trunk", -0.5, 3.0], "fn_rootarch": ["rock", 0.4, 1.5], "fn_ferns": ["brush", 0.0, 0.0],
	"inf_pipeline": ["rock", 0.35, 1.0], "inf_cache": ["rock", 0.5, 1.1], "inf_weather": ["trunk", -0.3, 1.0],
	"dsr_cholla": ["cactus", -0.35, 0.0], "dsr_agave": ["cactus", -0.6, 0.0], "dsr_ocotillo": ["trunk", -0.3, 1.0],
	"dsr_yuccatree": ["trunk", -0.3, 2.5], "dsr_willow": ["trunk", -0.25, 3.0], "dsr_brittle": ["brush", 0.0, 0.0],
	"dsr_marigold": ["brush", 0.0, 0.0],
	# round 11: vehicles + cave props (the big ones also block in valley_scatter's solids)
	"veh_truck": ["rock", 0.8, 2.2], "veh_trailer": ["rock", 0.7, 1.6], "veh_loader": ["rock", 0.7, 2.0],
	"veh_carshell": ["rock", 0.7, 1.0], "veh_container": ["rock", 0.9, 2.6], "veh_containeropen": ["rock", 0.9, 2.6],
	"veh_bike": ["trunk", -0.4, 0.8], "veh_quad": ["trunk", -0.5, 0.9],
	"cav_cart": ["rock", 0.5, 1.0], "cav_rockfall": ["rock", 0.7, 1.0], "cav_stalag": ["rock", 0.5, 1.6],
	"cav_crystals": ["rock", 0.4, 1.0], "cav_scaffold": ["trunk", -0.5, 3.0],
	"mkt_foodcart": ["rock", 0.5, 1.1], "mkt_barrels": ["rock", 0.5, 1.1], "mkt_tarpstack": ["rock", 0.6, 1.8],
	"farm_silo": ["rock", 1.2, 5.0], "farm_tank": ["rock", 0.85, 2.6], "farm_bales": ["rock", 0.5, 1.0],
	"farm_compost": ["rock", 0.5, 0.9], "farm_windpump": ["trunk", -0.7, 6.0],
	"sign_mound": ["rock", 0.8, 2.4], "sign_den": ["rock", 0.9, 1.4], "sign_carapace": ["rock", 0.6, 0.5],
	"pad_gpu": ["rock", 0.6, 1.2], "pad_jack": ["rock", 0.6, 1.4], "pad_crane": ["trunk", -0.7, 4.0],
	"sec_sandbags": ["rock", 0.6, 0.75], "sec_barrier": ["rock", 0.5, 0.8], "sec_watchtower": ["trunk", -0.8, 6.0],
	"cny_shelter": ["rock", 0.55, 3.0], "cny_panel": ["rock", 0.7, 2.7], "cny_seep": ["rock", 0.5, 2.4],
	"cny_fallslab": ["rock", 0.6, 1.3], "cny_talusfan": ["rock", 0.4, 1.0], "cny_window": ["rock", 0.5, 3.5],
	"cny_nestpillar": ["rock", 0.6, 4.0], "cny_ladder": ["rock", 0.55, 4.0],
	"rel_hatch": ["rock", 0.5, 1.3], "rel_condenser": ["rock", 0.4, 2.0], "rel_pylon": ["trunk", -0.5, 4.0],
	"rel_ring": ["rock", 0.6, 1.7], "rel_marker": ["rock", 0.35, 2.4],
	"pen_trough": ["rock", 0.5, 0.6], "pen_feedrack": ["rock", 0.6, 1.5], "pen_railstack": ["rock", 0.5, 0.6],
	"geo_mushroom": ["rock", 0.5, 3.0], "geo_split": ["rock", 0.7, 1.9], "geo_tafoni": ["rock", 0.7, 2.0],
	"geo_petrlog": ["rock", 0.25, 0.9], "geo_geode": ["rock", 0.5, 0.8],
	"wd_logpile": ["rock", 0.45, 1.1], "wd_stump": ["trunk", -0.6, 0.65], "wd_hollow": ["trunk", -0.8, 4.0],
	"wd_sawhorse": ["rock", 0.35, 1.0], "wd_blind": ["brush", 0.0, 0.0], "wd_bramble": ["brush", 0.0, 0.0],
	"wreck_tank": ["rock", 0.5, 0.8], "wreck_canopy": ["rock", 0.4, 0.5], "wreck_rations": ["rock", 0.4, 0.4],
	"trl_cairn": ["rock", 0.4, 1.4], "trl_shrine": ["rock", 0.5, 1.3], "trl_cart": ["rock", 0.6, 0.9],
	"trl_seat": ["rock", 0.5, 0.5], "trl_distpost": ["trunk", -0.15, 1.6], "trl_mirror": ["trunk", -0.1, 2.4],
	"crk_skiff": ["rock", 0.45, 1.1], "crk_drift": ["trunk", -0.6, 0.5], "crk_intake": ["trunk", -0.4, 1.0],
	"ck_fishrack": ["trunk", -0.12, 1.8], "ck_netpost": ["trunk", -0.12, 1.6], "ck_jar": ["rock", 0.35, 0.6],
	"ck_washing": ["rock", 0.5, 0.5], "ck_hide": ["brush", 0.0, 0.0], "ck_weir": ["brush", 0.0, 0.0],
	"ck_stickdam": ["brush", 0.0, 0.0],
	"sf_blocks": ["rock", 0.6, 0.85], "sf_sled": ["rock", 0.4, 0.45], "sf_rake": ["rock", 0.45, 0.6],
	"pd2_windsock": ["trunk", -0.12, 6.0], "pd2_scaffold": ["rock", 0.6, 4.0],
	"sf_shade": ["trunk", -0.15, 2.1], "sf_pillar": ["rock", 0.6, 2.6], "sf_survey": ["rock", 0.35, 0.5],
	# world thread 12-21 (Grigor NOTE "the rocks I'm standing next to I can walk through... medium cover"): the big
	# rocks and the sturdy yard / pad gear are solid too
	"cliff_chunk": ["rock", 0.75, 4.0], "balanced_rock": ["rock", 0.7, 4.0], "mesa_butte": ["rock", 0.9, 8.0], "rock_arch": ["rock", 0.0, 8.0], "geo_ventifacts": ["rock", 0.7, 1.2],
	"town_crates": ["rock", 0.6, 1.2], "town_drums": ["rock", 0.6, 1.0],
	"town_barrels": ["rock", 0.6, 1.0], "town_tank": ["rock", 0.8, 3.0], "town_bowser": ["rock", 0.6, 1.6],
	"town_genset": ["rock", 0.7, 1.2], "town_junk": ["rock", 0.55, 1.0], "pd2_drums": ["rock", 0.6, 1.0],
	"pd2_pallets": ["rock", 0.6, 1.0], "pd2_bowser": ["rock", 0.6, 1.6], "yd_barrels": ["rock", 0.6, 1.0],
	"yd_woodpile": ["rock", 0.55, 1.0],
	# 12-23 farm cover (Grigor NOTE "more cover points")
	"farm_hydro": ["rock", 0.6, 0.9],
}
## Grigor 12-25 NOTE ("this fallen tree and the camp item and others of similar category should be colideable and
## usable as cover ... figured out by you"): every placed thing the list above leaves out is sorted by what its own
## data says it is (kind, uses, real height): ground marks, crossings and walkways stay walkable; low things stop
## people but not the rover; the rest are solid, and cover where they stand half a metre or more. Their solid shape
## is their TRUE outline from the baked top-down height picture (the same one their shadow uses), cut into small
## round pieces, so a long fallen trunk is solid along its whole length and you can crouch anywhere behind it.
const LONG := ["mossy_log", "fn_fallen", "geo_petrlog", "crk_drift", "wd_logpile", "for_woodpile", "wreck_wing",
	"inf_pipeline", "pen_railstack", "fn_rootarch", "ruin_wall", "wreck_plates", "sf_sled", "sec_sandbags", "sec_barrier",
	"fo_windfall", "ju_log", "co_drift", "dn_ribs",
	"mesa_butte", "rock_arch", "balanced_rock", "cliff_chunk"]
const WALKABLE := ["ground", "walk", "crossing", "walk_under", "trail"]
const NO_BODY_KINDS := ["building", "layer", "landmark", "ship", "ground", "tree", "plant"]
const PART := 0.7                   # metres between the round pieces a true outline is cut into
const LOW_H := 0.35                 # lower than this, a thing is a ground mark you step over
const SMALL_H := 0.65               # lower than this, the rover rolls over it; people step round

## brush that hides a crouched man (tall enough)
const HIDE := {"sage_bush": 0.5, "dead_shrub": 0.35, "dry_grass": 0.3, "berry_bush": 0.55, "pampas": 0.6, "reeds_a": 0.55,
	"reeds_b": 0.55, "tall_grass_a": 0.45, "tall_grass_b": 0.45, "fern": 0.3, "prickly_pear": 0.4, "yucca": 0.3,
	"nat_saltbush": 0.4, "nat_whips": 0.3, "fn_ferns": 0.7, "dsr_brittle": 0.45}

var main: Node3D
var play: Node
var grid := {}                      # Vector2i cell -> Array of entries
var pgrid := {}                     # Vector2i cell -> true-outline pieces (kept apart so blocks() never walks them one by one)
var solids_n := 0
var flat := {}                      # "id@x,z" (dm) -> game hour it was flattened
var version := 0                    # goes up whenever a thing comes or goes (V3Walk forgets its cells then)
var _seen := {}                     # chunk key -> chunk node instance id the grid was built from
var _by_chunk := {}                 # chunk key -> its entries in the grid
var _more := false                  # chunks still waiting to be read in
var _bent: Array = []               # entries pressed down by the rover, standing back up
var _t := 0.0
var _rec_t := 0.0
var _dirty := false
var bgrid := {}                     # Vector2i cell -> true-outline groups touching it (blocks() reads one per thing, then its pieces)
var _groups := {}                   # chunk key -> [[cells], group]
var _parts := {}                    # "id|flip" -> [[Vector2 offset, r, h], ...] at scale 1 (true outline pieces)


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Props"
	if play.on("props"):
		_sync()


static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


func _hours() -> float:
	return play.kit.hours() if play.kit != null else 0.0


## keep the grid in step with the chunks: only a chunk that came, went or was rebuilt is read again (stability round
## 12-21: rebuilding the whole grid on every chunk change took up to 9 ms in one frame)
func _sync() -> void:
	var pcs = main.get("pieces")
	if pcs == null:
		return
	for k in _seen.keys():
		if not pcs.chunks.has(k) or not pcs.obs.has(k) or pcs.chunks[k].get_instance_id() != _seen[k]:
			_drop(k)
	_more = false
	for k in pcs.obs:
		if not _seen.has(k) and not (k is String and (SKIP_KEYS.has(k) or k.begins_with("cave_") or k.begins_with("ship"))) and pcs.chunks.has(k):
			if _more:
				return                  # one chunk a frame (a big one is ~5 ms): the next comes next frame
			_add(pcs, k)
			_more = true
	_more = false


func _drop(k) -> void:
	version += 1
	_seen.erase(k)
	var cells := {}
	for e in _by_chunk.get(k, []):
		cells[e["cell"]] = true
		if e["cls"] != "brush":
			solids_n -= 1
	_by_chunk.erase(k)
	if not _bent.is_empty():
		_bent = _bent.filter(func(e): return not (typeof(e["k"]) == typeof(k) and e["k"] == k))
	for c in cells:
		for gd in [grid, pgrid]:
			var l: Array = gd.get(c, [])
			for i in range(l.size() - 1, -1, -1):
				if typeof(l[i]["k"]) == typeof(k) and l[i]["k"] == k:       # keys are Strings or Vector2i
					l.remove_at(i)
			if l.is_empty():
				gd.erase(c)
	for gc in _groups.get(k, []):
		for c in gc[0]:
			var bl: Array = bgrid.get(c, [])
			bl.erase(gc[1])
			if bl.is_empty():
				bgrid.erase(c)
	_groups.erase(k)


func _add(pcs, k) -> void:
	version += 1
	var node: Node3D = pcs.chunks[k]
	_seen[k] = node.get_instance_id()
	var mms := {}
	for c in node.get_children():
		if c is MultiMeshInstance3D and c.has_meta("atlas"):
			mms[c.get_meta("atlas")] = c
	var mine: Array = []
	for o in pcs.obs[k]:
		var id: String = o[0]
		var d: Dictionary = pcs.piece(id)
		var p3: Vector3 = o[1]
		var sc: float = o[2]
		# (the lands' pieces say themselves what they are: "body" = the same three as in CLASS)
		var own: Array = d["body"] if d.get("body") is Array else CLASS.get(id, [])
		if d.has("body") and own.is_empty():
			continue
		if (own.is_empty() or LONG.has(id)) and _add_body(id, d, p3, sc, mms.get(o[3]), int(o[4]), k, mine):
			continue
		if own.is_empty():
			continue
		var cl: Array = own
		var r: float = float(cl[1])
		r = -r if r < 0.0 else r * float(d.get("footprint_r", 1.0)) * sc
		if cl[0] != "rock":
			r *= clampf(sc, 0.8, 1.2)
		var c := cell_of(p3.x, p3.z)
		var e := {"id": id, "cls": cl[0], "pos": Vector2(p3.x, p3.z), "y": p3.y, "r": r, "h": float(cl[2]) * sc,
			"hide": float(HIDE.get(id, d.get("hide", 0.0))), "mmi": mms.get(o[3]), "idx": o[4], "fkey": "%s@%d,%d" % [id, roundi(p3.x * 10.0), roundi(p3.z * 10.0)],
			"k": k, "cell": c}
		if not grid.has(c):
			grid[c] = []
		grid[c].append(e)
		mine.append(e)
		if cl[0] != "brush":
			solids_n += 1
		if flat.has(e["fkey"]):
			_squash(e, _flat_k(e["fkey"]))
		if not _under.is_empty() and cl[0] in ["brush", "cactus"]:
			_press(e)
	_by_chunk[k] = mine


## what a thing not in CLASS is, from its own data: "" (decor / walkable), "small" or "rock"
static func body_class(d: Dictionary) -> String:
	var kind: String = str(d.get("kind", ""))
	if kind in NO_BODY_KINDS or d.is_empty():
		return ""
	for m in d.get("mechanics", []):
		if str(m) in WALKABLE:
			return ""
	var h := _real_h(d)
	if h < LOW_H:
		return ""
	var fm: Array = d.get("footprint_m", [])
	var big := maxf(float(fm[0]), float(fm[1])) if fm.size() == 2 else float(d.get("footprint_r", 0.5)) * 2.0
	if h < SMALL_H:
		return "small"                      # knee-high or lower (a cargo net, a stool, a stove): the rover rolls over it
	return "rock"


static func _real_h(d: Dictionary) -> float:
	return float(d.get("real_height_m", d.get("height_m", 0.0)))


func _add_body(id: String, d: Dictionary, p3: Vector3, sc: float, mmi, idx: int, k, mine: Array) -> bool:
	var cls := "rock" if LONG.has(id) else body_class(d)
	if cls == "":
		return LONG.has(id) == false and not CLASS.has(id)
	var flip := false
	if mmi != null and is_instance_valid(mmi) and idx >= 0 and idx < (mmi as MultiMeshInstance3D).multimesh.instance_count:
		flip = (mmi as MultiMeshInstance3D).multimesh.get_instance_transform(idx).basis.z.z < 0.0
	var parts: Array = _outline(id, d, flip)
	if parts.is_empty():
		if LONG.has(id):
			return false                   # no outline picture: the plain round solid from CLASS
		var r0 := float(d.get("footprint_r", 0.4)) * sc
		parts = [[Vector2.ZERO, r0 / maxf(sc, 0.01), _real_h(d)]]
	var real := (float(CLASS[id][2]) if CLASS.has(id) else float(d["body"][2]) if d.get("body") is Array else _real_h(d)) * sc      # cover no higher than the thing really is
	var packed := PackedVector3Array()
	var reach := 0.0
	for i in parts.size():
		var pt: Array = parts[i]
		var off: Vector2 = pt[0] * sc
		var pos := Vector2(p3.x, p3.z) + off
		var h := minf(float(pt[2]) * sc, real if real > 0.0 else 99.0)
		var c := cell_of(pos.x, pos.y)
		var e := {"id": id, "cls": cls, "pos": pos, "y": p3.y, "r": float(pt[1]) * sc, "h": h if (h >= 0.5 and cls == "rock") else 0.0,
			"hide": 0.0, "mmi": null, "idx": -1, "fkey": "%s@%d,%d#%d" % [id, roundi(p3.x * 10.0), roundi(p3.z * 10.0), i],
			"k": k, "cell": c, "body": true}
		if not pgrid.has(c):
			pgrid[c] = []
		pgrid[c].append(e)
		mine.append(e)
		solids_n += 1
		packed.append(Vector3(pos.x, pos.y, float(e["r"])))
		reach = maxf(reach, off.length() + float(e["r"]))
	# one group per thing for blocks(): a bounding circle, then its pieces only when a point is inside it
	var g := {"pos": Vector2(p3.x, p3.z), "r": reach, "cls": cls, "parts": packed}
	var pad := reach + 1.2
	var c0 := cell_of(p3.x - pad, p3.z - pad)
	var c1 := cell_of(p3.x + pad, p3.z + pad)
	var cells := []
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var cc := Vector2i(cx, cz)
			if not bgrid.has(cc):
				bgrid[cc] = []
			bgrid[cc].append(g)
			cells.append(cc)
	if not _groups.has(k):
		_groups[k] = []
	_groups[k].append([cells, g])
	return true


## a thing's true outline from its baked top-down height picture (R top / range, G underside / range, A covered),
## cut into round pieces PART m apart: where it stands LOW_H or more and you can't walk under it (underside < 0.9 m)
func _outline(id: String, d: Dictionary, flip: bool) -> Array:
	var key := "%s|%d" % [id, 1 if flip else 0]
	if _parts.has(key):
		return _parts[key]
	var out := []
	var top: Dictionary = d.get("top", {})
	if not top.is_empty() and ResourceLoader.exists(str(top["img"])):
		var tex: Texture2D = load(str(top["img"]))
		var img: Image = tex.get_image() if tex != null else null
		if img != null and img.is_compressed():
			img.decompress()
		if img != null and top.has("rect"):              # its own part of a land's shared page
			img = img.get_region(Rect2i(top["rect"][0], top["rect"][1], top["rect"][2], top["rect"][3]))
		if img != null and not img.is_empty():
			var sz := Vector2(float(top["size"][0]), float(top["size"][1]))
			var rng := float(top.get("range", 24.0))
			var w := img.get_width()
			var hh := img.get_height()
			var part := maxf(PART, maxf(sz.x, sz.y) / 42.0)          # (a mesa: coarser pieces, and only its rim, below)
			var nx := maxi(1, int(ceil(sz.x / part)))
			var nz := maxi(1, int(ceil(sz.y / part)))
			var had := {}
			var sub := 3
			for ix in nx:
				for iz in nz:
					var best := 0.0
					for a in sub:
						for b in sub:
							var u := (float(ix) + (float(a) + 0.5) / sub) / nx
							var v := (float(iz) + (float(b) + 0.5) / sub) / nz
							var uv := Vector2(1.0 - v, 1.0 - u) if flip else Vector2(u, v)
							var px := img.get_pixel(clampi(int(uv.x * w), 0, w - 1), clampi(int(uv.y * hh), 0, hh - 1))
							if px.a > 0.5 and px.r * rng >= LOW_H and px.g * rng < 0.9:
								best = maxf(best, px.r * rng)
					if best > 0.0:
						var off := Vector2((float(ix) + 0.5) / nx - 0.5, (float(iz) + 0.5) / nz - 0.5) * sz
						had[Vector2i(ix, iz)] = [off, part * 0.62, best]
			for c in had:
				var inner := had.size() > 120
				for n in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
					inner = inner and had.has(c + n)
				if not inner:
					out.append(had[c])
	_parts[key] = out
	return out


## entries within reach of a point (3 x 3 cells: reach up to CELL)
func near(p: Vector2, reach := CELL) -> Array:
	var out := []
	var c := cell_of(p.x, p.y)
	var n := int(ceil(reach / CELL))
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var l = grid.get(c + Vector2i(dx, dz))
			if l != null:
				out.append_array(l)
			var lp = pgrid.get(c + Vector2i(dx, dz))
			if lp != null:
				out.append_array(lp)
	return out


## is this point inside something solid? who: "walk" (people) or "drive" (the rover: cacti go under its wheels)
func blocks(p: Vector3, who := "walk") -> bool:
	var p2 := Vector2(p.x, p.z)
	var c := cell_of(p.x, p.z)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var l = grid.get(c + Vector2i(dx, dz))
			if l == null:
				continue
			for e in l:
				var cl: String = e["cls"]
				if cl == "brush" or (cl == "cactus" and who == "drive"):
					continue
				var pad := BODY_R if who == "walk" else 1.0     # the rover asks for its nose point: half its width
				if p2.distance_to(e["pos"]) < float(e["r"]) + pad:
					return true
	var bl = bgrid.get(c)
	if bl != null:
		var pad2 := BODY_R if who == "walk" else 1.0
		for g in bl:
			if g["cls"] == "small" and who == "drive":
				continue
			if p2.distance_to(g["pos"]) > float(g["r"]) + pad2:
				continue
			for q in (g["parts"] as PackedVector3Array):
				if p2.distance_to(Vector2(q.x, q.y)) < q.z + pad2:
					return true
	return false


## all that blocks a walker in a piece of land, as rounds: Vector3(x, z, how near their middle may come). The same answer
## as blocks(p, "walk") for every point in it, for drawing a map of it in one go (V3Walk)
func rounds(area: Rect2) -> Array:
	var out := []
	var had := {}
	var a := cell_of(area.position.x, area.position.y)
	var b := cell_of(area.end.x - 0.01, area.end.y - 0.01)
	for x in range(a.x - 1, b.x + 2):
		for z in range(a.y - 1, b.y + 2):
			var c := Vector2i(x, z)
			for e in grid.get(c, []):
				if e["cls"] != "brush":
					out.append(Vector3(e["pos"].x, e["pos"].y, float(e["r"]) + BODY_R))
			for g in bgrid.get(c, []):
				var at: Vector2 = g["pos"]
				var gk := Vector3(at.x, at.y, float(g["r"]))
				if had.has(gk):
					continue
				had[gk] = true
				for q in (g["parts"] as PackedVector3Array):
					out.append(Vector3(q.x, q.y, q.z + BODY_R))
	return out


## cover pieces round a point, the same shape as the fight's own cover list ({pos, r, h})
func cover_near(p: Vector2, reach: float) -> Array:
	var out := []
	for e in near(p, reach):
		if float(e["h"]) > 0.0 and p.distance_to(e["pos"]) < reach + float(e["r"]):
			out.append(e)
	return out


## cover pieces close to the line a -> b (for lines of sight up to the fight's sight range)
func cover_along(a: Vector2, b: Vector2) -> Array:
	var out := []
	var got := {}
	var L := a.distance_to(b)
	var n := int(ceil(L / (CELL * 0.75))) + 1
	for i in n + 1:
		var q := a.lerp(b, float(i) / float(n))
		for gd in [grid, pgrid]:
			var l = gd.get(cell_of(q.x, q.y))
			if l == null:
				continue
			for e in l:
				if float(e["h"]) > 0.0 and not got.has(e["fkey"]):
					got[e["fkey"]] = true
					out.append(e)
	return out


## how well brush hides someone crouched here (0..0.6); standing, half of it
func brush_hide(p: Vector2, st: int) -> float:
	var best := 0.0
	for e in near(p, 2.0):
		if float(e["hide"]) > 0.0 and not flat.has(e["fkey"]) and p.distance_to(e["pos"]) < 1.3:
			best = maxf(best, float(e["hide"]))
	if main != null and main.get("grass") != null and main.grass.tall_at(p) > 0.45:      # crouched in the long grass
		best = maxf(best, 0.45)
	return best * (1.0 if st > 0 else 0.35)


# ------------------------------------------------------------------ the rover flattens brush and cacti
func _flat_k(fkey: String) -> float:
	var t: float = (_hours() - float(flat[fkey])) / RECOVER_H
	return lerpf(FLAT, 1.0, smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0)))


func _squash(e: Dictionary, k: float) -> void:
	var mo = e["mmi"]
	if mo == null or not is_instance_valid(mo):
		return                         # (its chunk was let go: a typed var errored on the freed picture)
	var mmi: MultiMeshInstance3D = mo
	var mm := mmi.multimesh
	var i: int = e["idx"]
	if i < 0 or i >= mm.instance_count:
		return
	if not e.has("t0"):
		e["t0"] = mm.get_instance_transform(i)
		_bent.append(e)
	var t0: Transform3D = e["t0"]
	var b := t0.basis
	b.y = b.y * k
	mm.set_instance_transform(i, Transform3D(b, t0.origin))


## what lies under the ships that stand here (ShipGround): the brush there is pressed to the ground until she leaves,
## so nothing grows up through her ramp and floor
var _under: Array[Rect2] = []
func pressed(rects: Array[Rect2]) -> void:
	_under = rects
	for k in _by_chunk:
		for e in _by_chunk[k]:
			if e["cls"] == "brush" or e["cls"] == "cactus":
				_press(e)


func _press(e: Dictionary) -> void:
	var on := false
	for r in _under:
		on = on or r.has_point(e["pos"])
	if on != e.get("under", false):
		e["under"] = on
		_squash(e, 0.02 if on else _flat_k(e["fkey"]) if flat.has(e["fkey"]) else 1.0)


func flatten_under(xf: Transform3D, half_len: float, half_w: float) -> int:
	var n := 0
	var inv := xf.affine_inverse()
	var p2 := Vector2(xf.origin.x, xf.origin.z)
	for e in near(p2, half_len + 1.0):
		var cl: String = e["cls"]
		if cl != "brush" and cl != "cactus":
			continue
		var l := inv * Vector3(e["pos"].x, xf.origin.y, e["pos"].y)
		if absf(l.x) < half_len and absf(l.z) < half_w + 0.3:
			var was: bool = flat.has(e["fkey"]) and _flat_k(e["fkey"]) < 0.5
			flat[e["fkey"]] = _hours()
			_squash(e, FLAT)
			if not was:
				n += 1
	return n


func _process(delta: float) -> void:
	if main == null:
		return
	_t += delta
	if _t > 0.3 or _more:
		_t = 0.0
		_sync()
	var rv = main.get("rover")
	if rv != null and rv.get("speed") != null and absf(float(rv.speed)) > 0.6:
		flatten_under(rv.global_transform, 3.2, 1.2)
	_rec_t += delta
	if _rec_t > 1.0 and not flat.is_empty():
		_rec_t = 0.0
		var now := _hours()
		var done := []
		for fk in flat:
			if now - float(flat[fk]) >= RECOVER_H:
				done.append(fk)
		for fk in done:
			flat.erase(fk)
		# stand them back up by how long ago they were driven over
		for i in range(_bent.size() - 1, -1, -1):       # only the ones that are bent (not the whole grid)
			var e: Dictionary = _bent[i]
			if e.get("under", false):
				continue
			_squash(e, _flat_k(e["fkey"]) if flat.has(e["fkey"]) else 1.0)
			if not flat.has(e["fkey"]):
				e.erase("t0")
				_bent.remove_at(i)


func save_state() -> Dictionary:
	return {"flat": flat}


func load_state(d) -> void:
	if typeof(d) == TYPE_DICTIONARY and d.get("flat") is Dictionary:
		flat = d["flat"]
		grid.clear()
		pgrid.clear()
		bgrid.clear()
		_groups.clear()
		_seen.clear()
		_by_chunk.clear()
		_bent.clear()
		solids_n = 0
