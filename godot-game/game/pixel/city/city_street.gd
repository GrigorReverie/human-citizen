class_name CityStreet
extends ShipDecks
## One Old Market street and a house you can walk through, from its cellar to its top floor (Grigor 12-31: "Keep in mind buildings
## should be accessible and many floors accessible for things to do in them ... Think of underground"). A test place: it only
## stands when the link says go=street, and it is on no map.
##   PLAN         the street, as [piece, x east, y north] in street metres (blender/pixel_city draws the pieces)
##   level        the storey he is on: "" in the street, "c" cellar, "0", "1", "2"
## A house is data, like a ship with storeys (ShipDecks): <house>.json and a floor map per storey, made and checked by
## blender/pixel_city/city_street.py walk. It opens round him storey by storey; the one above gives way to the one below.

const AT := Vector2(-3000, 180)       # flat, empty ground; nobody lives near
const HOUSE_AT := Vector2(-9.5, 10.2)
const ORDER := ["c", "0", "1", "2"]
const SHOW_S := 0.3
const PLAN := [["city_ground", 0, 0],
	["city_low", -26.25, 8.1], ["city_house", -9.5, 10.2], ["city_slim", 5.35, 9.6], ["city_arcade", 16.6, 9.6], ["city_corner", 31.1, 9.6],
	["city_back1", -27, 24.5], ["city_back2", -7.5, 24.5], ["city_back3", 10, 25], ["city_back1", 28, 25.5], ["city_back3", -45, 27], ["city_back2", 46, 27],
	["city_back3", -20, 38], ["city_back1", 1, 39], ["city_back2", 20, 39], ["city_back3", 39, 40], ["city_back2", -40, 41],
	["city_end", 42, 1], ["city_corner", 54, 12], ["city_arcade", 55, -6], ["city_west", -40.5, 0], ["city_low", -45, 11.5], ["city_slim", -53, 14],
	["city_south1", -25, -14], ["city_south2", -7, -13.8], ["city_south3", 12, -14.4], ["city_south2", 31, -14], ["city_south1", 48, -18.4],
	["city_south3", -36, -23.9], ["city_south2", -17, -23.4], ["city_south1", 1, -23.9], ["city_south3", 21, -24.9], ["city_west", -46, -12.9], ["city_south2", 40, -26.4],
	["city_south1", -27, -33.4], ["city_south2", -8, -33.4], ["city_south3", 11, -35.4], ["city_south1", 31, -36.4],
	["city_pole", -19.4, 3.55], ["city_pole", -2.7, 3.6], ["city_pole", 21.6, 3.5], ["city_pole", 8.3, -4.4], ["city_pole", -30, -4.5],
	["city_span", -31.5, 0], ["city_span", 1.6, 0], ["city_span", 12.6, 0], ["city_span", 25.8, 0],
	["city_stall1", -18.2, -5.7], ["city_stall2", 12.4, -5.7], ["city_stall1", 27.5, -5.8], ["city_cart", 2.6, -5.0], ["city_mkt_foodcart", -26.6, -5.4],
	["city_sofa", -36.6, 13.9], ["city_heap", 40.4, 12.6], ["city_heap", -38.0, 6.6], ["city_heap", 6.6, -6.6], ["city_skip", -4.6, -6.2], ["city_pile", 18.4, -6.0], ["city_pile", 40.0, 16.4], ["city_pile", 34.6, -4.8],
	["city_scoot", -5.8, 3.5], ["city_scoot", 19.4, 3.5], ["city_scoot", 31.4, -4.2], ["city_st_tap", -24, 3.6], ["city_st_bikes", -36.6, 9.2], ["city_mkt_barrels", -12.2, -6.4], ["city_st_tyres", 0.2, -5.6],
	["city_mkt_lanterns", -23.2, -6.4], ["city_st_bins", 10.9, 3.5], ["city_st_kiosk", 22.8, -5.6], ["city_yd_tub", -34.6, -5.4], ["city_mkt_tarpstack", 8.6, -7.0], ["city_yd_spools", 33.8, 3.2], ["city_mkt_notice", 7.4, 3.9], ["city_st_bench", 24.6, -4.6]]
