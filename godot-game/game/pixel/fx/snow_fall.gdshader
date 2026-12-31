// Falling snow and the blizzard (12-31, Grigor: "cold feeling"): three sheets of flakes, the near ones bigger, drifting on
// the wind; in a blizzard they come nearly level and the land goes white a few steps off. Per art pixel, over the picture.
shader_type spatial;
render_mode blend_premul_alpha;
#include "res://pixel/fx/rain_common.gdshaderinc"

uniform float storm_k = 0.0;              // 0 quiet snowfall .. 1 blizzard
uniform vec3 him = vec3(0.0);
uniform float see = 14.0;                 // metres seen clearly round him

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void over_(inout vec3 c, inout float a, vec3 lc, float la) {
	c = c * (1.0 - la) + lc * la;
	a = a * (1.0 - la) + la;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	vec3 pv;
	vec3 p = scene_point(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, pv);
	float px = view_m / VIEWPORT_SIZE.y;
	float al = allowed(p) * amt;
	vec3 c = vec3(0.0);
	float a = 0.0;
	vec3 lit = vec3(0.88, 0.94, 1.0) * max(day_k, vec3(0.16));
	vec2 here = pv.xy - (VIEW_MATRIX * vec4(him, 1.0)).xy;
	// the white: a thin veil in any snowfall, a wall in the blizzard, torn by gusts
	float gust = nz(p.xz / 23.0 + vec2(-st * 0.55, st * 0.30)) * 0.6 + nz(p.xz / 9.0 + vec2(-st * 1.1, st * 0.5)) * 0.4;
	float veil = mix(0.10, smoothstep(see * 0.45, see * 2.2, length(here) * (0.75 + 0.5 * gust)) * 0.86 + 0.10, storm_k);
	veil *= mix(1.0, 0.75 + 0.5 * gust, storm_k);
	over_(c, a, lit * mix(0.80, 0.86, gust), clamp(veil, 0.0, 0.93) * al);
	vec2 g = floor(here / px + 0.5);
	vec2 him_px = floor((VIEW_MATRIX * vec4(him, 1.0)).xy / px + 0.5) - floor((VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy / px + 0.5);
	g = mod(g + him_px, 4096.0);              // pinned to the world: they do not swim with the camera
	for (int i = 0; i < 4; i++) {
		if (i == 3 && storm_k < 0.05) {
			break;
		}
		float fi = float(i);
		float cell = 11.0 + 7.0 * fi;
		vec2 v = mix(vec2(9.0 + 5.0 * fi, 26.0 + 13.0 * fi), vec2(150.0 + 60.0 * fi, 62.0 + 16.0 * fi), storm_k);
		vec2 q = g + v * st;
		q.x += sin(q.y * 0.045 + fi * 2.0 + st * 0.6) * 5.0 * (1.0 - storm_k);
		vec2 id = floor(q / cell);
		vec2 f = q - id * cell;
		float r = h21(mod(id, 251.0) + fi * 17.0);
		vec2 at = 1.0 + (cell - 4.0) * vec2(h21(mod(id, 241.0) + 3.0 + fi), h21(mod(id, 239.0) + 9.0 + fi));
		vec2 d = floor(f - at + 0.5);
		float big = i == 2 && storm_k < 0.5 || i == 3 ? 1.0 : 0.0;
		float len = storm_k * floor(1.0 + fi * 0.7 + 3.0 * h21(mod(id, 233.0) + 21.0 + fi));              // in the wind each is drawn out to a dash
			float on = step(-0.5 - len, d.x) * step(d.x, 0.5 + big) * step(abs(d.y - floor(d.x * 0.4 * step(0.5, storm_k) + 0.5)), 0.5 + big * 0.5 * (1.0 - storm_k));
		on *= step(r, (0.32 + 0.50 * amt) * (0.55 + 0.45 * storm_k));
		over_(c, a, lit * 1.08, on * al * (mix(0.62, 0.34, storm_k) + 0.12 * fi));
	}
	ALBEDO = c;
	ALPHA = a;
}
