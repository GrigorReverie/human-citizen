#!/bin/sh
# sh sheets.sh <baked dir> <game>/pixel/vehicles: every sheet of the kit (after node bake.js <baked dir>)
cd "$(dirname "$0")"; B=$1; O=$2
for s in car_sedan=car_sedan car_estate=car_estate car_bits=car_bumper,car_bull,car_lamps,car_roof_lamps,car_rack,car_load,car_wing,car_scoop,car_spare,car_flaps,car_cage,car_number,car_snorkel car_wheels=wheel_rally,wheel_steel,wheel_knob \
 pick_nose=pick_nose pick_flat=pick_flat bed_crates=bed_crates bed_drums=bed_drums bed_wool=bed_wool bed_tools=bed_tools pick_bits=pick_bumper,pick_nose_top,pick_flat_top,pick_nose_load,pick_flat_load,pick_spare,pick_hoops pick_wheels=wheel_p_steel,wheel_p_spoke \
 truck_cab=truck_cab truck_logs=truck_logs truck_tank=truck_tank truck_crane=truck_crane truck_cover=truck_cover truck_bits=truck_rack,truck_load,truck_lamps,truck_visor,truck_stack,truck_spare,truck_bull truck_wheels=wheel_t_plate,wheel_t_steel; do echo $s; done | xargs -P 4 -I{} python3 pack.py "$B" "$O" {}