## the ways between the houses: from, to, and what AlleyKit.lane should know. Each has a trade or a habit of its own
const LANES := [
	# off the street, north side
	[Vector2(-33.7, 4.8), Vector2(-33.7, 15.7), {"seed": 11, "pave": "mud", "walls": [[0.0, 7.3, 1.7, 3.4, ["mend", "scrap"]]], "mid": [["fire", 7.6, -2.6]]}],                                    # the mender's
	[Vector2(-19.0, 4.8), Vector2(-19.0, 15.7), {"wide": 3.0, "seed": 12, "a": "veil", "over": ["lamps"], "things": ["door", "gas", "units"]}],                                                 # the Kettle's back door
	[Vector2(-0.45, 4.8), Vector2(-0.45, 15.7), {"wide": 2.1, "seed": 13, "pave": "slab", "walls": [[0.0, 10.2, 1.05, 2.1, ["pipes", "paint", "meters"]]]}],                                  # the slit
	[Vector2(24.5, 4.7), Vector2(24.5, 15.4), {"wide": 3.2, "seed": 1, "a": "arch", "b": "arch", "over": ["line", "line"], "things": ["bins", "crates", "grow"]}],
	# the lane behind it, 5 m wide, and what opens off that
	[Vector2(-36, 17.5), Vector2(37, 17.5), {"seed": 2, "walls": [[0.5, 17.5, 2.5, 5.0, ["stash", "stair", "bins"]], [21.5, 35.5, 2.5, 5.0, ["crates", "door", "rain"]], [38.5, 53.5, 3.0, 5.0, ["coop", "cards", "cellar"]], [55.5, 72.5, 3.5, 5.0, ["paint", "nook", "units"]]], "mid": [["barrow", 29.0, -1.2]]}],
	[Vector2(-16.5, 19.2), Vector2(-16.5, 29.6), {"wide": 4.0, "seed": 3, "pave": "slab", "over": ["line", "line"], "things": ["wash", "dye"]}],                                               # the washers and the dyer
	[Vector2(1.0, 19.2), Vector2(1.0, 30.5), {"wide": 3.0, "seed": 4, "a": "arch", "over": ["bridge", "lamps"], "walls": [[0.5, 10.3, 1.5, 3.0, ["shrine", "stair"]]]}],
	[Vector2(18.5, 19.2), Vector2(18.5, 30.5), {"wide": 2.0, "seed": 5, "pave": "brick", "walls": [[1.8, 10.8, 1.0, 2.0, ["meters", "den", "pipes"]]]}],                                       # the door without a name
	# the second lane north, and the ways out of it
	[Vector2(-36, 31.3), Vector2(-11, 31.3), {"seed": 14, "pave": "brick", "walls": [[8.5, 23.5, 2.2, 4.4, ["coop", "grow", "mend"]]]}],
	[Vector2(-11, 32.2), Vector2(37, 32.2), {"seed": 15, "pave": "brick", "walls": [[3.5, 20.5, 2.3, 4.6, ["cards", "bins", "stair"]], [24.0, 38.0, 2.3, 4.6, ["scrap", "wash"]], [42.5, 47.5, 3.3, 5.0, ["nook"]]], "mid": [["fire", 39.8, -0.9], ["barrow", 12.0, -1.4]]}],
	[Vector2(-29.4, 33.0), Vector2(-29.4, 43.0), {"wide": 3.8, "seed": 16, "pave": "mud", "walls": [[0.5, 9.5, 1.9, 3.8, ["nook", "scrap"]]]}],
	[Vector2(-9.5, 33.9), Vector2(-9.5, 43.5), {"wide": 4.0, "seed": 17, "walls": [[0.6, 9.6, 2.0, 4.0, ["dye", "crates"]]]}],
	[Vector2(11.25, 33.9), Vector2(11.25, 43.5), {"wide": 3.5, "seed": 18, "a": "gate", "over": ["props", "line"], "walls": [[1.0, 9.6, 1.75, 3.5, ["paint", "grow"]]]}],
	[Vector2(29.6, 33.9), Vector2(29.6, 44.0), {"wide": 3.8, "seed": 19, "pave": "slab", "walls": [[1.7, 10.0, 1.9, 3.8, ["units", "stash"]]]}],
	# off the street, south side
	[Vector2(-15.25, -17.1), Vector2(-15.25, -9.6), {"wide": 2.5, "seed": 6, "pave": "brick", "b": "gate", "walls": [[0.2, 6.6, 1.25, 2.5, ["rain", "paint"]]]}],
	[Vector2(1.25, -17.1), Vector2(1.25, -9.6), {"wide": 2.5, "seed": 7, "b": "arch", "clear": [[0, 4.0]], "things": ["crates"]}],
	[Vector2(22.75, -17.1), Vector2(22.75, -9.6), {"wide": 2.5, "seed": 8, "b": "veil", "over": ["line"], "walls": [[0.2, 6.6, 1.25, 2.5, ["gas", "shrine"]]]}],
	# the lane behind that, and the one after it
	[Vector2(-36, -18.8), Vector2(38, -18.8), {"seed": 9, "walls": [[2.5, 19.5, 1.3, 2.6, ["grow", "cellar", "units", "scrap"]], [22.0, 36.0, 1.5, 2.8, ["bins", "rain", "door", "shrine"]], [38.5, 57.5, 0.4, 2.0, ["paint", "meters", "pipes", "den"]], [60.0, 73.5, 1.3, 2.6, ["wash", "crates", "gas"]]]}],
	[Vector2(-25.25, -27.1), Vector2(-25.25, -20.5), {"wide": 2.5, "seed": 20, "pave": "mud", "things": ["coop", "rain"]}],
	[Vector2(-8.75, -27.1), Vector2(-8.75, -20.5), {"wide": 2.5, "seed": 21, "pave": "brick", "b": "gate", "walls": [[0.0, 6.0, 1.25, 2.5, ["gas"]]]}],
	[Vector2(10.5, -28.5), Vector2(10.5, -20.5), {"wide": 2.0, "seed": 22, "walls": [[0.0, 7.4, 1.0, 2.0, ["pipes", "meters"]]]}],
	[Vector2(31.75, -28.5), Vector2(31.75, -20.5), {"wide": 2.5, "seed": 23, "pave": "slab", "over": ["line"], "walls": [[0.0, 5.4, 1.25, 2.5, ["stash", "rain"]]]}],
	[Vector2(-38, -28.9), Vector2(1, -28.9), {"seed": 24, "pave": "slab", "walls": [[0.3, 11.5, 1.0, 2.0, ["pipes", "den", "meters"]], [14.0, 28.0, 2.0, 3.0, ["mend", "units", "stash"]], [30.5, 38.5, 1.5, 2.5, ["bins", "shrine"]]]}],
	[Vector2(1, -30.3), Vector2(40, -30.3), {"seed": 25, "pave": "mud", "walls": [[0.3, 8.5, 2.9, 4.0, ["dye", "coop"]], [10.5, 29.5, 1.4, 2.5, ["scrap", "cellar", "gas", "door"]], [32.0, 38.8, 0.4, 3.0, ["grow", "crates"]]]}],
	[Vector2(-16.75, -37.0), Vector2(-16.75, -30.6), {"wide": 3.5, "seed": 26, "pave": "brick", "things": ["cards", "rain"]}],
	[Vector2(0.25, -39.4), Vector2(0.25, -32.0), {"wide": 2.5, "seed": 27, "things": ["wash", "crates"]}],
	[Vector2(21.5, -39.8), Vector2(21.5, -32.0), {"wide": 2.0, "seed": 28, "pave": "slab", "things": ["den", "meters"]}]]
