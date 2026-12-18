// TERRAIN LIBRARY (ground detail layers). Each layer is one function: it takes the colour so far and returns it with the layer
// laid on, fades out by itself when its features drop under ~5 screen pixels (lod_px.x = pixels per metre), and works on any
// biome through three inputs: dry (0..1 how dry the ground is), the slope (nrm.y) and the biome colour already in col.
// Every layer also adds its relief (metres) to an inout height. terrain.gdshader turns that height into a bumped normal with
// screen derivatives, so plates, stones, slabs, gullies and crater bowls catch the sun and read as depth, not flat paint.
// Layers: g_plates (cracked mud / salt plates), g_stones (loose stones with a small shadow), g_gully (rain gullies down slopes),
//         g_scree (chips and flakes on steep rock), g_frost_k (helper: how much a shaded north slope holds frost).
// New layers are added here and listed in library/terrain/terrain.json.

// ground_px: screen pixels per metre at the 3 px art size (set by foliage.gd). Steady under the quality governor's resolution
// steps, so which layers show only changes when HE zooms, never by itself (Grigor 12-18: "the detail comes in and comes out")
global uniform float ground_px;

float g_fade(float feature_m) {
	return smoothstep(4.5, 10.0, ground_px * feature_m);
}

// ANTI-SHIMMER (Grigor 12-18: cracks and ground detail flickered from a distance). The view is orthographic, so one render pixel
// covers the same ground everywhere on screen: g_mpp() metres (the worst direction of the 3/4 tilt). Thin things (seams, cracks,
// stone discs, needle flecks) are drawn with g_band: its edge is smoothed over one pixel, and a band thinner than a pixel fades out
// instead of popping on and off as the camera slides. g_lod fades a repeating pattern to its mean when its period is under ~3 px.
// No screen derivatives: the layers return early per pixel, where dFdx/fwidth are not reliable.
float g_mpp() {
	return 1.5 / max(lod_px.x, 0.05);
}

// coverage of d < w (d >= 0), edge softened by `soft` (same units as d); fw = one render pixel in d's units. A band thinner than a
// pixel is drawn one pixel wide and lighter (about the same ink overall), so a crack stays a steady line instead of flickering
float g_band(float d, float w, float soft, float fw) {
	float we = max(w, fw * 0.6);
	float s = max(soft, fw * 0.5);
	return (1.0 - smoothstep(we - s, we + s, d)) * pow(w / we, 0.6);
}

// 1 while a pattern of period `size_m` spans 4+ art pixels, 0 under 2 (art pixels, so it holds still through quality steps)
float g_lod(float size_m) {
	return smoothstep(2.0, 4.0, size_m * ground_px / 1.5);
}

vec2 g_hash2(vec2 c) {
	return vec2(wx_hash(c + 1.3), wx_hash(c + 7.7));
}

// cracked mud and salt plates: a voronoi net, the seams dark with a pale lip, every plate a touch different in tone
vec3 g_plates(vec3 col, vec2 p, float dry, float flat_k, float salt, float basin, inout float h) {
	float amount = dry * flat_k * clamp(basin * 0.9 + salt, 0.0, 1.0);
	float fd = g_fade(1.1);
	if (amount * fd < 0.02) {
		return col;
	}
	vec2 q = p * 0.9 + 0.35 * vec2(wx_noise(p * 0.4), wx_noise(p * 0.4 + 9.0));
	vec2 ci = floor(q);
	vec2 cf = fract(q);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = g_hash2(ci + g);
			float d = length(g + o - cf);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = wx_hash(ci + g + 3.1);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float fwc = g_mpp() * 0.9 * 1.3;
	float seam = g_band(d2 - d1, 0.06, 0.03, fwc);
	float lip = smoothstep(0.09, 0.2, d2 - d1) * (1.0 - smoothstep(0.2, 0.34, d2 - d1)) * g_lod(0.3);
	vec3 c = col * (0.93 + 0.12 * id);
	c = mix(c, c * 1.08, lip * 0.5);
	c = mix(c, col * 0.5, seam);
	// relief (m): seams cut in, a lifted lip, every plate a little higher or lower than its neighbour
	h += amount * fd * (-0.07 * seam + 0.03 * lip);
	return mix(col, c, amount * fd);
}

