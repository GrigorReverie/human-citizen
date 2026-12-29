extends SceneTree
## Pixel valley stills: several places and hours, one scene each.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/pixel_valley_shots.gd -- out=/tmp/pv only=pad_dusk
var SHOTS := [
	["town_n", {"t": "15.5", "at": "104,-10"}],
	["town_o", {"t": "15.5", "at": "104,-10", "tdepth": "0"}],
	["door_new", {"t": "15.0", "at": "127,-42.5", "zoom": "26", "pos": "129.5,-48.06", "time_run": "0"}],
	["door_old", {"t": "15.0", "at": "127,-42.5", "zoom": "26", "pos": "129.5,-48.06", "time_run": "0", "tdepth": "0"}],
	["door_n2", {"t": "15.0", "at": "127,-42.5", "zoom": "26", "pos": "125.5,-61", "time_run": "0"}],
	["door_o2", {"t": "15.0", "at": "127,-42.5", "zoom": "26", "pos": "125.5,-61", "time_run": "0", "tdepth": "0"}],
	["rn_wide", {"t": "15.5", "at": "4900,-1100", "rain": "1", "raint": "90"}],
	["fg_wide", {"t": "7.2", "at": "4900,-1100", "fog": "1", "raint": "70"}],
	["st_wide", {"t": "15.5", "at": "-1700,1500", "storm": "1", "stormt": "80"}],
	["rn_town", {"t": "15.5", "at": "104,-10", "rain": "0", "raint": "80"}],
	["rn_clear", {"t": "15.5", "at": "104,-10"}],
	["rn_pour", {"t": "15.5", "at": "104,-10", "rain": "1", "raint": "110"}],
	["rn_night", {"t": "22.5", "at": "104,-10", "rain": "1", "raint": "100"}],
	["rn_close", {"t": "15.5", "at": "92,-4", "rain": "1", "raint": "90", "zoom": "16"}],
	["rn_creek", {"t": "15.5", "at": "260,238", "rain": "1", "raint": "125"}],
	["rn_creek_c", {"t": "15.5", "at": "260,238"}],
	["rn_forest", {"t": "15.5", "at": "1840,170", "rain": "0", "raint": "100"}],
	["rn_in", {"t": "15.5", "at": "140,-34.5", "rain": "1", "raint": "80"}],
	["rn_after", {"t": "17.5", "at": "104,-10", "rain": "0", "raint": "260"}],
	["rn_fly", {"t": "15.5", "at": "20,20", "rain": "1", "raint": "90", "fly": "1", "falt": "60"}],
	["fg_town", {"t": "7.2", "at": "104,-10", "fog": "1", "raint": "70"}],
	["fg_creek", {"t": "7.2", "at": "260,232", "fog": "1", "raint": "70"}],
	["fg_forest", {"t": "9", "at": "1840,170", "fog": "1", "raint": "70"}],
	["fg_night", {"t": "22.5", "at": "104,-10", "fog": "1", "raint": "70"}],
	["fg_fly", {"t": "7.2", "at": "400,120", "ship_at": "400,120", "fog": "1", "raint": "70", "fly": "1", "falt": "200"}],
	["st_close", {"t": "15.5", "at": "92,-4", "storm": "1", "stormt": "80", "zoom": "16"}],
	["st_close_c", {"t": "15.5", "at": "92,-4", "zoom": "16"}],
	["st_wall", {"t": "15.5", "at": "104,-10", "storm": "1", "stormt": "31"}],
	["st_heavy", {"t": "15.5", "at": "104,-10", "storm": "1", "stormt": "80"}],
	["st_light", {"t": "15.5", "at": "104,-10", "storm": "0", "stormt": "80"}],
	["st_black", {"t": "15.5", "at": "104,-10", "storm": "2", "stormt": "80"}],
	["st_night", {"t": "22.5", "at": "104,-10", "storm": "1", "stormt": "80"}],
	["st_clear", {"t": "15.5", "at": "104,-10"}],
	["st_in", {"t": "15.5", "at": "140,-34.5", "storm": "1", "stormt": "80"}],
	["st_fly", {"t": "15.5", "at": "20,20", "storm": "1", "stormt": "31", "fly": "1", "falt": "45"}],
	["st_fly_hi", {"t": "15.5", "at": "20,20", "storm": "1", "stormt": "60", "fly": "1", "falt": "250"}],
	["st_after", {"t": "15.5", "at": "104,-10", "storm": "1", "stormt": "215"}],
	["gem_pad", {"t": "16.5", "at": "-24,46", "zoom": "70"}],
	["gem_rocks", {"t": "16.5", "at": "-26,58", "zoom": "18"}],
	["gem_arch", {"t": "16.5", "at": "-258,-372", "zoom": "55"}],
	["cmp_pad_a", {"t": "17.2", "at": "-14,44"}],
	["cmp_pad_b", {"t": "17.2", "at": "-14,44", "clean": "1"}],
	["cmp_pad_c", {"t": "17.2", "at": "-14,44", "clean": "1", "fine": "2"}],
	["cmp_town_a", {"t": "17.2", "at": "84,-14"}],
	["cmp_town_b", {"t": "17.2", "at": "84,-14", "clean": "1"}],
	["cmp_town_c", {"t": "17.2", "at": "84,-14", "clean": "1", "fine": "2"}],
	["day_7_5", {"t": "7.5", "at": "-14,44", "clean": "1", "fine": "2"}],
	["day_12", {"t": "12", "at": "-14,44", "clean": "1", "fine": "2"}],
	["day_16_5", {"t": "16.5", "at": "-14,44", "clean": "1", "fine": "2"}],
	["day_19_3", {"t": "19.3", "at": "-14,44", "clean": "1", "fine": "2"}],
	["day_22_5", {"t": "22.5", "at": "-14,44", "clean": "1", "fine": "2"}],
	["wear_town_noon", {"t": "12", "at": "100,-22", "zoom": "60"}],
	["wear_town_night", {"t": "22.1", "at": "77,-15", "zoom": "50"}],
	["wear_town_noon_off", {"t": "12", "at": "100,-22", "zoom": "60", "wear": "0"}],
	["note_rocks_drive", {"t": "17.1", "at": "439,-337", "zoom": "50", "rover_at": "439,-337", "rover_h": "0.6", "drive": "1"}],
	["note_rocks_foot", {"t": "17.1", "at": "439,-337", "zoom": "50"}],
	["note_uphill_hl", {"t": "4.5", "at": "224,-262", "zoom": "52", "rover_at": "224,-262", "rover_h": "0.6", "drive": "1"}],
	["cave_out_day", {"t": "15", "at": "425,-40", "zoom": "60"}],
	["note_cave_lamp", {"t": "23.2", "at": "442,-78", "zoom": "16"}],
	["note_up_a", {"t": "4.5", "at": "249,-282", "zoom": "40", "rover_at": "249,-282", "rover_h": "1.5708", "drive": "1"}],
	["note_up_b", {"t": "4.5", "at": "249,-282", "zoom": "40", "rover_at": "249,-282", "rover_h": "4.7124", "drive": "1"}],
	["note_cave_off", {"t": "23.2", "at": "442,-78", "zoom": "16", "torchoff": "1"}],
	["note_cave_s", {"t": "23.2", "at": "442,-78", "zoom": "16", "face": "0,1"}],
	["ill_px", {"t": "15", "at": "104,-19", "zoom": "30", "face": "0.6,1"}],
	["ill_full", {"t": "15", "at": "104,-19", "zoom": "30", "face": "0.6,1", "pix": "0"}],
	["mid_v3", {"t": "15", "at": "104,-19", "zoom": "30", "face": "0.6,1"}],
	["mid_busy", {"t": "15", "at": "104,-19", "zoom": "30", "face": "0.6,1", "busy": "1"}],
	["dawn_4.8", {"t": "4.8", "at": "127,-11", "zoom": "30"}],
	["dawn_5.3", {"t": "5.3", "at": "127,-11", "zoom": "30"}],
	["dawn_5.6", {"t": "5.6", "at": "127,-11", "zoom": "30"}],
	["dawn_5.85", {"t": "5.85", "at": "127,-11", "zoom": "30"}],
	["dawn_5.95", {"t": "5.95", "at": "127,-11", "zoom": "30"}],
	["dawn_6.05", {"t": "6.05", "at": "127,-11", "zoom": "30"}],
	["dawn_6.3", {"t": "6.3", "at": "127,-11", "zoom": "30"}],
	["dawn_6.6", {"t": "6.6", "at": "127,-11", "zoom": "30"}],
	["dawn_7.0", {"t": "7.0", "at": "127,-11", "zoom": "30"}],
	["dawn_8.0", {"t": "8.0", "at": "127,-11", "zoom": "30"}],
	["dawn_19.8", {"t": "19.8", "at": "127,-11", "zoom": "30"}],
	["dawn_20.05", {"t": "20.05", "at": "127,-11", "zoom": "30"}],
	["dawn_20.2", {"t": "20.2", "at": "127,-11", "zoom": "30"}],
	["dawn_20.6", {"t": "20.6", "at": "127,-11", "zoom": "30"}],
	["mem_h", {"t": "6", "at": "157,-36", "zoom": "24"}],
	["outfit_armour", {"t": "16.5", "at": "-14,44", "zoom": "6", "outfit": "armour", "face": "-0.8,1"}],
	["outfit_hazmat", {"t": "16.5", "at": "-14,44", "zoom": "6", "outfit": "hazmat", "face": "-0.8,1"}],
	["outfit_none", {"t": "16.5", "at": "-14,44", "zoom": "6", "outfit": "clothes", "face": "-0.8,1"}],
	["outfit_suit", {"t": "16.5", "at": "-14,44", "zoom": "6", "outfit": "suit", "face": "-0.8,1"}],
	["note_cave_w", {"t": "23.2", "at": "442,-78", "zoom": "16", "face": "-1,0"}],
	["note_yard_0220", {"t": "2.33", "at": "160,-27", "zoom": "30"}],
	["note_pole_0005", {"t": "0.1", "at": "98,-18", "zoom": "30"}],
	["fr_a", {"t": "9.38", "at": "1372,-346", "rover_at": "1372,-346", "rover_h": "0.6", "drive": "1"}],
	["fr_b", {"t": "9.3", "at": "1355,-335", "rover_at": "1355,-335", "rover_h": "0.6", "drive": "1"}],
	["fr_c", {"t": "9.5", "at": "1390,-358", "rover_at": "1390,-358", "rover_h": "0.6", "drive": "1"}],
	["fr_b0", {"t": "9.3", "at": "1355,-335", "rover_at": "1355,-335", "rover_h": "0.6", "drive": "1", "rghost": "0", "fread": "0", "fspace": "0"}],
	["wreck_bump", {"t": "5.58", "at": "1065,-246", "view": "43"}],
	["fr_a_gem", {"t": "9.38", "at": "1372,-346", "rover_at": "1372,-346", "rover_h": "0.6", "drive": "1", "trees": "gem", "tlight": "0"}],
	["fr_walk", {"t": "9.38", "at": "1372,-346"}],
	["fr_walk_gem", {"t": "9.38", "at": "1372,-346", "trees": "gem"}],
	["fr_a_nf", {"t": "9.38", "at": "1372,-346", "rover_at": "1372,-346", "rover_h": "0.6", "drive": "1", "fread": "0"}],
	["air_fr_175", {"t": "14.4", "at": "1454,-255", "ship_at": "1454,-255", "fly": "1", "falt": "175"}],
	["air_fr_175_old", {"t": "14.4", "at": "1454,-255", "ship_at": "1454,-255", "fly": "1", "falt": "175", "farcano": "0"}],
	["riv_a", {"t": "9.8", "at": "1081,156", "zoom": "49", "time_run": "0"}],
	["riv_b", {"t": "9.8", "at": "1081,156", "zoom": "49", "time_run": "0", "shot_dt": "0.5"}],
	["shf_80_new", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "80"}],
	["shf_80_old", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "80", "shfade": "0"}],
	["shf_250_new", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "250"}],
	["shf_250_old", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "250", "shfade": "0"}],
	["shf_30_new", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "30"}],
	["shf_30_old", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "30", "shfade": "0"}],
	["shf_150_new", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "150"}],
	["shf_150_old", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "150", "shfade": "0"}],
	["shf_450_new", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "450"}],
	["shf_450_old", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "450", "shfade": "0"}],
	["shf_900_new", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "900"}],
	["shf_900_old", {"t": "12.5", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "900", "shfade": "0"}],
	["air_sand_160", {"t": "15.0", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "160"}],
	["air_sand_160_old", {"t": "15.0", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "160", "specks": "0"}],
	["air_sand_160_nosand", {"t": "15.0", "at": "1172,-142", "ship_at": "1172,-142", "fly": "1", "falt": "160", "sand": "0"}],
	["air_fr_high", {"t": "14.4", "at": "1454,-255", "ship_at": "1454,-255", "fly": "1", "falt": "120"}],
	["air_fr_high_old", {"t": "14.4", "at": "1454,-255", "ship_at": "1454,-255", "fly": "1", "falt": "120", "farcano": "0"}],
	["air_fr_mid", {"t": "12.3", "at": "1800,-200", "ship_at": "1800,-200", "fly": "1", "falt": "22"}],
	["air_fr_mid_gem", {"t": "12.3", "at": "1800,-200", "ship_at": "1800,-200", "fly": "1", "falt": "22", "trees": "gem", "tlight": "0"}],
	["dust_new", {"t": "10.5", "at": "160,-60", "zoom": "24", "rover_at": "120,-60", "rover_h": "0.0", "rgo": "220,-60", "pos": "158,-54"}],
	["dkgo_specks", {"t": "10.5", "at": "300,-40", "zoom": "40", "rover_at": "300,-40", "rover_h": "0.0", "rgo": "420,-40", "rfollow": "1", "pos": "296,-34"}],
	["beacon_day", {"t": "10.5", "at": "-30,60", "zoom": "18", "beacon": "-27,62", "pos": "-31,63"}],
	["beacon_night", {"t": "22.7", "at": "-30,60", "zoom": "18", "beacon": "-27,62", "pos": "-31,63"}],
	["beacon_day50", {"t": "10.5", "at": "-30,60", "zoom": "50", "beacon": "-27,62", "pos": "-31,63"}],
	["beacon_night50", {"t": "22.7", "at": "-30,60", "zoom": "50", "beacon": "-27,62", "pos": "-31,63"}],
	["sand_new", {"t": "7.0", "at": "1100,-25", "zoom": "70", "rover_at": "1100,-25", "rover_h": "0.0", "rgo": "1220,-25", "rfollow": "1", "pos": "1096,-19"}],
	["sand_old", {"t": "7.0", "at": "1100,-25", "zoom": "70", "rover_at": "1100,-25", "rover_h": "0.0", "rgo": "1220,-25", "rfollow": "1", "pos": "1096,-19", "sand": "clods"}],
	["sand_new30", {"t": "7.0", "at": "1100,-25", "zoom": "30", "rover_at": "1100,-25", "rover_h": "0.0", "rgo": "1220,-25", "rfollow": "1", "pos": "1096,-19"}],
	["sand_old30", {"t": "7.0", "at": "1100,-25", "zoom": "30", "rover_at": "1100,-25", "rover_h": "0.0", "rgo": "1220,-25", "rfollow": "1", "pos": "1096,-19", "sand": "clods"}],
	["dkgo_night", {"t": "22.7", "at": "300,-40", "zoom": "55", "rover_at": "300,-40", "rover_h": "0.0", "rgo": "420,-40", "rfollow": "1", "pos": "296,-34"}],
	["dkgo_day55", {"t": "10.5", "at": "300,-40", "zoom": "55", "rover_at": "300,-40", "rover_h": "0.0", "rgo": "420,-40", "rfollow": "1", "pos": "296,-34"}],
	["dkgo_clump", {"t": "10.5", "at": "300,-40", "zoom": "40", "rover_at": "300,-40", "rover_h": "0.0", "rgo": "420,-40", "rfollow": "1", "pos": "296,-34", "dust": "clump"}],
	["dk24_specks", {"t": "10.5", "at": "150,-58", "zoom": "24", "rover_at": "152,-62", "rover_h": "0.3", "rtrail": "1"}],
	["dk24_clump", {"t": "10.5", "at": "150,-58", "zoom": "24", "rover_at": "152,-62", "rover_h": "0.3", "rtrail": "1", "dust": "clump"}],
	["dk55_specks", {"t": "10.5", "at": "150,-58", "zoom": "55", "rover_at": "152,-62", "rover_h": "0.3", "rtrail": "1"}],
	["dk55_clump", {"t": "10.5", "at": "150,-58", "zoom": "55", "rover_at": "152,-62", "rover_h": "0.3", "rtrail": "1", "dust": "clump"}],
	["dust_old", {"t": "10.5", "at": "160,-60", "zoom": "24", "rover_at": "120,-60", "rover_h": "0.0", "rgo": "220,-60", "pos": "158,-54", "dustpx": "0", "ruts": "0"}],
	["ruts_new", {"t": "10.5", "at": "150,-58", "zoom": "22", "rover_at": "152,-62", "rover_h": "0.3", "rtrail": "1"}],
	["ruts_old", {"t": "10.5", "at": "150,-58", "zoom": "22", "rover_at": "152,-62", "rover_h": "0.3", "rtrail": "1", "dustpx": "0", "ruts": "0"}],
	["ruts_far", {"t": "10.5", "at": "150,-58", "zoom": "80", "rover_at": "152,-62", "rover_h": "0.3", "rtrail": "1"}],
	["ruts_far_old", {"t": "10.5", "at": "150,-58", "zoom": "80", "rover_at": "152,-62", "rover_h": "0.3", "rtrail": "1", "dustpx": "0", "ruts": "0"}],
	["fr_a0", {"t": "9.38", "at": "1372,-346", "rover_at": "1372,-346", "rover_h": "0.6", "drive": "1", "rghost": "0", "fread": "0", "fspace": "0"}],
	["air_fr1", {"t": "12.3", "at": "1800,-200", "ship_at": "1800,-200", "fly": "1", "falt": "45"}],
	["air_fr0", {"t": "12.3", "at": "1800,-200", "ship_at": "1800,-200", "fly": "1", "falt": "45", "canopy": "0", "fspace": "0", "fread": "0"}],
	["air_fr1l", {"t": "12.3", "at": "1800,-200", "ship_at": "1800,-200", "fly": "1", "falt": "45", "canopy": "0"}],
	["rover_close", {"t": "10", "at": "137,-13", "zoom": "14", "rover_at": "139,-12", "rover_h": "2.4"}],
	["rover_close_old", {"t": "10", "at": "137,-13", "zoom": "14", "rover_at": "139,-12", "rover_h": "2.4", "roverhd": "0"}],
	["rover_close30", {"t": "10", "at": "137,-13", "zoom": "30", "rover_at": "139,-12", "rover_h": "2.4"}],
	["note_rover_hl", {"t": "0.1", "at": "112,-16", "zoom": "30", "rover_at": "112,-16", "rover_h": "3.14159", "drive": "1"}],
	["note_rover_hl2", {"t": "0.1", "at": "178,-30", "zoom": "30", "rover_at": "178,-30", "rover_h": "3.14159", "drive": "1"}],
	["note_rover_pole", {"t": "0.1", "at": "137,-20", "zoom": "30", "rover_at": "137,-20", "rover_h": "3.14159", "drive": "1"}],
	["note_road_night", {"t": "0.1", "at": "121,-17", "zoom": "24", "face": "1,-0.4"}],
	["dbg_a", {"t": "0.1", "at": "101,-17", "zoom": "24", "face": "1,-0.4", "glowsh": "0"}],
	["dbg_b", {"t": "0.1", "at": "101,-17", "zoom": "24", "face": "1,-0.4", "torchoff": "1"}],
	["dbg_h1", {"t": "0.1", "at": "136,-19.1", "zoom": "40", "rover_at": "136,-19.1", "rover_h": "3.14159", "drive": "1"}],
	["dbg_h2", {"t": "0.1", "at": "126.6,-6", "zoom": "30", "rover_at": "126.6,-6", "rover_h": "1.5708", "drive": "1"}],
	["dbg_can1", {"t": "6", "at": "139,-39", "zoom": "24", "pos": "139,-39"}],
	["dbg_can2", {"t": "6", "at": "139,-39", "zoom": "24", "pos": "140.5,-40.5"}],
	["dbg_w1", {"t": "22.5", "at": "139,-39", "zoom": "24", "pos": "139,-39", "nohud2": "1"}],
	["dbg_w2", {"t": "22.5", "at": "139,-39", "zoom": "24", "pos": "139.37,-39.21", "nohud2": "1"}],
	["note_yard_0738", {"t": "7.63", "at": "170,-28", "zoom": "29"}],
	["note_yard_2030", {"t": "20.6", "at": "170,-28", "zoom": "29"}],
	["note_torch_0415", {"t": "4.25", "at": "494,-316", "zoom": "50"}],
	["anvil_close_1940", {"t": "19.67", "at": "409,-337", "ship_at": "409,-337", "zoom": "28"}],
	["anvil_close_2011", {"t": "20.18", "at": "411,-340", "ship_at": "409,-337", "zoom": "28"}],
	["anvil_close_2030", {"t": "20.5", "at": "405,-330", "ship_at": "409,-337", "zoom": "40"}],
	["anvil_ship_dusk", {"t": "19.8", "at": "395,-318", "ship_at": "409,-337", "zoom": "70"}],
	["anvil_ship_noon", {"t": "12", "at": "395,-318", "ship_at": "409,-337", "zoom": "70"}],
	["arch_noon", {"t": "12", "at": "-250,-395", "zoom": "60"}],
	["arch_eve", {"t": "18.4", "at": "-250,-395", "zoom": "60"}],
	["gem_mesa", {"t": "16.5", "at": "765,-405", "zoom": "120"}],
	["gem_balanced", {"t": "16.5", "at": "424,-322", "zoom": "36"}],
	["gem_cliff", {"t": "10", "at": "-18,40", "zoom": "40"}],
	["gem_forest", {"t": "12", "at": "1880,160", "zoom": "22"}],
	["fly_p0", {"t": "15", "fly": "1", "at": "-40,10", "falt": "150", "push": "0"}],
	["fly_g0", {"t": "15", "fly": "1", "at": "-40,10", "falt": "150", "grow": "0", "zoom": "90"}],
	["fly_alt20", {"t": "15", "fly": "1", "at": "-40,10", "falt": "20"}],
	["fly_alt150", {"t": "15", "fly": "1", "at": "-40,10", "falt": "150"}],
	["torch_tanks", {"t": "22.5", "at": "62,-6", "zoom": "40"}],
	["torch_rocks", {"t": "22.5", "at": "-40,60", "zoom": "40"}],
	["torch_close", {"t": "22.5", "at": "-40,60", "zoom": "18"}],
	["torch_close_creek", {"t": "22.5", "at": "250,226", "zoom": "18"}],
	["drama_noon", {"t": "12.5", "at": "-6,40", "zoom": "80"}],
	["drama_golden", {"t": "18.6", "at": "-6,40", "zoom": "80"}],
	["drama_forest", {"t": "12", "at": "1890,150", "zoom": "70"}],
	["drama_town", {"t": "17.6", "at": "100,-12", "zoom": "60"}],
	["drama_morning", {"t": "7.6", "at": "-6,40", "zoom": "80"}],
	["folk_cantina", {"t": "17.2", "at": "128,-24", "zoom": "26"}],
	["folk_road", {"t": "10", "at": "100,-18", "zoom": "40"}],
	["folk_road_off", {"t": "10", "at": "100,-18", "zoom": "40", "folk": "0"}],
	["folk_near", {"t": "13", "at": "141,-27", "zoom": "14"}],
	["folk_dusk", {"t": "19.8", "at": "128,-24", "zoom": "30"}],
	["walkin_cantina", {"t": "15", "at": "139,-37", "zoom": "30"}],
	["walkin_cantina_night", {"t": "22", "at": "139,-37", "zoom": "30"}],
	["walkin_office", {"t": "11", "at": "76,-31.5", "zoom": "30"}],
	["walkin_cabin", {"t": "18.5", "at": "150.5,-1", "zoom": "30"}],
	["walkin_hab", {"t": "13", "at": "59,-30.5", "zoom": "30"}],
	["walkin_store", {"t": "10", "at": "126,-52", "zoom": "30"}],
	["walkin_conthome", {"t": "21", "at": "135,-1.4", "zoom": "24"}],
	["walkin_garage_dawn", {"t": "5.97", "at": "157,-36", "zoom": "24"}],
	["walkin_garage_noon", {"t": "12", "at": "157,-36", "zoom": "24"}],
	["walkin_garage", {"t": "14", "at": "156,-37", "zoom": "30"}],
	["ghost_cabin", {"t": "7.5", "at": "153,-8.5", "zoom": "50"}],
	["ghost_cabin_close", {"t": "15", "at": "153,-8.5", "zoom": "20"}],
	["ghost_tree", {"t": "12", "at": "1890,128", "zoom": "30"}],
	["note_cave_floor", {"t": "0.95", "at": "428,-58", "zoom": "41"}],
	["note_cave_floor16", {"t": "0.95", "at": "428,-58", "zoom": "20"}],
	["note_cave_w2", {"t": "0.95", "at": "428,-58", "zoom": "20", "face": "-1,0"}],
	["note_cave_n2", {"t": "0.95", "at": "428,-58", "zoom": "20", "face": "0,-1"}],
	["note_cave_end", {"t": "2.5", "at": "440,-58", "zoom": "41"}],
	["note_cave_rf", {"t": "2.5", "at": "438,-60", "zoom": "20"}],
	["note_cave_rf2", {"t": "2.5", "at": "440,-58", "zoom": "41"}],
	["cave_day", {"t": "15", "at": "418,-41", "zoom": "44"}],
	["cave_dusk", {"t": "19.4", "at": "418,-41", "zoom": "44"}],
	["cave_slot_night", {"t": "22.5", "at": "426,-51", "zoom": "40"}],
	["cave_in", {"t": "14", "at": "430,-63", "zoom": "34"}],
	["cave_in_back", {"t": "14", "at": "420,-76", "zoom": "30"}],
	["cave8_gallery", {"t": "14", "at": "434.5,-84.5", "zoom": "34"}],
	["cave8_hall", {"t": "14", "at": "447,-90.2", "zoom": "30"}],
	["cave8_hidden", {"t": "14", "at": "421.5,-91.5", "zoom": "28"}],
	["cave8_scree", {"t": "14", "at": "450.5,-80", "zoom": "30"}],
	["walkin_dome", {"t": "13", "at": "97,-39", "zoom": "28"}],
	["walkin_dome_night", {"t": "22.5", "at": "97,-39", "zoom": "28"}],
	["walkin_shed", {"t": "15", "at": "116,-36", "zoom": "28"}],
	["walkin_greenhouse", {"t": "10", "at": "83,-52", "zoom": "26"}],
	["walkin_greenhouse_night", {"t": "21.5", "at": "83,-52", "zoom": "26"}],
	["town_north", {"t": "17.6", "at": "92,-47", "zoom": "46"}],
	["town_north_night", {"t": "21.8", "at": "92,-47", "zoom": "46"}],
	["town_market", {"t": "17.4", "at": "103,-17", "zoom": "36"}],
	["town_west", {"t": "10", "at": "64,-30", "zoom": "50"}],
	["town_east_dusk", {"t": "19.7", "at": "150,-24", "zoom": "44"}],
	["walkin_out", {"t": "15", "at": "139,-30", "zoom": "30"}],
	["halden_day", {"t": "11", "at": "100,-12", "zoom": "80"}],
	["life_garage", {"t": "17.5", "at": "158,-30", "zoom": "36"}],
	["life_yard", {"t": "18.6", "at": "140,-2", "zoom": "36"}],
	["life_cantina", {"t": "10.5", "at": "120,-20", "zoom": "34"}],
	["life_pump", {"t": "20.2", "at": "52,-12", "zoom": "36"}],
	["forest_camp", {"t": "17.5", "at": "1840,200", "zoom": "40"}],
	["forest_night", {"t": "22.5", "at": "1840,200", "zoom": "40"}],
	["forest_stand", {"t": "9.5", "at": "1886,104", "zoom": "36"}],
	["wreck_site", {"t": "16.5", "at": "1080,-255", "zoom": "110"}],
	["wreck_recorder", {"t": "15.5", "at": "1086,-238", "zoom": "40"}],
	["ruins_day", {"t": "16.0", "at": "575,-18", "zoom": "55"}],
	["ruins_night", {"t": "22.5", "at": "575,-18", "zoom": "45"}],
	["creek_pool", {"t": "16.0", "at": "-560,206", "zoom": "40"}],
	["creek_stones", {"t": "16.0", "at": "-538,212", "zoom": "36"}],
	["camp_ruins", {"t": "20.8", "at": "553,0", "zoom": "36"}],
	["forest_fallen", {"t": "15.5", "at": "1700,72", "zoom": "40"}],
	["forest_nest", {"t": "9.0", "at": "2000,150", "zoom": "40"}],
	["infra_town", {"t": "19.8", "at": "200,0", "zoom": "60"}],
	["infra_relay", {"t": "21.5", "at": "-150,-36", "zoom": "40"}],
	["flora_creek", {"t": "17.5", "at": "470,250", "zoom": "45"}],
	["flora_flats", {"t": "10.0", "at": "230,80", "zoom": "40"}],
	["veh_yard", {"t": "16.0", "at": "170,-40", "zoom": "40"}],
	["veh_yard_night", {"t": "21.5", "at": "170,-42", "zoom": "40"}],
	["veh_bike", {"t": "11.0", "at": "146,-26", "zoom": "26"}],
	["veh_shell", {"t": "17.5", "at": "300,62", "zoom": "26"}],
	["cav_grotto", {"t": "15.0", "at": "432,-40", "zoom": "40"}],
	["cav_grotto_night", {"t": "22.0", "at": "432,-40", "zoom": "40"}],
	["cav_ruins", {"t": "10.0", "at": "595,-38", "zoom": "30"}],
	["cav_bones", {"t": "17.0", "at": "700,42", "zoom": "26"}],
	["mkt_day", {"t": "10.5", "at": "46,-26", "zoom": "36"}],
	["mkt_night", {"t": "21.0", "at": "46,-26", "zoom": "36"}],
	["farm_corner", {"t": "9.0", "at": "119,32", "zoom": "40"}],
	["farm_day", {"t": "9.0", "at": "100,20", "zoom": "50"}],
	["farm_dusk", {"t": "18.6", "at": "100,20", "zoom": "50"}],
	["sec_tower", {"t": "16.0", "at": "36,-40", "zoom": "40"}],
	["sec_yard_night", {"t": "22.0", "at": "178,-44", "zoom": "40"}],
	["sign_flats", {"t": "17.0", "at": "420,112", "zoom": "30"}],
	["sign_den", {"t": "15.0", "at": "466,-78", "zoom": "30"}],
	["ship_pad", {"t": "16.0", "at": "-12,10", "zoom": "80"}],
	["street_day", {"t": "10.0", "at": "100,-20", "zoom": "45"}],
	["street_night", {"t": "21.5", "at": "62,-20", "zoom": "40"}],
	["gnd_creek", {"t": "16.5", "at": "138,258", "zoom": "50"}],
	["gnd_ruins", {"t": "11.0", "at": "575,0", "zoom": "50"}],
	["gnd_salt", {"t": "9.0", "at": "-310,-85", "zoom": "55"}],
	["cny_shelter", {"t": "17.0", "at": "-58,-134", "zoom": "40"}],
	["cny_panel", {"t": "10.0", "at": "162,-139", "zoom": "35"}],
	["cny_window", {"t": "18.0", "at": "758,-150", "zoom": "45"}],
	["cny_ladder", {"t": "9.5", "at": "898,-166", "zoom": "40"}],
	["rel_hatch", {"t": "16.0", "at": "224,38", "zoom": "35"}],
	["rel_graves", {"t": "18.5", "at": "612,-46", "zoom": "35"}],
	["rel_ring", {"t": "10.0", "at": "880,48", "zoom": "40"}],
	["rel_pylon", {"t": "20.0", "at": "-254,62", "zoom": "40"}],
	["pen_day", {"t": "15.5", "at": "136,24", "zoom": "40"}],
	["geo_mushroom", {"t": "17.5", "at": "206,-88", "zoom": "35"}],
	["geo_log", {"t": "10.5", "at": "480,154", "zoom": "35"}],
	["yards_day", {"t": "16.0", "at": "146,6", "zoom": "40"}],
	["wd_logging", {"t": "15.0", "at": "1424,46", "zoom": "40"}],
	["wd_blind", {"t": "12.0", "at": "1562,64", "zoom": "35"}],
	["wd_hollow", {"t": "11.0", "at": "1813,57", "zoom": "35"}],
	["wreck_sos", {"t": "10.0", "at": "1082,-214", "zoom": "45"}],
	["wreck_furrow", {"t": "16.5", "at": "1030,-250", "zoom": "50"}],
	["trl_shrine", {"t": "17.5", "at": "698,166", "zoom": "30"}],
	["trl_cart", {"t": "11.0", "at": "618,171", "zoom": "30"}],
	["sf_camp", {"t": "15.0", "at": "-322,-96", "zoom": "60"}],
	["sf_pillar", {"t": "17.6", "at": "-262,-134", "zoom": "22"}],
	["sf_survey", {"t": "9.0", "at": "-415,-67", "zoom": "18"}],
	["pd2_south", {"t": "15.5", "at": "-14,24", "zoom": "45"}],
	["pd2_east", {"t": "18.6", "at": "40,0", "zoom": "45"}],
	["ck_washing", {"t": "10.5", "at": "118,243", "zoom": "18"}],
	["ck_fisher", {"t": "16.0", "at": "387,244", "zoom": "26"}],
	["ck_raft", {"t": "11.0", "at": "452,262", "zoom": "18"}],
	["ck_weir", {"t": "12.0", "at": "596,266", "zoom": "18"}],
	["gnd_camp", {"t": "20.5", "at": "296,62", "zoom": "35"}],
	["nature_chimneys", {"t": "17.0", "at": "300,-150", "zoom": "50"}],
	["halden_dusk", {"t": "19.6", "at": "100,-12", "zoom": "80"}],
	["halden_night", {"t": "22", "at": "100,-12", "zoom": "80"}],
	["halden_close", {"t": "19.8", "at": "80,-22", "zoom": "40"}],
	["pad_night_ship", {"t": "21.5", "at": "-6,40", "zoom": "70"}],
	["grass_day", {"t": "10.5", "at": "1899,154", "zoom": "50"}],
	["grass_close", {"t": "16.5", "at": "1905,140", "zoom": "24"}],
	["grass_night", {"t": "3.4", "at": "1899,154", "zoom": "50"}],
	["grass_z12", {"t": "10.5", "at": "1899,154", "zoom": "12"}],
	["grass_edge", {"t": "10.5", "at": "1898,170", "zoom": "14"}],
	["clearing_pxp", {"t": "19.3", "at": "1885,150", "zoom": "60", "pxp": "1"}],
	["clearing_nop", {"t": "19.3", "at": "1885,150", "zoom": "60"}],
	["halden_morning", {"t": "8.5", "at": "84,-20", "zoom": "45"}],
	["halden_noon", {"t": "13", "at": "84,-20", "zoom": "45"}],
	["pad_dusk", {"t": "19.3", "at": "-6,40"}],
	["pad_dusk_wide", {"t": "19.3", "at": "-6,40", "zoom": "110"}],
	["pad_night", {"t": "21.5", "at": "-6,40", "zoom": "70"}],
	["pad_dusk_ns", {"t": "19.3", "at": "-6,40", "shadows": "0"}],
	["wreck_wide", {"t": "15", "at": "1070,-275", "zoom": "90"}],
	["behind_trees", {"t": "15", "at": "1885,192", "zoom": "40"}],
	["pad_center", {"t": "15", "at": "0,0", "zoom": "100", "hud": "0"}],
	["pad_day", {"t": "11", "at": "-6,40"}],
	["water_day", {"t": "11", "at": "300,240", "zoom": "30"}],
	["water_dusk", {"t": "19.4", "at": "300,240", "zoom": "30"}],
	["water_forest", {"t": "16", "at": "1820,200", "zoom": "34"}],
	["creek_day", {"t": "9.5", "at": "300,236", "zoom": "45"}],
	["cave_night", {"t": "22", "at": "520,236"}],
	["wreck_dusk", {"t": "18.8", "at": "1060,-240", "zoom": "40"}],
	["clearing_dusk", {"t": "19.6", "at": "1890,150", "zoom": "80"}],
	["camp_night", {"t": "22.5", "at": "1899,155", "zoom": "22"}],
	["herd_pad", {"t": "17.6", "zoom": "50"}],
	["start", {"t": "19.3"}],
	["herd_creek", {"t": "9.5", "at": "196,190", "zoom": "40"}],
	["herd_close", {"t": "18.6", "at": "-66,38", "zoom": "26"}],
	["crows_wreck", {"t": "16", "at": "1060,-250", "zoom": "120"}],
	["thin_foot_a", {"t": "15", "at": "1880,160", "zoom": "40", "fthin": "0"}],
	["thin_foot_b", {"t": "15", "at": "1880,160", "zoom": "40"}],
	["thin_foot2_a", {"t": "10", "at": "1760,40", "zoom": "40", "fthin": "0"}],
	["thin_foot2_b", {"t": "10", "at": "1760,40", "zoom": "40"}],
	["thin_air_a", {"t": "15", "fly": "1", "at": "1880,150", "ship_at": "1880,150", "falt": "130", "fthin": "0"}],
	["thin_air_b", {"t": "15", "fly": "1", "at": "1880,150", "ship_at": "1880,150", "falt": "130"}],
	["thin_low_a", {"t": "15", "fly": "1", "at": "1880,150", "ship_at": "1880,150", "falt": "45", "fthin": "0"}],
	["thin_low_b", {"t": "15", "fly": "1", "at": "1880,150", "ship_at": "1880,150", "falt": "45"}],
	["fly_forest130", {"t": "15", "fly": "1", "at": "1900,150", "ship_at": "1900,150", "falt": "130"}],
	["fly_forest0", {"t": "15", "fly": "1", "at": "1830,200", "ship_at": "1830,200", "falt": "28", "zoom": "60"}],
	["fly_forest1", {"t": "15", "fly": "1", "at": "1833,202", "ship_at": "1833,202", "falt": "28", "zoom": "60"}],
	["fly_forest2", {"t": "15", "fly": "1", "at": "1836,204", "ship_at": "1836,204", "falt": "28", "zoom": "60"}],
	["fly_forest3", {"t": "15", "fly": "1", "at": "1839,206", "ship_at": "1839,206", "falt": "28", "zoom": "60"}],
	["fly_forest4", {"t": "15", "fly": "1", "at": "1842,208", "ship_at": "1842,208", "falt": "28", "zoom": "60"}],
	["psh_day", {"t": "15", "at": "-25,44", "zoom": "20"}],
	["psh_dusk", {"t": "19.3", "at": "-25,44", "zoom": "20"}],
	["psh_night", {"t": "21.5", "at": "110,-25", "zoom": "24"}],
	["psh_town", {"t": "9.5", "at": "120,-30", "zoom": "30"}],
	["psh_herd", {"t": "16.5", "at": "-42,58", "zoom": "40", "pos": "-42,58"}],
	["psh_herd_day", {"t": "11", "at": "-42,58", "zoom": "40", "pos": "-42,58"}],
	["aud_day", {"t": "12", "at": "108,-29", "zoom": "50"}],
	["aud_close", {"t": "12", "at": "118,-34", "zoom": "22"}],
	["aud_pan", {"t": "12", "at": "122,-12", "zoom": "24"}],
	["aud_pan_old", {"t": "12", "at": "122,-12", "zoom": "24", "hfold": "1"}],
	["helm_suit", {"t": "15", "at": "-16,31.6", "zoom": "8", "pos": "-16,31.6", "outfit": "suit_helm"}],
	["helm_armour", {"t": "15", "at": "-16,31.6", "zoom": "8", "pos": "-16,31.6", "outfit": "armour_helm"}],
	["helm_hazmat", {"t": "15", "at": "-16,31.6", "zoom": "8", "pos": "-16,31.6", "outfit": "hazmat_helm"}],
	["top_armour", {"t": "16.5", "at": "-14,44", "zoom": "6", "outfit": "armour_top", "face": "-0.8,1"}],
	["top_suit", {"t": "16.5", "at": "-14,44", "zoom": "6", "outfit": "suit_top", "face": "-0.8,1"}],
	["top_hazmat", {"t": "16.5", "at": "-14,44", "zoom": "6", "outfit": "hazmat_top", "face": "-0.8,1"}],
	["crew_pad", {"t": "15", "at": "-16,31.6", "zoom": "11", "pos": "-16,31.6"}],
	["crew_pad_dusk", {"t": "18.6", "at": "-16,31.6", "zoom": "11", "pos": "-16,31.6"}],
	["ppw_8", {"t": "16.5", "at": "160,-27", "zoom": "30", "pos": "160,-27"}],
	["ppw_10", {"t": "8.5", "at": "160,-27", "zoom": "30", "pos": "160,-27", "pdoors": "1"}],
	["ppw_16", {"t": "8.5", "at": "158,-31.2", "zoom": "11", "pos": "158,-31.2", "face": "158,-20", "pdoors": "1"}],
	["ppw_18", {"t": "8.5", "at": "158,-31.2", "zoom": "11", "pos": "158,-31.2", "face": "158,-20", "ppsh": "0"}],
	["ppa1", {"t": "8.5", "at": "151,-32.6", "zoom": "11", "pos": "151,-32.6", "face": "151,-20", "ppsh": "1", "pdoors": "1"}],
	["ppa0", {"t": "8.5", "at": "151,-32.6", "zoom": "11", "pos": "151,-32.6", "face": "151,-20", "ppsh": "0", "pdoors": "1"}],
	["ppb1", {"t": "10.5", "at": "151,-32.6", "zoom": "11", "pos": "151,-32.6", "face": "151,-20", "ppsh": "1", "pdoors": "1"}],
	["ppb0", {"t": "10.5", "at": "151,-32.6", "zoom": "11", "pos": "151,-32.6", "face": "151,-20", "ppsh": "0", "pdoors": "1"}],
	["ppc1", {"t": "14", "at": "151,-32.6", "zoom": "11", "pos": "151,-32.6", "face": "151,-20", "ppsh": "1", "pdoors": "1"}],
	["ppc0", {"t": "14", "at": "151,-32.6", "zoom": "11", "pos": "151,-32.6", "face": "151,-20", "ppsh": "0", "pdoors": "1"}],
	["ppd", {"t": "17", "at": "149,-30.5", "zoom": "14", "pos": "149,-30.5", "face": "140,-20", "pdoors": "1"}],
	["ppe", {"t": "17", "at": "146,-29", "zoom": "14", "pos": "146,-29", "face": "140,-20", "pdoors": "1"}],
	["ppf", {"t": "17", "at": "163,-30.5", "zoom": "14", "pos": "163,-30.5", "face": "140,-20", "pdoors": "1"}],
	["ppg1", {"t": "17", "at": "150.2,-31.0", "zoom": "10", "pos": "150.2,-31.0", "face": "140,-20", "ppsh": "1"}],
	["ppg0", {"t": "17", "at": "150.2,-31.0", "zoom": "10", "pos": "150.2,-31.0", "face": "140,-20", "ppsh": "0"}],
	["pph1", {"t": "17", "at": "150.8,-31.3", "zoom": "10", "pos": "150.8,-31.3", "face": "140,-20", "ppsh": "1"}],
	["pph0", {"t": "17", "at": "150.8,-31.3", "zoom": "10", "pos": "150.8,-31.3", "face": "140,-20", "ppsh": "0"}],
	["ppi1", {"t": "17.3", "at": "153,-32.1", "zoom": "10", "pos": "153,-32.1", "face": "150,-20", "ppsh": "1"}],
	["ppi0", {"t": "17.3", "at": "153,-32.1", "zoom": "10", "pos": "153,-32.1", "face": "150,-20", "ppsh": "0"}],
	["ppj1", {"t": "17.3", "at": "158.5,-31.9", "zoom": "10", "pos": "158.5,-31.9", "face": "150,-20", "ppsh": "1"}],
	["ppj0", {"t": "17.3", "at": "158.5,-31.9", "zoom": "10", "pos": "158.5,-31.9", "face": "150,-20", "ppsh": "0"}],
	["ppk1", {"t": "17.6", "at": "155.2,-31.2", "zoom": "7", "pos": "155.2,-31.2", "face": "150,-20", "ppsh": "1"}],
	["ppk0", {"t": "17.6", "at": "155.2,-31.2", "zoom": "7", "pos": "155.2,-31.2", "face": "150,-20", "ppsh": "0"}],
	["ppl1", {"t": "17.6", "at": "155.2,-30.6", "zoom": "7", "pos": "155.2,-30.6", "face": "150,-20", "ppsh": "1"}],
	["ppl0", {"t": "17.6", "at": "155.2,-30.6", "zoom": "7", "pos": "155.2,-30.6", "face": "150,-20", "ppsh": "0"}],
	["ppm1", {"t": "17.6", "at": "156.8,-31.0", "zoom": "7", "pos": "156.8,-31.0", "face": "150,-20", "ppsh": "1"}],
	["ppm0", {"t": "17.6", "at": "156.8,-31.0", "zoom": "7", "pos": "156.8,-31.0", "face": "150,-20", "ppsh": "0"}],
	["ppn1", {"t": "17.6", "at": "157.4,-31.3", "zoom": "7", "pos": "157.4,-31.3", "face": "150,-20", "ppsh": "1"}],
	["ppn0", {"t": "17.6", "at": "157.4,-31.3", "zoom": "7", "pos": "157.4,-31.3", "face": "150,-20", "ppsh": "0"}],
	["ppo1", {"t": "17.6", "at": "157.7,-31.6", "zoom": "7", "pos": "157.7,-31.6", "face": "150,-20", "ppsh": "1"}],
	["ppo0", {"t": "17.6", "at": "157.7,-31.6", "zoom": "7", "pos": "157.7,-31.6", "face": "150,-20", "ppsh": "0"}],
	["ppq1", {"t": "17.6", "at": "157.3,-31.9", "zoom": "7", "pos": "157.3,-31.9", "face": "150,-20", "ppsh": "1"}],
	["ppq0", {"t": "17.6", "at": "157.3,-31.9", "zoom": "7", "pos": "157.3,-31.9", "face": "150,-20", "ppsh": "0"}],
	["ppr1", {"t": "18.0", "at": "156.6,-30.4", "zoom": "8", "pos": "156.6,-30.4", "face": "150,-20", "ppsh": "1"}],
	["ppr0", {"t": "18.0", "at": "156.6,-30.4", "zoom": "8", "pos": "156.6,-30.4", "face": "150,-20", "ppsh": "0"}],
	["pps1", {"t": "18.2", "at": "156.2,-29.8", "zoom": "8", "pos": "156.2,-29.8", "face": "150,-20", "ppsh": "1"}],
	["pps0", {"t": "18.2", "at": "156.2,-29.8", "zoom": "8", "pos": "156.2,-29.8", "face": "150,-20", "ppsh": "0"}],
	["ppwide", {"t": "17.6", "at": "174,-39", "zoom": "16", "pos": "171.8,-38.2", "face": "160,-30"}],
	["ppt1", {"t": "18.2", "at": "169.5,-37.2", "zoom": "9", "pos": "169.5,-37.2", "face": "160,-30", "ppsh": "1"}],
	["ppt0", {"t": "18.2", "at": "169.5,-37.2", "zoom": "9", "pos": "169.5,-37.2", "face": "160,-30", "ppsh": "0"}],
	["ppu1", {"t": "18.0", "at": "170.2,-37.6", "zoom": "9", "pos": "170.2,-37.6", "face": "160,-30", "ppsh": "1"}],
	["ppu0", {"t": "18.0", "at": "170.2,-37.6", "zoom": "9", "pos": "170.2,-37.6", "face": "160,-30", "ppsh": "0"}],
	["ppv1", {"t": "17.8", "at": "61,118", "zoom": "10", "pos": "59.6,120.0", "face": "50,130", "ppsh": "1", "props": "town_shed@62,118"}],
	["ppv0", {"t": "17.8", "at": "61,118", "zoom": "10", "pos": "59.6,120.0", "face": "50,130", "ppsh": "0", "props": "town_shed@62,118"}],
	["ppw1", {"t": "17.8", "at": "61,118", "zoom": "10", "pos": "59.4,120.2", "face": "50,130", "ppsh": "1", "props": "veh_container@62,118"}],
	["ppw0", {"t": "17.8", "at": "61,118", "zoom": "10", "pos": "59.4,120.2", "face": "50,130", "ppsh": "0", "props": "veh_container@62,118"}],
	["arch_new_16.5", {"t": "16.5", "at": "-266,-372", "zoom": "55", "pos": "-266,-372"}],
	["arch_old_16.5", {"t": "16.5", "at": "-266,-372", "zoom": "55", "pos": "-266,-372", "under": "0", "archdome": "1"}],
	["arch_new_9", {"t": "9", "at": "-266,-372", "zoom": "55", "pos": "-266,-372", "hfdump": "1"}],
	["arch_old_9", {"t": "9", "at": "-266,-372", "zoom": "55", "pos": "-266,-372", "under": "0", "archdome": "1"}],
	["stall1", {"t": "16.8", "at": "62,119", "zoom": "16", "pos": "61,121", "props": "mkt_stall_fruit@62,118;mkt_shade_seats@68,113;mkt_stall_tools@56,124", "under": "1"}],
	["stall0", {"t": "16.8", "at": "62,119", "zoom": "16", "pos": "61,121", "props": "mkt_stall_fruit@62,118;mkt_shade_seats@68,113;mkt_stall_tools@56,124", "under": "0"}],
	["n_dune", {"t": "6", "at": "1,66", "zoom": "30", "pos": "1,66"}],
	["n_bldg", {"t": "17.83", "at": "113,-30", "zoom": "24", "pos": "113,-30"}],
	["n_rack", {"t": "16.1", "at": "86,-21", "zoom": "14", "pos": "86,-21"}],
	["crew_pad_np", {"t": "15", "at": "-16,31.6", "zoom": "11", "pos": "-16,31.6", "ppsh": "0"}],
	["crew_night", {"t": "22.5", "at": "-16,31.6", "zoom": "24", "pos": "-16,31.6"}],
	["bridge_walk", {"t": "9", "at": "1833,206", "zoom": "14", "pos": "1833,206"}],
	["n_forest", {"t": "7.55", "at": "1845,191", "zoom": "50", "pos": "1845,191"}],
	["sand1", {"t": "8.2", "at": "30,52", "zoom": "12", "pos": "30,52", "steps": "1"}],
	["sand0", {"t": "8.2", "at": "30,52", "zoom": "12", "pos": "30,52", "steps": "1", "sand": "0"}],
	["sandw1", {"t": "8.2", "at": "30,52", "zoom": "30", "pos": "30,52", "steps": "1"}],
	["sandw0", {"t": "8.2", "at": "30,52", "zoom": "30", "pos": "30,52", "steps": "1", "sand": "0"}],
	["sand_grass", {"t": "9", "at": "1895,140", "zoom": "12", "pos": "1895,140", "steps": "1"}],
	["sand_bank", {"t": "9", "at": "1826,214", "zoom": "12", "pos": "1826,214", "steps": "1"}],
	["small_sh", {"t": "16.0", "at": "86,-24", "zoom": "18", "pos": "84,-18"}],
	["small_desert", {"t": "16.0", "at": "-60,90", "zoom": "18", "pos": "-60,90"}],
	["gun_aim", {"t": "15", "at": "-16,31.6", "zoom": "9", "pos": "-16,31.6", "gun": "aim"}],
	["n_ghostsh", {"t": "1.15", "at": "70,-24", "zoom": "26", "pos": "70,-24"}],
	["n_ghostsh2", {"t": "1.15", "at": "70,-24", "zoom": "26", "pos": "70,-24", "ppsh": "0"}],
	["n_ghostsh3", {"t": "1.15", "at": "70,-24", "zoom": "26", "pos": "70,-24", "folk": "0"}],
	["rover_sun", {"t": "16.5", "at": "-12,38", "zoom": "18", "pos": "-12,38"}],
	["rover_sun2", {"t": "10", "at": "-12,38", "zoom": "18", "pos": "-12,38"}],
	["fly_low", {"t": "17", "fly": "1", "at": "-40,10"}],
	["fly_low_3d", {"t": "17", "fly": "1", "at": "-40,10", "ship3d": "1"}],
	["fly_low_parts", {"t": "17", "fly": "1", "at": "-40,10", "merge": "0"}],
	["fly_dusk", {"t": "19.4", "fly": "1", "at": "-40,10", "zoom": "40"}],
	["fly_dusk_noship", {"t": "19.4", "fly": "1", "at": "-40,10", "zoom": "40", "shiphide": "1"}],
	["fly_wide", {"t": "15", "fly": "1", "at": "-40,10", "zoom": "120"}],
	["fly_dusk_parts", {"t": "19.4", "fly": "1", "at": "-40,10", "zoom": "40", "merge": "0"}],
	["tod_06", {"t": "6.3", "at": "-20,30", "zoom": "70"}],
	["tod_09", {"t": "9", "at": "-20,30", "zoom": "70"}],
	["tod_13", {"t": "13", "at": "-20,30", "zoom": "70"}],
	["tod_17", {"t": "17.5", "at": "-20,30", "zoom": "70"}],
	["tod_19", {"t": "19.3", "at": "-20,30", "zoom": "70"}],
	["tod_20", {"t": "20.4", "at": "-20,30", "zoom": "70"}],
	["tod_23", {"t": "23", "at": "-20,30", "zoom": "70"}],
	["valley_high", {"t": "16", "at": "400,0", "zoom": "170"}],
]
var out := "/tmp/pv"
var only := ""
var hide_hud := false
var wait := 90
var i := -1
var f := 0
var main: Node
var stats := []

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			only = a.substr(5)
		if a == "nohud":
			hide_hud = true
		if a.begins_with("wait="):
			wait = int(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out)
	_next()

