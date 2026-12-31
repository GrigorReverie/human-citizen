class_name TownGen
extends RefCounted
## Makes a place nobody drew (12-30). A few words go in (what it lives from, who runs it, how big, which land), a recipe comes
## out, the same one every time for the same words. TownPlan (Version 2's town generator) decides what a place needs and
## where the buildings stand; this turns its plan into today's items and gives it the finish a person would:
##   1. of TRIES plans the one is kept that reads best through the game's camera: doors in sight, homes on the street
##   2. DRESS: every building gets what its people would leave outside it, on the sides the camera sees
##   3. the street: lamps, a bench, a notice board, the name sign where you come in
##   4. the landing area, and the edge where the place meets the land (EDGE, by biome)
## A new world needs a FIT table with its own buildings and an EDGE line for its land; the rest stays.

const TRIES := 60
const C := 3.0                       # metres per cell of the plan

## what the plan asks for -> the items it can be (one is picked)
const FIT := {
	"tessaly": {
		"hab": ["town_hab"], "bunk": ["town_hab"], "barracks": ["town_hab"], "house": ["town_cabin"], "cabin": ["town_cabin"],
		"conthome": ["town_conthome"], "store": ["town_store"], "genstore": ["town_store"], "cargooff": ["town_store"],
		"cantina": ["town_cantina"], "mess": ["town_cantina"], "hall": ["town_cantina"], "sheriff": ["town_office"],
		"school": ["town_office"], "med": ["town_dome"], "shop": ["town_garage"], "garage": ["town_garage"], "glass": ["town_greenhouse"],
		"nursery": ["town_greenhouse"], "saw": ["town_shed"], "oreshed": ["town_shed"], "power": ["town_power"], "battery": ["town_genset"],
		"tank": ["town_tank"], "wtower": ["town_watertower"], "cond": ["town_cond"], "filter": ["town_cond"], "mast": ["town_mast"],
		"tower": ["sec_watchtower"], "wind": ["inf_turbine"], "well": ["st_tap"], "fire": ["camp_fire"], "tent": ["cmp_tent"],
		"awning": ["cmp_tarp"], "crates": ["town_crates", "town_pallet", "mkt_pallets_tarp"], "drum": ["yd_barrels", "town_drums"],
		"rover": ["veh_truck", "veh_quad", "veh_trailer"], "fuelstop": ["town_pump"], "barr": ["sec_barrier", "sec_sandbags"],
		"scrap": ["town_junk"], "stall": ["mkt_stall_fruit", "mkt_stall_spice", "mkt_stall_water", "mkt_stall_tools"],
		"cold": ["veh_container"], "seedstore": ["farm_silo"], "vault": ["veh_container"], "beacon": ["cmp_beacon"], "stove": ["cmp_stove"],
		"chairs": ["town_shade"], "grave": ["rel_graves"], "solarbox": ["cmp_solar"],
	},
	# wherever a place has a building style of its own ("look"): more shapes to pick from, and no plastic domes
	"looks": {
		"house": ["bld_stilt", "bld_round", "town_cabin", "town_hab"], "cabin": ["town_cabin", "bld_round"], "hab": ["town_hab", "bld_round"], "bunk": ["bld_long", "town_hab"],
		"barracks": ["bld_long"], "conthome": ["bld_round", "town_conthome"], "hall": ["bld_long", "bld_ell"], "mess": ["bld_ell", "town_cantina"],
		"sheriff": ["bld_tower", "town_hab"], "school": ["bld_long", "town_hab"], "med": ["bld_ell", "bld_round"], "tower": ["bld_tower"],
	},
	"looks_dune": {
		"store": ["town_store", "bld_tower"], "genstore": ["bld_step", "town_store"], "hab": ["bld_round", "bld_step", "town_hab"], "house": ["bld_round", "bld_step"], "cabin": ["bld_round"],
		"bunk": ["bld_long", "bld_step"], "shop": ["bld_tower", "town_garage"], "tent": ["cmp_tent"], "conthome": ["town_conthome", "bld_round"],
	},
	"looks_canyon": {
		"house": ["bld_step", "bld_round", "bld_hut"], "cabin": ["bld_round", "bld_hut"], "hab": ["bld_step", "town_hab", "bld_court"], "bunk": ["bld_court", "town_hab"], "barracks": ["bld_court"],
		"conthome": ["bld_hut"], "hall": ["bld_court"], "mess": ["town_cantina", "bld_court"], "store": ["town_store", "bld_barn"], "genstore": ["town_store"], "cargooff": ["bld_hut", "town_store"],
		"shop": ["town_garage", "bld_barn"], "garage": ["town_garage"], "sheriff": ["bld_tower"], "school": ["bld_step"], "med": ["bld_round"], "tower": ["bld_tower"], "tent": ["cmp_tarp"],
	},
	"looks_fell": {
		"house": ["bld_round", "bld_hut", "town_cabin"], "cabin": ["bld_round", "bld_hut"], "hab": ["town_hab", "bld_ell", "bld_round"], "bunk": ["bld_long"], "barracks": ["bld_long"],
		"conthome": ["bld_hut"], "hall": ["bld_long"], "mess": ["bld_ell", "town_cantina"], "store": ["bld_barn", "town_store"], "genstore": ["town_store"], "cargooff": ["bld_hut", "town_store"],
		"shop": ["town_garage"], "garage": ["town_garage"], "sheriff": ["bld_hut"], "school": ["bld_long"], "med": ["bld_round"], "tower": ["town_mast"], "tent": ["cmp_tarp"],
	},
	"looks_salt": {
		"house": ["bld_hut", "bld_round", "town_hab"], "cabin": ["bld_hut", "bld_round"], "hab": ["town_hab", "bld_round", "bld_court"], "bunk": ["bld_court", "town_hab"],
		"barracks": ["bld_court"], "conthome": ["town_conthome", "bld_hut"], "hall": ["bld_court"], "mess": ["bld_court"], "store": ["bld_barn", "town_store"], "genstore": ["town_store"],
		"cargooff": ["bld_hut", "town_store"], "shop": ["town_garage", "bld_barn"], "garage": ["town_garage"], "sheriff": ["town_hab"], "school": ["town_hab"], "med": ["bld_round"], "tent": ["cmp_tarp"],
	},
}
## things made of several items: [item, x, z, flip] round the middle of their ground
const SETS := {
	"saw": [["town_shed", 0, 0], ["wd_sawhorse", -3.2, 5.4], ["wd_logpile", 3.4, 5.6], ["yd_woodpile", -6.6, 1.0]],
	"logs": [["wd_logpile", -2.6, -2.6], ["wd_logpile", 2.8, -2.4], ["wd_logpile", -2.4, 0.6, true], ["veh_loader", 3.4, 1.6], ["wd_stump", -4.6, 3.6]],
	"salt": [["sf_pans", -2.8, 1.0], ["sf_pans", 3.0, 1.6, true], ["sf_blocks", -3.0, -3.0], ["sf_rake", 2.4, -2.2]],
	"yard": [["veh_container", -3.6, -3.0], ["town_crates", 3.4, -2.6], ["town_drums", -3.8, 1.4], ["pd2_pallets", 2.6, 1.8]],
	"field": [["farm_rows", -3.6, -1.6], ["farm_rows", 3.8, -1.6], ["farm_hydro", -4.4, 4.2], ["farm_scare", 5.4, 4.0]],
	"pens": [["pen_rails", 0, -3.8], ["pen_trough", -3.4, 0.4], ["pen_feedrack", 3.0, 0.0], ["pen_shade", 0.6, 2.8]],
	"plaza": [["st_planter", 0, 0], ["st_bench", -3.0, 1.6], ["st_bench", 3.0, 1.6, true], ["town_shade", 4.0, -2.2]],
}
## the same, for places with a style of their own
const LOOK_SETS := {
	"saw": [["it_sawmill", 0.6, 0.4], ["it_planks", -9.6, 0.6], ["wd_sawhorse", -8.8, 4.6], ["it_chopblock", 8.4, 3.6]],
	"logs": [["it_logstack", -4.6, -3.0], ["it_logstack", -4.0, 2.6], ["it_derrick", 4.8, 1.2], ["veh_loader", 12.6, -3.0]],
	"plaza": [["it_well", 0, 0], ["it_shelter", 5.6, -1.0]],
	"fold": [["it_ricks", -3.2, -2.2], ["it_peatstack", 3.6, -2.4], ["it_woolsacks", 3.0, 2.0], ["it_loom", -3.4, 2.6]],
	"quarry": [["it_derrick", -3.6, 0.6], ["it_blockstack", 3.8, -3.2], ["it_carver", 4.2, 2.4]],
	"salt": [["it_saltpans", -5.4, 1.6], ["it_saltheaps", 4.4, 2.6], ["sf_blocks", 4.6, -2.6], ["sf_sled", -3.6, -3.4], ["sf_rake", 0.6, -1.4]],
}
## where a place lives from something laid out over open ground: the field of it behind the houses, up-screen, where nothing
## hides it. purpose -> [item, columns, rows, metres from one to the next, how often one is missing]
const WORKS := {
	"saltworks": ["it_saltpans", 4, 3, Vector2(12.6, 7.4), 0.12],
	"herding": ["it_fold", 3, 1, Vector2(14.0, 10.0), 0.0],
	"quarry": ["it_quarryface", 4, 1, Vector2(13.7, 8.0), 0.0],          # one long cut cliff
}
## what people of a styled place leave round their homes, beside DRESS: [item, x, z, how often]
const LOOK_DRESS := [["it_baskets", 2.4, 5.7, 0.5], ["it_hides", -7.2, 3.8, 0.45], ["it_chopblock", -7.6, 5.4, 0.5], ["it_hives", 7.6, 4.6, 0.4], ["it_smokerack", -8.4, -2.6, 0.4], ["it_trough", 5.8, 6.4, 0.35], ["it_kiln", 8.6, -1.0, 0.6], ["it_loom", 1.6, 6.2, 0.5]]
## what gathers round a building: [item, x, z, how often]. South and west are the faces the camera sees
const DRESS := {
	"town_cabin": [["yd_tub", -7.4, 1.2, 0.6], ["yd_woodpile", -7.6, -1.6, 0.8], ["yd_barrels", 4.6, 5.6, 0.6], ["town_washline", -8.6, 4.6, 0.6], ["yd_swing", 7.8, 5.2, 0.3]],
	"town_conthome": [["yd_coop", -4.0, 3.6, 0.7], ["yd_tub", 5.0, 3.0, 0.5], ["yd_spools", -7.8, 1.0, 0.6], ["st_planter", 3.6, 2.6, 0.5]],
	"town_hab": [["town_lockers", 3.2, 5.6, 0.7], ["yd_cooker", -7.4, 1.6, 0.6], ["st_bench", 1.0, 5.4, 0.4], ["st_bins", -6.9, -1.6, 0.5]],
	"town_store": [["town_pallet", 6.6, 5.8, 0.8], ["mkt_hand_cart", 0.8, 5.7, 0.7], ["town_drums", -9.4, 0.4, 0.5], ["mkt_sacks_stack", -5.9, 5.3, 0.7]],
	"town_cantina": [["town_shade", 6.0, 8.6, 0.7], ["st_planter", 1.2, 6.8, 0.6], ["st_bench", -5.4, 6.8, 0.8], ["yd_barrels", -8.8, 0.0, 0.5]],
	"town_garage": [["town_barrels", 8.0, 2.0, 0.8], ["st_tyres", 6.4, 5.6, 0.9], ["town_gascyl", -6.9, 2.4, 0.6]],
	"town_office": [["mkt_notice", 1.4, 4.0, 1.0], ["st_bench", 4.4, 3.9, 0.7]],
	"town_dome": [["st_bench", 3.4, 6.4, 0.7], ["town_crates", -7.6, 1.0, 0.4]],
	"town_greenhouse": [["town_cart", 2.6, 4.3, 0.8], ["farm_compost", -7.4, 0.6, 0.6]],
	"town_shed": [["town_cart", 7.0, 1.0, 0.5]],
	"town_power": [["town_genset", 5.0, 2.0, 0.7]],
	"town_watertower": [["st_tap", -2.6, 2.6, 0.9]],
	"bld_round": [["yd_tub", -6.6, 1.6, 0.6], ["yd_barrels", 4.4, 5.4, 0.7], ["town_washline", -7.6, 4.8, 0.5]],
	"bld_stilt": [["yd_woodpile", -6.6, 0.0, 0.8], ["yd_barrels", 3.4, 6.6, 0.6], ["town_cart", 6.6, 3.0, 0.4]],
	"bld_long": [["st_bench", 2.6, 4.9, 0.8], ["yd_barrels", -8.6, 5.0, 0.7], ["yd_woodpile", -12.0, 0.0, 0.7]],
	"bld_ell": [["yd_barrels", -5.4, 2.6, 0.7], ["st_bench", -3.6, 2.4, 0.6]],
	"bld_hut": [["yd_barrels", 3.4, 2.4, 0.6], ["yd_tub", -3.6, 1.2, 0.5], ["town_washline", -5.0, 3.6, 0.4]],
	"bld_court": [["st_bench", -1.8, 0.8, 0.8], ["yd_barrels", 9.2, 4.0, 0.6], ["yd_cooker", 2.0, 2.4, 0.5]],
	"bld_step": [["yd_barrels", 4.8, 6.4, 0.6], ["yd_tub", -7.2, 1.8, 0.5], ["st_bench", 1.4, 6.2, 0.6]],
	"bld_tower": [["st_bench", 2.2, 4.4, 0.6], ["yd_barrels", -4.6, 1.0, 0.6]],
	"bld_barn": [["town_pallet", 8.6, 3.0, 0.8], ["sf_blocks", -9.4, 2.6, 0.8], ["mkt_hand_cart", 1.4, 6.2, 0.7]],
	"town_tank": [["town_bowser", 0.4, 4.0, 0.5]],
}
## what grows and lies where the place stops, by the land it stands on: [item, weight]
const EDGE := {
	"fell": [["granite_boulder", 1.6], ["nat_boulders", 0.5], ["dry_grass", 4.0], ["tall_grass_a", 1.6], ["cairn", 0.15], ["gravel_patch", 1.0], ["moss_mound", 0.8], ["nat_saltbush", 0.5]],
	"forest": [["wd_stump", 3.0], ["fern", 3.0], ["mossy_log", 1.0], ["berry_bush", 1.5], ["shelf_stump", 1.2], ["mossy_boulder", 1.0], ["moss_mound", 1.4], ["tall_grass_a", 2.0], ["root_patch", 0.8], ["gravel_patch", 0.8]],
	"desert": [["boulder_a", 1.0], ["sage_bush", 2.0], ["dry_grass", 3.0], ["yucca", 0.8], ["slab_low", 0.7], ["dsr_agave", 0.6], ["tumbleweed", 0.6]],
	"dune": [["dry_grass", 4.0], ["tumbleweed", 0.8], ["dead_shrub", 0.8], ["nat_saltbush", 1.0], ["gnd_pebbles", 0.6], ["nat_bones", 0.15], ["slab_low", 0.4]],
	"red": [["slab_low", 1.6], ["boulder_a", 0.8], ["dry_grass", 2.4], ["yucca", 0.8], ["dsr_agave", 1.0], ["dead_shrub", 1.0], ["cairn", 0.12], ["gnd_pebbles", 1.0]],
	"salt": [["gnd_salt", 3.0], ["sf_ridges", 1.0], ["dead_shrub", 0.6]],
}

