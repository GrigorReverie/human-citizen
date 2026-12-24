shader_type canvas_item;
// Version 3 wrist map (neutral device sheet, "WRIST MAP"): dark slate land drawn straight from the valley's baked
// height + kinds pictures. Thin contour every 10 m, a brighter one every 50 m (Grigor 12-14: height lines on the map),
// soft hill shading, teal water, darker forest, and only the land he has seen (seen mask; the rest stays dark).
// Drawn on a coarse pixel grid (px) so the map reads as pixel art like the game.

uniform sampler2D h_tex : filter_nearest;
uniform sampler2D k_tex : filter_nearest;
uniform sampler2D seen_tex : filter_linear;
uniform vec4 land = vec4(-768.0, -768.0, 3072.0, 1536.0);   // the pictures' world rect: x0, z0, w, d
uniform vec4 view = vec4(-400.0, -300.0, 800.0, 600.0);      // the world rect shown in this control: x0, z0, w, d
uniform vec4 axes = vec4(1.0, 0.0, 0.0, -1.0);              // world xz of the map's right (xy) and up (zw)
uniform vec2 hrange = vec2(-20.0, 140.0);
uniform vec2 size_px = vec2(300.0, 300.0);                  // control size in game px
uniform float px = 2.0;                                      // map pixel in game px
uniform float fog = 1.0;                                     // 1 = unseen land dark
uniform float m_per_px = 2.0;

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
	float ha = (a.r * 255.0 * 256.0 + a.g * 255.0) / 65535.0;
	float hb = (b.r * 255.0 * 256.0 + b.g * 255.0) / 65535.0;
	float hc = (c.r * 255.0 * 256.0 + c.g * 255.0) / 65535.0;
	float hd = (d.r * 255.0 * 256.0 + d.g * 255.0) / 65535.0;
	float v = mix(mix(ha, hb, f.x), mix(hc, hd, f.x), f.y);
	return hrange.x + v * (hrange.y - hrange.x);
}

void fragment() {
	// snap to the map's pixel grid
	vec2 p = (floor(UV * size_px / px) + 0.5) * px / size_px;
	// turned so the game's north (screen up in the world view) is up on the map
	vec2 q = (p - 0.5) * view.zw;
	vec2 w = view.xy + 0.5 * view.zw + axes.xy * q.x - axes.zw * q.y;
	vec2 lu = (w - land.xy) / land.zw;
	if (lu.x < 0.0 || lu.y < 0.0 || lu.x > 1.0 || lu.y > 1.0) {
		COLOR = vec4(0.07, 0.08, 0.09, 1.0);
	} else {
		float e = max(m_per_px * px, 2.0);
		float h = h_at(w);
		float hx = h_at(w + vec2(e, 0.0));
		float hz = h_at(w + vec2(0.0, e));
		vec3 n = normalize(vec3(h - hx, e, h - hz));
		float shade = clamp(dot(n, normalize(vec3(-0.6, 0.9, -0.5))), 0.0, 1.0);
		vec4 k = texture(k_tex, lu);
		vec3 base = vec3(0.165, 0.182, 0.198);
		base = mix(base, vec3(0.105, 0.135, 0.125), k.r * 0.9);       // forest: a touch green
		base = mix(base, vec3(0.165, 0.170, 0.175), k.b * 0.7);       // bare rock: lighter
		base = mix(base, vec3(0.19, 0.185, 0.17), k.a * 0.6);         // tracks
		vec3 col = base * (0.45 + 0.85 * shade);
		// contours: thin every 10 m, brighter every 50 m; gated by slope so flat floors at a round height stay clean
		float slope = length(vec2(hx - h, hz - h)) / e;
		float band = e * max(slope, 0.004);
		float c10 = 1.0 - smoothstep(0.0, band * 0.9, abs(mod(h + 5.0, 10.0) - 5.0));
		float c50 = 1.0 - smoothstep(0.0, band * 0.9, abs(mod(h + 25.0, 50.0) - 25.0));
		float gate = smoothstep(0.004, 0.02, slope);
		col = mix(col, vec3(0.36, 0.38, 0.40), c10 * 0.55 * gate);
		col = mix(col, vec3(0.58, 0.60, 0.61), c50 * 0.75 * gate);
		// design system 12-24: finer 2.5 m lines only when zoomed in (a map pixel under ~1.5 m)
		float fine = 1.0 - smoothstep(1.0, 1.6, m_per_px * px);
		if (fine > 0.0) {
			float c25 = 1.0 - smoothstep(0.0, band * 0.8, abs(mod(h + 1.25, 2.5) - 1.25));
			col = mix(col, vec3(0.30, 0.32, 0.34), c25 * 0.35 * gate * fine);
		}
		// rock pictures: bare rock gets a scatter of small stones (lit side + shadow), so rock reads as rock
		float rock = smoothstep(0.35, 0.7, k.b);
		if (rock > 0.0) {
			vec2 cell = floor(w / max(e * 1.6, 2.5));
			float r1 = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
			if (r1 > 0.72) {
				col = mix(col, vec3(0.42, 0.42, 0.40) * (0.7 + 0.5 * shade), rock * 0.8);
			} else if (r1 > 0.62) {
				col = mix(col, col * 0.55, rock * 0.8);
			}
		}
		// water: fill 346896 with a lighter edge 6eacde (design system 12-24)
		float wet = smoothstep(0.03, 0.12, k.g);
		if (wet > 0.0) {
			float wn = smoothstep(0.03, 0.12, texture(k_tex, (w + vec2(e * 1.5, 0.0) - land.xy) / land.zw).g)
				* smoothstep(0.03, 0.12, texture(k_tex, (w - vec2(e * 1.5, 0.0) - land.xy) / land.zw).g)
				* smoothstep(0.03, 0.12, texture(k_tex, (w + vec2(0.0, e * 1.5) - land.xy) / land.zw).g)
				* smoothstep(0.03, 0.12, texture(k_tex, (w - vec2(0.0, e * 1.5) - land.xy) / land.zw).g);
			vec3 wcol = mix(vec3(0.431, 0.675, 0.871), vec3(0.204, 0.408, 0.588), step(0.5, wn));
			col = mix(col, wcol, wet);
		}
		// fog of war: land he has not seen stays dark, a faint relief only
		float s = texture(seen_tex, lu).r;
		float seen = mix(1.0, smoothstep(0.15, 0.6, s), fog);
		col = mix(vec3(0.05, 0.055, 0.065) + col * 0.42, col, seen);
		COLOR = vec4(col, 1.0);
	}
}