## buildings are solid as [piece: width, depth]; everything smaller by its own outline (V3Props)
const SOLID := {"city_low": [11.5, 7.8], "city_slim": [9.5, 10.8], "city_arcade": [12.6, 10.8], "city_corner": [10, 10.8], "city_back1": [17, 9], "city_back2": [14, 9], "city_back3": [15, 9],
	"city_end": [9, 15], "city_south1": [17, 7], "city_south2": [14, 7], "city_south3": [19, 8], "city_west": [8, 11]}
## [x, y, height, colour, reach]: the poles' lamps, shop fronts, the house's own door
const GLOW := [[-20.1, 3.25, 5.2, Color(1.7, 1.25, 0.7), 11.0], [-3.4, 3.3, 5.2, Color(1.7, 1.25, 0.7), 11.0], [20.9, 3.2, 5.2, Color(1.7, 1.25, 0.7), 11.0], [7.6, -4.7, 5.2, Color(1.7, 1.25, 0.7), 11.0],
	[-30.7, -4.8, 5.2, Color(1.7, 1.25, 0.7), 11.0], [-12.7, 3.2, 2.4, Color(1.5, 0.85, 0.42), 8.0], [2.2, -5.2, 1.3, Color(1.4, 0.6, 0.24), 6.0], [2.9, 3.2, 2.2, Color(1.1, 0.72, 0.42), 7.0], [12.9, 3.2, 2.2, Color(1.1, 0.72, 0.42), 7.0]]
## what he can do on each storey: x, z round the house's middle
const THINGS := [
	{"id": "bowl", "lv": "0", "x": 1.5, "z": 1.2, "name": "The Low Kettle", "tag": "EAT", "icon": "fire", "items": [["A BOWL OF NOODLES · 6 cr", "city:bowl", true], ["TEA · 2 cr", "city:tea", false]]},
	{"id": "patch", "lv": "1", "x": 2.0, "z": 1.9, "name": "Clinic", "tag": "HEAL", "icon": "medkit", "items": [["GET PATCHED UP · 15 cr", "city:patch", true]]},
	{"id": "bed", "lv": "2", "x": 0.6, "z": 3.4, "name": "Room to rent", "tag": "SLEEP", "icon": "rest", "items": [["TAKE THE ROOM · 10 cr", "city:bed", true]]},
	{"id": "table", "lv": "c", "x": -0.4, "z": 0.75, "name": "The table nobody mentions", "tag": "TRADE", "icon": "crate", "items": []}]
const STAIR_TAG := {"down": ["Cellar stairs", "Up to the bar"], "up1": ["Up to the clinic", "Down to the bar"], "up2": ["Up to the rooms", "Down to the clinic"]}

var at := Vector3.ZERO                 # the middle of the street
var hp := Vector3.ZERO                 # the middle of the house, on the street's ground
var deep := 0.0                        # 0..1 how far down in the cellar: the street above goes dark
var entry := {}                        # its line in scatter.inside
var stairs := {}                       # number in the maps -> the stair
var _y := {}
var _fl := {}
var _stood := false
var _met := false
var _told := false
var _steady := ""                      # the storey drawn whole
var _over := ""                        # the one above it that is fading in or out
var _k := 0.0
var _late: Node
## 12-31 ("when I'm zoomed in, I should be able to see it in more details ... transitional level of details based on zoom"):
## the street's pictures three times finer, in a pack of their own, held only while the view is close enough to show them
const FINE := {"look_city": "look_city", "look_city_ground": "look_city_ground", "city_cut": "city_cut", "city_b_cut": "city_cut"}
var _fine := {}                        # picture -> ImageTexture
var _fine_k := 0.0
var _fine_far := 0.0
var _wait := 0.6                       # until PixelPieces.stream has listed what may go
var see := SeePast.new()
var _ways: Array = []                  # what AlleyKit laid: [piece, x, y, lift]
var _cuts := {}                        # box in see -> its floor is laid open


static var visit := 0                 # YOU, Test switches: 1 = to the street, -1 = back home (0 = what the link says)


## the game starts again on the street, or at home where he left it. His own game is saved first and never touched here
static func travel(m: Node3D, there: bool) -> String:
	if there:
		if not m._parked:
			return "Land first, then take the trip."
		if m.play != null:
			m.play.save_now()
	visit = 1 if there else -1
	m.get_tree().reload_current_scene.call_deferred()
	return ""


static func opts_for(opts: Dictionary) -> void:
	if visit == 1:
		for k in PlaySave.PLACING:
			opts.erase(k)
		opts.merge({"go": "street", "welcome": "0"}, true)
	elif visit == -1 and wanted(opts):
		opts.erase("go")


