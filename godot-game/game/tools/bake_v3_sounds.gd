extends SceneTree
## Packs the WAV files made by tools/sound/make_v3_sounds.py into small QOA streams for the game: pixel/sound/v3/*.res
## (about a fifth of the raw size). Names starting with alt_ stay out: they are only for the listening page.
##   python3 tools/sound/make_v3_sounds.py DIR
##   godot --headless --path . -s res://tools/bake_v3_sounds.gd -- DIR
##   ... -- DIR dump=DIR2      also writes Version 2's kit as WAV files (for the listening page)
##   ... -- DIR rich           the richer set (tools/sound/make_v3_rich.py) into pixel/sound/rich/, which rides in its own
##                             small pack on the phone (outfit_sound.pck, tools/pack_outfits.gd)
var OUT := "res://pixel/sound/v3/"


func _initialize() -> void:
	var dir := ""
	var dump := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dump="):
			dump = a.substr(5)
		elif a == "rich":
			OUT = "res://pixel/sound/rich/"
		else:
			dir = a
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("info.json")))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for f in DirAccess.get_files_at(OUT):
		if f.ends_with(".res"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + f))
	var packed := 0
	var count := 0
	for n in info:
		if n.begins_with("alt_") or n.begins_with("ui_deny") or n.begins_with("fly_"):     # made, not used
			continue
		if not OUT.ends_with("rich/") and n.get_slice("_%s" % n.get_slice("_", n.get_slice_count("_") - 1), 0) in V3Sound.RICH + ["awning", "bench", "sign", "tree_creak"]:
			continue                                                  # a recording took its place (12-30)
		var loop: bool = info[n]["loop"]
		var q := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(dir.path_join(n + ".wav")),
			{"compress/mode": 2, "edit/loop_mode": 2 if loop else 0, "edit/loop_begin": 0, "edit/loop_end": -1})
		if loop:
			q.loop_end = int(round(float(info[n]["s"]) * float(info[n]["sr"])))
		packed += q.data.size()
		ResourceSaver.save(q, OUT + n + ".res", ResourceSaver.FLAG_COMPRESS)
		count += 1
	print("packed %d sounds: %d KB" % [count, packed / 1024])
	if dump != "":
		DirAccess.make_dir_recursive_absolute(dump)
		for n in SoundKit.names():
			for v in SoundKit.variants_of(n):
				SoundKit.build(n, v).save_to_wav(dump.path_join("%s_%d.wav" % [n, v]))
	quit()
