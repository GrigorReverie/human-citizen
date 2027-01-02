// what the yard's boxes throw on the sand
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"
uniform float k = 0.0;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	ALBEDO = mix(vec3(1.0), CAST_SHADOW, k * sun_visibility(at + vec3(0.0, 0.05, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy));
}