static func wanted(opts: Dictionary) -> bool:
	return str(opts.get("go", "")) == "street"


func setup(m: Node3D) -> void:
	main = m
	at = Vector3(AT.x, m.ground.height_at(AT.x, AT.y), AT.y)
	hp = spot(HOUSE_AT.x, HOUSE_AT.y)
	js = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/city/low_kettle.json"))
	js["lift"] = {"id": -1}
	_w = int(js["w"])
	_h = int(js["h"])
	_res = float(js["res"])
	_o = Vector2(js["x0"], js["z0"])
	for f in js["floors"]:
		var im := (load(f["map"]) as Texture2D).get_image()
		im.convert(Image.FORMAT_RGB8)
		maps[f["id"]] = im.get_data()
		_y[f["id"]] = float(f["y"])
		_fl[f["id"]] = f
	for s in js["stairs"]:
		stairs[int(s["id"])] = s
	m.land._keep.append(Rect2(at.x - 74.0, at.z - 60.0, 148.0, 110.0))
	# solid: every building, and the house but for its doorway
	for e in PLAN:
		if SOLID.has(e[0]):
			var s: Array = SOLID[e[0]]
			m.scatter.solids.append(Rect2(at.x + float(e[1]) - float(s[0]) * 0.5, at.z - float(e[2]) - float(s[1]) * 0.5, s[0], s[1]))
	var hx: float = js["half"][0]
	var hz: float = js["half"][1]
	var d0: float = float(js["door"][0]) - float(js["door"][2]) * 0.5
	var d1: float = float(js["door"][0]) + float(js["door"][2]) * 0.5
	m.scatter.solids.append(Rect2(hp.x - hx, hp.z - hz, hx * 2.0, hz * 2.0 - 1.2))
	m.scatter.solids.append(Rect2(hp.x - hx, hp.z + hz - 1.2, d0 + hx, 1.2))
	m.scatter.solids.append(Rect2(hp.x + d1, hp.z + hz - 1.2, hx - d1, 1.2))
	entry = {"id": "city_house", "cut": "city_house_0", "p": hp, "rect": Rect2(hp.x - hx, hp.z - hz, hx * 2.0, hz * 2.0), "storeys": true, "zoom": 0.8, "spec": {}}
	m.scatter.inside.append(entry)
	_late = Late.new()
	_late.city = self
	_late.process_priority = 60
	m.add_child(_late)


## people stand on the ground everywhere else (Townsfolk sets them there each frame); in here on their own storey
class Late extends Node:
	var city
	func _process(_dt: float) -> void:
		city.late()


func glow() -> Array:
	return GLOW.map(func(l): return [spot(l[0], l[1]) + Vector3(0, l[2], 0), l[3], l[4], 0.0, false]) + AlleyKit.lights(ways()).map(func(l): return [spot(l[0], l[1]) + Vector3(0, l[2], 0), l[3], l[4], 0.0, false])


func ways() -> Array:
	if _ways.is_empty():
		for l in LANES:
			_ways += AlleyKit.lane(l[0], l[1], l[2])
	return _ways


## a building that gave way shows its floors and the foot of its walls
func _cut_tick() -> void:
	for i in see.boxes.size():
		var b: Array = see.boxes[i]
		if b[8] > 0.0 and not _cuts.has(i):
			_cuts[i] = true
			var c := AlleyKit.cut(b[6] - at.x, at.z - b[7], b[2] - b[0], b[3] - b[1], i)
			var sh: bool = main.pieces.shadows
			main.pieces.shadows = false
			main.pieces.begin_chunk("city_cut%d" % i)
			for e in c:
				main.pieces.add(e[0], spot(e[1], e[2]) + Vector3(0, e[3], 0))
			main.pieces.end_chunk()
			main.pieces.shadows = sh
		elif b[8] <= 0.0 and _cuts.has(i):
			_cuts.erase(i)
			main.pieces.drop_chunk("city_cut%d" % i)


func spot(x: float, y: float) -> Vector3:
	return at + Vector3(x, 0, -y)


## trodden earth under and between the blocks: one patch laid again and again [x0, x1, step, y rows]
const YARDS := [-73.0, 84.0, 21.0, [-13.0, -26.0, -38.0, 13.0, 26.0, 39.0, 50.0, -49.0, 61.0, -60.0]]


