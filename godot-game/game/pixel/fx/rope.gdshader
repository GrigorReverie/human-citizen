// Any rope, cord or line in the world (pixel/fx/rope_line.gd builds it). Grigor 01-01, the climbing rope in Lowhollow:
// "The rope shouldn't glow yellow". It was one flat bright colour. Now it is a round, twisted strand that only shows by
// the light that reaches it, the same sums as a person standing there (shaders/sprite.gdshader).
// UV.x = -1..1 across, UV.y = metres along, NORMAL = across the strand, TANGENT = its face towards the camera.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"

uniform vec4 rope_col : source_color = vec4(0.52, 0.44, 0.33, 1.0);
uniform float twist_m = 0.16;      // metres from one turn of the strands to the next (0 = smooth, a cable)

varying vec3 wq;
varying vec3 across;
varying vec3 front;

void vertex() {
	wq = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	across = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	front = (MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz;
}

void fragment() {
	float u = clamp(UV.x, -1.0, 1.0);
	vec3 n = normalize(across * u + front * sqrt(max(1.0 - u * u, 0.04)));
	vec3 base = rope_col.rgb;
	if (twist_m > 0.001) {
		base *= fract(UV.y / twist_m + u * 0.35) < 0.36 ? 0.74 : 1.0;      // the dark line between two strands
	}
	base *= 1.0 - 0.35 * abs(u);
	float vis = wi_t.y > 0.95 ? 1.0 : sun_visibility(wq + vec3(0.0, 0.25, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	vec3 lit = paint_light(base, n, vis) * cave_dim() + base * lamp_light(wq, n);
	lit += base * vec3(0.15, 0.16, 0.21) * wi_t.y * (1.0 - 0.8 * wi_t.z);      // the cave's faint cool fill, as on people
	ALBEDO = lit;
}
