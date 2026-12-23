extends SceneTree
## godot --headless --path . -s res://tools/pack_outfits.gd -- out=/path/dir
## Packs each look's sheets (imported textures + their .import remaps + sprites.json) into <dir>/outfit_<look>.pck
## for OutfitPack: one small pack per look, fetched only when someone wears it.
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
			elif f.ends_with(".png.import"):
				var cf := ConfigFile.new()
				cf.load(dir + f)
				var ctex := String(cf.get_value("remap", "path", ""))
				if ctex == "":
					continue
				pk.add_file(dir + f, ProjectSettings.globalize_path(dir + f)); n += 1
				pk.add_file(ctex, ProjectSettings.globalize_path(ctex)); n += 1
		pk.flush()
		print("OUTFITS PACKED ", o, " ", n, " -> ", path)
	# weapons in hand: one pack per weapon and look (outfit_gun_<weapon>_<look>.pck); the holsters stay in the game pack
	for kind in WeaponBook.KINDS:
		for o in ["captain"] + CaptainSprite.OUTFITS + CaptainSprite.CREW_LOOKS:
			var name := "gun_%s_%s" % [kind, o]
			_pack(name, "res://people/captain/" + WeaponBook.dir(kind, o), out, func(f: String): return f.begins_with("g_"))
	quit()


func _pack(name: String, dir: String, out: String, want: Callable) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		print("OUTFITS MISSING ", name)
		return
	var pk := PCKPacker.new()
	var path := out.path_join("outfit_%s.pck" % name)
	pk.pck_start(path)
	var n := 0
	for f in d.get_files():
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
	pk.flush()
	print("OUTFITS PACKED ", name, " ", n, " -> ", path)
