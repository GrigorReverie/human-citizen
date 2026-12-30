extends SceneTree
## Bakes the pixel valley test's land (pixel/valley_map.gd) into pixel/valley/: height (16 bit RG) + ground kinds.
## godot --headless --path . -s res://tools/bake_valley.gd
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://pixel/valley"))
	var t := Time.get_ticks_msec()
	ValleyMap.new().bake(ProjectSettings.globalize_path("res://pixel/valley/valley_h.png"), ProjectSettings.globalize_path("res://pixel/valley/valley_k.png"))
	ValleyMap.pack(Image.load_from_file(ProjectSettings.globalize_path("res://pixel/valley/valley_h.png")), ProjectSettings.globalize_path("res://pixel/valley/valley_h.bin"))      # (what the game loads)
	print("baked in ", (Time.get_ticks_msec() - t) / 1000.0, " s")
	quit()
