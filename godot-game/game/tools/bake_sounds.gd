extends SceneTree
## Bakes Version 2's sound kit (sound/sound_kit.gd, every recipe made from maths) into small files for Version 3
## (stability round 2026-12-21, Grigor: "a phone game"). Making a sound from maths in GDScript took up to 35 ms for one
## sound (wind, thunder, the engine start) and ~2.5 s in all on this machine, several times that in a phone browser,
## all while he played. Baked once here, the game only loads them (under 1 ms each) and the files are QOA-compressed
## (about a fifth of the raw size in memory: ~0.5 MB instead of 2.5 MB).
## Re-run after any change to sound/sound_kit.gd or sound/synth.gd (tests/play_sound_test.gd checks the stamp):
##   godot --headless --path . -s res://tools/bake_sounds.gd
const OUT := "res://pixel/sound/kit/"


static func stamp() -> String:
	return (FileAccess.get_file_as_string("res://sound/sound_kit.gd") + FileAccess.get_file_as_string("res://sound/synth.gd")).md5_text()


static func path_of(n: String, v: int) -> String:
	return OUT + "%s_%d.res" % [n, v]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var tmp := OS.get_cache_dir().path_join("hc_bake.wav")
	var raw := 0
	var packed := 0
	var count := 0
	for n in SoundKit.names():
		for v in SoundKit.variants_of(n):
			var s: AudioStreamWAV = SoundKit.build(n, v)
			raw += s.data.size()
			s.save_to_wav(tmp)
			var loop := SoundKit.is_loop(n)
			var q := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(tmp),
				{"compress/mode": 2, "edit/loop_mode": 2 if loop else 0, "edit/loop_begin": 0, "edit/loop_end": -1})
			if loop:
				q.loop_end = s.loop_end
			packed += q.data.size()
			ResourceSaver.save(q, path_of(n, v), ResourceSaver.FLAG_COMPRESS)
			count += 1
	var f := FileAccess.open(OUT + "stamp.txt", FileAccess.WRITE)
	f.store_string(stamp())
	f.close()
	DirAccess.remove_absolute(tmp)
	print("baked %d sounds: %.2f MB raw -> %.2f MB" % [count, raw / 1048576.0, packed / 1048576.0])
	quit()
