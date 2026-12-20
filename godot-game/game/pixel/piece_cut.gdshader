// Pixel pivot: a walk-in building's cutaway picture (roof off, front walls low, the room furnished). Same as
// piece.gdshader, plus true per-pixel depth and position from its height map (see piece_body.gdshaderinc, CUT).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_prepass_alpha;
#define CUT
#include "res://pixel/piece_body.gdshaderinc"
