class_name WideLand
extends Node
## The land round the valley in play (Grow the map, 12-29): how much of it is charted (his pick, kept on the phone),
## its edge for boots, rover and ship, what grows in its chunks, and the places standing out there. Everything is made
## from pieces the game already has (Grigor's reuse rule); nothing here holds memory until he is near it.
## Links: land=3|6|12|24 (km), wide=0 (no land outside the valley: the old smeared edge).

const CFG := "user://v3_land.cfg"
const ROVER_V := 11.0                  # m/s she really makes over open ground (measured in the playtest)
const FLY_V := 190.0
const INSET := 40.0                    # he stops this far inside the charted land's edge

var main: Node3D
var size_id := WideMap.DEFAULT
var rect := WideMap.rect(WideMap.DEFAULT)
var on := true
var _said := -100.0
var _up := {}                         # places standing now
var roads: Roads                      # the worn ways between them, and who drives there
var use: WayUse                       # how worn each of them is today, from who goes there
var _trod := Vector2.INF
var traffic: Traffic
var growth: LandDress                 # what grows on the planet past the hand-made land


func setup(m: Node3D) -> void:
	main = m
	name = "WideLand"
	on = main.ground.wide_on
	var keep: bool = main.opts.get("save", "1") != "0"
	if keep and not main.opts.has("land"):
		var c := ConfigFile.new()
		if c.load(CFG) == OK:
			size_id = String(c.get_value("land", "size", size_id))
	size_id = String(main.opts.get("land", size_id))
	if not WideMap.SIZES.has(size_id):
		size_id = WideMap.DEFAULT
	if not on:
		size_id = "3"
	rect = WideMap.rect(size_id)
	if main.ground.planet != null:              # the whole planet is charted: nothing to run up against
		rect = Rect2(-1.0e7, -1.0e7, 2.0e7, 2.0e7)
		V3Controls.planet_top = main.PLANET_CEIL


static func label(id: String) -> String:
	return String(WideMap.SIZES[id][0])


## his pick from YOU. Says no while he stands outside the smaller size (nothing ever moves him).
func pick(id: String) -> String:
	if not WideMap.SIZES.has(id) or not on:
		return ""
	var r := WideMap.rect(id)
	for p in _who():
		if not r.grow(-INSET - 10.0).has_point(p):
			return "Someone is further out than %s. Come back in first." % label(id)
	size_id = id
	rect = r
	if main.opts.get("save", "1") != "0":
		var c := ConfigFile.new()
		c.set_value("land", "size", id)
		c.save(CFG)
	return "Charted land: %s across" % label(id)


## where he, the ship and the rover are: a smaller size must hold them all
func _who() -> Array:
	var out := [Vector2(main.rig.target.global_position.x, main.rig.target.global_position.z), Vector2(main._ship_at.x, main._ship_at.z)]
	if main.rover != null and is_instance_valid(main.rover):
		out.append(Vector2(main.rover.global_position.x, main.rover.global_position.z))
	return out


## boots and wheels stop at the edge of the charted land (V3's _solid asks; the route finders too, so it says nothing)
func past_edge(p: Vector3) -> bool:
	return not rect.grow(-INSET).has_point(Vector2(p.x, p.z))


## said when he comes up against it, now and then
func _say_edge(at: Vector2) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if main.core != null or main.hud == null or now - _said < 20.0 or rect.grow(-INSET - 5.0).has_point(at):
		return
	_said = now
	main.hud.toast("Edge of the charted land.", 3.0)


## the highest ground round the view: the shadow buffer must reach over it (the valley alone stays at its 140 m)
## (looked up again only when the view has moved on a bit)
var _top_at := Vector2(INF, INF)
var _top := 140.0
func shadow_top(c: Vector2, ext: float) -> float:
	if c.distance_squared_to(_top_at) > 24.0 * 24.0:
		_top_at = c
		_top = _high(c, ext)
	return _top


