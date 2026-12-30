shader_type canvas_item;
// The plan map's land (pixel/ui/v3_plan.gd): the wrist map's look (v3_map.gdshader) for a much closer view. Contours
// every metre or two instead of ten, and what the squad can see right now is lit, the rest lies dark.
// Each pair of eyes has one row in `sight`: how far it sees, all the way round.

uniform sampler2D h_tex : filter_nearest;
uniform sampler2D k_tex : filter_linear;
uniform sampler2D sight : filter_nearest;
uniform vec4 land = vec4(-768.0, -768.0, 3072.0, 1536.0);   // the pictures' world rect: x0, z0, w, d
uniform vec2 centre = vec2(0.0);                             // world xz in the middle of the screen
uniform float m_per_px = 0.2;                                // metres per game px
uniform vec4 axes = vec4(1.0, 0.0, 0.0, -1.0);               // world xz of the map's right (xy) and up (zw)
uniform vec2 hrange = vec2(-20.0, 140.0);
uniform vec2 size_px = vec2(300.0, 300.0);
uniform float px = 2.0;                                      // map pixel in game px
uniform vec2 steps = vec2(1.0, 5.0);                         // metres between thin and bold contours
uniform sampler2D views : filter_nearest;                     // two rows per calm raider: upright, crouched (V3PlanSight.fan)
uniform vec4 foe[8];                                         // x, z, way he looks (angle), 1 = draw his view
uniform vec2 view_reach = vec2(34.0, 16.0);
uniform float view_half = 0.96;
const float VIEW_MAX = 40.0;
uniform vec4 eye[8];                                         // x, z, reach (0 = none), unused
const float SIGHT_MAX = 128.0;
uniform sampler2D shut : filter_linear;                      // where nobody can walk (V3PlanWalk)
uniform vec4 shut_rect = vec4(0.0, 0.0, 1.0, 1.0);           // its world rect: x0, z0, w, d
uniform vec4 home = vec4(0.0);                                // the parked Brask: x, z, half her length and width (0 = not here)
uniform float hatch = 6.0;                                   // map pixels from one stroke to the next

float shut_at(vec2 w) {
	vec2 u = (w - shut_rect.xy) / shut_rect.zw;
	return u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0 ? 0.0 : texture(shut, u).r;
}

float h_at(vec2 w) {
	vec2 ts = vec2(textureSize(h_tex, 0));
	vec2 t = (w - land.xy) / land.zw * ts - 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = fract(t);
	ivec2 mx = ivec2(ts) - 1;
	vec4 a = texelFetch(h_tex, clamp(i, ivec2(0), mx), 0);
	vec4 b = texelFetch(h_tex, clamp(i + ivec2(1, 0), ivec2(0), mx), 0);
	vec4 c = texelFetch(h_tex, clamp(i + ivec2(0, 1), ivec2(0), mx), 0);
	vec4 d = texelFetch(h_tex, clamp(i + ivec2(1, 1), ivec2(0), mx), 0);
	vec4 hs = (vec4(a.r, b.r, c.r, d.r) * 255.0 * 256.0 + vec4(a.g, b.g, c.g, d.g) * 255.0) / 65535.0;
	return hrange.x + mix(mix(hs.x, hs.y, f.x), mix(hs.z, hs.w, f.x), f.y) * (hrange.y - hrange.x);
}

float line_at(float h, float stp, float band) {
	return 1.0 - smoothstep(0.0, band, abs(mod(h + stp * 0.5, stp) - stp * 0.5));
}