# ------------------------------------------------------------------ the street comes up once its pictures are here
func _stand() -> void:
	var p: PixelPieces = main.pieces
	for a in ["look_city", "look_city_ground", "city_cut"]:
		if not p.art_here(a):
			if not _told and main.hud != null:
				_told = true
				main.hud.toast("The street is on its way. A few seconds.", 4.0)
			return
	_stood = true
	# the storeys' pictures under a second name: the one that fades has a material of its own (the pictures are held once)
	p.lib["atlases"]["city_b_cut"] = p.lib["atlases"]["city_cut"]
	p.mats["city_b_cut"] = p.mats["city_cut"].duplicate()
	for lv in ORDER:
		var d: Dictionary = p.piece("city_house_" + lv).duplicate()
		d["atlas"] = "city_b_cut"
		p.lib["pieces"]["city_house_%s_b" % lv] = d
	p.begin_chunk("city")
	for i in (YARDS[3] as Array).size():
		var x: float = YARDS[0] + (i % 3) * 5.0
		while x < YARDS[1]:
			p.add("city_yard", spot(x, YARDS[3][i]), 1.0)
			x += YARDS[2]
	for q in [Vector2(-47.0, 0.0), Vector2(-68.0, 0.0), Vector2(56.0, 0.0), Vector2(77.0, 0.0)]:        # and past the street's two ends
		p.add("city_yard", spot(q.x, q.y), 1.0)
	for e in PLAN:
		p.add(e[0], spot(e[1], e[2]))
	for e in ways():
		p.add(e[0], spot(e[1], e[2]) + Vector3(0, e[3], 0))
	p.end_chunk()
	for e in PLAN:
		if SOLID.has(e[0]) or e[0] == "city_house":
			var s: Array = SOLID.get(e[0], [float(js["half"][0]) * 2.0, float(js["half"][1]) * 2.0])
			see.add(spot(e[1], e[2]), s[0], s[1], float(p.piece(e[0])["real_height_m"]), p.piece(e[0]).get("top", {}))
	see.stub = 0.0
	see.lean = 1.0
	see.mats = [p.mats["look_city"], p.mats["look_city_ground"]]
	var air := AlleyAir.new()
	air.see = see
	air.setup(main, AlleyKit.air(ways()).map(func(q): return [q[0], spot(q[1], q[2]) + Vector3(0, q[3], 0)]))
	main.add_child(air)
	if main.hf != null:
		main.hf.walls(at.y - 0.5)
	for a in ["look_city", "city_cut", "city_b_cut"]:
		(p.mats[a] as ShaderMaterial).set_shader_parameter("wall_y0", at.y - 0.5)
	(p.mats["look_city_ground"] as ShaderMaterial).set_shader_parameter("paving", 1.0)
	(p.mats["look_city"] as ShaderMaterial).set_shader_parameter("relief", 1.0)
	main._hf_added = true


# ------------------------------------------------------------------ the floors
func y_at(lv: String, lx: float, lz: float) -> float:
	var c := _cell(lx, lz) if maps.has(lv) else -1
	if c < 0 or (maps[lv] as PackedByteArray)[c] == 0:
		return NAN
	return (maps[lv] as PackedByteArray)[c + 1] * float(js["g_m"]) + float(js["g0"])


func _on_lift(_lv: String, _lx: float, _lz: float) -> bool:
	return false


func _may(lv: String, a: Vector2, b: Vector2) -> bool:
	var ya := y_at(lv, a.x, a.y)
	var yb := y_at(lv, b.x, b.y)
	return not is_nan(yb) and (is_nan(ya) or absf(ya - yb) <= RISE)


func walk(p: Vector3, dir: Vector3, dist: float) -> Vector3:
	var o: Vector3 = main._ship_at
	var q := super.walk(p - hp + o, dir, dist)          # (the ship's own steps, round another middle)
	return q - o + hp


## his feet on the storey's floor (after the valley's own rules have put him on the ground)
func stand() -> void:
	if level == "":
		return
	var c: Vector3 = main.captain.position - hp
	var y := y_at(level, c.x, c.z)
	if is_nan(y):
		var n := nearest(level, c.x, c.z, 0.6)
		y = y_at(level, n.x, n.y) if n != Vector2.INF else float(_y[level])
	# (the maps know heights in steps of 5 cm: up a stair he rises evenly)
	main.captain.position.y = hp.y + (y if absf(y - _last_y) > 0.6 else lerpf(_last_y, y, 0.35))
	_last_y = main.captain.position.y - hp.y


var _last_y := 0.0


func tick(delta: float) -> void:
	if not _stood:
		_stand()
	_level_tick()
	deep = move_toward(deep, 1.0 if level == "c" else 0.0, delta / 0.5)
	var hx: float = js["half"][0]
	var hz: float = js["half"][1]
	var g := 3.0 + 2.5 * deep          # what stands close before its two near walls gives way too; down there the picture reaches out under the street
	entry["rect"] = Rect2(hp.x - hx - g * 0.55 - 9.0 * deep, hp.z - hz, hx * 2.0 + g * 0.55 + 9.0 * deep, hz * 2.0 + g)
	if main.play != null:
		_people()
	_show_tick(delta)
	if _stood:
		see.tick(delta, main.captain.position, main.rig.camera.global_transform.basis.z, main.captain.visible and level == "")
		_cut_tick()
		_fine_tick(delta)