func _high(c: Vector2, ext: float) -> float:
	if not on or WideMap.outside(c.x, c.y) <= 0.0 and WideMap.in_valley(c.x - ext * 0.5, c.y - ext * 0.5) and WideMap.in_valley(c.x + ext * 0.5, c.y + ext * 0.5):
		return 140.0
	var top := 0.0
	for j in 5:
		for i in 5:
			top = maxf(top, main.ground.height_at(c.x + (i / 4.0 - 0.5) * ext, c.y + (j / 4.0 - 0.5) * ext))
	return maxf(140.0, ceilf((top + 45.0) / 40.0) * 40.0)


## the shadow buffer's self-shade slack out here: more than half a cell's climb on a steep slope
func slack(c: Vector2, ext: float) -> float:
	if not on or WideMap.in_valley(c.x, c.y):
		return 0.0
	return 0.75 * ext / (512.0 if ext >= 320.0 else 1024.0)


func region(at: Vector2) -> String:
	if main.ground.planet_w(at.x, at.y) > 0.5:
		var nm: String = main.ground.planet.sights.name_at(at.x, at.y)
		if nm != "":
			return nm
		var g: Vector4 = main.ground.planet.ground(at.x, at.y)
		var sea: bool = g.w > 0.0 and g.x <= PlanetRecipe.SEA_Y
		var l: Dictionary = main.ground.planet.land_at(at.x, at.y)
		return "Open sea" if sea else "Shore" if l["id"] == "coast" else String(l["name"])
	if WideMap.in_valley(at.x, at.y):
		return ""
	var k: Color = main.ground.kinds_at(at.x, at.y)
	var t: float = main.ground.tint_at(at.x, at.y)
	if t > 0.4:
		return "The Pale Flats"
	if t < -0.4:
		return "The Red Steps"
	if k.r > 0.35:
		return "Tarrow Forest"
	if at.x > 3600.0 and at.y < -2600.0:
		return "The Shoulder"
	if at.y < -2700.0 and at.x < 2600.0:
		return "The Dune Sea"
	return "The Open Dry"


## the name of where he is, for the device: a place close by, or the region
func place_name(c: Vector2) -> String:
	if not on:
		return ""
	for id in WideMap.PLACES:
		if c.distance_to(WideMap.PLACES[id]["at"]) < float(WideMap.PLACES[id]["r"]) * 1.6:
			return WideMap.PLACES[id]["name"]
	return region(c)


## the hull in the dunes stops him like the valley's wreck does (valley_main._solid)
func dune_wreck() -> Vector3:
	var c: Vector2 = WideMap.PLACES["w_dunewreck"]["at"]
	return Vector3(c.x, 0.0, c.y)


## about how long the long way across takes, for the size picker: by rover, and flying
func crossing(id: String) -> String:
	var m := WideMap.rect(id).size.x
	return "Rover %d min, ship %s" % [maxi(1, roundi(m / ROVER_V / 60.0)), "%d s" % (roundi(m / FLY_V / 5.0) * 5) if m / FLY_V < 90.0 else "%d min" % roundi(m / FLY_V / 60.0)]


# ------------------------------------------------------------------ what grows out there
const SALT_S := [["gnd_salt", 3.0], ["sf_ridges", 0.5], ["nat_bones", 0.12], ["dead_shrub", 0.3]]
const DUNE_S := [["dry_grass", 4.0], ["tumbleweed", 0.8], ["dead_shrub", 0.8], ["nat_saltbush", 0.8], ["gnd_pebbles", 0.25], ["nat_bones", 0.08]]
const RED_S := [["dry_grass", 2.0], ["dead_shrub", 1.4], ["nat_whips", 1.2], ["dsr_ocotillo", 1.0], ["prickly_pear", 0.8], ["nat_barrelcacti", 0.8], ["dsr_agave", 0.8], ["gnd_pebbles", 0.5]]
const RED_R := [["boulder_banded", 1.2], ["red_stump_rock", 1.4], ["rock_cleft", 1.0], ["rubble_pile", 1.2], ["split_rock", 0.8], ["geo_mushroom", 0.4], ["nat_hoodoo", 0.35], ["cny_fallslab", 0.4]]
const RED_WALL := [["cliff_chunk", 1.0], ["red_stump_rock", 2.0], ["cny_talusfan", 1.0], ["rubble_pile", 1.6]]
const HIGH_S := [["dry_grass", 4.0], ["tall_grass_a", 1.6], ["tall_grass_b", 1.2], ["sage_bush", 1.6], ["fern", 0.7], ["berry_bush", 0.4], ["meadow_flowers", 0.3], ["bones", 0.05]]
const HIGH_R := [["granite_boulder", 1.6], ["slab_stack", 1.2], ["nat_slabs", 1.0], ["nat_boulders", 1.0], ["nat_boulders", 0.8]]
const LONE := ["saguaro", "saguaro", "dead_tree", "nat_dead", "nat_spike", "dsr_yuccatree", "dsr_yuccatree"]


