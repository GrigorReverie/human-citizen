extends SceneTree
## Packs pixel/valley/valley_h.png into valley_h.bin (what the game loads and ships) and checks that every height comes
## back exactly. Run after tools/bake_valley.gd.
## godot --headless --path . -s res://tools/pack_valley.gd
func _initialize() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://pixel/valley/valley_h.png"))
	var out := ProjectSettings.globalize_path("res://pixel/valley/valley_h.bin")
	ValleyMap.pack(img, out)
	var t := Time.get_ticks_msec()
	var back := ValleyMap.unpack(out)
	t = Time.get_ticks_msec() - t
	img.convert(Image.FORMAT_RG8)
	print("the same heights: ", back.get_data() == img.get_data(), ", ", FileAccess.get_file_as_bytes(out).size() / 1024, " KB, unpacks in ", t, " ms")
	quit()
