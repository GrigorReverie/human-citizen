// Cutaway interior, settled: opaque (writes depth), people on the decks stand in front of it.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/cutaway.gdshaderinc"

void fragment() {
	vec4 c = cut_sample();
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
	DEPTH = cut_depth(VERTEX + vec3(0.0, 0.0, cut_lift(cut_full())), PROJECTION_MATRIX);
}