func _clear(x: float, z: float, room: float) -> bool:
	for id in WideMap.PLACES:
		var e: Dictionary = WideMap.PLACES[id]
		if (e["at"] as Vector2).distance_squared_to(Vector2(x, z)) < (float(e["r"]) * 0.8 + room) * (float(e["r"]) * 0.8 + room):
			return false
	if roads != null and roads.edge(Vector2(x, z)) < 1.0 + room * 0.35:
		return false
	for r in _keep:
		if r.grow(room * 0.5).has_point(Vector2(x, z)):
			return false
	return true


## one 128 m chunk outside the valley (ValleyScatter.dress hands it over): the same seeds, counts and tree spacing as
## the valley's own, with each region's plants and stones
func dress(s: ValleyScatter, key: Vector2i, small: bool) -> void:
	var g: PixelGround = s.g
	var p: PixelPieces = s.p
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, 77))
	var x0 := key.x * ValleyScatter.CH
	var z0 := key.y * ValleyScatter.CH
	var mid := Vector2(x0 + 64.0, z0 + 64.0)
	var t: float = g.tint_at(mid.x, mid.y)
	var where := region(mid)
	var dune := where == "The Dune Sea"
	var high := where == "The Shoulder"
	p.begin_chunk(key)
	if g.planet_w(mid.x, mid.y) > 0.4:          # past the hand-made land every land has its own (LandKits)
		if growth == null:
			growth = LandDress.new()
			growth.g = g
			growth.p = p
			growth.roads_clear = _clear
		await growth.dress(key, small, s)
		await SnowDress.dress(s, key, small, _clear)                 # the snow land lies by its own rules: drifts, wind, ice
		await s.pictures()
		p.end_chunk()
		return
	if roads != null:
		s.way_marks(key, roads)
	var trees: Array = []
	for i in 260:
		if i & 7 == 0:
			await s.breath()
		var x := x0 + rng.randf() * ValleyScatter.CH
		var z := z0 + rng.randf() * ValleyScatter.CH
		var k := g.kinds_at(x, z)
		if k.g > 0.03 or not _clear(x, z, 6.0):
			continue
		if k.r > 0.45 and rng.randf() < k.r * 0.95:
			var crowd := false
			for q in trees:
				if (q as Vector2).distance_squared_to(Vector2(x, z)) < s.tree_gap * s.tree_gap:
					crowd = true
					break
			if crowd or (s.thin > 0.0 and not s._grove_keeps(x, z, k.r, rng)):
				continue
			trees.append(Vector2(x, z))
			s.trees_n += 1
			var id := s._pick(rng, ValleyScatter.TREES)
			if g.kinds_at(x, z + 8.0).g > 0.02:
				id = "birch"
			p.add(id, Vector3(x, g.height_at(x, z), z), rng.randf_range(0.8, 1.2), rng.randf() < 0.5)
			continue
		var roll := rng.randf()
		if t > 0.5 or roll > 0.16:                    # (nothing stands on the salt; most tries place nothing)
			continue
		var slope := 1.0 - g.normal_at(x, z).y
		var rocks: Array = RED_R if t < -0.4 else HIGH_R if high else ValleyScatter.F_ROCK if k.r > 0.4 else ValleyScatter.DRY_ROCK
		if slope > 0.16 or k.b > 0.3:
			if t < -0.4 and slope > 0.2:
				rocks = RED_WALL
			if roll < 0.12:
				s.lay(roads, s._pick(rng, rocks), Vector3(x, g.height_at(x, z), z), rng.randf_range(0.7, 1.3), rng.randf() < 0.5)
		elif roll < (0.004 if dune else 0.02):
			s.lay(roads, s._pick(rng, rocks), Vector3(x, g.height_at(x, z), z), rng.randf_range(0.6, 1.2), rng.randf() < 0.5)
		elif not dune and not high and k.r < 0.3 and roll < 0.028:
			p.add(LONE[rng.randi() % LONE.size()], Vector3(x, g.height_at(x, z), z), rng.randf_range(0.8, 1.15), rng.randf() < 0.5)
	if small:
		var table: Array = SALT_S if t > 0.4 else RED_S if t < -0.4 else DUNE_S if dune else HIGH_S if high else ValleyScatter.DRY_SMALL
		var near_wet := false
		for j in 7:
			for i in 7:
				near_wet = near_wet or g.kinds_at(x0 + i * 21.0, z0 + j * 21.0).g > 0.02
		var dens := 0.02 if t > 0.4 else 0.03 if dune else 0.10 if high else 0.08
		for i in 900:
			if i & 7 == 0:
				await s.breath()
			var x := x0 + rng.randf() * ValleyScatter.CH
			var z := z0 + rng.randf() * ValleyScatter.CH
			var roll := rng.randf()
			if roll > 0.75:
				continue
			var k := g.kinds_at(x, z)
			if k.g > 0.05 or k.b > 0.3 or not _clear(x, z, -4.0):
				continue
			var at := Vector3(x, 0.0, z)
			if k.r > 0.4:
				if roll < 0.55 * k.r:
					at.y = g.height_at(x, z)
					s.lay(roads, s._pick(rng, ValleyScatter.UNDER), at, rng.randf_range(0.75, 1.25), rng.randf() < 0.5)
			elif roll < dens:
				at.y = g.height_at(x, z)
				p.add(s._pick(rng, table), at, rng.randf_range(0.7, 1.2), rng.randf() < 0.5)
			elif near_wet:
				# a lake's shore: reeds and long grass where the water is a few steps off
				if maxf(g.kinds_at(x + 9.0, z).g, maxf(g.kinds_at(x - 9.0, z).g, maxf(g.kinds_at(x, z + 9.0).g, g.kinds_at(x, z - 9.0).g))) > 0.03:
					at.y = g.height_at(x, z)
					p.add(s._pick(rng, ValleyScatter.WET_SMALL), at, rng.randf_range(0.7, 1.2), rng.randf() < 0.5)
	await s.pictures()
	p.end_chunk()


