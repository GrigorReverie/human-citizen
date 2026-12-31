class_name TownPlan
extends RefCounted
## ONE SEEDED PLAN PER SETTLEMENT (towns round 1). The plan is data: which buildings stand where, how big, which way
## their doors face, where the pad, plaza, lamps and fence are. The town you walk through (TownBuild) and the town
## map you read (TownMapView) are both drawn from this same plan, so they always match.
## It is the Outpost Kit Lab generator (outpost-kit/outpost-kit-lab.html gen()) ported to GDScript for Tessaly:
## size (camp, hamlet, outpost, village) x faction x purpose x land picks the parts, a layout (cluster, scatter, strip,
## ring, grid) places them with real gaps, and a landing pad sits at the south edge. Cells are 3 m. No art, no renders.

const CELL := 3.0

## kind -> [name, w cells, h cells, real height m, colour, short label, enterable]
const KIT := {
	"hab": ["Habitat module", 4, 3, 4.2, "8d97a6", "Hab", true], "bunk": ["Bunkhouse", 4, 3, 4.4, "8a93a0", "Bunks", true],
	"power": ["Generator / solar", 2, 2, 2.6, "c9b45a", "Power", false], "mast": ["Comms mast", 1, 1, 14.0, "b9bfc9", "Mast", false],
	"store": ["Storage shed", 5, 3, 4.0, "9a8f7a", "Store", true], "yard": ["Storage yard", 5, 4, 0.1, "7d7465", "Yard", false],
	"crates": ["Crate stack", 2, 1, 1.6, "b08a52", "Crates", false], "shop": ["Workshop", 6, 4, 4.5, "8c8576", "Shop", true],
	"tower": ["Watchtower", 1, 1, 8.0, "7d8696", "Tower", false], "mine": ["Mine head", 3, 3, 6.0, "6e6458", "Mine", false],
	"glass": ["Greenhouse", 3, 2, 3.6, "6fae7e", "Green", false], "med": ["Med hut", 5, 3, 3.6, "cfd6de", "Med", true],
	"tent": ["Tent", 2, 2, 1.6, "8a6e4a", "Tent", false], "barr": ["Barricade", 2, 1, 1.2, "777066", "Barr.", false],
	"lamp": ["Lamp mast", 1, 1, 6.0, "e6d98a", "Lamp", false], "rover": ["Rover", 2, 1, 2.4, "b0643c", "Rover", false],
	"tank": ["Fuel / water tank", 1, 1, 4.0, "a9aeb6", "Tank", false], "fire": ["Campfire", 1, 1, 0.5, "e0742a", "Fire", false],
	"plaza": ["Plaza / market", 6, 5, 0.1, "8a8272", "Plaza", false], "field": ["Field", 5, 4, 0.1, "6f8a52", "Field", false],
	"hatch": ["Stair hatch (down)", 1, 1, 0.1, "2a2826", "Hatch", false], "flag": ["Faction flag", 1, 1, 6.0, "9aa0a8", "Flag", false],
	"oreshed": ["Ore shed", 2, 2, 4.5, "86735c", "Ore", false], "hut": ["Guard hut", 1, 1, 3.2, "8a8f98", "Hut", false],
	"awning": ["Tarp awning", 2, 2, 2.6, "7a8a6a", "Tarp", false], "bedroll": ["Bedrolls", 1, 1, 0.25, "6a5a7a", "Beds", false],
	"stove": ["Cook stove", 1, 1, 0.9, "5a5550", "Stove", false], "drum": ["Water drum", 1, 1, 1.0, "5f7a8c", "Drum", false],
	"chairs": ["Table + chairs", 2, 1, 0.8, "8a7a60", "Table", false], "solarbox": ["Solar + battery box", 2, 1, 0.9, "3d4a66", "Solar", false],
	"rack": ["Tool rack", 1, 1, 1.8, "7d6a52", "Rack", false], "latrine": ["Latrine", 1, 1, 2.3, "6e7a6a", "Latrine", false],
	"beacon": ["Signal beacon", 1, 1, 3.0, "c9b45a", "Beacon", false],
	"house": ["Family house", 4, 3, 4.2, "9a8e80", "House", true], "cabin": ["Prefab cabin", 4, 3, 3.6, "8f948a", "Cabin", true],
	"conthome": ["Container home", 4, 3, 2.9, "8c6a55", "Cont.", true], "pens": ["Animal pens", 4, 3, 0.1, "7a6a4e", "Pens", false],
	"fungus": ["Fungus shed", 2, 2, 3.8, "6e6a5e", "Fungus", false], "mess": ["Kitchen + mess hall", 5, 4, 4.5, "a08a6a", "Mess", true],
	"cold": ["Cold store", 2, 2, 4.0, "b8c4cc", "Cold", false], "wtower": ["Water tower", 1, 1, 9.0, "7f9aa8", "W.tower", false],
	"well": ["Well pump", 1, 1, 1.4, "6a7a80", "Well", false], "filter": ["Filter house", 2, 2, 4.2, "7fa2ae", "Filter", false],
	"cond": ["Moisture condenser", 1, 1, 3.2, "a8b8c0", "Cond.", false], "solar": ["Solar row", 4, 1, 1.6, "34405a", "Solar", false],
	"wind": ["Wind spinner", 1, 1, 9.0, "c8ccd2", "Wind", false], "battery": ["Battery shed", 2, 1, 3.2, "5a6a50", "Batt.", false],
	"garage": ["Vehicle garage", 6, 4, 5.0, "7d7a72", "Garage", true], "salvage": ["Salvage yard", 4, 4, 0.1, "6a5e50", "Salvage", false],
	"stall": ["Market stall", 1, 1, 2.6, "b0784a", "Stall", false], "genstore": ["General store", 5, 3, 4.2, "a8946a", "Store", true],
	"fuelstop": ["Fuel stop", 2, 2, 3.2, "c46a3a", "Fuel", false], "cargooff": ["Cargo office", 5, 3, 4.2, "9a8a6a", "Cargo", true],
	"cantina": ["Cantina", 5, 4, 4.5, "8a5a4a", "Cantina", true], "hall": ["Meeting hall", 5, 4, 5.0, "8e8a80", "Hall", true],
	"chapel": ["Chapel", 2, 3, 6.0, "b4aca0", "Chapel", false], "memorial": ["Memorial stones", 2, 2, 0.1, "7a7468", "Memorial", false],
	"school": ["School room", 5, 3, 4.2, "a6a07a", "School", true], "sheriff": ["Militia post", 5, 3, 4.5, "6a7a96", "Militia", true],
	"lockup": ["Lock-up", 2, 1, 3.0, "5a5a60", "Cells", false], "scrap": ["Scrapheap", 3, 3, 0.1, "5e564c", "Scrap", false],
	"grave": ["Graveyard", 3, 3, 0.1, "6a6650", "Graves", false], "wreck": ["Old wreck (stripped)", 6, 4, 0.1, "4e4a46", "Wreck", false],
	"pit": ["Fight pit", 3, 3, 0.1, "5a3a32", "Pit", false], "loot": ["Loot pile", 2, 2, 0.1, "5a4a3a", "Loot", false],
	"vault": ["Vault", 2, 2, 3.0, "5a5650", "Vault", false], "barracks": ["Barracks", 5, 3, 4.5, "6a7896", "Barracks", true],
	"nursery": ["Nursery", 4, 3, 3.6, "a8b88a", "Nursery", true], "seedstore": ["Seed store", 2, 2, 3.2, "9aa86a", "Seeds", false],
	"barn": ["Barn", 4, 3, 5.0, "8a7a62", "Barn", false],
	# Version 3 (12-30, pixel/library/town_gen.gd): a sawmill's own things, and the street a place grew along
	"saw": ["Saw shed", 4, 3, 4.8, "8a7a62", "Saw", false], "logs": ["Log yard", 4, 3, 1.4, "7a6248", "Logs", false],
	"salt": ["Salt pans", 4, 3, 0.4, "c8c2b8", "Salt", false], "quarry": ["Cutting yard", 5, 4, 0.4, "a86a48", "Stone", false], "fold": ["Stackyard", 5, 4, 0.4, "8a7a52", "Hay", false], "road": ["Road", 1, 1, 0.0, "8a8272", "Road", false],
}
## the line the map shows when you tap a building
const LINE := {
	"cantina": "Drinks, food and talk. Work gets passed around here.", "mess": "Hot meals for whoever is working.",
	"hall": "Where the place meets and decides things.", "sheriff": "The local militia. Trouble gets reported here.",
	"med": "Patch-ups, medicine and a bed if you need one.", "shop": "Tools, repairs and spare parts.", "store": "Stores and stock.",
	"cargooff": "Cargo jobs and deliveries are booked here.", "fuelstop": "Fuel for ships and rovers.", "tower": "Watches the landing field.",
	"garage": "Rovers and repairs.", "genstore": "Supplies and odds and ends.", "power": "Keeps the lights and pumps running.",
	"chapel": "A quiet place.", "school": "Where the children learn.", "lockup": "Cells for the trouble-makers.",
	"vault": "Where the traders keep what matters.", "barracks": "Where the guards sleep.", "mine": "The way down to the ore.",
	"oreshed": "Ore is sorted and stored here.", "house": "Someone lives here.", "cabin": "Someone lives here.",
	"conthome": "A container made into a home.", "hab": "Living quarters.", "bunk": "Bunks for workers.",
	"glass": "Food grows under glass.", "fungus": "Food grows in the dark here.", "cold": "Cold store for food.",
	"tank": "Water or fuel.", "wtower": "Water tower.", "filter": "Cleans the water.", "nursery": "Young plants for the fields.",
	"seedstore": "Seed for next season.", "scrap": "Scrap yard.", "salvage": "Salvage yard.", "yard": "Storage yard.",
	"plaza": "The open square.", "field": "Fields.", "grave": "Graves.", "memorial": "A memorial.", "pit": "A fighting pit.",
	"loot": "Loot pile.", "tent": "A tent.", "pad": "Landing area.", "barn": "Animals and feed.", "pens": "Animal pens.",
}
const FLAT := ["road", "plaza", "field", "yard", "hatch", "pens", "salvage", "memorial", "scrap", "grave", "wreck", "pit", "loot", "bedroll"]
const POLE := ["mast", "tower", "lamp", "flag", "wtower", "wind", "cond", "beacon"]
const SMALL := ["crates", "drum", "stove", "chairs", "rack", "latrine", "solarbox", "well", "cond", "beacon", "stall", "barr", "fire", "solar", "battery", "awning", "bedroll"]
const SIZES := {
	"camp": {"p": [5, 8], "W": 18, "H": 13}, "hamlet": {"p": [6, 9], "W": 22, "H": 16},
	"outpost": {"p": [10, 15], "W": 30, "H": 22}, "village": {"p": [18, 28], "W": 42, "H": 32},
}
const PAD_CELLS := {"camp": 16, "hamlet": 16, "outpost": 20, "village": 20}     # 48 m clearings for a small ship, 60 m for the Brask (58 m)
const BGAP := {"camp": 1, "hamlet": 2, "outpost": 3, "village": 3}
const FACS := {
	"security": {"n": "Union Watch", "style": "tidy", "tower": 1.0, "lamp": 1.0, "flags": 1.0},
	"traders": {"n": "Traders' Guild", "style": "tidy", "store": 1.5, "crates": 1.5, "lamp": 1.0, "yards": 1, "flags": 1.0},
	"miners": {"n": "Halden Mining", "style": "work", "mine": 1.0, "rover": 1.0, "tank": 1.0, "flags": 0.6},
	"pilots": {"n": "Pilots' Lodge", "style": "tidy", "lamp": 1.0, "flags": 0.8},
	"outlaws": {"n": "Ashline Raiders", "style": "scrap", "barr": 2.0, "tent": 1.5, "tower": 1.0, "flags": 0.7},
	"smugglers": {"n": "Quiet Hand", "style": "hidden", "crates": 1.5, "tent": 1.0, "flags": 0.15},
}
const PURS := {
	"mining": {"need": ["mine", "power", "store", "tank"], "opt": ["shop", "rover", "hab", "crates", "lamp", "oreshed"]},
	"settlers": {"need": ["hab", "glass", "power", "tank"], "opt": ["bunk", "store", "med", "lamp", "rover"]},
	"forward": {"need": ["hab", "tower", "power", "mast"], "opt": ["barr", "store", "med", "bunk", "lamp"]},
	"relay": {"need": ["mast", "power", "hab"], "opt": ["tank", "lamp"]},
	"trade": {"need": ["store", "hab", "crates"], "opt": ["shop", "lamp", "tank", "rover", "tent"]},
	# only when asked for by name (want): the seeded map never draws them, so its places stay as they were
	"timber": {"need": ["saw", "logs", "power", "wtower"], "opt": ["rover", "crates", "garage", "logs", "store"]},
	"saltworks": {"need": ["salt", "store", "power", "wtower"], "opt": ["salt", "crates", "rover", "tank"]},
	"quarry": {"need": ["quarry", "store", "power", "wtower"], "opt": ["crates", "rover", "tank", "garage"]},
	"herding": {"need": ["fold", "store", "power", "mast"], "opt": ["wind", "rover", "tank", "wind"]},
}
const FAC_KEYS := ["security", "traders", "miners", "pilots", "outlaws", "smugglers"]
const PUR_KEYS := ["mining", "settlers", "forward", "relay", "trade"]


