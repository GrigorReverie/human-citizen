// Cutaway interior while it fades in or out over the hull (stand up / sit down): a plain overlay.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_test_disabled, depth_draw_never, blend_mix;
#include "res://shaders/cutaway.gdshaderinc"

void fragment() {
	vec4 c = cut_sample();
	ALBEDO = c.rgb;
	ALPHA = c.a * fade;
}
