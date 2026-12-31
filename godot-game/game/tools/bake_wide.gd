extends SceneTree
## Bakes the land round the valley (pixel/wide/wide_map.gd): wide_h.bin (height steps, high byte R, low byte G) and
## wide_k.bin (kinds). Run again after changing the land or a place. Then run bake_roads.gd: it cuts the
## mountain roads into this land.
## godot --headless --path . -s res://tools/bake_wide.gd
func _initialize() -> void:
	var t := Time.get_ticks_msec()
	var h := ProjectSettings.globalize_path(WideMap.H_BIN)
	var k := ProjectSettings.globalize_path(WideMap.K_BIN)
	WideMap.new().bake(h + ".webp", k + ".webp")      # (Godot picks the format by the name's end)
	DirAccess.rename_absolute(h + ".webp", h)
	DirAccess.rename_absolute(k + ".webp", k)
	print("baked in ", (Time.get_ticks_msec() - t) / 1000.0, " s")
	quit()
