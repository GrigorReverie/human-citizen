extends "res://tests/pixel_valley_shots.gd"
## Stills of the land round the valley (pixel/wide/): its places and regions, the valley's old edges, from the air.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/wide_shots.gd -- out=/tmp/w only=w_mill nohud

func _initialize():
	SHOTS = [
		["edge_w", {"t": "16.5", "at": "-768,60"}], ["edge_n", {"t": "16.5", "at": "300,-768"}],
		["edge_s", {"t": "16.5", "at": "300,768"}], ["edge_e", {"t": "16.5", "at": "2304,100"}],
		["pad", {"t": "16.5", "at": "-14,44"}],
		["r_dune", {"t": "17.5", "at": "-2200,-4300"}], ["r_salt", {"t": "16.5", "at": "-6800,3000"}],
		["r_red", {"t": "16.5", "at": "1700,5000"}], ["r_high", {"t": "16.5", "at": "6200,-4800"}],
		["r_dry", {"t": "16.5", "at": "-1700,1500"}], ["r_forest", {"t": "16.5", "at": "3900,-900"}]]
	for h in [60, 300, 900]:
		for r in [["salt", "-6200,2600"], ["red", "2000,4600"], ["dune", "-1500,-4000"], ["lake", "4900,-1100"], ["high", "6800,-5000"], ["west", "-768,0"], ["east", "2304,0"]]:
			SHOTS.append(["a%d_%s" % [h, r[0]], {"t": "16.5", "at": r[1], "ship_at": r[1], "fly": "1", "falt": str(h)}])
	SHOTS.append(["track", {"t": "16.5", "at": "1720,-878", "zoom": "60", "rover_at": "1700,-880", "rover_h": "0.0", "drive": "1"}])
	SHOTS.append(["track_air", {"t": "16.5", "at": "1800,-900", "ship_at": "1800,-900", "fly": "1", "falt": "160"}])
	for id in WideMap.PLACES:
		var c: Vector2 = WideMap.PLACES[id]["at"]
		for t in [["", "16.5"], ["_n", "21.5"]]:
			SHOTS.append([id + t[0], {"t": t[1], "at": "%f,%f" % ([c.x - 8.0, c.y + 14.0] if not id in ["w_tarn", "w_longwater"] else [c.x - 22.0, c.y + 28.0] if id == "w_tarn" else [c.x - 14.0, c.y - 62.0]), "zoom": "60"}])
	# a generated place, all of it, then its two ends and the landing field (only=mill_...)
	var m: Vector2 = WideMap.PLACES["w_mill"]["at"]
	var dc: Vector2 = WideMap.PLACES["w_dunecamp"]["at"]
	for e in [["dune_all", 0, 6, "115", "13"], ["dune_town", -4, 4, "78", "10"], ["dune_w", -22, 2, "60", "16"], ["dune_e", 18, 2, "60", "9"], ["dune_night", 4, 2, "75", "21.5"]]:
		SHOTS.append([e[0], {"t": e[4], "at": "%f,%f" % [dc.x + e[1], dc.y + e[2]], "zoom": e[3], "wearnow": "1"}])
	for e in [["mill_all", 0, 6, "115", "13"], ["mill_town", -4, 6, "78", "10"], ["mill_dusk", 4, 4, "70", "17.2"], ["mill_w", -26, 2, "62", "13"], ["mill_e", 18, 2, "62", "16.5"], ["mill_pad", 0, 52, "80", "13"], ["mill_night", 6, 2, "75", "21.5"]]:
		SHOTS.append([e[0], {"t": e[4], "at": "%f,%f" % [m.x + e[1], m.y + e[2]], "zoom": e[3], "wearnow": "1"}])
	var sw: Vector2 = WideMap.PLACES["w_saltworks"]["at"]
	for e in [["salt_all", 0, 6, "115", "13"], ["salt_town", -4, 4, "78", "10"], ["salt_w", -22, 2, "60", "16"], ["salt_e", 18, 2, "60", "9"], ["salt_night", 4, 2, "75", "21.5"], ["salt_dusk", 4, 4, "70", "17.2"]]:
		SHOTS.append([e[0], {"t": e[4], "at": "%f,%f" % [sw.x + e[1], sw.y + e[2]], "zoom": e[3], "wearnow": "1"}])
	var sh: Vector2 = WideMap.PLACES["w_shoulder"]["at"]
	for e in [["fell_all", 0, 6, "115", "13"], ["fell_town", -4, 4, "78", "10"], ["fell_w", -22, 2, "60", "16"], ["fell_e", 18, 2, "60", "9"], ["fell_n", 0, -26, "70", "11"], ["fell_night", 4, 2, "75", "21.5"], ["fell_dusk", 4, 4, "70", "17.2"]]:
		SHOTS.append([e[0], {"t": e[4], "at": "%f,%f" % [sh.x + e[1], sh.y + e[2]], "zoom": e[3], "wearnow": "1"}])
	var st: Vector2 = WideMap.PLACES["w_steps"]["at"]
	for e in [["steps_all", 0, 6, "115", "13"], ["steps_town", -4, 4, "78", "10"], ["steps_w", -22, 2, "60", "16"], ["steps_e", 18, 2, "60", "9"], ["steps_n", 0, -26, "70", "11"], ["steps_night", 4, 2, "75", "21.5"], ["steps_dusk", 4, 4, "70", "17.2"]]:
		SHOTS.append([e[0], {"t": e[4], "at": "%f,%f" % [st.x + e[1], st.y + e[2]], "zoom": e[3], "wearnow": "1"}])
	for e in [["root_mouth", "w_cave_root"], ["salt_mouth", "w_cave_salt"]]:      # the generated caves from outside
		var cm: Vector2 = WideMap.PLACES[e[1]]["at"]
		SHOTS.append([e[0], {"t": "14", "at": "%f,%f" % [cm.x - 2.0, cm.y + 4.0], "zoom": "30"}])
	# the roads and who drives them
	SHOTS.append(["hal_gate", {"t": "10", "at": "172,-9", "zoom": "42", "truck_p_crates": "166,-14", "truck_trader2": "190,-18"}])
	SHOTS.append(["hal_street", {"t": "16", "at": "128,-8", "zoom": "42", "truck_trader2": "115,-14", "truck_p_tools": "150,-18"}])
	SHOTS.append(["hal_night", {"t": "21.5", "at": "172,-9", "zoom": "42", "truck_p_tools": "166,-14"}])
	SHOTS.append(["hal_ridge", {"t": "15", "at": "360,-268", "zoom": "70", "truck_p_crates": "360,-278"}])
	SHOTS.append(["hal_ridge2", {"t": "9", "at": "486,-573", "zoom": "70", "truck_tanker2": "486,-583"}])
	SHOTS.append(["hal_blob", {"t": "14", "at": "378,-262", "zoom": "34"}])
	SHOTS.append(["enc_steam", {"t": "11", "at": "597,-679", "zoom": "18", "enc": "huck", "enc_at": "603,-682"}])
	for e in [["enc_huck", "huck", 603, -682, "11"], ["enc_dov", "dov", 298, -104, "16"], ["enc_tarek", "tarek", 2246, -1355, "9"], ["enc_calla", "calla", 543, -1197, "21.5"]]:
		SHOTS.append([e[0], {"t": e[4], "at": "%d,%d" % [e[2] + 1, e[3] + 5], "zoom": "32", "enc": e[1], "enc_at": "%d,%d" % [e[2], e[3]]}])
	for e in [["enc_lark", "lark", "10"], ["enc_mirel", "mirel", "15"], ["enc_anouk", "anouk", "12"], ["enc_wes", "wes", "16"], ["enc_bettan", "bettan", "20.8"]]:
		SHOTS.append([e[0], {"t": e[2], "at": "700,-885", "zoom": "26", "enc": e[1], "enc_at": "700,-900"}])
	SHOTS.append(["road_dune", {"t": "9.5", "at": "1912,-2222", "zoom": "42", "truck_logger": "628"}])
	SHOTS.append(["road_wood", {"t": "14", "at": "2783,-834", "zoom": "48", "truck_logger": "2387"}])
	SHOTS.append(["road_salt", {"t": "16.5", "at": "-5066,1662", "zoom": "42", "truck_trader": "587"}])
	SHOTS.append(["road_night", {"t": "21.5", "at": "2172,-1730", "zoom": "42", "truck_logger": "1187"}])
	SHOTS.append(["road_air", {"t": "10", "at": "1500,-2300", "ship_at": "1500,-2300", "fly": "1", "falt": "160"}])
	SHOTS.append(["road_fork", {"t": "15", "at": "970,-2380", "zoom": "80"}])
	# the smaller ways: back roads, paths, walking paths
	for e in [["way_back", 695, -312, "60", "15"], ["way_back_dune", 230, -3527, "60", "10"], ["way_back_salt", -3782, 1296, "60", "16"], ["way_back_wood", 2943, -246, "60", "13"], ["way_path", -43, -201, "50", "10"], ["way_foot_rocks", 186, -289, "42", "10"], ["way_path_cave", 419, -36, "50", "10"],
			["way_wreck", 1100, -240, "60", "10"], ["way_wreck_w", 1060, -330, "60", "10"], ["way_gate", 180, -13, "42", "10"], ["way_bench", 134, -15, "42", "10"], ["way_fork", 240, -58, "60", "16"], ["way_foot", 190, 62, "42", "10"], ["way_foot_seat", 1232, -2370, "42", "17"], ["way_foot_mill", 3406, -760, "42", "12"], ["way_foot_steps", 2949, 5437, "42", "15"], ["way_foot_fell", 5768, -5252, "42", "11"], ["way_fork2", 380, -300, "60", "9"]]:
		SHOTS.append([e[0], {"t": e[4], "at": "%d,%d" % [e[1], e[2]], "zoom": e[3]}])
	for e in [["way_main_valley", 700, -130, "60", "10"], ["way_main_wreck", 1000, -200, "60", "16"], ["way_main_forest", 2650, 1400, "60", "13"], ["way_main_south", 2650, 4300, "60", "15"], ["way_cave_all", 430, -50, "60", "10"], ["way_town_out", 200, -40, "60", "15"]]:
		SHOTS.append([e[0], {"t": e[4], "at": "%d,%d" % [e[1], e[2]], "zoom": e[3]}])
	SHOTS.append(["way_air", {"t": "10", "at": "500,-300", "ship_at": "500,-300", "fly": "1", "falt": "220"}])
	SHOTS.append(["halden_yard", {"t": "15", "at": "56,-2", "zoom": "30", "wearnow": "1"}])
	SHOTS.append(["halden_mid", {"t": "15", "at": "110,-22", "zoom": "60", "wearnow": "1"}])
	SHOTS.append(["truck_mill", {"t": "13", "at": "3492,-628", "zoom": "42", "wearnow": "1"}])
	SHOTS.append(["truck_dune", {"t": "10", "at": "1474,-2572", "zoom": "42", "wearnow": "1"}])
	super()


## frames are only drawn just before the picture (quicker here, where there is no graphics card); needs --fixed-fps 60
func _process(d):
	RenderingServer.render_loop_enabled = f < 3 or f > wait - 45
	return super(d)
