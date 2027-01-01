shader_type canvas_item;
// Version 3 wrist map (neutral device sheet, "WRIST MAP"): dark slate land drawn straight from the valley's baked
// height + kinds pictures. Thin contour every 10 m, a brighter one every 50 m (Grigor 12-14: height lines on the map),
// soft hill shading, teal water, darker forest, and only the land he has seen (seen mask; the rest stays dark).
// Drawn on a coarse pixel grid (px) so the map reads as pixel art like the game.

#include "res://pixel/land.gdshaderinc"      // hmap, kmap: the valley and the wide land round it
#include "res://pixel/ui/map_land.gdshaderinc"
uniform sampler2D seen_tex : filter_linear;
uniform sampler2D seen_wide_tex : filter_linear;             // the wide land he has seen (48 m cells)
uniform vec4 charted = vec4(-768.0, -768.0, 3072.0, 1536.0); // how much of the land is on the map: x0, z0, w, d
uniform vec4 view = vec4(-400.0, -300.0, 800.0, 600.0);      // the world rect shown in this control: x0, z0, w, d
uniform vec4 axes = vec4(1.0, 0.0, 0.0, -1.0);              // world xz of the map's right (xy) and up (zw)
uniform vec2 size_px = vec2(300.0, 300.0);                  // control size in game px
uniform float px = 2.0;                                      // map pixel in game px
uniform float fog = 1.0;                                     // 1 = unseen land dark
uniform float m_per_px = 2.0;
uniform float round_r = 0.0;                                 // > 0: a round map (the dial), radius in game px

float h_at(vec2 w) {
	return m_per_px * px > 24.0 ? land_h_quick(w) : land_h(w);
}

void fragment() {
	if (round_r > 0.0 && length((UV - 0.5) * size_px) > round_r) {
		discard;
	}
	// snap to the map's pixel grid
	vec2 p = (floor(UV * size_px / px) + 0.5) * px / size_px;
	// turned so the game's north (screen up in the world view) is up on the map
	vec2 q = (p - 0.5) * view.zw;
	vec2 w = view.xy + 0.5 * view.zw + axes.xy * q.x - axes.zw * q.y;
	vec2 lu = (w - VAL.xy) / VAL.zw;
	vec2 cu = (w - charted.xy) / charted.zw;
	if (cu.x < 0.0 || cu.y < 0.0 || cu.x > 1.0 || cu.y > 1.0) {
		COLOR = vec4(0.07, 0.08, 0.09, 1.0);
	} else {
		float e = max(m_per_px * px, 2.0);
		float pl = land_planet(w);
		float h;
		float hx;
		float hz;
		float over = -1.0;
		vec4 k = land_k(w);
		if (pl >= 1.0 && e < 24.0) {
			// out on the planet the height, its rise and the water's edge come from the same reads, exact
			vec4 g = pl_ground(w);
			h = g.x;
			hx = h + g.y * e;
			hz = h + g.z * e;
			over = g.w;
			k.g = clamp(over * 0.5, 0.0, 1.0);
		} else {
			h = h_at(w);
			hx = h_at(w + vec2(e, 0.0));
			hz = h_at(w + vec2(0.0, e));
			over = k.g > 0.0 ? k.g * 2.0 : -1.0;
		}
		vec3 n = normalize(vec3(h - hx, e * mix(1.0, 0.45, smoothstep(12.0, 50.0, e)), h - hz));
		float shade = clamp(dot(n, normalize(vec3(-0.6, 0.9, -0.5))), 0.0, 1.0);
		float tint = land_tint(w);
		vec3 base = vec3(0.165, 0.182, 0.198);
		base = mix(base, vec3(0.105, 0.135, 0.125), k.r * 0.9);       // forest: a touch green
		base = mix(base, vec3(0.165, 0.170, 0.175), k.b * 0.7);       // bare rock: lighter
		base = mix(base, vec3(0.19, 0.185, 0.17), k.a * 0.6);         // tracks
		base = mix(base, vec3(0.30, 0.305, 0.31), max(tint, 0.0) * 0.8);          // salt: pale
		base = mix(base, vec3(0.235, 0.165, 0.150), max(-tint, 0.0) * 0.8);        // the red country: a touch of rust
		// out on the planet each land has its own colour, and all of it is charted (from orbit): no fog there
		if (pl > 0.0) {
			vec3 lc = land_paint(w).rgb;
			base = mix(base, mix(vec3(dot(lc, vec3(0.33))), lc, 0.75) * 0.42, pl);
		}
		vec3 col = base * (0.45 + 0.85 * shade);
		float s = lu.x < 0.0 || lu.y < 0.0 || lu.x > 1.0 || lu.y > 1.0 ? texture(seen_wide_tex, (w - WIDE_0) / (WIDE_TEX * float(WIDE_N))).r : texture(seen_tex, lu).r;
		float seen = mix(1.0, max(smoothstep(0.15, 0.6, s), pl), fog);
		if (seen > 0.05) {
			col = mix(col, map_dress(w, axes.xy, axes.zw, m_per_px * px, col, k, pl, over, shade), seen);
		}
		// contours: thin every 10 m, brighter every 50 m; gated by slope so flat floors at a round height stay clean
		float slope = length(vec2(hx - h, hz - h)) / e;
		float band = e * max(slope, 0.004);
		float c10 = 1.0 - smoothstep(0.0, band * 0.9, abs(mod(h + 5.0, 10.0) - 5.0));
		float c50 = 1.0 - smoothstep(0.0, band * 0.9, abs(mod(h + 25.0, 50.0) - 25.0));
		float gate = smoothstep(0.004, 0.02, slope);
		col = mix(col, vec3(0.36, 0.38, 0.40), c10 * 0.55 * gate * (1.0 - smoothstep(8.0, 20.0, e)));
		col = mix(col, vec3(0.58, 0.60, 0.61), c50 * 0.75 * gate * (1.0 - smoothstep(30.0, 90.0, e)));
		// design system 12-24: finer 2.5 m lines only when zoomed in (a map pixel under ~1.5 m)
		float fine = 1.0 - smoothstep(mix(1.0, 7.0, pl), mix(1.6, 11.0, pl), m_per_px * px);
		if (fine > 0.0) {
			float c25 = 1.0 - smoothstep(0.0, band * 0.8, abs(mod(h + 1.25, 2.5) - 1.25));
			col = mix(col, vec3(0.30, 0.32, 0.34), c25 * 0.35 * gate * fine);
		}
		// rock pictures: bare rock gets a scatter of small stones (lit side + shadow), so rock reads as rock
		float rock = smoothstep(0.35, 0.7, k.b) * (1.0 - smoothstep(12.0, 30.0, e));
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
			float wn = smoothstep(0.03, 0.12, land_k(w + vec2(e * 1.5, 0.0)).g)
				* smoothstep(0.03, 0.12, land_k(w - vec2(e * 1.5, 0.0)).g)
				* smoothstep(0.03, 0.12, land_k(w + vec2(0.0, e * 1.5)).g)
				* smoothstep(0.03, 0.12, land_k(w - vec2(0.0, e * 1.5)).g);
			vec3 wcol = mix(vec3(0.431, 0.675, 0.871), vec3(0.204, 0.408, 0.588), step(0.5, wn));
			col = mix(col, wcol, wet);
		}
		// fog of war: land he has not seen stays dark, a faint relief only
		col = mix(vec3(0.05, 0.055, 0.065) + col * 0.42, col, seen);
		COLOR = vec4(col, 1.0);
	}
}
