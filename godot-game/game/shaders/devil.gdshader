// Dust devil: a leaning, spinning column of sand. Drawn as a soft, see-through cone with spiral streaks.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/wx_common.gdshaderinc"

uniform float strength = 1.0;
uniform float seed = 0.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
	float h = clamp((VERTEX.y + 11.0) / 22.0, 0.0, 1.0);
	// the column wobbles and leans with the wind
	VERTEX.x += sin(TIME * 1.3 + seed + h * 3.0) * 1.2 * h + wind_vec.x * 3.0 * h * h;
	VERTEX.z += cos(TIME * 1.1 + seed * 1.7 + h * 2.5) * 1.2 * h + wind_vec.y * 3.0 * h * h;
}

void fragment() {
	float h = clamp((lp.y + 11.0) / 22.0, 0.0, 1.0);
	float ang = atan(lp.z, lp.x);
	float sp = wx_noise(vec2(ang * 2.2 + h * 9.0 - TIME * 5.0 + seed, h * 7.0 - TIME * 1.6));
	float sp2 = wx_noise(vec2(ang * 5.0 - TIME * 8.0, h * 16.0 - TIME * 2.5 + seed));
	float body = 0.3 + 0.7 * smoothstep(0.25, 0.8, sp * 0.65 + sp2 * 0.35);
	float fade = (1.0 - smoothstep(0.55, 1.0, h)) * smoothstep(0.0, 0.04, h);
	// soft edges: fade where the surface turns away from the camera
	float rimk = abs(dot(normalize(NORMAL), vec3(0.0, 0.0, 1.0)));
	ALBEDO = mix(vec3(0.60, 0.43, 0.28), vec3(0.86, 0.70, 0.50), sp);
	ALPHA = body * fade * smoothstep(0.05, 0.6, rimk) * 0.72 * strength;
}
