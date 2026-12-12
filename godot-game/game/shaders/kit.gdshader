// The biome kit in the game, rigid pieces: rocks, cliffs, ground clutter (vertex colours carry the paint).
// Same painted light and height-buffer shadows as everything else; thin lines come from the line pass.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;

#include "res://shaders/kit_body.gdshaderinc"