## the fine pictures come in as he zooms in and go as he zooms out, mixed by how much ground an art pixel covers
func _fine_tick(delta: float) -> void:
	var to := ZoomDetail.want(main)            # (when and how fast is the whole game's: pixel/zoom_detail.gd)
	# inside this, zoomed in, nothing but the city is in the picture: the yards reach 25 m further than he can see from here.
	# Either the desert's pictures are held or the fine ones, never both; whoever is to go goes first
	var c: Vector3 = main.captain.position - at
	var town: bool = c.x > -56.0 and c.x < 54.0 and absf(c.z) < 43.0
	if not town:
		to = 0.0
	var near_in: bool = main.rig.camera.size < CLOSE_IN
	_fine_far = 0.0 if to > 0.0 else _fine_far + delta
	main.pieces.street = not AppBuild.on() and (near_in and town or main.pieces.street and not _fine.is_empty())
	if not _fine_any:                          # (a screen that can't read them still puts the desert away)
		return
	if to > 0.0:
		var need: Array = ["look_city", "look_city_ground"] if level == "" else ["city_cut", "look_city", "look_city_ground"]
		if not AppBuild.on() and (_wait > 0.0 or not main.pieces.street or main.pieces.away.keys().any(func(a): return main.pieces._atlas_on.get(a, false))):
			need = []                          # first the desert's pictures go, then these come: never both held
			_wait = maxf(_wait - delta, 0.0) if main.pieces.street else 0.6      # (counted from when they were told to go)
		for n in need:
			if _fine.has(n):
				continue
			var path := "res://pixel/city/art/%s_fine.res" % n
			if not OutfitPack.fetch("city_fine", path):
				break
			_fine[n] = load(path)
			for a in FINE:
				if FINE[a] == n:
					(main.pieces.mats[a] as ShaderMaterial).set_shader_parameter("fine", _fine[n])
			break                              # one a frame
	else:
		_wait = 0.6
	if to <= 0.0 and _fine_k <= 0.0 and _fine_far > (120.0 if AppBuild.on() else ZoomDetail.KEEP_S if near_in and town else 0.3) and not _fine.is_empty():
		_drop_fine(_fine.keys())
	if not AppBuild.on() and level == "" and _fine.has("city_cut") and not _shown:
		_drop_fine(["city_cut"])
	# close up nothing shows of the coarse colours: they go too (10 MB), and are back before the first of them is mixed in
	_sharp = _sharp + delta if to >= 1.0 and _fine_k >= 1.0 else 0.0
	if _sharp > 1.0 and not AppBuild.on():
		for a in BARE:
			if _fine.has(a) and not _bare.has(a):
				_bare[a] = true
				(main.pieces.mats[a] as ShaderMaterial).set_shader_parameter("col", null)
	elif _sharp <= 0.0 and not _bare.is_empty():
		_dress(_bare.keys()[0])                # one a frame
	if _bare.is_empty() or _sharp > 0.0:
		_fine_k = ZoomDetail.step_k(_fine_k, to, delta)
	for a in FINE:
		if main.pieces.mats.has(a):
			(main.pieces.mats[a] as ShaderMaterial).set_shader_parameter("fine_k", _fine_k if _fine.has(FINE[a]) else 0.0)


var _fine_any: bool = ZoomDetail.usable()
const CLOSE_IN := 46.0                 # m of view height
const BARE := ["look_city", "look_city_ground"]
var _bare := {}                        # atlas -> true while its coarse colours are let go
var _sharp := 0.0                      # s it has been all fine


func _dress(a: String) -> void:
	_bare.erase(a)
	(main.pieces.mats[a] as ShaderMaterial).set_shader_parameter("col", load(main.pieces.lib["atlases"][a]["col"]))


func _drop_fine(which: Array) -> void:
	for n in which:
		if _bare.has(n):
			_dress(n)
		_fine.erase(n)
		for a in FINE:
			if FINE[a] == n:
				(main.pieces.mats[a] as ShaderMaterial).set_shader_parameter("fine", null)
				(main.pieces.mats[a] as ShaderMaterial).set_shader_parameter("fine_k", 0.0)


func _level_tick() -> void:
	if not main.captain.visible or not main._parked:
		level = ""
		return
	var c: Vector3 = main.captain.position - hp
	if level == "":
		if absf(c.x - float(js["door"][0])) < float(js["door"][2]) * 0.5 and c.z < float(js["half"][1]) + 0.55 and room("0", c.x, c.z) > 0:
			level = "0"
			_last_y = y_at("0", c.x, c.z)
		return
	if level == "0" and c.z > float(js["half"][1]) + 0.95:
		level = ""
		return
	var r := room(level, c.x, c.z)
	if stairs.has(r):
		var s: Dictionary = stairs[r]
		level = s["hi"] if c.y > (float(_y[s["lo"]]) + float(_y[s["hi"]])) * 0.5 else s["lo"]
	elif r == 0:
		var n := nearest(level, c.x, c.z, 1.0)
		if n == Vector2.INF:
			level = ""                                     # taken somewhere else
		elif not main.auto_busy():
			main.captain.position.x = hp.x + n.x
			main.captain.position.z = hp.z + n.y


func _steps(pts: Array, spd: float) -> Array:
	return pts.map(func(p): return {"k": "walk", "to": hp + Vector3(p.x, 0, p.y), "spd": spd, "max": 25.0})


func _between(a: String, b: String) -> Dictionary:
	for s in js["stairs"]:
		if s["lo"] == a and s["hi"] == b or s["lo"] == b and s["hi"] == a:
			return s
	return {}


## from a spot on one storey to a spot on another, by every stair between
func route(la: String, a: Vector2, lb: String, b: Vector2, spd := 2.3) -> Array:
	var out := []
	var i := ORDER.find(la)
	var j := ORDER.find(lb)
	while i != j:
		var n := i + (1 if j > i else -1)
		var s := _between(ORDER[i], ORDER[n])
		var mid := Vector2((float(s["x"][0]) + float(s["x"][1])) * 0.5, (float(s["z"][0]) + float(s["z"][1])) * 0.5)
		var w := path(ORDER[i], a, mid)
		if w.is_empty():
			return []
		out.append_array(_steps(w, spd))
		a = mid
		i = n
	var last := path(lb, a, b)
	return [] if last.is_empty() else out + _steps(last, spd)


func here2() -> Vector2:
	var c: Vector3 = main.captain.position - hp
	return Vector2(c.x, c.z)


## the step outside its door, and one inside
func _door(inside: float) -> Vector2:
	return Vector2(js["door"][0], float(js["half"][1]) - inside)


