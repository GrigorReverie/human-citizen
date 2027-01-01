// The light under the clouds and everything rain touches going dark: multiplies what is already drawn.
shader_type spatial;
render_mode blend_mul;
#define OVER_GROUND      // the ground and what stands on it; a ship over it is left to rain_ship.gdshader
#include "res://pixel/fx/rain_common.gdshaderinc"

void vertex() {
	POSITION = gate_quad(VERTEX.xy, PROJECTION_MATRIX);
}

void fragment() {
	vec3 pv;
	vec3 p = scene_point(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, pv);
	DEPTH = gate_depth(p, FRAGCOORD.z, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);
	float al = allowed(p);
	float h0 = max(p.y - land(p.xz), 0.0);
	float ground = 1.0 - smoothstep(0.2, 0.6, h0);
	vec4 k = land_k(p.xz);
	// the soaking starts in patches and closes up (never one flat wash); it dries back the same way
	float n = nz(mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p.xz / 83.0) * 0.4 + nz(mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * p.xz / 19.0) * 0.35 + nz(p.xz / 5.3) * 0.25;
	float w = smoothstep(n - 0.12, n + 0.22, soak * 1.3) * al;
	w = floor(w * 5.0 + bayer(FRAGCOORD.xy)) / 5.0;
	float water = smoothstep(0.02, 0.06, k.g);
	vec3 wet = mix(vec3(0.74, 0.74, 0.79), vec3(0.86, 0.90, 0.90), k.r);
	wet = mix(vec3(0.85, 0.87, 0.91), wet, ground);          // roofs, walls, leaves take less
	vec3 c = mix(vec3(1.0), wet, w * (1.0 - water));
	c *= mix(vec3(1.0), vec3(0.88, 0.94, 1.0), over * al);
	c = mix(c, vec3(1.0), 0.45 * (1.0 - day_k.x));          // at night there is little left to take
	ALBEDO = c;
}
