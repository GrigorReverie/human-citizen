// TERRAIN LIBRARY (ground detail layers). Each layer is one function: it takes the colour so far and returns it with the layer
// laid on, fades out by itself when its features drop under ~5 screen pixels (lod_px.x = pixels per metre), and works on any
// biome through three inputs: dry (0..1 how dry the ground is), the slope (nrm.y) and the biome colour already in col.
// Layers: g_plates (cracked mud / salt plates), g_stones (loose stones with a small shadow), g_gully (rain gullies down slopes),
//         g_scree (chips and flakes on steep rock), g_frost_k (helper: how much a shaded north slope holds frost).
// New layers are added here and listed in library/terrain/terrain.json.

float g_fade(float feature_m) {
	return smoothstep(4.5, 10.0, lod_px.x * feature_m);
}

vec2 g_hash2(vec2 c) {
	return vec2(wx_hash(c + 1.3), wx_hash(c + 7.7));
}

// cracked mud and salt plates: a voronoi net, the seams dark with a pale lip, every plate a touch different in tone
vec3 g_plates(vec3 col, vec2 p, float dry, float flat_k, float salt, float basin) {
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
	float seam = 1.0 - smoothstep(0.03, 0.09, d2 - d1);
	float lip = smoothstep(0.09, 0.2, d2 - d1) * (1.0 - smoothstep(0.2, 0.34, d2 - d1));
	vec3 c = col * (0.93 + 0.12 * id);
	c = mix(c, c * 1.08, lip * 0.5);
	c = mix(c, col * 0.5, seam);
	return mix(col, c, amount * fd);
}

// loose stones: scattered discs, lit top and a dark rim on the low side, size and number grow with gravel
vec3 g_stones(vec3 col, vec2 p, float grav, float slope_k) {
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
		float disc = 1.0 - smoothstep(r * 0.85, r, length(d));
		float shade = smoothstep(-r, r, dot(d, vec2(-0.6, 0.8)));
		vec3 stone = col * mix(0.76, 1.1, 1.0 - shade) * (0.88 + 0.2 * wx_hash(ci + 8.8));
		float rim = (1.0 - smoothstep(r * 0.95, r * 1.35, length(d - vec2(0.03, -0.045)))) * (1.0 - disc);
		outc = mix(outc, col * 0.78, rim * present * 0.4 * fd);
		outc = mix(outc, stone, disc * present * fd);
	}
	return outc;
}

// rain gullies: thin dark channels that run down the slope, branching by a warped ridge, deeper where it is steeper
vec3 g_gully(vec3 col, vec2 p, vec3 nrm, float dry) {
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
	float ch = 1.0 - smoothstep(0.0, 0.035 + 0.02 * steep, ridge);
	ch *= smoothstep(0.3, 0.75, wx_noise(vec2(q.x * 0.06, q.y * 0.1 + 13.0)) + 0.25 * steep);
	vec3 c = mix(col, col * mix(0.62, 0.5, steep), ch * 0.8);
	// a pale gravel apron where the channel spreads out
	c = mix(c, col * 1.08, smoothstep(0.015, 0.0, abs(ridge - 0.08)) * 0.25 * steep);
	return mix(col, c, steep * fd * (0.55 + 0.45 * dry));
}

// scree: flakes and chips thrown over steep ground, coarse and dark
vec3 g_scree(vec3 col, vec2 p, vec3 nrm, float grav) {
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
	float chip = 1.0 - smoothstep(0.1, 0.2, length((cf - o) * vec2(1.0, 1.7)));
	vec3 flake = col * mix(0.7, 1.15, wx_hash(ci + 4.4));
	return mix(col, flake, chip * present * steep * fd);
}

// forest floor (from the old game's woodland ground): dark needle litter flecks, moss patches, bare soil showing through,
// all in a painted band so it reads at pixel size; fades with distance like the rest
vec3 g_forest_floor(vec3 col, vec2 p, float forest, vec3 nrm) {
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
	float fleck = (1.0 - smoothstep(0.03, 0.07, abs(across))) * (1.0 - smoothstep(0.12, 0.2, abs(along))) * step(0.55, h);
	c = mix(c, litter * 0.7, fleck * 0.7);
	return mix(col, c, amount * fd);
}