# ------------------------------------------------------------------ a tap
func tap(sp: Vector2) -> bool:
	if not main.captain.visible or main.auto_busy():
		return level != "" and main.captain.visible
	var o: Vector3 = main.rig.camera.project_ray_origin(sp)
	var d: Vector3 = main.rig.camera.project_ray_normal(sp)
	if level == "":
		if not _front(o - hp, d) or main.captain.position.distance_to(hp) > 45.0:
			return false
		var st := []
		var step := _door(-1.3)
		for p in main.walk_route(main.captain.position, hp + Vector3(step.x, 0, step.y)):
			st.append({"k": "walk", "to": p, "spd": 2.6, "max": 20.0})
		if st.is_empty():
			return false
		main.walk_steps(st + _steps([_door(-0.4), _door(1.6)], 1.9), "Going in")
		return true
	var h: float = _y[level]
	var to := Vector2.INF
	for i in 2:
		var q := o + d * ((hp.y + h - o.y) / d.y) - hp
		to = nearest(level, q.x, q.z, 1.8)
		if to == Vector2.INF:
			break
		h = y_at(level, to.x, to.y)
	if to != Vector2.INF:
		main.walk_steps(route(level, here2(), level, to), "Walking")
		return true
	var out = main.ctl.ground_hit(sp)
	if out == null or main._solid(out):
		return true
	var w := route(level, here2(), "0", _door(0.9)) + _steps([_door(-1.4)], 1.9)
	w.append({"k": "call", "fn": func():
		main._auto.clear()
		main.ctl.goto = out})
	main.walk_steps(w, "Going out")
	return true


## does this ray meet the front of the house (its south or west wall)?
func _front(o: Vector3, d: Vector3) -> bool:
	var hx: float = js["half"][0]
	var hz: float = js["half"][1]
	var a := o + d * ((hz - o.z) / d.z)
	if absf(a.x) < hx and a.y > 0.0 and a.y < 9.9:
		return true
	a = o + d * ((-hx - o.x) / d.x)
	return absf(a.z) < hz and a.y > 0.0 and a.y < 9.9


# ------------------------------------------------------------------ the storey round him
func lamps() -> Array:
	return [] if level == "" else _fl[level]["lamps"]


func show(on: bool) -> void:
	_shown = on
	main.pieces.drop_chunk("walkin")
	main.pieces.drop_chunk("walkin_up")
	_over = ""
	_steady = ""
	if on:
		_steady = level if level != "" else "0"
		_put("walkin", _steady, "")


func _put(key: String, lv: String, other: String) -> void:
	_chunk2(key, "city_house_" + lv + other, hp + Vector3(0, float(_fl[lv]["dy"]), 0))
	var m: ShaderMaterial = main.pieces.mats["city_b_cut" if other != "" else "city_cut"]
	m.set_shader_parameter("storey_y", hp.y + float(_y[lv]))
	m.set_shader_parameter("house_box", Vector4(hp.x - float(js["half"][0]), hp.z - float(js["half"][1]), hp.x + float(js["half"][0]), hp.z + float(js["half"][1])))


func _chunk2(key: String, id: String, p: Vector3) -> void:
	var sh: bool = main.pieces.shadows
	main.pieces.shadows = false
	main.pieces.drop_chunk(key)
	main.pieces.begin_chunk(key)
	main.pieces.add(id, p, 1.0)
	main.pieces.end_chunk()
	main.pieces.shadows = sh


func _show_tick(delta: float) -> void:
	if not _shown:
		return
	var up: ShaderMaterial = main.pieces.mats["city_b_cut"]
	if _over == "":
		if level == "" or level == _steady:
			return
		if ORDER.find(level) > ORDER.find(_steady):
			_over = level                                  # the storey above comes in over this one
			_k = 0.0
		else:
			_over = _steady                                # this one gives way to the storey below
			_k = 1.0
			_steady = level
		up.set_shader_parameter("fade_k", _k)
		_put("walkin_up", _over, "_b")
		if _k > 0.5:
			_put("walkin", _steady, "")
	var to := 1.0 if level == _over else 0.0
	_k = move_toward(_k, to, delta / SHOW_S)
	up.set_shader_parameter("fade_k", _k)
	if _k == to:
		if to == 1.0:
			_steady = _over
			_put("walkin", _steady, "")
		main.pieces.drop_chunk("walkin_up")
		_over = ""


# ------------------------------------------------------------------ who lives here
func _people() -> void:
	if _met or not _stood or main.folk == null or not main.play.people._bound:
		return
	_met = true
	for k in CityPeople.KITS:
		var lv: String = k["lv"]
		var p: Vector3 = spot(k["at"][0], k["at"][1]) if lv == "" else hp + Vector3(k["at"][0], 0, k["at"][1])
		var f: Dictionary = main.folk.stranger(CityPeople.person(k), Vector2(p.x, p.z), Vector2(k["face"][0], k["face"][1]).normalized(), Vector2(p.x, p.z))
		f["city"] = lv
		f["role"] = k.get("does", "loiter")
		if k.has("rounds"):
			f["rounds"] = k["rounds"].map(func(r): return [Vector2(at.x + r[0], at.z - r[1]), Vector2(r[2], r[3])])
			f["to"] = 0
			f["wait"] = 4.0
			f["role"] = "rounds"


func late() -> void:
	if main.folk == null:
		return
	var open: bool = main.walk_in != null and main.walk_in.is_inside("city_house")
	for f in main.folk.folk:
		if not f.has("city"):
			continue
		var n: Node3D = f["node"]
		if f["city"] == "":
			n.visible = deep < 0.5
			continue
		n.visible = open and level == f["city"]
		var y := y_at(f["city"], n.position.x - hp.x, n.position.z - hp.z)
		n.position.y = hp.y + (float(_y[f["city"]]) if is_nan(y) else y)