# ------------------------------------------------------------------ the places
## each place: pieces [id, dx east, dz south, flip, scale] round its middle (the camera looks from the south-west),
## and its lamps [dx, dz, height, reach, power]. "gen" instead: nobody drew it, TownGen makes it from these words
const BUILD := {
	"w_tarn": {"p": [["for_leanto", 6, 4], ["for_woodpile", 12, 2], ["camp_fire", 4, 10], ["ck_fishrack", -10, 6], ["for_logbench", 8, 13], ["trl_distpost", 20, 16]], "shore": [Vector2(-0.6, 0.8), [["crk_jetty", 0, 0], ["crk_skiff", 11, 5, true], ["ck_netpost", -7, -4]]], "l": [[4, 10, 0.8, 11, 1.5]]},
	"w_mill": {"gen": {"size": "hamlet", "n": 7, "fac": "miners", "pur": "timber", "loc": "rain", "lay": "strip", "edge": "forest", "look": "forest", "W": 28, "H": 18,
		"off": Vector2(0, 1.5), "pad": Vector2(2, 60), "pad_r": 32.0, "no": ["mine", "tent", "cond", "tank"]}},
	"w_longwater": {"p": [["for_stand", 18, 2], ["cmp_tent", -8, 6], ["cmp_stove", -4, 8], ["for_marker", 0, 16], ["ck_hide", -18, -6]], "shore": [Vector2(0, -1), [["crk_jetty", 0, -1], ["crk_skiff", 12, -2], ["ck_raft", -14, -3], ["ck_netpost", 7, 4]]], "l": [[-4, 8, 0.6, 7, 1.0]]},
	"w_giant": {"p": [["fn_fallen", 0, 0, false, 1.6], ["fn_rootarch", 12, -8, false, 1.4], ["fn_ferns", -9, 5], ["fn_ferns", 7, 8, true], ["for_shrooms", -4, 6], ["fn_nest", 15, 6], ["wd_hollow", -16, -8, false, 1.3]], "l": []},
	"w_dunewreck": {"p": [["brask_wreck", 0, 0], ["wreck_wing", 32, 20], ["wreck_cargo", -34, 16], ["wreck_pod", 24, 32, true], ["wreck_tank", -22, 28], ["wreck_plates", -38, -4], ["wreck_furrow", 44, 4], ["wreck_strut", 38, -10], ["wreck_sos", -10, 42]], "l": []},
	"w_ring": {"p": [["rel_ring", 0, -6, false, 2.2], ["rel_ring", 16, 8, true, 1.8], ["rel_hatch", -10, 6], ["rel_condenser", 6, 12], ["ruin_plate", -16, -2], ["rel_graves", 20, -10], ["gnd_paving", -4, 14], ["gnd_paving", 9, 2, true], ["ruin_columns", -22, -12]], "l": []},
	"w_dunecamp": {"gen": {"size": "hamlet", "n": 11, "fac": "traders", "pur": "trade", "loc": "desert", "lay": "strip", "edge": "dune", "look": "dune", "W": 26, "H": 16,
		"off": Vector2(0, 1.5), "pad": Vector2(2, 57), "pad_r": 32.0, "no": ["mine"]}},
	# generated caves (CaveSite): the piece of the same name is the rock at the mouth, "cover" what grows on the land over it
	"w_cave_root": {"cave": true, "cover": "wood"},
	"w_cave_salt": {"cave": true, "cover": "salt"},
	"w_saltworks": {"gen": {"size": "hamlet", "n": 5, "fac": "miners", "pur": "saltworks", "loc": "desert", "lay": "strip", "edge": "salt", "look": "salt", "W": 28, "H": 18,
		"off": Vector2(0, 1.5), "pad": Vector2(2, 60), "pad_r": 32.0, "also": ["mess", "cabin"], "no": ["mine", "tent"]}},
	"w_pylons": {"p": [["ruin_pylon", 0, 0, false, 1.6], ["ruin_pylon", 24, -10, true, 1.5], ["rel_pylon", -24, 10, false, 1.6], ["rel_mast", 10, 12, false, 1.3], ["inf_pipeline", -10, -6], ["inf_stakes", 14, 4], ["rel_marker", -4, 16]], "l": []},
	"w_geode": {"p": [["geo_geode", 0, 0, false, 2.0], ["geo_geode", 9, 6, true, 1.5], ["geo_geode", -8, 7, false, 1.3], ["cav_crystals", 4, -6, false, 2.4], ["cav_crystals", -10, -4, true, 2.0], ["cav_crystals", 14, -2, false, 1.6], ["geo_split", -16, 4, false, 1.5], ["geo_mushroom", 18, 10, false, 1.3], ["sf_pillar", -4, -14, false, 1.4]], "l": [[4, -5, 1.0, 8, 0.7, "cold"], [-10, -3, 1.0, 7, 0.6, "cold"]]},
	"w_gate": {"p": [["rock_arch", 0, 0, false, 1.0], ["hoodoo", 34, -12, false, 1.3], ["hoodoo", -36, 6, true, 1.1], ["cairn", -10, 26], ["cairn", 12, 30], ["cny_panel", 26, 14], ["gnd_firering", -4, 32]], "l": []},
	"w_steps": {"gen": {"size": "hamlet", "n": 3, "fac": "miners", "pur": "quarry", "loc": "desert", "lay": "strip", "edge": "red", "look": "canyon", "W": 28, "H": 18,
		"off": Vector2(0, 1.5), "pad": Vector2(2, 60), "pad_r": 32.0, "also": ["house", "mess"], "no": ["mine", "tent"]}},
	# (after the older four: names and stories are dealt in this order)
	"w_shoulder": {"gen": {"size": "hamlet", "n": 9, "fac": "pilots", "pur": "herding", "loc": "ridge", "lay": "strip", "edge": "fell", "look": "fell", "W": 28, "H": 18,
		"off": Vector2(0, 1.5), "pad": Vector2(2, 60), "pad_r": 32.0, "also": ["house", "mess"], "no": ["mine", "tent", "cond"]}},
	"w_oldtown": {"p": [["ruin_dome", 0, -8, false, 1.6], ["ruin_wall", 18, -4, false, 1.2], ["ruin_wall", -18, -2, true, 1.2], ["ruin_columns", 8, 10, false, 1.3], ["ruin_stairs", -8, 8, false, 1.2], ["ruin_door", 24, 12, false, 1.2], ["ruin_tank", -28, 12], ["ruin_pylon", 32, -14, false, 1.4], ["gnd_paving", 0, 4], ["gnd_paving", 4, 16, true], ["gnd_paving", -12, 18], ["rel_graves", -34, -10], ["ruined_arch", 14, 22, false, 1.4]], "l": []},
	"w_far": {"p": [["rel_mast", 0, 0, false, 1.5], ["cmp_beacon", 5, 5, false, 1.6], ["inf_sensor", -6, 4], ["rel_marker", 10, -4], ["trl_cairn", -12, 10], ["trl_seat", 4, 12], ["wreck_seat", -14, -6]], "l": [[5, 5, 3.0, 12, 1.4]]},
}