## the plan of one settlement. size: camp | hamlet | outpost | village; n: its number on the map (seeds everything);
## loc: desert | ridge | ice | rain (the land it stands on). Returns {parts, lamps, W, H (site, cells), pad, fac, pur, fence}.
## parts: {k, x, y, w, h (cells, top-left), t (door side: 0 north, 1 east, 2 south, 3 west; every door faces south, to the camera), i}
## want (12-30, optional): {fac, pur, lay} decided by a story instead of the number, road = true keeps a street free through
## the middle, east to west, no = [kinds this place never has]
static func make(size: String, n: int, loc: String, want := {}) -> Dictionary:
	var R := RandomNumberGenerator.new()
	R.seed = n * 7919 + 13
	var fac: String = FAC_KEYS[(n * 5 + (n / 3)) % FAC_KEYS.size()]
	var pur: String = PUR_KEYS[(n * 3 + (n / 5)) % PUR_KEYS.size()]
	if size == "village" and (fac == "outlaws" or fac == "smugglers"):
		fac = "security" if n % 2 == 0 else "traders"          # a town keeps the law; camps and hamlets can be rough
	fac = want.get("fac", fac)
	pur = want.get("pur", pur)
	var F: Dictionary = FACS[fac]
	var P: Dictionary = PURS[pur]
	var Z: Dictionary = SIZES[size]
	var big: bool = size == "village"
	var camp: bool = size == "camp"
	var cnt: int = (Z["p"][0] as int) + R.randi() % ((Z["p"][1] as int) - (Z["p"][0] as int) + 1)
	var list: Array = []
	if camp:
		list = ["tent"]
		if R.randf() < 0.6:
			list.append("tent")
		list.append("fire")
		var extra := ["crates", "rover", "awning", "bedroll", "stove", "drum", "chairs", "solarbox", "rack", "latrine", "beacon", "crates"]
		if fac == "outlaws":
			extra.append("loot")
		if pur == "relay":
			list.append("mast")
		for i in 3 + R.randi() % 4:
			list.append(extra[R.randi() % extra.size()])
		if fac == "outlaws":
			list.append("barr")
	else:
		list = (P["need"] as Array).duplicate()
		if size == "hamlet":
			list = list.slice(0, 4)
		for k in F:
			if KIT.has(k) and typeof(F[k]) == TYPE_FLOAT and k != "flags":
				var c := int(floor((F[k] as float) * (3.0 if big else 1.0))) + (1 if R.randf() < fmod(F[k] as float, 1.0) else 0)
				for i in c:
					list.append(k)
		var pool: Array = (P["opt"] as Array).duplicate() + ["hab", "crates", "lamp"]
		var homes := ["house", "cabin", "conthome", "house"]
		if size == "hamlet" or size == "outpost":
			pool += homes + ["well", "solar", "wind", "garage", "genstore", "latrine", "cold", "battery", "cond" if loc == "desert" else "filter"]
		if big:
			pool += homes + homes + ["bunk", "store", "shop", "power", "tank", "glass", "well", "filter", "wtower", "solar", "solar", "wind", "battery",
				"garage", "genstore", "fuelstop", "cargooff", "fungus", "cold", "pens", "cond" if loc == "desert" else "filter"]
		if loc == "ice" or loc == "rain":
			pool = pool.filter(func(k): return k != "cond")
		if loc == "rain":
			pool += ["glass", "drum", "drum", "pens"]
		if loc == "desert":
			pool += ["cond", "tank"]
		if loc == "ice":
			pool += ["power", "cold", "tank"]
		if loc == "ridge":
			pool += ["wind", "wind"]
		while list.size() < cnt:
			list.append(pool[R.randi() % pool.size()])
		# people need somewhere to live
		var nh: Array = {"hamlet": [2, 3], "outpost": [1, 3], "village": [4, 6]}[size]
		var hk: Array = ["conthome", "cabin", "tent"] if fac == "outlaws" else (["bunk", "cabin"] if fac == "security" else ["house", "cabin", "conthome", "house"])
		for i in (nh[0] as int) + R.randi() % ((nh[1] as int) - (nh[0] as int) + 1):
			list.append(hk[R.randi() % hk.size()])
		if big:
			for k in ["mess", "cantina", "hall", "chapel", "school", "sheriff", "med", "grave", "scrap", "memorial"]:
				if R.randf() < 0.6:
					list.append(k)
			for i in 3:
				list.append("stall")
		elif size == "outpost" and R.randf() < 0.4:
			list.append(["cantina", "mess", "sheriff", "scrap"][R.randi() % 4])
		if size != "hamlet":
			if fac == "outlaws":
				list += ["pit", "loot"]
			if fac == "traders":
				list.append("vault")
			if fac == "security":
				list.append("barracks")
		if pur == "settlers" and size != "hamlet":
			list += ["nursery", "seedstore"]
		var ny := (1 if big else (1 if size == "outpost" and pur != "relay" else 0)) + (1 if F.has("yards") and size != "hamlet" else 0) + (1 if pur == "trade" and big else 0)
		for i in ny:
			list.append("yard")
		if big:
			list.append("plaza")
			list.append("field" if pur == "mining" or R.randf() < 0.5 else "glass")
			list.append("hatch")
		if F["style"] == "hidden":
			list = list.filter(func(k): return (k != "tower" and k != "mast") or R.randf() < 0.3)
		var nfl := int(round((F["flags"] as float) * (3.0 if big else (2.0 if size == "outpost" else 1.0)) + R.randf() * 0.6))
		for i in nfl:
			list.append("flag")
	# a settlement that has a cantina and a store keeps one of each for the town's people to use
	if not camp and not list.has("cantina") and (big or size == "outpost"):
		list.append("cantina")
	if not camp and not list.has("store") and not list.has("genstore"):
		list.append("store")
	list += want.get("also", [])
	list = list.filter(func(k): return KIT.has(k) and not k in want.get("no", []))
	var tight: bool = F["style"] == "hidden" or F["style"] == "scrap"
	var W: int = want.get("W", Z["W"])
	var H: int = want.get("H", Z["H"])
	var cx: float = W * 0.5
	var cy: float = H * 0.5
	var lay: String = "cluster" if (camp or F["style"] == "hidden") else ("scatter" if F["style"] == "scrap" else ("strip" if F["style"] == "work" else ("ring" if pur == "settlers" or pur == "trade" else "grid")))
	lay = want.get("lay", lay)
	var BG: int = maxi(1, int(round(BGAP[size] / 2.0))) if tight else (BGAP[size] as int)
	var parts: Array = []
	if want.get("road", false):
		parts.append({"k": "road", "x": 0, "y": int(cy) - 1, "w": W, "h": 2, "t": 0, "i": 0})
	var order := {"plaza": 0, "fire": 0, "saw": 1, "logs": 2, "salt": 2, "quarry": 2, "fold": 2, "mine": 2, "wreck": 2, "yard": 3, "hab": 4, "awning": 1, "flag": 20, "hatch": 19, "stall": 18, "bedroll": 17, "stove": 17, "chairs": 17}
	list.sort_custom(func(a, b):
		var oa: int = order.get(a, 9)
		var ob: int = order.get(b, 9)
		if oa != ob:
			return oa < ob
		return KIT[a][1] * KIT[a][2] > KIT[b][1] * KIT[b][2])
	var drop := 0
	for i in list.size():
		if _place(parts, list[i], i, R, lay, W, H, cx, cy, BG) == null:
			drop += 1
	# the landing pad: south of the site, flat, keep-clear all round
	var pc: int = PAD_CELLS[size]
	var pad := {"k": "pad", "x": int(cx - pc * 0.5), "y": H + 3, "w": pc, "h": pc, "t": 0, "i": parts.size()}
	parts.append(pad)
	# lamps along the open ground
	var lamps: Array = []
	if not camp and (F.has("lamp") or F["style"] == "tidy"):
		for i in int(round(W * H / 90.0)):
			var x := 2 + R.randi() % (W - 3)
			var y := 2 + R.randi() % (H - 3)
			if _ok(parts, x, y, 1, 1, "lamp", W, H, BG):
				lamps.append(Vector2(x, y))
	var fence: bool = (not camp) and not (size == "hamlet" and F["style"] != "tidy") and (F.has("tower") or big or F["style"] == "scrap")
	return {"parts": parts, "lamps": lamps, "W": W, "H": H, "cx": cx, "cy": cy, "pad": pad, "fac": fac, "pur": pur, "size": size, "n": n,
		"fence": fence, "fac_name": F["n"], "drop": drop}


