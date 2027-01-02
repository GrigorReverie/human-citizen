extends SceneTree
## godot --headless --path . -s res://tools/pack_outfits.gd -- out=/path/dir
## Packs each look's sheets (imported textures + their .import remaps + sprites.json) into <dir>/outfit_<look>.pck
## for OutfitPack: one small pack per look, fetched only when someone wears it.
## swimming, wading, mud and shivering go in packs of their own (12-29): fetched when anyone comes near water
const WATER := CaptainSprite.WATER + ["wade"]


func _init() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	for o in CaptainSprite.OUTFITS + CaptainSprite.CREW_LOOKS:
		var dir := "res://people/captain/%s/" % o
		var d := DirAccess.open(dir)
		if d == null:
			print("OUTFITS MISSING ", o)
			continue
		var pk := PCKPacker.new()
		var path := out.path_join("outfit_%s.pck" % o)
		pk.pck_start(path)
		var n := 0
		for f in d.get_files():
			if f == "sprites.json":
				pk.add_file(dir + f, ProjectSettings.globalize_path(dir + f)); n += 1
			elif f.ends_with(".png.import") and not f.get_slice("_8_", 0) in WATER + CaptainSprite.STORM and not (o in CaptainSprite.CREW_LOOKS and f.get_slice("_8_", 0) in CaptainSprite.CREW_EXTRA):
				var cf := ConfigFile.new()
				cf.load(dir + f)
				var ctex := String(cf.get_value("remap", "path", ""))
				if ctex == "":
					continue
				pk.add_file(dir + f, ProjectSettings.globalize_path(dir + f)); n += 1
				pk.add_file(ctex, ProjectSettings.globalize_path(ctex)); n += 1
		# the holsters belong to the look: they come with it, and so does the list of its weapon sheets
		for kind in WeaponBook.KINDS:
			n += _add(pk, "res://people/captain/" + WeaponBook.dir(kind, o), func(f: String): return f.begins_with("h_") or f == "sprites.json")
		pk.flush()
		print("OUTFITS PACKED ", o, " ", n, " -> ", path)
	# weapons in hand: one pack per weapon and look (outfit_gun_<weapon>_<look>.pck); only the holster over the captain's
	# own clothes stays in the game pack
	for kind in WeaponBook.KINDS:
		for o in ["captain"] + CaptainSprite.OUTFITS + CaptainSprite.CREW_LOOKS:
			var name := "gun_%s_%s" % [kind, o]
			_pack(name, "res://people/captain/" + WeaponBook.dir(kind, o), out, func(f: String): return f.begins_with("g_"))
	# the captain's hurt moves (12-24): fetched a little after the start, or when he gets hurt
	_pack("captain_hurt", "res://people/captain/", out, func(f: String): return f.ends_with(".png.import") and f.get_slice("_8_", 0) in CaptainSprite.HURT)
	# swimming, mud and shivering: the captain's body (townsfolk and raiders too), and each of the squad
	_pack("captain_water", "res://people/captain/", out, func(f: String): return f.ends_with(".png.import") and f.get_slice("_8_", 0) in CaptainSprite.WATER)
	_pack("captain_rain", "res://people/captain/", out, func(f: String): return f.ends_with(".png.import") and f.get_slice("_8_", 0) in CaptainSprite.RAIN)
	for o in CaptainSprite.CREW_LOOKS:
		_pack("water_" + o, "res://people/captain/%s/" % o, out, func(f: String): return f.ends_with(".png.import") and f.get_slice("_8_", 0) in WATER)
	# the earlier versions' other moves (12-29, V3Moves): the captain's by what they are for, each of the squad's in one
	for k in CaptainSprite.PACKS:
		var list: Array = CaptainSprite.PACKS[k]
		_pack("captain_" + k, "res://people/captain/", out, func(f: String): return f.ends_with(".png.import") and f.get_slice("_8_", 0) in list)
	for o in CaptainSprite.CREW_LOOKS:
		_pack("moves_" + o, "res://people/captain/%s/" % o, out, func(f: String): return f.ends_with(".png.import") and f.get_slice("_8_", 0) in CaptainSprite.CREW_EXTRA)
	# townsfolk clothing (12-29): one pack per wardrobe, all its looks together
	for home in FolkLooks.WARDROBE:
		var name: String = FolkLooks.WARDROBE[home]["pack"]
		var pk := PCKPacker.new()
		pk.pck_start(out.path_join("outfit_%s.pck" % name))
		var n := 0
		for o in FolkLooks.of_home(home):
			n += _add(pk, "res://people/captain/%s/" % o, func(f: String): return f == "sprites.json" or f.get_slice("_8_", 0) in FolkLooks.BASE)
		pk.flush()
		print("OUTFITS PACKED " if n > 0 else "OUTFITS MISSING ", name, " ", n)
		# and what each does in water, mud, cold, wind and rain: fetched when any of that comes near
		for o in FolkLooks.of_home(home):
			_pack(FolkLooks.moves_pack(o), "res://people/captain/%s/" % o, out, func(f: String): return f.ends_with(".png.import") and not f.get_slice("_8_", 0) in FolkLooks.BASE)
	# leaning into a sandstorm and hunched in the rain: each of the squad
	for o in CaptainSprite.CREW_LOOKS:
		_pack("storm_" + o, "res://people/captain/%s/" % o, out, func(f: String): return f.ends_with(".png.import") and f.get_slice("_8_", 0) in CaptainSprite.STORM)
	# the rover's close-up turns (12-24): only fetched when he zooms in on it
	_pack("rover_hd", "res://pixel/rover/", out, func(f: String): return f.begins_with("outrider_hd_"))      # (12-30: the Outrider; it was the Burro)
	# work trucks (12-31): one small pack each, fetched when he comes near a place that has one (Truck)
	for k in Truck.KINDS:
		var tpk := PCKPacker.new()
		tpk.pck_start(out.path_join("outfit_truck_%s.pck" % k))
		var tn := _add(tpk, "res://pixel/trucks/", func(f: String): return f in [k + "_col.png.import", k + "_nh.png.import", k + "_hd_col.png.import", k + "_hd_nh.png.import"])
		for j in [k + ".json", k + "_hd.json"]:
			tpk.add_file("res://pixel/trucks/" + j, ProjectSettings.globalize_path("res://pixel/trucks/" + j))
		tpk.flush()
		print("OUTFITS PACKED truck_", k, " ", tn + 2)
	# building styles (12-31, blender/pixel_town/layers.py): one pack each, fetched on the way to a place built like that
	var lk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/looks/looks.json"))
	for a in lk["atlases"]:
		var lpk := PCKPacker.new()
		lpk.pck_start(out.path_join("outfit_%s.pck" % a))
		var tops := {}
		for q in lk["pieces"]:
			if lk["pieces"][q]["atlas"] == a:
				tops[String(lk["pieces"][q]["top"]["img"]).get_file() + ".import"] = true
		var ln := _add(lpk, "res://pixel/looks/", func(f: String): return f.begins_with(a + "_")) + _add(lpk, "res://pixel/looks/top/", func(f: String): return tops.has(f))
		lpk.flush()
		print("OUTFITS PACKED ", a, " ", ln)
	# what grows in each land of a planet (12-31, blender/pixel_lands): one pack a land, fetched as he comes near it
	var lds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/lands/lands.json"))
	for a in lds["atlases"]:
		var gpk := PCKPacker.new()
		gpk.pck_start(out.path_join("outfit_%s.pck" % lds["atlases"][a]["pack"]))
		var gt := {}
		for q in lds["pieces"]:
			if lds["pieces"][q]["atlas"] == a and lds["pieces"][q].get("top"):
				gt[String(lds["pieces"][q]["top"]["img"]).get_file() + ".import"] = true
		var gn := _add(gpk, "res://pixel/lands/", func(f: String): return f.begins_with(a + "_")) + _add(gpk, "res://pixel/lands/top/", func(f: String): return gt.has(f))
		gpk.flush()
		print("OUTFITS PACKED ", lds["atlases"][a]["pack"], " ", gn)
	# generated caves (12-31, tools/pack_cave_gen.py): the rock at the mouth and the cutaway of one cave in one pack
	var cvs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://pixel/caves/caves.json"))
	for id in cvs["pieces"]:
		if not cvs["pieces"][id].has("inside"):
			continue
		var kpk := PCKPacker.new()
		var kn: String = cvs["atlases"][cvs["pieces"][id]["atlas"]]["pack"]
		kpk.pck_start(out.path_join("outfit_%s.pck" % kn))
		var kc := _add(kpk, "res://pixel/caves/", func(f: String): return f.begins_with(kn + "_")) + _add(kpk, "res://pixel/caves/top/", func(f: String): return f.begins_with(id + "_"))
		kpk.flush()
		print("OUTFITS PACKED ", kn, " ", kc)
	# the snow land's trees, rocks and ice (12-31, SnowDress)
	var npk := PCKPacker.new()
	npk.pck_start(out.path_join("outfit_snow_kit.pck"))
	var nn := _add(npk, "res://pixel/snow/", func(f: String): return f.ends_with(".png.import")) + _add(npk, "res://pixel/snow/top/", func(_f: String): return true)
	npk.flush()
	print("OUTFITS PACKED snow_kit ", nn)
	# the ground's painted covers (01-01, GroundSheets, blender/pixel_ground)
	var gdpk := PCKPacker.new()
	gdpk.pck_start(out.path_join("outfit_ground.pck"))
	for f in ["sheets.bin", "here.tres"]:
		gdpk.add_file("res://pixel/ground/" + f, ProjectSettings.globalize_path("res://pixel/ground/" + f))
	gdpk.flush()
	print("OUTFITS PACKED ground")
	# the land's natural sights (01-01, blender/pixel_sights): the small ones together, each great wonder by itself (PlanetSights)
	var gspk := PCKPacker.new()
	gspk.pck_start(out.path_join("outfit_sights.pck"))
	var gsn := 0
	for f in DirAccess.get_files_at("res://pixel/sights/"):
		if f.ends_with(".bin") or f == "here.tres":
			gspk.add_file("res://pixel/sights/" + f, ProjectSettings.globalize_path("res://pixel/sights/" + f)); gsn += 1
	gspk.flush()
	print("OUTFITS PACKED sights ", gsn)
	for f in DirAccess.get_files_at("res://pixel/sights/big/"):
		if f.ends_with(".bin"):
			var gwpk := PCKPacker.new()
			gwpk.pck_start(out.path_join("outfit_wonder_%s.pck" % f.get_basename()))
			for g in [f, f.get_basename() + ".tres"]:
				gwpk.add_file("res://pixel/sights/big/" + g, ProjectSettings.globalize_path("res://pixel/sights/big/" + g))
			gwpk.flush()
			print("OUTFITS PACKED wonder_", f.get_basename(), " 2")
	# a capital's street (12-31): its buildings, paving and the opened house (CityStreet)
	var ypk := PCKPacker.new()
	ypk.pck_start(out.path_join("outfit_city.pck"))
	var yn := _add(ypk, "res://pixel/city/art/", func(_f: String): return true) + _add(ypk, "res://pixel/city/art/top/", func(_f: String): return true)
	ypk.flush()
	print("OUTFITS PACKED city ", yn)
	# ... and the same pictures three times finer, for the close view (12-31, tools/pack_city_fine.gd)
	var zpk := PCKPacker.new()
	zpk.pck_start(out.path_join("outfit_city_fine.pck"))
	for a in ["look_city", "look_city_ground", "city_cut"]:
		var zf := "res://pixel/city/art/%s_fine.res" % a
		zpk.add_file(zf, ProjectSettings.globalize_path(zf))
	zpk.flush()
	print("OUTFITS PACKED city_fine 3")
	# places' fine pictures for the close view (ZoomDetail): a pack a place
	var zoom: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ZoomDetail.BOOK))["places"]
	for pl in zoom:
		var hpk := PCKPacker.new()
		hpk.pck_start(out.path_join("outfit_%s.pck" % zoom[pl]["pack"]))
		var hn := 0
		for hf in DirAccess.get_files_at("res://pixel/zoom/art/"):
			if hf.begins_with(pl + "_") and hf.ends_with(".res"):
				hpk.add_file("res://pixel/zoom/art/" + hf, ProjectSettings.globalize_path("res://pixel/zoom/art/" + hf)); hn += 1
		hpk.flush()
		print("OUTFITS PACKED ", zoom[pl]["pack"], " ", hn)
	# the Brask, while the Mule stands in for her (12-29): parked, flying and leaning pictures, her two decks and what moves inside; her
	# wreck, her floor maps and her lists stay in the game
	_pack("ship_brask", "res://pixel/ships/", out, func(f: String): return ["fly", "lean", "landed", "move", "main_cut", "upper_cut", "bits_cut"].any(func(k): return f.begins_with("brask_%s_" % k)))
	_pack("ship_mule_lean", "res://pixel/ships/", out, func(f: String): return f.begins_with("mule_lean_"))      # her leaning in the air (01-02)
	# the camp kit (12-29): fetched a little after the start (V3Camp); its atlas, its list and its shadow cards
	var cpk := PCKPacker.new()
	cpk.pck_start(out.path_join("outfit_camp.pck"))
	var cn := _add(cpk, "res://pixel/camp/", func(_f: String): return true) + _add(cpk, "res://pixel/camp/top/", func(_f: String): return true)
	cpk.add_file("res://pixel/camp/camp_pieces.json", ProjectSettings.globalize_path("res://pixel/camp/camp_pieces.json"))
	cpk.flush()
	print("OUTFITS PACKED camp ", cn + 1)
	# the animals of the lands (01-01, pixel/fauna.gd): a pack for each sort of land, fetched when one of its kinds is near
	var fauna := FaunaKits.packs()
	for p in fauna:
		var apk := PCKPacker.new()
		apk.pck_start(out.path_join("outfit_%s.pck" % p))
		for k in fauna[p]:
			for e in [".json", ".bin", "_fine.bin"]:
				apk.add_file(Fauna.DIR + k + e, ProjectSettings.globalize_path(Fauna.DIR + k + e))
		apk.flush()
		print("OUTFITS PACKED ", p, " ", fauna[p].size() * 3)
	# the recordings (12-30): wind, water, town, steps, rover (V3Sound.RICH), fetched as soon as the game runs
	var spk := PCKPacker.new()
	spk.pck_start(out.path_join("outfit_sound.pck"))
	var sn := 0
	for f in DirAccess.get_files_at("res://pixel/sound/rich/"):
		spk.add_file("res://pixel/sound/rich/" + f, ProjectSettings.globalize_path("res://pixel/sound/rich/" + f))
		sn += 1
	spk.flush()
	print("OUTFITS PACKED sound ", sn)
	# the live body (01-02): its joints, moves and clothes, fetched by whoever draws people that way (the trial, for now)
	var bpk := PCKPacker.new()
	bpk.pck_start(out.path_join("outfit_live_body.pck"))
	for f in DirAccess.get_files_at(BodyData.DIR):
		bpk.add_file(BodyData.DIR + f, ProjectSettings.globalize_path(BodyData.DIR + f))
	bpk.flush()
	print("OUTFITS PACKED live_body")
	quit()


func _pack(name: String, dir: String, out: String, want: Callable) -> void:
	var pk := PCKPacker.new()
	var path := out.path_join("outfit_%s.pck" % name)
	pk.pck_start(path)
	var n := _add(pk, dir, want)
	pk.flush()
	print("OUTFITS PACKED " if n > 0 else "OUTFITS MISSING ", name, " ", n, " -> ", path)


## the wanted sheets of a folder (imported pictures + their .import remaps); how many files went in
func _add(pk: PCKPacker, dir: String, want: Callable) -> int:
	var d := DirAccess.open(dir)
	if d == null:
		return 0
	var n := 0
	for f in d.get_files():
		if want.call(f) and f == "sprites.json":
			pk.add_file(dir + f, ProjectSettings.globalize_path(dir + f))
			n += 1
		if not want.call(f) or not f.ends_with(".png.import"):
			continue
		var cf := ConfigFile.new()
		cf.load(dir + f)
		var ctex := String(cf.get_value("remap", "path", ""))
		if ctex == "":
			continue
		pk.add_file(dir + f, ProjectSettings.globalize_path(dir + f))
		pk.add_file(ctex, ProjectSettings.globalize_path(ctex))
		n += 2
	return n
