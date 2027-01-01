// Her faint outline where trees or rocks hide her (as piece_rig_ghost.gdshader), one layer however many parts lie behind
// each other.
shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 78;
#include "res://pixel/rover/solid_rig.gdshaderinc"
uniform vec4 ghost_col : source_color = vec4(0.94, 0.9, 0.82, 1.0);
uniform float ghost_a = 0.22;

void vertex() {
	POSITION = rig_clip(part_at(int(CUSTOM0.r * 255.0 + 0.5), VERTEX), VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE, 1.9);
}

void fragment() {
	ALBEDO = ghost_col.rgb;
	ALPHA = ghost_a;
}