// loose stones: scattered discs, lit top and a dark rim on the low side, size and number grow with gravel
vec3 g_stones(vec3 col, vec2 p, float grav, float slope_k, inout float hh) {
	float fd = g_fade(0.75);
	float amount = clamp(grav * 0.9 + slope_k * 0.5, 0.0, 1.0);
	if (amount * fd < 0.02) {
		return col;
	}
	vec3 outc = col;
	for (int s = 0; s < 2; s++) {
		float sc = s == 0 ? 3.0 : 1.4;
		vec2 q = p * sc + float(s) * 17.0;
		vec2 ci = floor(q);
		vec2 cf = fract(q);
		vec2 o = g_hash2(ci) * 0.5 + 0.25;
		float h = wx_hash(ci + 5.5);
		float present = step(1.0 - 0.38 * amount * (s == 0 ? 1.0 : 0.45), h);
		float r = (0.1 + 0.14 * wx_hash(ci + 2.2)) * (s == 0 ? 1.0 : 1.7);
		vec2 d = cf - o;
		float fwc = g_mpp() * sc;
		float disc = g_band(length(d), r * 0.92, r * 0.08, fwc);
		float shade = smoothstep(-r, r, dot(d, vec2(-0.6, 0.8)));
		vec3 stone = col * mix(0.76, 1.1, 1.0 - shade) * (0.88 + 0.2 * wx_hash(ci + 8.8));
		float rim = g_band(length(d - vec2(0.03, -0.045)), r * 1.15, r * 0.2, fwc) * (1.0 - disc) * clamp(0.8 * r / fwc - 0.5, 0.0, 1.0);
		outc = mix(outc, col * 0.78, rim * present * 0.4 * fd);
		outc = mix(outc, stone, disc * present * fd);
		hh += disc * present * fd * 0.9 * r / sc;      // a stone stands up about as high as it is wide
	}
	return outc;
}

// rain gullies: thin dark channels that run down the slope, branching by a warped ridge, deeper where it is steeper
vec3 g_gully(vec3 col, vec2 p, vec3 nrm, float dry, inout float h) {
	float steep = smoothstep(0.88, 0.7, nrm.y);
	float fd = g_fade(0.8);
	if (steep * fd < 0.02) {
		return col;
	}
	vec2 down = normalize(-nrm.xz + 0.0001);
	vec2 side = vec2(-down.y, down.x);
	vec2 q = vec2(dot(p, side), dot(p, down));
	float w = wx_noise(vec2(q.x * 0.5, q.y * 0.08)) * 2.4;
	float ridge = abs(wx_noise(vec2((q.x + w) * 0.9, q.y * 0.05 + 4.0)) - 0.5);
	float fwg = g_mpp() * 0.9 * 1.4;
	float gw = 0.5 * (0.035 + 0.02 * steep);
	float ch = g_band(ridge, gw, gw, fwg);
	ch *= smoothstep(0.3, 0.75, wx_noise(vec2(q.x * 0.06, q.y * 0.1 + 13.0)) + 0.25 * steep);
	vec3 c = mix(col, col * mix(0.62, 0.5, steep), ch * 0.8);
	// a pale gravel apron where the channel spreads out
	c = mix(c, col * 1.08, g_band(abs(ridge - 0.08), 0.0075, 0.0075, fwg) * 0.25 * steep);
	h -= ch * steep * fd * 0.14 * (0.55 + 0.45 * dry);      // the channel is cut into the slope
	return mix(col, c, steep * fd * (0.55 + 0.45 * dry));
}

