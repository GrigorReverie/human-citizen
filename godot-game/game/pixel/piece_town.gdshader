// Pixel pivot: the town atlas (buildings, stalls, props): piece.gdshader plus per-pixel depth from the ground under
// each pixel's true point (see piece_body.gdshaderinc, TRUE_DEPTH), so people in front of a wall or step stay in front.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#define TRUE_DEPTH
#include "res://pixel/piece_body.gdshaderinc"
