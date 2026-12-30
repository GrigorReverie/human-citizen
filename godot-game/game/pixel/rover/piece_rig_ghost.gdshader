// The Outrider's faint outline where trees or rocks hide her (as piece_ghost.gdshader does for the Burro).
shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;
#define RIG
#define GHOST
uniform vec4 ghost_col : source_color = vec4(0.94, 0.9, 0.82, 1.0);
uniform float ghost_a = 0.22;
uniform float ghost_push = 0.0;
#include "res://pixel/piece_body.gdshaderinc"