static func _find(parts: Array, k: String) -> Dictionary:
	for p in parts:
		if p["k"] == k:
			return p
	return {}


static func _is_b(k: String) -> bool:
	return not FLAT.has(k) and not POLE.has(k) and not SMALL.has(k)


static func _ok(parts: Array, x: int, y: int, w: int, h: int, k: String, W: int, H: int, bg: int) -> bool:
	if x < 1 or y < 1 or x + w > W - 1 or y + h > H - 1:
		return false
	for p in parts:
		var gap: int = bg if _is_b(k) and _is_b(p["k"]) else 1
		if x < p["x"] + p["w"] + gap and x + w + gap > p["x"] and y < p["y"] + p["h"] + gap and y + h + gap > p["y"]:
			return false
	return true


static func _place(parts: Array, k: String, i: int, R: RandomNumberGenerator, lay: String, W: int, H: int, cx: float, cy: float, bg: int):
	var K: Array = KIT[k]
	for t in 600:
		var rot: bool = R.randf() < 0.5 if (lay == "scatter" or lay == "cluster") else R.randf() < 0.15
		if enterable(k):
			rot = false                     # a walk-in room keeps its door on the south wall and its furniture plan
		var w: int = K[2] if rot else K[1]
		var h: int = K[1] if rot else K[2]
		var sp := 1.0 + t / 60.0
		var x := 0
		var y := 0
		if k == "plaza" or k == "fire":
			x = int(round(cx - w * 0.5))
			y = int(round(cy - h * 0.5))
		elif k == "stall":
			var pl := _find(parts, "plaza")
			var c := Vector2(cx, cy) if pl.is_empty() else Vector2(pl["x"] + pl["w"] * 0.5, pl["y"] + pl["h"] * 0.5)
			var a := R.randf() * TAU
			var r := 3.5 + R.randf() * 2.0 * sp
			x = int(round(c.x + cos(a) * r * 1.3))
			y = int(round(c.y + sin(a) * r))
		elif k == "bedroll" or k == "stove" or k == "chairs":
			var f := _find(parts, "fire")
			if f.is_empty():
				f = _find(parts, "awning")
			var fc := Vector2(cx, cy) if f.is_empty() else Vector2(f["x"] + f["w"] * 0.5, f["y"] + f["h"] * 0.5)
			var a := R.randf() * TAU
			var r := 1.5 + R.randf() * 1.5 * sp
			x = int(round(fc.x + cos(a) * r))
			y = int(round(fc.y + sin(a) * r))
		elif k == "hatch" or k == "flag":
			var pl := _find(parts, "plaza")
			var c := Vector2(pl["x"] + pl["w"] * 0.5, pl["y"] + pl["h"] * 0.5) if (not pl.is_empty() and R.randf() < 0.7) else Vector2(cx, cy)
			var a := R.randf() * TAU
			var r := (2.0 if k == "flag" else 3.0) + R.randf() * 6.0 * sp
			x = int(round(c.x + cos(a) * r * 1.3))
			y = int(round(c.y + sin(a) * r))
		elif lay == "grid":
			var sx := maxi(3, int(round(W / 9.0)))
			var sy := maxi(3, int(round(H / 7.0)))
			x = int(round((cx + (R.randi() % 9 - 4) * sx * 0.95 - w * 0.5) / 2.0)) * 2
			y = int(round((cy + (R.randi() % 7 - 3) * sy * 0.9 - h * 0.5) / 2.0)) * 2
		elif lay == "strip":
			var side := -1.0 if R.randf() < 0.5 else 1.0
			x = int(round(cx + (R.randf() - 0.5) * (W - 6) * minf(1.0, sp) - w * 0.5))
			y = int(round(cy + side * (1.5 + R.randf() * 3.0 * sp) - h * 0.5))
			if k == "mine":
				x = int(round(3 + R.randf() * 3))
		elif lay == "ring":
			var a := R.randf() * TAU
			var r := (minf(W, H) * 0.22 + R.randf() * minf(W, H) * 0.2) * sp
			x = int(round(cx + cos(a) * r * 1.35 - w * 0.5))
			y = int(round(cy + sin(a) * r - h * 0.5))
		elif lay == "cluster":
			var a := R.randf() * TAU
			var r := (0.0 if i == 0 else ((1.0 + R.randf() * 1.6) if W <= 18 else (1.5 + R.randf() * 3.0))) * sp
			x = int(round(cx + cos(a) * r * 1.3 - w * 0.5))
			y = int(round(cy + sin(a) * r - h * 0.5))
		else:
			x = int(round(2 + R.randf() * (W - 4 - w)))
			y = int(round(2 + R.randf() * (H - 4 - h)))
		if t < 400 and ["grave", "scrap", "wreck", "salvage", "latrine", "wind"].has(k):
			if R.randf() < 0.5:
				x = 2 if R.randf() < 0.5 else W - 2 - w
			else:
				y = 2 if R.randf() < 0.5 else H - 2 - h
		if t < 400 and (k == "mast" or k == "tower"):
			if R.randf() < 0.5:
				x = 2 if R.randf() < 0.5 else W - 2 - w
			else:
				y = 2 if R.randf() < 0.5 else H - 2 - h
		if _ok(parts, x, y, w, h, k, W, H, bg):
			var p := {"k": k, "x": x, "y": y, "w": w, "h": h, "t": 2, "i": parts.size()}
			parts.append(p)
			return p
	return null


