// The biome kit in the game, plants: they lean and rock with the wind (travelling gusts), leaves flutter, a bush
// parts around anyone walking through it (mov0..3) and keeps shaking for a moment after (per-instance custom
// data from foliage.gd). Drawn after the thin-line pass, with depth, so leaves never become a scribble of lines.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_always, blend_mix;
#define KIT_PLANT

#include "res://shaders/kit_body.gdshaderinc"
