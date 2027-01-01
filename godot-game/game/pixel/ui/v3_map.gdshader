shader_type canvas_item;
// Version 3 wrist map: the land drawn straight from the ground's own height + kinds pictures, in the colours of its
// ground. Thin contour every 10 m, a brighter one every 50 m (Grigor 12-14: height lines on the map), soft hill shading,
// water, woods. One look for the whole planet, Halden's valley too (Grigor 01-01: "It should be the same as the rest of
// the world"): all land is charted from orbit, only roads and places wait to be found (v3_device).
// Drawn on a coarse pixel grid (px) so the map reads as pixel art like the game.

#include "res://pixel/land.gdshaderinc"      // hmap, kmap: the valley and the wide land round it
#include "res://pixel/ui/map_land.gdshaderinc"
uniform vec4 charted = vec4(-768.0, -768.0, 3072.0, 1536.0); // how much of the land is on the map: x0, z0, w, d
uniform vec4 view = vec4(-400.0, -300.0, 800.0, 600.0);      // the world rect shown in this control: x0, z0, w, d
uniform vec4 axes = vec4(1.0, 0.0, 0.0, -1.0);              // world xz of the map's right (xy) and up (zw)
uniform vec2 size_px = vec2(300.0, 300.0);                  // control size in game px
uniform float px = 2.0;                                      // map pixel in game px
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
		vec4 feel;
		vec3 lc = map_paint(w, pl, k, tint, feel);
		vec3 base = mix(vec3(dot(lc, vec3(0.33))), lc, 0.75) * 0.42;
		vec3 col = base * (0.45 + 0.85 * shade);
		col = map_dress(w, axes.xy, axes.zw, m_per_px * px, col, k, lc, feel, over, shade);
		// contours: thin every 10 m, brighter every 50 m; gated by slope so flat floors at a round height stay clean
		float slope = length(vec2(hx - h, hz - h)) / e;
		float band = e * max(slope, 0.004);
		float c10 = 1.0 - smoothstep(0.0, band * 0.9, abs(mod(h + 5.0, 10.0) - 5.0));
		float c50 = 1.0 - smoothstep(0.0, band * 0.9, abs(mod(h + 25.0, 50.0) - 25.0));
		float gate = smoothstep(0.004, 0.02, slope);
		col = mix(col, vec3(0.36, 0.38, 0.40), c10 * 0.55 * gate * (1.0 - smoothstep(8.0, 20.0, e)));
		col = mix(col, vec3(0.58, 0.60, 0.61), c50 * 0.75 * gate * (1.0 - smoothstep(30.0, 90.0, e)));
		// finer 2.5 m lines when zoomed in (a map pixel under 7 to 11 m)
		float fine = 1.0 - smoothstep(7.0, 11.0, m_per_px * px);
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
		COLOR = vec4(col, 1.0);
	}
}