var _facts := {}                      # place -> PlaceBuild.facts: what is solid, its rooms, doors and lamps
var _trucks := {}                     # place -> its work trucks (Truck) while it stands
var _keep: Array[Rect2] = []          # ground of the generated places the land's own plants and rocks stay off


## the recipe TownGen made for a place ({} = it was laid out by hand)
func made(id: String) -> Dictionary:
	return TownGen.recipe(id, BUILD[id]["gen"], main.pieces) if BUILD.get(id, {}).has("gen") else {}


## what stands at a place, whoever laid it out
func parts(id: String) -> Array:
	return made(id)["parts"] if BUILD[id].has("gen") else BUILD[id].get("p", [])


## the lamps of every place, for the main list of fixed glow lamps (the nearest few light the ground)
func lamps() -> Array:
	var out := []
	if not on:
		return out
	roads = Roads.new()
	use = WayUse.new(TessalyWays.places(), roads.list)
	use.settle(float(main.opts.get("ways_day", "1")))
	if main.opts.has("ways_wear"):                # stills: every way worn this much
		for r in roads.list:
			r["wear"] = float(main.opts["ways_wear"])
	if main.opts.get("traffic", "1") != "0":
		traffic = Traffic.new()
		add_child(traffic)
		traffic.setup(main, roads)
	for id in BUILD:
		var c: Vector2 = WideMap.PLACES[id]["at"]
		_facts[id] = PlaceBuild.facts(main.pieces, main.ground, c, parts(id), id)
		for q in made(id).get("trucks", []) if not V3Rides.wanted(main.opts) else []:       # (else V3Rides stands them there)
			_facts[id]["solids"].append_array(Truck.solids(c + Vector2(q["x"], q["z"]), q["h"], q["id"]))
		main.scatter.inside.append_array(_facts[id]["inside"])
		if BUILD[id].has("cave") and main.pieces.has(id):
			_cave_site(id, c)
		if BUILD[id].has("gen"):
			out.append_array(_facts[id]["lamps"])
			for r in made(id)["keep"]:
				_keep.append(Rect2(r.position + c, r.size))
		for l in BUILD[id].get("l", []):
			var col: Color = Color(0.45, 0.80, 1.0) if l.size() > 5 else Color(1.0, 0.72, 0.42)
			out.append([Vector3(c.x + l[0], main.ground.height_at(c.x + l[0], c.y + l[1]) + float(l[2]), c.y + l[1]), col * float(l[4]), float(l[3]), 0.25 if float(l[2]) < 1.5 and l.size() <= 5 else 0.0])
	return out


