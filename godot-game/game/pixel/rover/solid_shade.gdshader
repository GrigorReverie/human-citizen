// Her sun shadow in her own shape: the same model laid flat along the sun on the land (outrider_solid.gd hands over the
// heights round her). Each pixel is darkened once however many of her parts cover it (stencil).
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 77;
#include "res://pixel/rover/solid_rig.gdshaderinc"

uniform float k = 0.0;
uniform vec3 run = vec3(0.0, 1.0, 0.0);    // towards the sun, a low one held up so the shadow ends within reach
uniform vec4 land = vec4(0.0, 0.0, 1.0, 0.0);      // x0, z0, a step (m)
uniform float land_y[49];
varying vec3 wp;

float land_at(vec2 xz) {
	vec2 g = clamp((xz - land.xy) / land.z, vec2(0.0), vec2(5.999));
	ivec2 i = ivec2(floor(g));
	vec2 f = g - floor(g);
	int a = i.y * 7 + i.x;
	return mix(mix(land_y[a], land_y[a + 1], f.x), mix(land_y[a + 7], land_y[a + 8], f.x), f.y);
}

void vertex() {
	vec3 p = part_at(int(CUSTOM0.r * 255.0 + 0.5), VERTEX);
	vec3 g = p;
	for (int j = 0; j < 3; j++) {
		float y = land_at(g.xz);
		g = p - run * (max(p.y - y, 0.0) / run.y);
		g.y = y;
	}
	wp = g + vec3(0.0, 0.05, 0.0);
	vec4 v = VIEW_MATRIX * vec4(wp, 1.0);
	vec3 o = (VIEW_MATRIX * vec4(rig_at, 1.0)).xyz;
	vec2 px = 2.0 / (vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE);
	v.xy += floor(o.xy / px + 0.5) * px - o.xy;
	v.z += 0.35;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = mix(vec3(1.0), CAST_SHADOW, k * sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy));
}
