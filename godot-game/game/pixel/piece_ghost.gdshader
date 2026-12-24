// Grigor 12-24 forest video: the rover vanished behind the trees. Like the captain's ghost (shaders/sprite_ghost),
// the rover's own picture draws a faint cream silhouette wherever something nearer hides it: the same billboard as
// piece.gdshader, with an INVERTED depth test, pushed a little toward the camera so its own pixels never ghost it.
shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;
#define GHOST
uniform vec4 ghost_col : source_color = vec4(0.94, 0.9, 0.82, 1.0);
uniform float ghost_a = 0.22;
uniform float ghost_push = 2.5;
#include "res://pixel/piece_body.gdshaderinc"
