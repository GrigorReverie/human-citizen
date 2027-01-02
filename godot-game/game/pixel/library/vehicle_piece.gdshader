// One sheet of a vehicle put together from parts (VehicleSprite): the Outrider's rig, with paint, rust, dents and dirt laid on by
// where they are on the vehicle (piece_body.gdshaderinc, RIG and KIT).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#define RIG
#define KIT
#include "res://pixel/piece_body.gdshaderinc"