## places come up as he nears (before they could be in view) and go again behind him
var _look_t := 0.0
var _look_at := Vector2.INF
var _look_r := 0.0
func stream(focus: Vector2, reach: float) -> void:
	_say_edge(Vector2(main.rig.target.global_position.x, main.rig.target.global_position.z))
	if not on:
		return
	if roads != null:
		_use_step()
		roads.show(focus, [main.ground.mat, main.ground.far_mat], reach)
	if traffic != null:
		traffic.stream(focus, reach, minf(main.get_process_delta_time(), 0.1))
	_wear_step()
	if growth != null and not growth.late.is_empty():
		for k in growth.arrived(main.scatter.busy):             # a land's pictures came in: its squares are set out again
			main.pieces.drop_chunk(k)
	# (twenty places to look up: a few times a second, and at once after a jump)
	_look_t -= main.get_process_delta_time()
	if _look_t > 0.0 and focus.distance_to(_look_at) < 4.0 and absf(reach - _look_r) < 10.0:
		return
	_look_t = 0.2
	_look_at = focus
	_look_r = reach
	for id in BUILD:
		var d: float = (WideMap.PLACES[id]["at"] as Vector2).distance_to(focus)
		var look: String = BUILD[id]["gen"].get("look", "") if BUILD[id].has("gen") else ""
		if not _up.has(id) and d < reach + 900.0 and not main.pieces.look_here(look):
			continue                       # (its building style is on its way: asked for long before he can see the place)
		if not _up.has(id) and BUILD[id].has("cave") and d < reach + 900.0 and not (main.pieces.has(id) and main.pieces.art_here(id.trim_prefix("w_")) and main.pieces.art_here(id.trim_prefix("w_") + "_cut")):
			continue
		if not _up.has(id) and d < reach + 190.0:
			_stand(id)
		elif _up.has(id) and d > reach + 420.0:
			main.pieces.drop_chunk(_up[id])
			for r in _facts[id]["solids"]:
				main.scatter.solids.erase(r)
			for q in _trucks.get(id, []):
				q.queue_free()
			_trucks.erase(id)
			_up.erase(id)
			if _wear_of == id:
				_wear_of = ""
				if not _home_wear.is_empty():
					_set_wear(_home_wear[0], _home_wear[1])