// scree: flakes and chips thrown over steep ground, coarse and dark
vec3 g_scree(vec3 col, vec2 p, vec3 nrm, float grav, inout float hh) {
	float steep = smoothstep(0.93, 0.78, nrm.y);
	float fd = g_fade(0.75);
	if (steep * fd < 0.02) {
		return col;
	}
	vec2 q = p * 4.0;
	vec2 ci = floor(q);
	vec2 cf = fract(q);
	float h = wx_hash(ci + 21.0);
	float present = step(0.72 - 0.2 * grav, h);
	vec2 o = g_hash2(ci + 3.0) * 0.5 + 0.25;
	float chip = g_band(length((cf - o) * vec2(1.0, 1.7)), 0.15, 0.05, g_mpp() * 4.0 * 1.7);
	vec3 flake = col * mix(0.7, 1.15, wx_hash(ci + 4.4));
	hh += chip * present * steep * fd * 0.05;
	return mix(col, flake, chip * present * steep * fd);
}

// forest floor (from the old game's woodland ground): dark needle litter flecks, moss patches, bare soil showing through,
// all in a painted band so it reads at pixel size; fades with distance like the rest
vec3 g_forest_floor(vec3 col, vec2 p, float forest, vec3 nrm, inout float hh) {
	float amount = smoothstep(0.1, 0.6, forest);
	float fd = g_fade(0.6);
	if (amount * fd < 0.02) {
		return col;
	}
	float patch_n = wx_noise(p * 0.18 + 3.0) * 0.6 + wx_noise(p * 0.7 + 8.0) * 0.4;
	vec3 moss = vec3(0.30, 0.42, 0.18);
	vec3 litter = vec3(0.30, 0.20, 0.12);
	vec3 c = mix(col, mix(col, moss, 0.55), smoothstep(0.52, 0.66, patch_n) * 0.6);
	c = mix(c, litter, smoothstep(0.38, 0.28, patch_n) * 0.4);
	// needle flecks: tiny dashes along a fixed angle, dark on lit ground
	vec2 q = p * 5.0;
	vec2 ci = floor(q);
	vec2 cf = fract(q) - 0.5;
	float h = wx_hash(ci + 41.0);
	float ang = h * 6.2831;
	float along = dot(cf, vec2(cos(ang), sin(ang)));
	float across = dot(cf, vec2(-sin(ang), cos(ang)));
	float fwf = g_mpp() * 5.0;
	float fleck = g_band(abs(across), 0.05, 0.02, fwf) * g_band(abs(along), 0.16, 0.04, fwf) * step(0.55, h);
	c = mix(c, litter * 0.7, fleck * 0.7);
	// roots: a ridged network of thin dark ridges lying on the litter, thicker near trunks is not known here so it is even
	float rt = abs(wx_noise(p * 0.55 + 31.0) - 0.5);
	float root = g_band(rt, 0.0175, 0.0175, g_mpp() * 0.55 * 1.4) * smoothstep(0.3, 0.6, wx_noise(p * 0.12 + 5.0));
	c = mix(c, vec3(0.2, 0.14, 0.1), root * 0.55);
	hh += amount * fd * (0.07 * smoothstep(0.52, 0.66, patch_n) + 0.02 * fleck + 0.07 * root);      // moss cushions and root ridges stand proud of the litter
	return mix(col, c, amount * fd);
}

// shore sand (old game: sand at the shore, h < 4 m + noise): a pale damp band along any water, darker right at the waterline
vec3 g_shore(vec3 col, vec2 p, float y, float water_y, inout float hh) {
	float above = y - water_y;
	float band = 1.3 + 2.2 * wx_noise(p * 0.12 + 5.0) + 0.5 * wx_noise(p * 0.6);
	float k = (1.0 - smoothstep(band * 0.55, band, above)) * step(-0.2, above);
	vec3 sand = vec3(0.87, 0.80, 0.66) * (0.94 + 0.1 * wx_noise(p * 2.2));
	vec3 c = mix(col, sand, k * 0.85);
	float wet = 1.0 - smoothstep(0.0, 0.5 + 0.25 * wx_noise(p * 0.8), above);
	hh += k * 0.05 * sin(above * 9.0 + wx_noise(p * 0.5) * 6.0) * g_lod(0.7);      // wave-laid ripples in the sand band
	return mix(c, c * vec3(0.72, 0.7, 0.68), wet * 0.7 * step(-0.2, above));
}