# ------------------------------------------------------------------ marks
func _marks() -> Array:
	var out := []
	for t in THINGS:
		if t["lv"] == level:
			out.append({"id": t["id"], "name": t["name"], "tag": t["tag"], "icon": t["icon"], "at": Vector3(t["x"], float(_y[level]) + 1.2, t["z"]), "stand": Vector2(t["x"], t["z"]), "r": 2.4,
				"items": t["items"] if t["id"] != "table" else _table_items()})
	for s in js["stairs"]:
		if not level in [s["lo"], s["hi"]]:
			continue
		var low: bool = level == s["lo"]
		var east: bool = low != (float(s["up"]) > 0.0)       # its near end on this storey
		var x: float = float(s["x"][1]) + 0.45 if east else float(s["x"][0]) - 0.45
		var name: String = STAIR_TAG[s["name"]][1 if (level == s["hi"]) != (s["name"] == "down") else 0]
		out.append({"id": "stair_" + String(s["name"]), "name": name, "tag": "UP" if low else "DOWN", "icon": "up" if low else "down",
			"at": Vector3(x, float(_y[level]) + 1.1, (float(s["z"][0]) + float(s["z"][1])) * 0.5), "stand": nearest(level, x, (float(s["z"][0]) + float(s["z"][1])) * 0.5), "r": 1.6,
			"items": [["GO UP" if low else "GO DOWN", "city:stair:" + String(s["name"]), true]]})
	return out


func _dist(s: Dictionary) -> float:
	return here2().distance_to(Vector2(s["at"].x, s["at"].z))


func markers() -> Array:
	var out := []
	if level == "" or not main.captain.visible:
		return out
	for s in _marks():
		var d := _dist(s)
		out.append({"key": "city_" + s["id"], "title": s["name"], "label": s["name"], "tag": s["tag"], "icon": s["icon"], "pos": hp + (s["at"] as Vector3),
			"r": s["r"], "sys": true, "tone": "use", "value": "", "items": s["items"], "small": d > 5.0})
	return out


func near(key: String) -> bool:
	return _marks().any(func(s): return "city_" + s["id"] == key and _dist(s) <= float(s["r"]))


func go(key: String) -> String:
	if main.auto_busy() or level == "":
		return ""
	for s in _marks():
		if "city_" + s["id"] != key:
			continue
		if String(s["id"]).begins_with("stair_"):
			return press("city:stair:" + String(s["id"]).trim_prefix("stair_"))      # (there is only one thing to do at a stair)
		var st := route(level, here2(), level, s["stand"])
		if not st.is_empty():
			st.append({"k": "call", "fn": func(): main.hud.open_ring("m:" + key)})
			main.walk_steps(st, "Walking over")
	return ""


func press(id: String) -> String:
	var a := id.split(":")
	var body: V3Body = main.play.body
	match a[1]:
		"stair":
			for s in js["stairs"]:
				if s["name"] == a[2] and not main.auto_busy():
					var to: String = s["hi"] if level == s["lo"] else s["lo"]
					var low: bool = to == s["lo"]
					var east: bool = low != (float(s["up"]) > 0.0)
					var end := nearest(to, float(s["x"][1]) + 0.7 if east else float(s["x"][0]) - 0.7, (float(s["z"][0]) + float(s["z"][1])) * 0.5)
					main.walk_steps(route(level, here2(), to, end), "Up the stairs" if not low else "Down the stairs")
		"bowl":
			if _pay(6):
				body.food = minf(1.0, body.food + 0.55)
				body.water = minf(1.0, body.water + 0.15)
				return "Noodles, hot enough to hurt. Oda watches until the bowl is empty."
			return "Not enough credits."
		"tea":
			if _pay(2):
				body.water = minf(1.0, body.water + 0.4)
				return "Black tea in a glass that used to be a jar."
			return "Not enough credits."
		"patch":
			if body.wound < 0.02 and not body.injury in V3Body.HURTS and body.hp > 0.98:
				return "Sefa looks you over. Nothing wrong with you that sleep won't mend."
			if _pay(15):
				body.wound = 0.0
				body.injury = &""
				body.hp = 1.0
				return "Eleven stitches' worth of humming, and you're whole again."
			return "Not enough credits."
		"bed":
			if _pay(10):
				return body.sleep()
			return "Not enough credits."
		"sell":
			var n: int = main.play.kit.pack.take(a[2], 99)
			if n > 0:
				var got := n * _price(a[2])
				main.play.jobs.credits += got
				return "%d cr, counted out in small notes. No receipt." % got
	return ""


func _pay(n: int) -> bool:
	if main.play.jobs.credits < n:
		return false
	main.play.jobs.credits -= n
	return true


## under the street they pay a third more and ask nothing
func _price(it: String) -> int:
	return int(round(float(V3Body.SELLS[it][1]) * 1.35))


func _table_items() -> Array:
	var out := []
	for it in V3Body.SELLS:
		var n: int = main.play.kit.pack.count(it)
		if n > 0:
			out.append(["SELL %d %s · %d cr" % [n, Items.name_of(it).to_upper(), n * _price(it)], "city:sell:" + it, true])
	return out if not out.is_empty() else [["NOTHING TO SELL YET", "city:none", false]]
