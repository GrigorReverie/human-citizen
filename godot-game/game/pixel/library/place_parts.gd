class_name PlaceParts
extends RefCounted
## What each item of the library brings along wherever it stands (12-30): how solid it is, where its doors are, how it lights
## the ground. Taken from Halden, where every one of these was set by hand; now any place gets them by naming the item.
## (Loose things not listed here are solid by their own outline: V3Props.) Local metres: x east, z south.

const WARM := Color(1.0, 0.72, 0.40)

## item -> [width, depth] round its middle, or [x, z, width, depth]
const SOLID := {
	"town_tank": [4.4, 4.4], "town_crates": [5.4, 1.3], "town_power": [6.0, 6.0], "town_cond": [1.8, 1.8],
	"town_stall": [4.2, 3.0], "town_watertower": [4.0, 4.0], "town_pump": [5.0, 2.8], "town_dish": [5.0, 5.0],
	"town_bowser": [4.8, 1.6], "town_barrels": [3.4, 1.8], "town_junk": [3.4, 2.2], "town_gascyl": [1.6, 0.8],
	"town_drums": [3.2, 2.2], "town_genset": [2.4, 1.2], "town_pallet": [1.6, 1.3], "town_trough": [3.0, 1.6],
	"town_lockers": [4.2, 1.4], "town_cart": [2.6, 1.2], "town_solar": [21.0, 2.4],
}
## things you pass under or round on their own thin legs: no box, whatever their picture covers
const OPEN := ["town_mast", "town_tower", "town_shade", "town_washline", "town_sign", "town_whip"]
## item -> [[door x, door distance south of the middle, lamp strength]]: the lamp over the step and the step itself
const DOORS := {
	"town_office": [[-3.5, 3.0, 1.6]], "town_dome": [[0.0, 6.3, 1.4]], "town_shed": [[0.0, -2.2, 1.6]],
	"town_cantina": [[-2.0, 6.0, 2.2], [3.9, 6.0, 1.2]], "town_conthome": [[1.5, 1.55, 1.2]], "town_cabin": [[-1.0, 4.2, 1.4]],
	"town_hab": [[-2.5, 4.5, 1.4]], "town_store": [[-2.5, 4.5, 1.3], [3.5, 4.5, 1.2]],
	"town_garage": [[-1.5, 5.0, 1.4], [4.0, 5.0, 1.2]], "town_stall": [[0.0, 0.6, 0.9]], "town_pump": [[0.0, -0.1, 1.0]],
	"town_greenhouse": [[-3.0, 3.0, 1.2]],
	"bld_ell": [[-1.6, 1.0, 1.4]], "bld_tower": [[-0.9, 3.2, 1.4]], "bld_long": [[-1.0, 3.5, 1.8]], "bld_step": [[-3.4, 5.0, 1.4]],
	"bld_stilt": [[-1.8, 7.4, 1.0]], "bld_round": [[0.0, 4.6, 1.4]], "bld_hut": [[-0.8, 1.8, 1.1]], "bld_court": [[0.0, -1.2, 1.5]], "bld_barn": [[-2.0, 4.5, 1.6], [4.6, 4.5, 1.2]],
}
## item -> its walls as [x, z, width, depth] boxes, where one box round the footprint would fill an open yard
const WALLS := {
	"bld_ell": [[-7.0, -7.0, 14.0, 8.0], [1.6, 1.0, 5.4, 6.0]],
	"bld_court": [[-8.0, -7.0, 16.0, 5.8], [-8.0, -1.2, 4.6, 7.2], [3.4, -1.2, 4.6, 7.2]],
	"bld_stilt": [[-4.9, -3.5, 9.8, 8.8], [-2.2, 5.3, 1.9, 2.4]],
	"it_sawmill": [[-6.1, 0.3, 11.0, 1.4], [-1.7, -1.5, 1.4, 1.3], [-5.8, -1.9, 3.1, 1.7]],
	"it_shelter": [[-2.2, -1.6, 4.4, 0.6], [-0.7, -0.3, 1.4, 1.4]],
	"it_gate": [[-0.45, -4.05, 0.9, 0.9], [-0.45, 3.15, 0.9, 0.9]],
	"it_derrick": [[-1.9, -1.5, 3.8, 1.3], [-2.0, 3.2, 4.0, 0.7]],
	"it_fold": [[2.38, 1.99, 1.7, 1.7], [3.23, 0.52, 1.7, 1.7], [3.44, -1.16, 1.7, 1.7], [2.98, -2.8, 1.7, 1.7], [1.93, -4.13, 1.7, 1.7], [0.45, -4.95, 1.7, 1.7], [-1.24, -5.13, 1.7, 1.7], [-2.87, -4.65, 1.7, 1.7], [-4.18, -3.57, 1.7, 1.7], [-4.97, -2.07, 1.7, 1.7], [-5.12, -0.38, 1.7, 1.7], [-4.61, 1.24, 1.7, 1.7], [-3.51, 2.53, 1.7, 1.7], [-1.99, 3.3, 1.7, 1.7], [-0.3, 3.41, 1.7, 1.7], [0.7, -0.9, 1.9, 0.9], [-2.4, 1.4, 2.0, 1.0]],      # a ring with a gap to the south-east
	"it_carver": [[-1.9, -0.5, 4.2, 1.1]],
	"it_quarryface": [[-6.9, -4.8, 13.8, 6.6]],
	"it_flagpole": [[-0.6, -0.6, 1.2, 1.2]],
	"it_lanternpost": [[-0.25, -0.25, 0.5, 0.5]],
	"bld_round": [[-4.7, -2.0, 9.4, 4.0], [-3.4, -3.4, 6.8, 6.8], [-2.0, -4.7, 4.0, 9.4]],
}
## item -> [[x, height, z, colour, reach, flicker, (indoor), (warm pool only at night)]]
const LAMPS := {
	"town_lamp": [[0.0, 5.8, 1.0, Color(1.8, 1.404, 0.864), 13.0, 0.0, false, true]],
	"it_lanternpost": [[-0.65, 2.2, 0.1, Color(1.5, 1.05, 0.55), 10.0, 0.06, false, true]],
	"it_gate": [[-0.32, 2.6, 3.6, Color(1.1, 0.77, 0.40), 7.0, 0.06, false, true], [-0.32, 2.6, -3.6, Color(1.1, 0.77, 0.40), 7.0, 0.06, false, true]],
	"it_shelter": [[0.0, 0.6, 0.4, Color(1.3, 0.70, 0.28), 9.0, 0.35, false, true]],
	"it_kiln": [[0.0, 0.5, 1.6, Color(1.3, 0.62, 0.24), 7.0, 0.3, false, true]],
	"it_smokerack": [[0.0, 0.4, 0.0, Color(0.7, 0.36, 0.14), 4.5, 0.3, false, true]],
	"it_sawmill": [[-1.7, 2.5, 2.75, Color(1.1, 0.77, 0.40), 8.0, 0.0, false, true]],
	"town_sign": [[0.0, 3.1, 0.2, Color(0.8, 0.592, 0.336), 5.0, 0.0]],
	"town_greenhouse": [[0.0, 2.2, 0.0, Color(1.3, 1.04, 0.676), 10.0, 0.0]],
	"veh_containeropen": [[-2.4, 2.0, 1.6, Color(0.7, 0.546, 0.322), 6.0, 0.0]],
	"mkt_lanterns": [[-2.0, 2.6, 0.2, Color(0.7, 0.518, 0.28), 6.0, 0.0, false, true], [2.0, 2.6, 0.2, Color(0.7, 0.518, 0.28), 6.0, 0.0, false, true]],
	"mkt_stall_food": [[0.0, 1.1, 0.6, Color(0.55, 0.275, 0.11), 4.0, 0.0]],
	"sec_spotmast": [[0.0, 6.7, 0.4, Color(1.2, 1.104, 0.9), 14.0, 0.0, false, true]],
	"pad_beacons": [[-0.9, 0.35, 0.2, Color(0.35, 0.238, 0.0875), 3.0, 0.0], [0.9, 0.35, 0.2, Color(0.35, 0.238, 0.0875), 3.0, 0.0]],
	"pd2_windsock": [[0.0, 6.1, 0.0, Color(0.5, 0.125, 0.075), 4.0, 0.0]],
	"st_booth": [[0.0, 1.45, 0.4, Color(0.1925, 0.2975, 0.35), 2.5, 0.0]],
	"st_kiosk": [[0.0, 1.35, 0.3, Color(0.4, 0.368, 0.288), 3.0, 0.0]],
	"camp_fire": [[0.0, 0.6, 0.0, Color(1.4, 0.77, 0.308), 11.0, 0.35, false, true]],
}