static var _made := {}


## the recipe of a place: {at, parts, facts for others: road (z of the street), street (its ends), pad, pad_r, keep (ground
## the land's own plants stay off), edge, fac, fac_name, pur, plan}. All metres from `at`.
static func recipe(id: String, spec: Dictionary, p: PixelPieces) -> Dictionary:
	if not _made.has(id):
		_made[id] = _make(spec, p)
	return _made[id]


static func _make(spec: Dictionary, p: PixelPieces) -> Dictionary:
	var size: String = spec.get("size", "hamlet")
	var want := {"fac": spec["fac"], "pur": spec["pur"], "road": true, "W": spec.get("W", TownPlan.SIZES[size]["W"]), "H": spec.get("H", TownPlan.SIZES[size]["H"]), "no": spec.get("no", []) + ["latrine", "hatch", "bedroll", "rack", "chapel", "memorial", "flag", "lamp", "pit", "loot"]}
	for k in ["lay", "also"]:
		if spec.has(k):
			want[k] = spec[k]
	var best := {}
	var top := -INF
	for i in TRIES:
		var plan := TownPlan.make(size, int(spec["n"]) + i * 101, spec.get("loc", "desert"), want)
		var s := _score(plan)
		if s > top:
			top = s
			best = plan
	var R := RandomNumberGenerator.new()
	R.seed = int(spec["n"]) * 977 + 5
	var off: Vector2 = spec.get("off", Vector2.ZERO)
	var half := Vector2(int(best["W"]), int(best["H"])) * C * 0.5
	var fit: Dictionary = FIT[spec.get("style", "tessaly")].duplicate()
	var look: String = spec.get("look", "")
	if look != "":
		fit.merge(FIT["looks"], true)
		fit.merge(FIT.get("looks_" + look, {}), true)
	var used := {}
	var ctx := {"p": p, "boxes": [], "out": [], "look": look}
	# the street stays free, and so does the way from every door out to it
	var road_z := off.y - C * 0.5 + (0.0 if int(best["H"]) % 2 == 0 else -C * 0.5)
	ctx["boxes"].append(Rect2(off.x - half.x - 30.0, road_z - 2.6, half.x * 2.0 + 60.0, 5.2))
	var pad_r: float = spec.get("pad_r", 24.0)
	var pad: Vector2 = spec.get("pad", off + Vector2(0, half.y + 6.0 + pad_r))
	var homes: Array = []
	for q in best["parts"]:
		if q["k"] in ["road", "pad"]:
			continue
		var c: Vector2 = TownPlan.centre_m(best, q) + off
		var sets: Dictionary = LOOK_SETS if look != "" and LOOK_SETS.has(q["k"]) else SETS
		if sets.has(q["k"]):
			for e in sets[q["k"]]:
				_put(ctx, e[0], c + Vector2(e[1], e[2]), e.size() > 3 and e[3], false)
				if DRESS.has(e[0]):
					homes.append([e[0], c + Vector2(e[1], e[2])])
			continue
		var ids: Array = fit.get(q["k"], [])
		if ids.is_empty():
			continue
		# the least used of what fits here, so no two neighbours are twins
		ids = ids.map(func(q): return q + "+" + look if q.begins_with("bld_") else q).filter(func(q): return p.has(q) and _free(ctx, _box(p, q, c)) \
				and (look == "" or p.piece(q)["kind"] != "building" or q.begins_with("bld_") or p.has(q + "+" + look) or p.piece(q)["footprint_m"][0] < 8.0))      # no house here without the place's own make
		if ids.is_empty():
			continue
		ids.sort_custom(func(a, b): return used.get(a, 0) * 10 + hash(a) % 7 < used.get(b, 0) * 10 + hash(b) % 7)
		var id: String = ids[0]
		used[id] = used.get(id, 0) + 1
		_put(ctx, id, c, not p.piece(id).has("inside") and R.randf() < 0.4 and p.piece(id)["kind"] != "building" and not id.begins_with("town_"), true)
		homes.append([id, c])
	var works: Array = WORKS.get(spec["pur"], []) if look != "" else []
	if not works.is_empty():
		var step: Vector2 = works[3]
		var first := Vector2(off.x - (int(works[1]) - 1) * step.x * 0.5 - half.x * 0.3, off.y - half.y - 7.0)
		for ry in int(works[2]):
			for rx in int(works[1]):
				if R.randf() >= float(works[4]):
					_put(ctx, works[0], first + Vector2(rx * step.x + (ry % 2) * 2.4, -ry * step.y), false, true)
	for h in homes:                                  # door lanes, before anything is set down in them
		for d in PlaceParts.DOORS.get(h[0].get_slice("+", 0), []):
			ctx["boxes"].append(Rect2(h[1].x + d[0] - 1.1, h[1].y + d[1], 2.2, 4.2))
	for h in homes:
		for e in DRESS.get(h[0].get_slice("+", 0), []):
			if R.randf() < float(e[3]):
				_put(ctx, e[0], h[1] + Vector2(e[1] + R.randf_range(-0.3, 0.3), e[2] + R.randf_range(-0.2, 0.2)), false, true)
		if look != "":
			var turn := R.randi() % LOOK_DRESS.size()
			for i in LOOK_DRESS.size():
				var e: Array = LOOK_DRESS[(i + turn) % LOOK_DRESS.size()]
				if R.randf() < float(e[3]) and used.get(e[0], 0) < 2 and not h[0].begins_with("town_shed"):
					if _put(ctx, e[0], h[1] + Vector2(e[1] + R.randf_range(-0.5, 0.5), e[2] + R.randf_range(-0.3, 0.3)), false, true):
						used[e[0]] = used.get(e[0], 0) + 1
	if look != "":                                   # and every base that has this look wears it
		for e in ctx["out"].duplicate():
			if p.has(e[0] + "+" + look):
				ctx["out"].append([e[0] + "+" + look, e[1], e[2]])
	# the street: lamps on the far kerb (their light falls on it), things to sit on and read on the near one
	var x := off.x - half.x + 5.0
	while x < off.x + half.x:
		_try(ctx, "it_lanternpost" if look != "" else "town_lamp", Vector2(x, road_z - 3.4), 3.0)
		x += 17.0
	if look != "":                                   # the way in, the well and somewhere to sit out of the rain
		_put(ctx, "it_gate", Vector2(off.x - half.x - 7.0, road_z), false, false)
		_try(ctx, "it_well", Vector2(off.x + 3.0, road_z + 5.4), 14.0)
		_try(ctx, "it_shelter", Vector2(off.x + half.x - 9.0, road_z + 7.4), 16.0)
		_try(ctx, "it_flagpole", Vector2(off.x - 3.0, road_z - 4.6), 12.0)
	else:
		_try(ctx, "town_sign", Vector2(off.x - half.x - 6.0, road_z + 3.8), 4.0)
	_try(ctx, "mkt_notice", Vector2(off.x - 6.0, road_z + 3.6), 8.0)
	_try(ctx, "st_bench", Vector2(off.x + 7.0, road_z + 3.4), 8.0)
	_try(ctx, "trl_distpost", Vector2(off.x + half.x + 9.0, road_z + 3.6), 4.0)
	_try(ctx, "gnd_rubbish", Vector2(off.x + half.x - 4.0, road_z + 9.0), 10.0)
	# where ships land: an open field with lights at its corners, what serves a ship along the side away from the camera's foot
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_put(ctx, "pad_beacons", pad + q * pad_r * 0.92, false, false)
	_try(ctx, "pd2_windsock", pad + Vector2(pad_r * 0.98, -pad_r * 0.55), 5.0)
	for e in [["pd2_drums", -0.55, -1.0], ["pd2_pallets", -0.25, -1.0], ["pad_gpu", 0.3, -1.0], ["pd2_firecart", 0.55, -1.0], ["pad_netting", -1.02, -0.2]]:
		_try(ctx, e[0], pad + Vector2(e[1], e[2]) * pad_r, 4.0)
	if look != "":                                   # a fence between the houses and the field, open where the drive comes through
		var fx := -pad_r * 0.8
		while fx < pad_r * 0.8:
			if absf(fx + 2.0) > 5.5:
				var at := pad + Vector2(fx + 2.0, -pad_r - 3.0)
				if _free(ctx, Rect2(at - Vector2(1.9, 0.3), Vector2(3.8, 0.6))):
					_put(ctx, "it_fence", at, false, false)
			fx += 4.0
	# the edge: thick at the corners the town leaves over, never on the street or the landing field
	var site := Rect2(off - half, half * 2.0).grow(5.0)
	var edge: Array = EDGE.get(spec.get("edge", "desert"), [])
	for i in int(spec.get("edge_n", 70)):
		var a := R.randf() * TAU
		var q := site.get_center() + Vector2(cos(a) * site.size.x * 0.5, sin(a) * site.size.y * 0.5) * R.randf_range(1.0, 1.32)
		if q.distance_to(pad) < pad_r + 3.0 or absf(q.y - road_z) < 5.0:
			continue
		var id := _pick(R, edge)
		if _free(ctx, _box(p, id, q).grow(0.3)):
			ctx["out"].append([id, q.x, q.y, {"flip": R.randf() < 0.5, "k": snappedf(R.randf_range(0.8, 1.15), 0.01)}])
			ctx["boxes"].append(_box(p, id, q))
	# its work truck, nose to the street or along it, where a driver would leave her: near the work, never on the street itself
	var trucks := []
	var tr: String = spec.get("truck", Truck.fits(spec["pur"]))
	if tr != "":
		var best_d := INF
		var work := Vector2(pad.x - pad_r * 0.5, road_z + 8.0)
		for q in best["parts"]:
			if q["k"] in ["logs", "saw", "yard", "salt", "field"]:
				work = TownPlan.centre_m(best, q) + off
				break
		var spot := {}
		for gx in range(-30, 31, 2):
			for gz in range(-24, 25, 1):
				var at := work + Vector2(gx, gz)
				if absf(at.y - road_z) > 26.0:
					continue
				for h in [0.2, PI - 0.2, PI * 0.5 + 0.2]:
					var sz := Vector2(absf(cos(h)) * Truck.SIZE.x + absf(sin(h)) * Truck.SIZE.y, absf(sin(h)) * Truck.SIZE.x + absf(cos(h)) * Truck.SIZE.y)
					var d := at.distance_to(work) + absf(at.y - road_z) * 0.6
					var ground := Rect2(at - sz * 0.5, sz)
					if d >= best_d or not _free(ctx, ground.grow(1.7)):
						continue
					for b in ctx["boxes"]:                # behind a house the camera never sees her: only if there is nowhere else
						if b.size.x > 5.0 and b.size.x < 40.0 and b.size.y > 4.0 and b.intersects(Rect2(ground.position + Vector2(-7, 2), ground.size + Vector2(2, 5))):
							d += 40.0
							break
					if d < best_d:
						best_d = d
						spot = {"id": tr, "x": at.x, "z": at.y, "h": h}
		if not spot.is_empty():
			trucks.append(spot)
	return {"trucks": trucks, "parts": ctx["out"], "road": road_z, "street": Vector2(off.x - half.x - 24.0, off.x + half.x + 24.0), "pad": pad, "pad_r": pad_r,
		"site": site, "keep": [site.grow(3.0) if works.is_empty() else site.grow(3.0).merge(Rect2(site.position.x, site.position.y - int(works[2]) * works[3].y - 6.0, site.size.x, 10.0)), Rect2(pad - Vector2.ONE * (pad_r + 6.0), Vector2.ONE * (pad_r + 6.0) * 2.0)],
		"fac": spec["fac"], "fac_name": best["fac_name"], "pur": spec["pur"], "plan": best, "score": top}


