class_name LandKits
extends RefCounted
## What grows and lies in each land of a planet (PlanetRecipe.LANDS), as data (12-31, Grigor: "bring it to the same level
## of detail of vegetation and all of it"). pixel/planet/land_dress.gd sets it out, chunk by chunk; a new land, or the same
## land on another planet, is one more entry here. The pictures are drawn by blender/pixel_lands (one small atlas and one
## pack per land, "land_<id>"); any other piece of the library may stand in a list too.
##
##   trees    [piece, weight]          tree: the share of tries that want a tree inside a grove, open: the same in a glade
##   gap      metres between trunks    edge: pieces that stand where a grove ends (young trees, bushes a man high)
##   rocks    lie in loose groups      rock: how many (share of tries), steep: what lies on slopes instead
##   lone     one tall thing by itself, seen from far off, and lone_n: about how many in a square of 128 m
##   small    the plants underfoot in the open, under: those between the trees; small_n / under_n: share of tries
##   wet      [piece, weight, from, to] by metres of water over the ground (under 0: above it), along pools and shores
##   wade     how deep in the water its trees may stand
##   great    the great rocks (blender/pixel_lands/landmarks.py), one drawing each, in this land's own stone and cover
##            ([piece, weight, look], look as in PieceLooks), great_n: about how many in a square of 128 m. Only where the
##            pictures have room (the app)
##   feels    what steps, dust and tracks take it for: sand, salt, rock, soil, grass, mud, ash, snow
##   shore    which trees stand on its beaches (the "coast" kit does the rest); "" = a muddy bank instead of a beach

