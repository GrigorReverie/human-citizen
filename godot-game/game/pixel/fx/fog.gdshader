// Fog (weather round 2, 12-29): banks lying on the land, thickest along the creek and in the forest. The view ray is
// walked down through the layer, so roofs, masts and tree tops stand out of it and people sink into it.
shader_type spatial;
render_mode blend_premul_alpha;
#include "res://pixel/fx/storm_common.gdshaderinc"

uniform sampler2D kmap : filter_linear, repeat_disable;
uniform vec3 him = vec3(0.0);
uniform float see = 15.0;
uniform float view_m = 50.0;

float creek_z(float x) {
	return 205.0 + 70.0 * sin(x / 340.0 + 0.6) + 28.0 * sin(x / 97.0 + 2.0);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, textureLod(depth_tex, SCREEN_UV, 0.0).r) * 2.0 - 1.0, 1.0);
	vec3 pv = v.xyz / v.w;
	vec3 p = (INV_VIEW_MATRIX * vec4(pv, 1.0)).xyz;
	vec3 back = normalize(INV_VIEW_MATRIX[2].xyz);
	float b = bayer(floor(FRAGCOORD.xy));
	float al = allowed(p) * amt;
	float g = land(p.xz);
	float h0 = max(p.y - g, 0.0);
	float fk = textureLod(kmap, (p.xz - rect.xy) / rect.zw, 0.0).r;
	float near = 1.0 - smoothstep(20.0, 90.0, abs(p.z - creek_z(p.x)));
	float thick = max(near, fk);
	float up = smoothstep(14.0, 34.0, g - 0.018 * max(p.x, 0.0));       // the valley's sides stand clear of it
	float top = mix(8.0, 12.0, thick) * (1.0 - up);
	vec3 c = vec3(0.0);
	float a = 0.0;
	float len = (top * 1.3 - h0) / back.y;
	if (al > 0.01 && len > 0.0) {
		float keep = 1.0;
		float lit = 0.0;
		const int N = 7;
		float dt = len / float(N);
		for (int i = 0; i < N; i++) {
			vec3 q = p + back * (float(i) + b) * dt;
			float h = h0 + back.y * (float(i) + b) * dt;
			// slow banks: wide ones, with wisps drifting across them
			vec2 u = q.xz + vec2(-st * 0.7, st * 0.35);
			// (the noise picture repeats: three sizes that share no common step, the small one gone from high up)
			vec2 ur = vec2(u.x * 0.83 - u.y * 0.56, u.x * 0.56 + u.y * 0.83);
			float n = nz(ur / 613.0) * 0.40 + nz(u / 167.0) * 0.38 + mix(nz(vec2(ur.x / 47.0 + h * 0.02, ur.y / 61.0 - st * 0.004)), 0.5, smoothstep(110.0, 240.0, view_m)) * 0.30 - 0.04;
			float d = smoothstep(top * (0.35 + 1.3 * n), top * (0.35 + 1.3 * n) * 0.45, h) * (0.35 + 1.2 * smoothstep(0.25, 0.75, n));
			float ka = 1.0 - exp(-d * dt * mix(0.115, 0.125, thick) * al);
			lit += keep * ka * (0.55 + 0.45 * clamp(h / top, 0.0, 1.0) + (n - 0.45) * 1.1);
			keep *= 1.0 - ka;
		}
		a = 1.0 - keep;
		float li = a > 0.004 ? lit / a : 0.8;
		vec2 q2 = pv.xy - (VIEW_MATRIX * vec4(him, 1.0)).xy;
		a *= mix(1.0, smoothstep(see * 0.3, see * 1.25, length(q2)) * 0.86 + 0.14, step(0.5, amt) * smoothstep(0.5, 0.8, amt));
		a = clamp(floor(a * 16.0 + b) / 16.0, 0.0, 0.88);
		li = floor(clamp(li, 0.0, 1.1) * 9.0 + b) / 9.0;
		c = mix(vec3(0.52, 0.58, 0.63), vec3(0.86, 0.90, 0.92), clamp(li, 0.0, 1.0)) * day_k * a;
	}
	ALBEDO = c;
	ALPHA = a;
}
