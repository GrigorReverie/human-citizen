// Still shadows (performance round 1): one pass over the height buffer's square, one texel per ground cell. Each
// texel marches from the highest surface in its cell towards the sun, once, and keeps the answer (1 = sunlit).
// height_field.gd only runs it after the buffer settles; light_common reads it instead of marching per pixel.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_test_disabled;

#include "res://shaders/light_common.gdshaderinc"

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 xz = hf_rect.xy + uv * hf_rect.z;
	vec3 p = vec3(xz.x, hf_receiver(uv, xz), xz.y);
	float occ = hf_march(p, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	ALBEDO = vec3(1.0 - occ);
}