const KITS := {
	"desert": {"feels": "sand", "shore": "palm", "gap": 14.0, "tree": 0.05, "open": 0.008, "trees": [["de_ironwood", 3.0], ["dead_tree", 0.7]],
		"great": [["mesa_butte", 1.0, {}], ["rock_arch", 1.0, {}], ["balanced_rock", 2.0, {"dust": 0.3}], ["cliff_chunk", 1.0, {}]], "great_n": 0.10,
		"rocks": [["boulder_a", 1.0], ["boulder_cracked", 1.0], ["rock_cluster", 1.0], ["split_rock", 0.6], ["flat_rock", 0.7], ["slab_low", 0.7]], "rock": 0.05,
		"steep": [["boulder_a", 1.0], ["rubble_pile", 1.0], ["boulder_cracked", 1.0]],
		"lone": [["saguaro", 3.0], ["de_stack", 1.2]], "lone_n": 1.6,
		"small": [["de_creosote", 3.0], ["dry_grass", 3.0], ["sage_bush", 1.6], ["yucca", 0.8], ["dead_shrub", 0.8], ["prickly_pear", 0.5], ["barrel_cactus", 0.4], ["bones", 0.03]], "small_n": 0.13},
	"dunes": {"feels": "sand", "shore": "palm", "gap": 18.0, "tree": 0.035, "open": 0.0, "trees": [["dn_tamarisk", 2.0], ["dn_saxaul", 1.4]],
		"rocks": [["dn_ventifact", 1.0]], "rock": 0.008, "steep": [], "lone": [["dn_ribs", 1.0], ["dn_ventifact", 2.0]], "lone_n": 0.22,
		"small": [["dn_marram", 5.0], ["dn_ring", 1.4]], "small_n": 0.06, "tufts": 0.85},
	"salt": {"feels": "salt", "shore": "", "gap": 20.0, "tree": 0.0, "open": 0.0, "trees": [],
		"great": [["balanced_rock", 2.0, {"stone": "salt", "dust": 0.3}], ["cliff_chunk", 1.0, {"stone": "salt"}], ["rock_arch", 1.0, {"stone": "salt"}]], "great_n": 0.10,
		"rocks": [["sl_crystals", 1.0]], "rock": 0.02, "steep": [["sl_crystals", 1.0]], "lone": [["sl_tower", 1.4], ["sl_deadtree", 1.0]], "lone_n": 0.6,
		"small": [["sl_plates", 1.2], ["sl_samphire", 2.4], ["sl_crystals", 0.25]], "small_n": 0.07, "tufts": 0.9},
	"canyon": {"feels": "sand", "shore": "none", "gap": 9.0, "tree": 0.06, "open": 0.01, "trees": [["cn_juniper", 1.0]],
		"great": [["mesa_butte", 1.4, {"stone": "rust", "dust": 0.3}], ["cliff_chunk", 2.0, {}], ["balanced_rock", 1.4, {"stone": "rust"}], ["rock_arch", 1.2, {"dust": 0.3}]], "great_n": 0.16,
		"rocks": [["cn_boulders", 2.0], ["cn_ledge", 0.8]], "rock": 0.06, "steep": [["cn_boulders", 2.2], ["cn_ledge", 1.6]],
		"lone": [["cn_pinnacle", 1.0]], "lone_n": 0.8,
		"small": [["cn_redbrush", 3.0], ["cn_sotol", 1.0], ["dry_grass", 1.6]], "small_n": 0.15},
	"high": {"feels": "grass", "shore": "none", "gap": 12.0, "tree": 0.045, "open": 0.0, "trees": [["hi_rowan", 1.0]],
		"great": [["cliff_chunk", 2.0, {"stone": "granite", "cover": ["moss", 0.6]}], ["balanced_rock", 1.0, {"stone": "granite", "cover": ["moss", 0.4]}]], "great_n": 0.10,
		"rocks": [["hi_lichen", 1.0]], "rock": 0.07, "steep": [["hi_lichen", 3.0], ["hi_tor", 0.5]],
		"lone": [["hi_tor", 1.0]], "lone_n": 0.9,
		"small": [["hi_heather", 3.4], ["hi_tussock", 2.6], ["hi_gorse", 0.9]], "small_n": 0.36},
	"forest": {"feels": "soil", "shore": "none", "gap": 5.0, "tree": 0.62, "open": 0.02, "trees": [["fo_oak", 2.2], ["fo_fir", 2.6], ["fo_rust", 1.3]],
		"great": [["cliff_chunk", 2.0, {"stone": "slate", "cover": ["moss", 0.9]}], ["balanced_rock", 1.0, {"stone": "granite", "cover": ["moss", 0.8]}]], "great_n": 0.04,
		"edge": [["fo_sapling", 2.0], ["fo_hazel", 1.4]], "edge_n": 0.10,
		"rocks": [["fo_mossrock", 1.0]], "rock": 0.025, "steep": [["fo_mossrock", 1.0]],
		"lone": [["fo_windfall", 1.0]], "lone_n": 1.3,
		"small": [["fo_bracken", 1.0], ["gr_flowers", 1.0]], "small_n": 0.10,
		"under": [["fo_bracken", 4.0], ["fo_hazel", 0.8], ["fo_sapling", 0.5], ["fern", 1.4], ["moss_mound", 1.0]], "under_n": 0.34},
	"grass": {"feels": "grass", "shore": "palm", "gap": 26.0, "tree": 0.05, "open": 0.004, "trees": [["gr_umbrella", 4.0], ["gr_baobab", 0.5]],
		"edge": [["gr_thorn", 1.0]], "edge_n": 0.02,
		"rocks": [["gr_termite", 1.0]], "rock": 0.008, "steep": [["gr_kopje", 1.0]],
		"lone": [["gr_kopje", 1.0], ["gr_baobab", 0.6], ["gr_termite", 1.0]], "lone_n": 0.55,
		"small": [["gr_gold", 4.0], ["gr_red", 2.2], ["gr_flowers", 1.4], ["gr_aloe", 0.35], ["gr_thorn", 0.12]], "small_n": 0.34},
	# (what stands in the snow goes by the drifts and the wind: pixel/snow/snow_dress.gd sets it out)
	"snow": {"feels": "snow", "shore": "", "gap": 12.0, "tree": 0.0, "open": 0.0, "trees": [], "rocks": [], "rock": 0.0, "steep": [], "lone": [], "lone_n": 0.0, "small": [], "small_n": 0.0},
	"wetland": {"feels": "mud", "shore": "", "gap": 7.5, "wade": 0.75, "tree": 0.26, "open": 0.03, "trees": [["we_cypress", 2.4], ["we_willow", 1.4], ["we_snag", 0.5]],
		"rocks": [], "rock": 0.0, "steep": [], "lone": [["we_snag", 1.0]], "lone_n": 1.0,
		"small": [["we_sedge", 3.0], ["we_iris", 1.0], ["gr_flowers", 0.4]], "small_n": 0.26,
		"wet": [["we_cattail", 4.0, -0.35, 0.40], ["we_lily", 1.6, 0.30, 0.74], ["we_sedge", 2.4, -0.8, 0.15], ["we_iris", 1.0, -0.6, 0.05]], "wet_n": 0.42},
	# (the "coast" of the globe is the open sea; this kit is what stands along the beaches of every other land)
	"coast": {"feels": "sand", "shore": "palm", "gap": 8.0, "tree": 0.07, "open": 0.01, "trees": [["co_palm", 2.0], ["co_palm_short", 1.4]],
		"rocks": [["co_tiderock", 1.0]], "rock": 0.02, "steep": [["co_tiderock", 1.0]], "lone": [["co_stack", 1.0]], "lone_n": 0.25,
		"small": [["co_beachgrass", 4.0], ["co_seagrape", 0.7]], "small_n": 0.16,
		"wet": [["co_shells", 2.0, -0.9, -0.1], ["co_drift", 0.35, -1.1, -0.35]], "wet_n": 0.05},
	"jungle": {"feels": "soil", "shore": "palm", "gap": 6.0, "wade": 0.2, "tree": 0.70, "open": 0.012, "trees": [["ju_broad", 2.6], ["ju_kapok", 0.7], ["ju_treefern", 1.4], ["ju_bamboo", 0.7]],
		"edge": [["ju_banana", 1.6], ["ju_treefern", 0.8], ["ju_bamboo", 0.4]], "edge_n": 0.16,
		"rocks": [["fo_mossrock", 1.0]], "rock": 0.008, "steep": [["fo_mossrock", 1.0]],
		"lone": [["ju_log", 1.0]], "lone_n": 1.4,
		"small": [["ju_ferns", 1.6], ["ju_heliconia", 1.4], ["ju_taro", 0.8]], "small_n": 0.32,
		"under": [["ju_ferns", 3.0], ["ju_taro", 2.0], ["ju_heliconia", 0.8], ["ju_banana", 0.35]], "under_n": 0.48,
		"wet": [["ju_taro", 1.0, -0.8, 0.1], ["we_cattail", 0.6, -0.3, 0.3]], "wet_n": 0.3},
	"lava": {"feels": "ash", "shore": "none", "gap": 14.0, "tree": 0.04, "open": 0.01, "trees": [["la_charred", 1.0]],
		"great": [["cliff_chunk", 2.0, {"stone": "basalt"}], ["rock_arch", 1.0, {"stone": "basalt"}], ["mesa_butte", 0.5, {"stone": "basalt"}]], "great_n": 0.10,
		"rocks": [["la_scoria", 1.6], ["la_ropes", 1.6]], "rock": 0.10, "steep": [["la_columns", 1.0], ["la_scoria", 1.6]],
		"lone": [["la_spire", 1.0], ["la_vent", 0.9], ["la_columns", 0.8]], "lone_n": 1.2,
		"small": [["la_silversword", 1.0], ["la_fireweed", 1.6]], "small_n": 0.09, "tufts": 0.8},
}