## how well a plan reads: everything it needed found room, homes stand close to the street, no door behind another building
static func _score(plan: Dictionary) -> float:
	var s := -6.0 * int(plan["drop"])
	var big: Array = plan["parts"].filter(func(q): return TownPlan._is_b(q["k"]) and q["k"] != "pad" and maxi(q["w"], q["h"]) > 1)
	var mid: float = plan["cy"]
	var north := 0
	for a in big:
		var c := TownPlan.centre_m(plan, a)
		var gap: float = absf(a["y"] + a["h"] * 0.5 - mid) - a["h"] * 0.5
		s -= maxf(0.0, gap - 1.0) * 0.5
		if a["y"] + a["h"] <= mid:
			north += 1                         # its door opens onto the street
			s += 1.5
		if not TownPlan.enterable(a["k"]):
			continue
		var door := c + Vector2(0, a["h"] * C * 0.5 + 1.0)
		for b in big:
			if b == a:
				continue
			var d: Vector2 = door - TownPlan.centre_m(plan, b)     # the camera looks from the south-west: what is up-screen of b is hidden
			var up: float = (d.x - d.y) * 0.7071
			var side: float = absf(d.x + d.y) * 0.7071
			if up > 0.0 and up < 4.0 + (b["w"] + b["h"]) * C * 0.35 + 5.0 and side < (b["w"] + b["h"]) * C * 0.36:
				s -= 4.0
	if north == big.size() or north == 0:
		s -= 6.0                               # a street has two sides
	return s