// tundra (old game: cold ground goes grey): grey-tan mottles with pale frost patches and a few embedded stones
vec3 g_tundra(vec3 col, vec2 p, float cold, vec3 nrm, inout float hh) {
	float amount = smoothstep(0.15, 0.7, cold);
	float fd = g_fade(1.5);
	if (amount * fd < 0.02) {
		return col;
	}
	float n = wx_noise(p * 0.09 + 17.0) * 0.6 + wx_noise(p * 0.5 + 2.0) * 0.4;
	vec3 grey = vec3(0.55, 0.53, 0.47);
	vec3 c = mix(col, grey * (0.85 + 0.3 * n), 0.35 * amount);
	float frost = smoothstep(0.66, 0.74, wx_noise(p * 0.22 + 41.0)) * (0.6 + 0.4 * nrm.y);
	c = mix(c, vec3(0.86, 0.9, 0.93), frost * 0.28 * amount);
	hh += amount * fd * (0.05 * frost + 0.04 * (n - 0.5));      // frost lies in low drifts, the ground is lumpy
	return mix(col, c, fd);
}

// lava country (old game: V > 0.01 -> dark basalt 74,66,64 with mottling): broken slabs, pale cracks, small vesicle pits
vec3 g_lava_rock(vec3 col, vec2 p, float lava, vec3 nrm, inout float hh) {
	float amount = smoothstep(0.1, 0.55, lava + (wx_noise(p * 0.35) - 0.5) * 0.3);
	if (amount < 0.02) {
		return col;
	}
	float v = 0.8 + 0.3 * wx_noise(p * 0.45);
	vec3 base = vec3(0.075, 0.066, 0.064) * 2.0 * v;
	float fd = g_fade(0.9);
	if (fd > 0.02) {
		vec2 q = p * 0.7 + 0.3 * vec2(wx_noise(p * 0.3), wx_noise(p * 0.3 + 9.0));
		vec2 ci = floor(q);
		vec2 cf = fract(q);
		float d1 = 9.0;
		float d2 = 9.0;
		float id = 0.0;
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 g = vec2(float(i), float(j));
				float d = length(g + g_hash2(ci + g + 60.0) - cf);
				if (d < d1) {
					d2 = d1;
					d1 = d;
					id = wx_hash(ci + g + 6.6);
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
		float seam = g_band(d2 - d1, 0.08, 0.04, g_mpp() * 0.7 * 1.3);
		base *= (0.88 + 0.28 * id);
		base = mix(base, base * 1.6 + 0.02, seam * 0.5 * fd);
		float pit = step(0.93, wx_hash(floor(p * 6.0) + 70.0)) * g_band(length(fract(p * 6.0) - 0.5), 0.21, 0.09, g_mpp() * 6.0);
		base = mix(base, base * 0.45, pit * fd);
		hh += amount * fd * (0.05 * wx_noise(p * 0.8) - 0.1 * seam - 0.05 * pit);      // broken slabs, dropped seams, small pits
	}
	return mix(col, base, amount * 0.92);
}

// meteor craters (old game's Pell craters, sparse here): a dark bowl floor, a bright rim on the sun side, thrown-out pale rock;
// only on barren flats (cold land, lava fields). Colour only for now; no bowl in the height.
vec3 g_craters(vec3 col, vec2 p, float barren, inout float hh) {
	float fd = g_fade(3.0);
	if (barren * fd < 0.02) {
		return col;
	}
	vec2 q = p / 36.0;
	vec2 ci = floor(q);
	vec3 outc = col;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 cc = ci + g;
			float h = wx_hash(cc + 90.0);
			if (h > 0.2 * barren) {
				continue;
			}
			vec2 ctr = (cc + g_hash2(cc + 91.0) * 0.6 + 0.2) * 36.0;
			float R = 2.0 + 5.0 * wx_hash(cc + 92.0);
			vec2 d = p - ctr;
			float r = length(d) / R;
			float bowl = 1.0 - smoothstep(0.55, 0.95, r);
			float rim = smoothstep(0.85, 1.0, r) * (1.0 - smoothstep(1.0, 1.25, r));
			float sun = clamp(0.5 + 0.5 * dot(normalize(d + 0.0001), vec2(-0.6, 0.8)), 0.0, 1.0);
			float rays = smoothstep(1.0, 1.1, r) * (1.0 - smoothstep(1.6, 2.6, r)) * smoothstep(0.55, 0.8, wx_noise(vec2(atan(d.y, d.x) * 3.0 + cc.x, cc.y)));
			hh += (-0.06 * bowl + 0.03 * rim) * R * fd * barren;      // bowl down, rim up (shading only; the real ground height is unchanged)
			outc = mix(outc, col * (0.62 + 0.2 * (1.0 - sun)), bowl * 0.9 * fd);
			outc = mix(outc, col * 1.28 + 0.03, rim * (0.4 + 0.6 * sun) * fd);
			outc = mix(outc, col * 1.15 + 0.02, rays * 0.35 * fd);
		}
	}
	return outc;
}