## the kit of a land by its place in PlanetRecipe.LANDS
static func by_ix(i: int) -> Dictionary:
	return KITS[PlanetRecipe.LANDS[i]["id"]]


## the land under a spot of the game (id, name and kit); {} on the hand-made map, which has its own ways
static func at(ground, x: float, z: float) -> Dictionary:
	if ground == null or ground.planet == null or ground.planet_w(x, z) <= 0.5:
		return {}
	var l: Dictionary = PlanetRecipe.LANDS[ground.planet.land_for(x, z, 0.5)]
	return {"id": l["id"], "name": l["name"], "kit": KITS[l["id"]], "surface": KITS[l["id"]]["feels"]}


## the atlases a land draws from (their packs are asked for before anything of it is set out)
static func atlases(land_id: String, lib: Dictionary) -> Array:
	var out := {}
	var kit: Dictionary = KITS[land_id]
	for k in ["trees", "edge", "rocks", "steep", "lone", "small", "under", "wet"]:
		for e in kit.get(k, []):
			if lib["pieces"].has(e[0]):
				out[lib["pieces"][e[0]]["atlas"]] = true
	if AppBuild.on():
		for e in kit.get("great", []):
			if lib["pieces"].has(e[0]):
				out[lib["pieces"][e[0]]["atlas"]] = true
	return out.keys()
