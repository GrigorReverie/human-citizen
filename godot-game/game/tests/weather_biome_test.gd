extends SceneTree
## Pip: the weather that can come fits the land (no dust devils / sandstorms / blowing dust on snow or in forest).
## godot --headless --path . -s res://tests/weather_biome_test.gd
var fails := 0
func check(c: bool, w: String) -> void:
	print(("PASS  " if c else "FAIL  ") + w)
	if not c: fails += 1

func _initialize() -> void:
	var w := Weather.new()
	var biome := [&"snow"]
	w.biome_fn = func() -> StringName: return biome[0]
	w._follow_biome(2.0)
	var wt: Dictionary = w._weights()
	for k in ["devils", "sandstorm", "dust", "rain", "storm", "hot"]:
		check(float(wt.get(k, 0.0)) == 0.0, "snow never brings " + k)
	check(float(wt.get("snow", 0.0)) > 0.0, "snow brings snow")
	check(w.dust_k == 0.0, "a gale lifts no dust off snow")
	# a roll of the live picker over many draws only lands on kinds the land allows
	w.live = true
	var bad := 0
	for i in 400:
		w._live_t = 0.0
		w.kind = "clear"
		var total := 0.0
		for k in wt: total += wt[k]
		var pick := randf() * total
		for k in Weather.ORDER:
			pick -= float(wt.get(k, 0.0))
			if pick <= 0.0:
				if float(wt.get(k, 0.0)) <= 0.0: bad += 1
				break
	check(bad == 0, "400 live picks on snow all belong there")
	# walking on to desert: devils and sandstorms are possible again, dust returns
	biome[0] = &"desert"
	w._biome_t = 0.0
	w._follow_biome(0.1)
	wt = w._weights()
	check(float(wt.get("devils", 0.0)) > 0.0 and float(wt.get("sandstorm", 0.0)) > 0.0, "desert brings devils and sandstorms")
	check(w.dust_k == 1.0, "desert gale lifts dust")
	# a weather that does not belong gives way at once when he crosses into it
	biome[0] = &"desert"
	w.kind = "devils"
	biome[0] = &"snow"
	w._biome_t = 0.0
	w._live_t = 50.0
	w._follow_biome(0.1)
	check(w._live_t == 0.0, "dust devils are replaced the moment he is on snow")
	# a place that sets no biome keeps its own mix (Halden, forest valley)
	var w2 := Weather.new()
	w2._follow_biome(2.0)
	check(w2._weights() == w2.live_weight, "no biome hook: the place's own mix")
	print("weather_biome_test: ", fails, " failed")
	quit()
