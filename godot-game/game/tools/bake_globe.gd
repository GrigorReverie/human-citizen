extends SceneTree
## Bakes a planet of PlanetRecipe.WORLDS (pixel/library/planet_recipe.gd) into pixel/planet/<id>.bin: heights and lands, one
## small lossless picture. Run again after changing its entry or the climate rules; the lands' colours and shapes need no bake.
## godot --headless --path . -s res://tools/bake_globe.gd [-- tessaly]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var id: String = a[0] if a.size() > 0 else "tessaly"
	var t := Time.get_ticks_msec()
	var r := PlanetRecipe.new().bake(id)
	var p := ProjectSettings.globalize_path("res://pixel/planet/%s.bin" % id)
	(r["img"] as Image).save_webp(p + ".webp", false)
	DirAccess.rename_absolute(p + ".webp", p)
	print("%s baked in %.1f s, %d KB" % [id, (Time.get_ticks_msec() - t) / 1000.0, FileAccess.get_file_as_bytes(p).size() / 1024])
	for i in PlanetRecipe.LANDS.size():
		print("  %-9s %4.1f %%" % [PlanetRecipe.LANDS[i]["id"], 100.0 * r["count"][i] / (PlanetRecipe.N * PlanetRecipe.M)])
	quit()