// pad wear (old game: tyre marks, oil, scorch on the paving): scorch around the landing spot, oil spots, rubber arcs
vec3 g_pad_wear(vec3 slab, vec2 p, float ring_r) {
	float r = length(p);
	vec3 c = slab;
	float scorch = (1.0 - smoothstep(2.0, ring_r * 0.45, r)) * (0.55 + 0.45 * wx_noise(p * 0.7 + 3.0));
	c = mix(c, c * vec3(0.42, 0.4, 0.4), scorch * 0.7);
	vec2 oi = floor(p * 0.8);
	vec2 of = fract(p * 0.8);
	float oh = wx_hash(oi + 120.0);
	float oil = step(0.9, oh) * (1.0 - smoothstep(0.1, 0.32, length(of - 0.5 - (g_hash2(oi + 121.0) - 0.5) * 0.3)));
	c = mix(c, c * vec3(0.55, 0.57, 0.62), oil * 0.7);
	float arc = abs(wx_noise(vec2(atan(p.y, p.x) * 6.0, r * 0.35)) - 0.5);
	float tyre = g_band(arc, 0.015, 0.015, g_mpp() * max(0.35, 6.0 / max(r, 1.0)) * 1.3) * smoothstep(ring_r * 0.2, ring_r * 0.4, r) * (1.0 - smoothstep(ring_r * 0.8, ring_r, r));
	c = mix(c, c * 0.72, tyre * 0.5);
	return c;
}

// snow (terrain library): wind-sculpted drifts and sastrugi. Long low ridges laid along the wind, blue in the troughs, with broad
// dune-like swells; bright ground only. The drifts that bank against rocks are meshes (planet_stream.gd _drift).
vec3 g_snow(vec3 col, vec2 p, float lum, inout float hh) {
	float amount = smoothstep(0.5, 0.65, lum);
	float fd = g_fade(1.2);
	if (amount * fd < 0.02) {
		return col;
	}
	vec2 w = normalize(vec2(0.9, 0.44));
	vec2 q = vec2(dot(p, w), dot(p, vec2(-w.y, w.x)));
	float swell = wx_noise(vec2(q.x * 0.04, q.y * 0.16) + 12.0);
	float ridge = wx_noise(vec2(q.x * 0.12, q.y * 0.9) + 3.0);
	float saw = mix(0.2, smoothstep(0.55, 0.8, ridge), g_lod(1.1));
	hh += amount * fd * (0.22 * swell + 0.06 * saw);
	vec3 c = mix(col, col * vec3(0.84, 0.9, 1.0), smoothstep(0.35, 0.55, swell) * 0.0 + (1.0 - saw) * 0.12 * smoothstep(0.4, 0.7, swell));
	return mix(col, c, amount * fd);
}