static func _box(p: PixelPieces, id: String, at: Vector2) -> Rect2:
	var d: Dictionary = p.piece(id)
	var fm: Array = d.get("footprint_m", [])
	var r: float = d.get("footprint_r", 0.4)
	var sz := Vector2(fm[0], fm[1]) if fm.size() == 2 and float(fm[0]) > 0.0 else Vector2(r, r) * 2.0
	return Rect2(at - sz * 0.5, sz)


static func _free(ctx: Dictionary, r: Rect2) -> bool:
	for b in ctx["boxes"]:
		if (b as Rect2).intersects(r):
			return false
	return true


static func _put(ctx: Dictionary, id: String, at: Vector2, flip: bool, ask: bool) -> bool:
	var p: PixelPieces = ctx["p"]
	if id.begins_with("it_") and not id.contains("+"):      # (these come in every place's own make)
		id += "+" + ctx["look"]
	if not p.has(id):
		return false
	var r := _box(p, id, at)
	if ask and not _free(ctx, r):
		return false
	ctx["boxes"].append(r)
	ctx["out"].append([id, snappedf(at.x, 0.1), snappedf(at.y, 0.1)] + ([{"flip": true}] if flip else []))
	return true


## the free spot nearest to where it should be, along the street (within `reach` metres), or not at all
static func _try(ctx: Dictionary, id: String, at: Vector2, reach: float) -> bool:
	for i in int(reach) * 2 + 1:
		var dx := (i + 1) / 2 * (1.0 if i % 2 == 0 else -1.0)
		if _put(ctx, id, at + Vector2(dx, 0), false, true):
			return true
	return false


static func _pick(R: RandomNumberGenerator, table: Array) -> String:
	var sum := 0.0
	for e in table:
		sum += float(e[1])
	var x := R.randf() * sum
	for e in table:
		x -= float(e[1])
		if x <= 0.0:
			return e[0]
	return table[-1][0]