func _next():
	if main:
		main.queue_free()
		main = null
	i += 1
	while i < SHOTS.size() and only != "" and not (SHOTS[i][0] in only.split(",")):
		i += 1
	if i >= SHOTS.size():
		for s in stats:
			print(s)
		quit()
		return
	var o: Dictionary = SHOTS[i][1].duplicate()
	o["time_run"] = "0"
	if hide_hud:
		o["hud"] = "0"
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0

func _process(_d):
	if main == null:
		return false
	f += 1
	# only the first frames and the last ones before the picture are drawn (needs --fixed-fps 30; the hf bakes need a few)
	RenderingServer.render_loop_enabled = f < 6 or f > wait - 24
	if f == wait - 30:
		main.set_meta("seq0", main.hf._seq)
		main.set_meta("mb0", main.hf.mask_bakes)
	if SHOTS[i][1].has("face") and f > 5 and f < wait:
		var fc: PackedStringArray = str(SHOTS[i][1]["face"]).split(",")
		main.captain.facing = Vector2(float(fc[0]), float(fc[1])).normalized()
		if main.get("cs") != null:
			main.cs.facing = main.captain.facing
	if SHOTS[i][1].has("pos") and f > 5:
		var pc: PackedStringArray = str(SHOTS[i][1]["pos"]).split(",")
		main.captain.global_position = Vector3(float(pc[0]), main.captain.global_position.y, float(pc[1]))
	if SHOTS[i][1].get("pix", "") == "0":      # full resolution: hold the scale against the quality governor
		root.scaling_3d_scale = 1.0
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if SHOTS[i][1].has("outfit") and f > 3 and main.get("cs") != null:
		main.cs.set_meta("outfit", SHOTS[i][1]["outfit"])
	if SHOTS[i][1].get("torchoff", "") == "1" and f > 5:
		main.set("torch_off", true)
	if f == 8 and SHOTS[i][1].has("rtrail") and main.rover:    # dust + ruts stills: dust kicked up, ruts laid behind her
		main.rover.set_meta("dust_test", true)
		var rp: Vector3 = main.rover.position
		var hd: float = main.rover.heading
		var bt := Basis(Vector3.UP, hd)
		var fw := bt * Vector3(1, 0, 0)
		var newr: bool = SHOTS[i][1].get("ruts", "1") != "0"
		for k in 120:
			var c := rp - fw * (3.0 + k * 0.18) + bt * Vector3(0, 0, sin(k * 0.04) * 1.2)
			for side in [-1.12, 1.12]:
				for fwd in [-1.45, 1.45]:
					var pw := c + bt * Vector3(fwd, 0, side)
					if newr:
						main.trail.tyre(Vector2(pw.x, pw.z), Vector2(fw.x, fw.z), 0.42, 0.9)
					else:
						main.trail.track(Vector2(pw.x, pw.z), 0.42, 0.9)
		# a grazer walked across, and the captain
		var a0 := Vector2(rp.x - 10.0, rp.z + 9.0)
		for k in 60:
			var q := a0 + Vector2(k * 0.3, -k * 0.05)
			var gy: float = main.ground.height_at(q.x, q.y)
			if newr:
				main.trail.hooves("shot_an", Vector3(q.x, gy, q.y))
			main.trail.feet("shot_cap", Vector3(q.x + 1.0, gy, q.y + 3.0), gy)
	if f > 8 and SHOTS[i][1].has("rtrail") and main.rover:
		main.rover.position = main.rover.position     # (parked: the dust kicks up from the meta)
	if f == 12 and SHOTS[i][1].has("rgo") and main.rover:     # rover driven a stretch first (dust, ruts behind her)
		var gg: PackedStringArray = str(SHOTS[i][1]["rgo"]).split(",")
		main.rover.drive_to(Vector2(float(gg[0]), float(gg[1])))
		if SHOTS[i][1].has("rfollow"):
			main.rig.target = main.rover          # the camera rides along (dust stills while she drives)
	if SHOTS[i][1].has("beacon") and main.has_method("scan_beacon"):    # Kaia's scan beacon planted, then its ping
		var bq: PackedStringArray = str(SHOTS[i][1]["beacon"]).split(",")
		var bp := Vector3(float(bq[0]), 0, float(bq[1]))
		if f == 10:
			main.scan_beacon(bp)
		if f == wait - int(SHOTS[i][1].get("pingf", "12")):
			main.scan_ping(bp, 120.0)
	if f == wait - 2 and SHOTS[i][1].has("rover_at"):
		for l in main.get_tree().get_nodes_in_group("moving_lamp"):
			if l.on:
				print("lamp ", l.name, " at ", l.global_position, " dir ", -l.global_basis.z)
	if f == wait - 2 and SHOTS[i][1].has("outfit"):
		print("outfit sheet ", main.cs._name_of(main.cs.move), " facing ", main.cs.facing, " move ", main.cs.move, " frame ", main.cs._mat.get_shader_parameter("frame"), " tex ", main.cs._mat.get_shader_parameter("col").get_size(), " ", main.cs._mat.get_shader_parameter("col").resource_path)
	if f == wait - 2 and SHOTS[i][1].has("face"):
		print("captain at ", main.captain.global_position, " poles ", main.pieces.poles.size(), " picked ", main.lights._pole_last, " used ", main.lights.used)
	if f == wait - 40 and SHOTS[i][1].get("shiphide", "") == "1" and main.ship:
		main.ship.visible = false
	if f == 30 and SHOTS[i][1].has("steps"):      # boot prints: the captain and one of the crew walked up to here
		var pc2: PackedStringArray = str(SHOTS[i][1]["pos"]).split(",")
		var end := Vector2(float(pc2[0]), float(pc2[1]))
		for w in 2:
			var last := Vector2.INF
			for k in 120:
				var tt := float(k) / 119.0
				var q := end + Vector2(-9.0 + tt * 9.0 + w * 1.4, 7.0 * (1.0 - tt) + sin(tt * 3.0) * 1.5 + w * 0.6 - 0.8)
				var gy: float = main.ground.height_at(q.x, q.y)
				main.trail.feet("shot_w%d" % w, Vector3(q.x, gy, q.y), gy)
	if f == wait - 1 and SHOTS[i][0] == "n_ghostsh":
		var st := [main]
		while st.size() > 0:
			var nd: Node = st.pop_back()
			for ch in nd.get_children():
				st.append(ch)
			if nd is CaptainSprite and nd.is_inside_tree():
				var gp: Vector3 = nd.global_position
				if Vector2(gp.x - 70, gp.z + 24).length() < 14.0:
					print("CS ", nd.get_path(), " at ", gp, " vis ", nd.is_visible_in_tree(), " shown ", nd.shown, " spr ", nd._sprite.visible, " sh ", nd._shadow.visible, " meta ", nd.get_meta_list(), " indoor ", nd.indoor)
	if f == wait - 1 and SHOTS[i][1].has("steps"):
		var np := 0
		for y in range(0, main.trail.SIZE):
			for x in range(0, main.trail.SIZE):
				if main.trail.pimg.get_pixel(x, y).a > 0.0:
					np += 1
		print("prints in the map ", np, " origin ", main.trail.origin, " stamps ", main.trail.stamps)
	if f == 20 and SHOTS[i][1].has("pdoors"):
		var at: Vector2 = Vector2(float(SHOTS[i][1]["pos"].split(",")[0]), float(SHOTS[i][1]["pos"].split(",")[1]))
		for dd in main.scatter.doors:
			if Vector2(dd.x, dd.z).distance_to(at) < 25.0:
				print("door ", dd)
		print("sun ", CaptainSprite.sun)
	if f == wait - 1 and SHOTS[i][0] == "crew_night":
		var on := 0
		for l in main.lights.crew_torch.values():
			on += 1 if l.on else 0
		print("lamps used ", main.lights.used, " crew torches on ", on, " of ", main.lights.crew_torch.size(), " mine ", main.lights.torch.on)
	if f == wait - 1 and SHOTS[i][1].has("hfdump"):
		main.hf.top_vp.get_texture().get_image().save_png("/tmp/pp/hf_top.png")
		main.hf.bot_vp.get_texture().get_image().save_png("/tmp/pp/hf_bot.png")
		print("hf rect ", main.hf.origin, " ", main.hf.extent, " z ", main.hf.z0, " ", main.hf.z1)
	if f == wait - 1 and main.get("pshadows") and SHOTS[i][1].has("pdoors"):
		main.pshadows.vp.get_texture().get_image().save_png("/tmp/pp/pptex.png")
		print("pp0 ", RenderingServer.global_shader_parameter_get("pp0"), " pq0 ", RenderingServer.global_shader_parameter_get("pq0"), " side ", RenderingServer.global_shader_parameter_get("pp_side"), " slots ", CaptainSprite.pp_slot.size())
	if f == wait:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out, SHOTS[i][0]])
		var rs := RenderingServer
		stats.append("%s fps %d draws %d objs %d prims %d vmem %.0f MB tex %.0f MB nodes %d" % [SHOTS[i][0], Engine.get_frames_per_second(),
			rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
			rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, root.get_tree().get_node_count()])
		stats.append("   forest trees placed %d" % [main.scatter.trees_n])
		if main.ship:
			stats.append("   ship merged %s" % [main.ship.merged_on])
		stats.append("   hf changes in 30 frames %d, mask bakes %d, ext %.0f px %d" % [main.hf._seq - main.get_meta("seq0"), main.hf.mask_bakes - main.get_meta("mb0"), main.hf.extent, main.hf.px])
		_next()
	return false