void fragment() {
	vec2 p = (floor(UV * size_px / px) + 0.5) * px - 0.5 * size_px;
	vec2 w = centre + (axes.xy * p.x - axes.zw * p.y) * m_per_px;
	vec2 lu = (w - land.xy) / land.zw;
	if (lu.x < 0.0 || lu.y < 0.0 || lu.x > 1.0 || lu.y > 1.0) {
		COLOR = vec4(0.05, 0.055, 0.065, 1.0);
	} else {
		float e = max(m_per_px * px, 1.0);
		float h = h_at(w);
		float hx = h_at(w + vec2(e, 0.0));
		float hz = h_at(w + vec2(0.0, e));
		vec3 n = normalize(vec3(h - hx, e * 0.5, h - hz));
		float shade = clamp(dot(n, normalize(vec3(-0.6, 0.9, -0.5))), 0.0, 1.0);
		vec4 k = texture(k_tex, lu);
		vec3 base = vec3(0.185, 0.205, 0.225);
		base = mix(base, vec3(0.13, 0.17, 0.155), k.r * 0.9);     // forest
		base = mix(base, vec3(0.20, 0.21, 0.22), k.b * 0.7);      // bare rock
		base = mix(base, vec3(0.225, 0.22, 0.20), k.a * 0.6);     // tracks
		vec3 col = base * (0.45 + 0.85 * shade);
		float slope = length(vec2(hx - h, hz - h)) / e;
		float band = m_per_px * px * max(slope, 0.01);
		float gate = smoothstep(0.006, 0.03, slope);
		col = mix(col, vec3(0.40, 0.43, 0.45), line_at(h, steps.x, band * 0.8) * 0.35 * gate);
		col = mix(col, vec3(0.58, 0.60, 0.61), line_at(h, steps.y, band * 1.1) * 0.6 * gate);
		float wet = smoothstep(0.03, 0.12, k.g);
		col = mix(col, vec3(0.231, 0.604, 0.561) * (0.65 + 0.3 * k.g), wet);
		float seen = 0.0;
		int rays = textureSize(sight, 0).x;
		for (int i = 0; i < 8; i++) {
			if (eye[i].z <= 0.0) {
				continue;
			}
			vec2 d = w - eye[i].xy;
			float r = length(d);
			if (r > eye[i].z) {
				continue;
			}
			int a = int(fract(atan(d.y, d.x) / 6.2831853 + 1.0) * float(rays)) % rays;
			float far = texelFetch(sight, ivec2(a, i), 0).r * SIGHT_MAX;
			seen = max(seen, 1.0 - smoothstep(far - 0.5, far + 0.5, r));
		}
		col = mix(vec3(0.035, 0.042, 0.05) + col * 0.5, col, seen);
		// where the raiders would notice someone upright (pale) and someone crouched (strong)
		bool up = false;
		bool low = false;
		int fan = textureSize(views, 0).x;
		for (int i = 0; i < 8; i++) {
			vec2 d = w - foe[i].xy;
			float r = length(d);
			if (foe[i].w < 0.5 || r > view_reach.x) {
				continue;
			}
			float a = fract((atan(d.y, d.x) - foe[i].z) / 6.2831853 + 0.5) - 0.5;
			a = a * 6.2831853 / view_half * 0.5 + 0.5;
			if (a <= 0.0 || a >= 1.0) {
				continue;
			}
			int ray = int(a * float(fan));
			vec3 v = texelFetch(views, ivec2(ray, i * 2), 0).rgb * VIEW_MAX;
			up = up || r < v.x || r > v.y && r < v.z;
			v = texelFetch(views, ivec2(ray, i * 2 + 1), 0).rgb * VIEW_MAX;
			low = low || r < v.x || r > v.y && r < v.z;
		}
		col = mix(col, vec3(0.88, 0.33, 0.30), low ? 0.44 : (up ? 0.19 : 0.0));
		// nobody can walk here: dark, hatched, with a hard edge. Neutral grey, so it is neither theirs (red) nor cover (teal)
		if (shut_at(w) > 0.5) {
			float m = m_per_px * px;
			bool edge = shut_at(w + vec2(m, 0.0)) <= 0.5 || shut_at(w - vec2(m, 0.0)) <= 0.5 || shut_at(w + vec2(0.0, m)) <= 0.5 || shut_at(w - vec2(0.0, m)) <= 0.5;
			float s = mod((dot(w, axes.xy) - dot(w, axes.zw)) / m, hatch);
			col = edge ? vec3(0.66, 0.68, 0.70) : (s < 1.5 ? vec3(0.50, 0.52, 0.54) : vec3(0.10, 0.11, 0.125));
			if (abs(w.x - home.x) < home.z && abs(w.y - home.y) < home.w) {
				col = edge ? vec3(0.31, 0.72, 0.67) : (s < 1.5 ? vec3(0.22, 0.48, 0.45) : vec3(0.09, 0.17, 0.165));     // his own ship: teal
			}
		}
		COLOR = vec4(col, 1.0);
	}
}