## a generated cave lies under level ground, its mouth at the place's own spot: the rules know it from the start (its rock
## and what grows over it come up with the other places)
func _cave_site(id: String, c: Vector2) -> void:
	var m: Array = main.pieces.piece(id)["inside"]["centre"]
	var mid := c + Vector2(float(m[0]), -float(m[1])) - (CaveSite.mouth() - CaveSite.at)
	main.scatter.add_cave(id, id, mid, main.ground.height_at(mid.x, mid.y))
	_keep.append(main.scatter.caves[id]["rect"].grow(3.0))
	_keep.append(Rect2(c.x - 16.0, c.y - 6.0, 34.0, 42.0))      # no tree in front of the mouth


const COVER := {"wood": ValleyScatter.UNDER, "salt": [["gnd_salt", 3.0], ["sf_ridges", 0.6], ["dead_shrub", 0.3]]}
func _stand_cave(id: String) -> void:
	var cv: Dictionary = main.scatter.caves[id]
	var o: Vector3 = cv["o"]
	var ins: Dictionary = cv["spec"]
	var y := o.y + float(ins["sink"])
	main.pieces.begin_chunk(cv["out"])
	main.pieces.add(id, Vector3(o.x + float(ins["out_c"][0]), y + float(ins["out_dy"]), o.z - float(ins["out_c"][1])), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var b: Rect2 = cv["rect"].grow(4.0)
	var kind: String = BUILD[id]["cover"]
	for i in int(b.get_area() * (0.05 if kind == "wood" else 0.012)):
		var q := Vector2(rng.randf_range(b.position.x, b.end.x), rng.randf_range(b.position.y, b.end.y))
		if Vector2(q.x - o.x, o.z - q.y).distance_to(Vector2(0.0, 5.0)) < 10.0:
			continue
		main.pieces.add(main.scatter._pick(rng, COVER[kind]), Vector3(q.x, main.ground.height_at(q.x, q.y), q.y), rng.randf_range(0.75, 1.25), rng.randf() < 0.5)
	main.pieces.end_chunk()
	_up[id] = cv["out"]
	_trucks[id] = []
	main._hf_added = true


func _stand(id: String) -> void:
	if BUILD[id].has("cave"):
		if main.scatter.caves.has(id):
			_stand_cave(id)
		return
	var c: Vector2 = WideMap.PLACES[id]["at"]
	var key := "wide_" + id
	main.pieces.begin_chunk(key)
	PlaceBuild.put(main.pieces, main.ground, c, parts(id))
	main.scatter.solids.append_array(_facts[id]["solids"])
	if BUILD[id].has("shore"):                 # what belongs at the water's edge, the nearest one that way
		var dir: Vector2 = BUILD[id]["shore"][0]
		var s := 0.0
		while s < 200.0 and main.ground.kinds_at(c.x + dir.x * s, c.y + dir.y * s).g < 0.05:
			s += 1.0
		for e in BUILD[id]["shore"][1]:
			var q := c + dir * s + Vector2(e[1], e[2])
			main.pieces.add(e[0], Vector3(q.x, main.ground.height_at(q.x, q.y), q.y), 1.0, e.size() > 3 and e[3])
	main.pieces.end_chunk()
	_up[id] = key
	_trucks[id] = []
	for q in made(id).get("trucks", []) if not V3Rides.wanted(main.opts) else []:
		var tr := Truck.new()
		tr.setup(main, q["id"], c + Vector2(q["x"], q["z"]), q["h"], int(hash(id + str(_trucks[id].size())) % 9973) + 1)          # (each place has its own)
		main.add_child(tr)
		_trucks[id].append(tr)
	main._hf_added = true
	if BUILD[id].has("gen") and main.opts.get("wear", "1") != "0":
		if not _wears.has(id):
			_wears[id] = PlaceWear.new()
			_wears[id].setup(made(id), _facts[id]["doors"], c)
		_wear_of = id
		_wear_on = false


# the worn ground of the place he is near: the shader holds one picture, Halden's until a generated place comes up
var _wears := {}
var _wear_of := ""
var _wear_on := false
var _home_wear := []


## the ways wear with the days, and under his own feet and wheels
func _use_step() -> void:
	if main.opts.has("ways_day") or main.opts.has("ways_wear"):                 # stills: link ways_day=60 shows the land as it lies that day
		return
	var play = main.get("play")
	if play != null and use.to(float(play.day) + float(main.hour) / 24.0):
		roads.worn()
	if main.ground.planet != null and main.ground.planet.home_at() != Vector2.ZERO:
		return                                    # (another part of the planet by the same numbers)
	var t: Vector3 = main.rig.target.global_position
	var p := Vector2(t.x, t.z)
	var m := p.distance_to(_trod)
	if m < 6.0:
		return
	_trod = p
	if m > 40.0 or not main._parked:              # (carried there, or up in the air)
		return
	var n := roads.under(p)
	if n >= 0:
		use.tread(n, m / maxf(RoadWay.long(roads.list[n]["pts"]), 60.0) * (1.0 + 0.5 * (play.crew.squad().size() if play != null and play.crew != null else 0)))
		roads.worn()


func _wear_step() -> void:
	if _wear_of == "" or _wear_on or not _wears[_wear_of].step(2.5 if not main.opts.has("wearnow") else 9000.0):
		return
	_wear_on = true
	if _home_wear.is_empty():
		_home_wear = [main.ground.mat.get_shader_parameter("wear"), main.ground.mat.get_shader_parameter("wear_rect")]
	_set_wear(_wears[_wear_of].tex, _wears[_wear_of].rect)


func _set_wear(t: Variant, r: Variant) -> void:
	for m in [main.ground.mat, main.ground.far_mat]:
		m.set_shader_parameter("wear", t)
		m.set_shader_parameter("wear_rect", r if r != null else Vector4())
