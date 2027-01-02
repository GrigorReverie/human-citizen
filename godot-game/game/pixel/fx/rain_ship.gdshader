// The rain on a ship in the air: a wet, darker hull and the streaks that fall before her. Only on her own pixels: the ground's
// passes (rain_tint, rain_fall) leave her out, this one draws nothing but her (scene_point.gdshaderinc, gate_depth).
shader_type spatial;
render_mode blend_premul_alpha;
#define OVER_SHIP
#define OVER_GROUND
#include "res://pixel/fx/rain_common.gdshaderinc"

void vertex() {
	// no more of the picture than she can cover
	vec4 at = PROJECTION_MATRIX * VIEW_MATRIX * vec4(ship_up.xyz, 1.0);
	vec2 half_ = ship_up.w * vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]);
	POSITION = gate_quad(clamp(at.xy / at.w + VERTEX.xy * half_, vec2(-1.0), vec2(1.0)), PROJECTION_MATRIX);
}

void fragment() {
	vec4 e = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.0, 1.0);
	vec3 o = (INV_VIEW_MATRIX * vec4(e.xy / e.w, 0.0, 1.0)).xyz;
	vec3 back = normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 p = o - back * (o.y / back.y);
	for (int i = 0; i < 4; i++) {
		p += back * ((land(p.xz) - p.y) / back.y);
	}
	DEPTH = gate_depth(p, FRAGCOORD.z, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
	vec3 c = vec3(0.0);
	float a = (0.12 * soak + 0.07 * over) * mix(1.0, 0.55, 1.0 - day_k.x);
	if (rain > 0.01) {
		vec2 sp = (VIEW_MATRIX * vec4(p, 1.0)).xy - (VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
		streaks(c, a, sp / (view_m / VIEWPORT_SIZE.y), 1.0);
	}
	c += vec3(0.62, 0.70, 0.86) * flash * 0.30;
	ALBEDO = c;
	ALPHA = a;
}