# ------------------------------------------------------------------ reading the plan
## a part's centre in metres from the site centre (the settlement's map position)
static func centre_m(plan: Dictionary, p: Dictionary) -> Vector2:
	return Vector2((p["x"] + p["w"] * 0.5 - plan["cx"]) * CELL, (p["y"] + p["h"] * 0.5 - plan["cy"]) * CELL)


static func label(k: String) -> String:
	return (KIT[k][5] as String) if KIT.has(k) else k


static func nice(k: String) -> String:
	return (KIT[k][0] as String) if KIT.has(k) else k.capitalize()


static func enterable(k: String) -> bool:
	return KIT.has(k) and (KIT[k][6] as bool)


## the room type a plan building gives its inside: the four interiors TownKit knows (round 2 adds the rest)
static func room_type(k: String) -> String:
	match k:
		"cantina", "mess", "hall":
			return "cantina"
		"store", "genstore", "cargooff", "sheriff", "school", "med", "barracks":
			return "depot"
		"shop", "garage":
			return "hangar"
		_:
			return "habitat"


## every building you can walk into: {k, type, c (metres from the settlement centre), w, d (metres), t (door side), door (metres)}
static func buildings(plan: Dictionary) -> Array:
	var out: Array = []
	for p in plan["parts"]:
		if not enterable(p["k"]):
			continue
		var c := centre_m(plan, p)
		var sz := Vector2(p["w"], p["h"]) * CELL
		var t: int = p["t"]
		var dv := [Vector2(0, -sz.y * 0.5), Vector2(sz.x * 0.5, 0), Vector2(0, sz.y * 0.5), Vector2(-sz.x * 0.5, 0)][t] as Vector2
		out.append({"k": p["k"], "type": room_type(p["k"]), "c": c, "w": sz.x, "d": sz.y, "t": t, "door": c + dv, "i": p["i"]})
	return out


## where the cantina bar, depot desk and the street are, for the people of the town (TownFolk)
static func spots(plan: Dictionary) -> Array:
	var out: Array = []
	var plaza := _find(plan["parts"], "plaza")
	if not plaza.is_empty():
		out.append(centre_m(plan, plaza))
	for b in buildings(plan):
		var dv := [Vector2(0, -2.5), Vector2(2.5, 0), Vector2(0, 2.5), Vector2(-2.5, 0)][b["t"]] as Vector2
		out.append((b["door"] as Vector2) + dv)
	for l in plan["lamps"]:
		out.append(Vector2((l.x + 0.5 - plan["cx"]) * CELL, (l.y + 0.5 - plan["cy"]) * CELL) + Vector2(1.0, 1.5))
	return out


## the land a place stands on, for the plan: its biome name -> desert | ridge | ice | rain
static func loc_of(biome: StringName) -> String:
	match String(biome):
		"snow", "cold_desert":
			return "ice"
		"forest", "grass", "scrub":
			return "rain"
		"canyon", "mountain":
			return "ridge"
	return "desert"
