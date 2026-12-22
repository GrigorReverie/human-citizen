extends SceneTree
## godot --headless --path . -s res://tools/pack_outfits.gd -- out=/path/outfits.pck
## Packs the suit sheets (imported textures + their .import remaps + sprites.json) for OutfitPack.
func _init() -> void:
	var out := "/tmp/outfits.pck"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var pk := PCKPacker.new()
	pk.pck_start(out)
	var n := 0
	for o in ["suit", "armour", "hazmat"]:
		var dir := "res://people/captain/%s/" % o
		var d := DirAccess.open(dir)
		if d == null:
			continue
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
	print("OUTFITS PACKED ", n, " -> ", out)
	quit()
