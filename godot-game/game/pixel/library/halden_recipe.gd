class_name HaldenRecipe
extends RefCounted
## Halden Flats as a recipe (12-30): the first place the library builds. A recipe says WHAT stands WHERE and nothing else;
## how solid a thing is, where its door is and how it lights the ground belong to the thing itself (PlaceParts), so the
## same cantina works in any town. Laid by PlaceBuild. Metres from the middle of the landing pad: x east, z south.
## Each line: [item, x, z, {flip, k (size), solid (only where this one differs)}]

const AT := Vector2.ZERO
const PARTS := {
	## the working yard east of the garage
	"yard": [
		["veh_truck", 168.5, -30.5], ["veh_container", 174.5, -37.5], ["veh_containeropen", 175, -47, {"flip": true}],
		["veh_loader", 169.5, -51.5, {"flip": true}], ["veh_bike", 149.5, -27], ["veh_trailer", 141, -57],
	],
	## the traders' square west of the hab: two rows of stalls across an aisle that opens onto the road, clutter in front of the stall that sells it
	"market": [
		["mkt_lanterns", 44, -21], ["mkt_stall_fruit", 39.1, -33.1], ["mkt_stall_spice", 42.5, -33.1],
		["mkt_stall_food", 46, -33.1], ["mkt_stall_water", 49.4, -33.1, {"flip": true}], ["mkt_shade_seats", 39.4, -26.1],
		["mkt_stall_tools", 45.4, -26.1, {"flip": true}], ["mkt_stall_repair", 48.9, -26.1],
		["mkt_crate_fruit", 38.2, -31.5], ["mkt_crate_greens", 39, -31.35], ["mkt_crate_roots", 39.9, -31.5],
		["mkt_sack_spice", 41.8, -31.4], ["mkt_sack_grain", 42.5, -31.55], ["mkt_spice_tray", 43.3, -31.4],
		["mkt_bread_basket", 45.2, -31.35], ["mkt_pot_burner", 46.9, -31.4], ["mkt_jars", 48.4, -31.4],
		["mkt_water_jug", 50.3, -31.3], ["mkt_water_drum", 50.9, -31.9], ["mkt_table_cups", 39.6, -27.7],
		["mkt_stool", 38.7, -27.6], ["mkt_stool", 40.4, -27.5], ["mkt_bench", 37.6, -26.3], ["mkt_toolbox", 44.4, -27.6],
		["mkt_parts_tray", 45.3, -27.7], ["mkt_cable_coil", 46.3, -27.6], ["mkt_batteries", 47.9, -27.7],
		["mkt_radio", 48.8, -27.6], ["mkt_generator", 50, -27.5], ["mkt_work_lamp", 50.8, -27.3],
		["mkt_hand_cart", 36.4, -29.8], ["mkt_potted_plant", 51.4, -24.9], ["mkt_sacks_stack", 36.6, -32.7],
		["mkt_pallets_tarp", 39, -37.3], ["mkt_laundry", 47, -37.5], ["mkt_notice", 82, -21.5],
	],
	## the dry farm south of the road, with things a man can crouch behind
	"farm": [
		["farm_rows", 88, 18], ["farm_rows", 96, 18], ["farm_rows", 104, 18], ["farm_rows", 92, 25.5],
		["farm_rows", 100, 25.5], ["farm_hydro", 80, 14], ["farm_hydro", 80, 17.5], ["farm_windpump", 112.5, 14],
		["farm_silo", 118.5, 12.5, {"paint": "blue", "with": ["band"]}], ["farm_tank", 111, 22, {"paint": "blue"}], ["farm_compost", 82, 26], ["farm_bales", 116, 27],
		["farm_scare", 108.5, 28.5], ["farm_scare", 84, 11], ["farm_bales", 96, 30.8], ["farm_bales", 86.5, 21.8],
		["farm_bales", 123, 30], ["veh_trailer", 104, 31.6], ["pd2_pallets", 113.5, 31.2],
		["town_crates", 106.5, 21.8, {"solid": []}], ["yd_barrels", 121.8, 19.5],
		["pen_railstack", 115.6, 17.6, {"flip": true}], ["wd_logpile", 78, 30.2], ["trl_cart", 119.5, 35.6],
		["sec_sandbags", 127.5, 33.5],
	],
	## the watch tower over the square, the fenced yard, barriers where the road leaves town
	"watch": [
		["sec_watchtower", 32, -46], ["sec_fence", 174.5, -57.5], ["sec_spotmast", 181.5, -43], ["sec_barrier", 186, -11.5],
		["sec_barrier", 186, -21.5, {"flip": true}],
	],
	## what serves a ship on the pad, kept off her outline and on the camera's side
	"pad": [
		["pad_jack", -39, 9.5], ["pad_netting", -37, 15], ["pad_crane", -43, -6], ["pad_beacons", -45, 1],
		["pad_reel", 2, 24], ["pad_gpu", 13, 26], ["pad_stairs", 23, 22], ["pad_toolchest", -6, 23.5],
		["pd2_windsock", 41, -41], ["pd2_bowser", -29, 31], ["pd2_water", -40.5, 27, {"flip": true}],
		["pd2_firecart", 30, 24], ["pd2_compressor", 32.5, 29], ["pd2_scaffold", 25, -25], ["pd2_pallets", -45, 20.5],
		["pd2_drums", 41, 12],
	],
	## street furniture, kept off the walkers' lines from each door to the road
	"street": [
		["st_bench", 92, -19.8], ["st_bench", 132, -20.6, {"flip": true}], ["st_booth", 70, -19.8], ["st_kiosk", 54, -20],
		["st_tap", 111, -27], ["st_bins", 128, -28.5], ["st_planter", 80, -20], ["st_planter", 118, -20],
		["veh_quad", 89, -26], ["st_tyres", 163.5, -26],
	],
	## the herder's corner east of the farm
	"pens": [
		["pen_rails", 134, 14], ["pen_gate", 140, 14], ["pen_trough", 134, 19], ["pen_lick", 138.5, 21],
		["pen_feedrack", 130, 20.5], ["pen_shade", 136.5, 25.5], ["pen_hiderack", 129.5, 27.5],
		["pen_railstack", 142.5, 26, {"flip": true}],
	],
	## the backyards of the homes south of the road
	"yards": [
		["yd_tub", 131.5, 5], ["yd_barrels", 139.5, 4.6], ["yd_coop", 146, 5.5], ["yd_dish", 155.5, 3.6],
		["yd_woodpile", 158.5, 4], ["yd_swing", 150, 10], ["yd_spools", 164, -8], ["yd_cooker", 66, -27],
	],
	## the town itself: homes, office, dome, cantina, store, garage, and what stands round them
	"town": [
		["town_office", 78, -33], ["town_dome", 97, -40], ["town_shed", 114, -37, {"with": ["ridge"]}], ["town_cantina", 140, -38],
		["town_tank", 72, -6, {"paint": "green", "with": ["band", "stairs"]}],
		["town_tank", 78.5, -6, {"paint": "yellow", "with": ["num", "pipes"]}], ["town_mast", 90, -54], ["town_crates", 109, -31],
		["town_conthome", 136, -2], ["town_cabin", 153, -3], ["town_power", 124, -3], ["town_cond", 128, -24.5],
		["town_tower", 58, -56], ["town_hab", 60, -33], ["town_store", 126, -54], ["town_garage", 157, -38, {"with": ["domes"]}],
		["town_stall", 100, -22.5], ["town_stall", 106, -22.5], ["town_watertower", 70, -50], ["town_pump", 60, -9],
		["town_greenhouse", 82, -52], ["town_dish", 106, -54], ["town_bowser", 53.5, -6], ["town_barrels", 166, -36],
		["town_junk", 166.5, -44], ["town_gascyl", 157, -45], ["town_drums", 137, -47.5], ["town_genset", 124, 3.8],
		["town_pallet", 111.5, -22], ["town_shade", 121.5, -27], ["town_trough", 146, -10], ["town_sign", 39, -11.5],
		["town_whip", 113.5, -58.5], ["town_lockers", 64, -26], ["town_cart", 90, -49], ["town_washline", 146.5, 6.5],
		["town_solar", 103, -9], ["town_solar", 103, -4.8], ["town_solar", 103, -0.6], ["town_solar", 103, 3.6],
		["town_lamp", 44, -19.1], ["town_lamp", 62, -19.1], ["town_lamp", 86, -19.1], ["town_lamp", 106, -19.1],
		["town_lamp", 126, -19.1], ["town_lamp", 148, -19.1],
	],
}
