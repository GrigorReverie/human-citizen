// How the sights of a land are painted (01-01, Grigor: "Make sure they are better looking than that"): layered cliffs,
// falling water, lava, hot springs. Included by ground.gdshader after land.gdshaderinc and pixel_common.gdshaderinc.
// Everything is worked out in world metres and drawn in whole art pixels by the camera's grid, so nothing swims.

// a noise carried along by a stream without ever smearing: two copies, each starts again while the other shows
float sp_drift(vec2 p, vec2 v, float t, float every) {
	float a = fract(t / every);
	float b = fract(t / every + 0.5);
	float na = px_noise(p - v * (a - 0.5) * every);
	float nb = px_noise(p + 37.0 - v * (b - 0.5) * every);
	return mix(na, nb, abs(a * 2.0 - 1.0));
}

// rock that stands up: beds of different hardness, blocks between joints, lit tops and dark seams, streaks where water
// runs down it. u: metres along the face (to the right of the picture), y: height, c: the land's own rock
vec3 sp_cliff(vec3 c, vec2 nz, float u, float y, float steep, float pxm, float seed) {
	float warp = px_noise(nz / 31.0 + 5.0) * 2.4 + px_noise(nz / 9.0 + 2.0) * 0.5;
	float v = y + warp;
	// great beds, four to seven metres, each its own shade
	float big = v / 5.3;
	float bi = floor(big + 0.30 * sin(big * 2.1));
	float tone = px_hash(vec2(bi, 3.0 + seed));
	vec3 o = c * mix(0.80, 1.17, tone);
	o = mix(o, o * vec3(1.10, 0.95, 0.84), step(0.62, px_hash(vec2(bi, 11.0))) * 0.8);
	// courses inside them, and the blocks of each
	float thick = mix(0.85, 1.7, px_hash(vec2(bi, 5.0)));
	float cv = (v + (px_noise(vec2(u / 6.0, v / 3.0)) - 0.5) * 1.1) / thick;
	float ci = floor(cv);
	float cf = cv - ci;
	float fine = 1.0 - smoothstep(0.16, 0.42, pxm / thick);
	float wide = mix(2.0, 8.5, px_hash(vec2(ci, 7.0)));
	float bu = u / wide + px_hash(vec2(ci, 13.0)) * 9.0 + (px_noise(vec2(u / 3.0, ci)) - 0.5) * 0.5;
	float bid = floor(bu);
	float bf = (bu - bid) * wide;
	float one = px_hash(vec2(bid, ci * 3.0 + 1.0));
	o *= 1.0 + (one - 0.5) * 0.20 * fine;
	float seam = max(pxm, 0.10);
	float gap = step(bf, seam) * step(0.5, one);
	float under = step(cf * thick, seam);
	float top = step((1.0 - cf) * thick, seam * 1.3) * (1.0 - gap);
	o *= 1.0 - (under * (0.12 + 0.28 * one) + gap * 0.24) * fine * steep;
	o *= 1.0 + top * 0.17 * fine * steep;
	// clefts from top to bottom
	float cl = px_noise(vec2(u / 4.2 + (px_noise(nz / 5.0) - 0.5) * 0.5, y / 90.0) + 19.0);
	o *= 1.0 - smoothstep(0.030, 0.0, abs(cl - 0.5)) * 0.42 * steep;
	// dark streaks under the rim, pale ones from salts
	float st = px_noise(vec2(u / 1.3, y / 14.0 + seed));
	o = mix(o, o * vec3(0.72, 0.70, 0.74), smoothstep(0.66, 0.80, st) * 0.55 * steep);
	o = mix(o, o * 1.16 + 0.02, smoothstep(0.30, 0.20, st) * 0.45 * steep);
	return o;
}

// the colours of heat, 0 a dull red skin .. 1 nearly white, in the few steps a painter would mix
vec3 sp_heat(float h) {
	h = floor(clamp(h, 0.0, 1.0) * 8.0 + 0.5) / 8.0;
	vec3 c = mix(vec3(0.26, 0.030, 0.030), vec3(0.72, 0.085, 0.030), smoothstep(0.0, 0.26, h));
	c = mix(c, vec3(1.00, 0.30, 0.045), smoothstep(0.22, 0.50, h));
	c = mix(c, vec3(1.00, 0.62, 0.13), smoothstep(0.48, 0.74, h));
	return mix(c, vec3(1.00, 0.93, 0.58), smoothstep(0.72, 1.0, h));
}

// lava (01-01, Grigor: "yellow would be like glowing red, glowing basically hot lava", "Red should be like a little stream"):
// it glows wherever it is open, marbled by its own flow, and rafts of black crust ride on it, broken into plates.
// d: metres in from its edge, hw: half its width, v: how it runs, m/s. Returns the colour it gives off (a: crust there)
vec4 sp_lava(vec2 nz, vec2 v, float d, float hw, float t, float pxm) {
	vec2 q = nz - floor(nz / 512.0) * 512.0;
	float every = 9.0;
	v *= min(1.0, 1.1 / max(length(v), 0.01));
	bool thin = hw <= 1.6;
	// seen from higher up everything on it is bigger, so it never gets finer than the eye can take
	float big = pow(2.0, max(ceil(log2(max(pxm, 0.01) / 0.42)), 0.0));
	// the glowing melt: broad slow tongues of brighter and darker heat, a finer marbling in them, and close by the skin
	// that forms on it, drawn out into strings and wrinkles, with the bright melt between
	float fit = big * (thin ? 0.42 : 1.0);
	float m1 = sp_drift(q / (4.6 * fit), v / (4.6 * fit), t, every);
	float m2 = sp_drift(q / (1.5 * fit) + m1 * 1.7, v * 1.2 / (1.5 * fit), t, 5.0);
	float m3 = sp_drift(q / (0.55 * fit) + m2 * 1.3, v * 1.3 / (0.55 * fit), t, 3.5);
	float close_ = smoothstep(0.11, 0.04, pxm);
	float skin = 0.0;
	if (close_ > 0.0) {
		float s1 = sp_drift((q + (vec2(m2, m3) - 0.5) * 1.5) / vec2(0.40, 0.33), v / 0.37, t, 4.0);
		float s2 = px_noise(q / 0.11 + m3 * 2.0);
		skin = (smoothstep(0.50, 0.62, s1) * 0.30 + (s2 - 0.5) * 0.12 - smoothstep(0.34, 0.22, s1) * 0.16) * close_;
	}
	float in_ = smoothstep(0.0, thin ? 0.9 : 2.4, d);
	float h = (thin ? 0.24 : 0.33) + (m1 - 0.5) * 0.55 + (m2 - 0.5) * 0.50 + (m3 - 0.5) * 0.28 * smoothstep(0.5, 0.2, pxm) + in_ * (thin ? 0.20 : 0.22);
	h -= skin;
	h += 0.05 * sin(t * 1.1 + px_noise(q / 21.0) * 6.0);      // (it breathes)
	vec3 c = sp_heat(h);
	// the rafts
	float where = px_noise(q / (17.0 * big) + 3.0) * 0.6 + px_noise(q / (6.0 * big)) * 0.4;
	float raft = thin ? smoothstep(0.60, 0.72, m1 * 0.5 + where * 0.5) * 0.7 : smoothstep(0.50, 0.66, where + 0.12 * (1.0 - in_));
	float crust = 0.0;
	if (raft > 0.02) {
		vec3 sum = vec3(0.0);
		for (int i2 = 0; i2 < 2; i2++) {
			float a = fract(t / every + float(i2) * 0.5);
			float size = (thin ? 0.9 : 2.7) * big;
			vec2 p = (q - v * (a - 0.5) * every) / size + float(i2) * 7.3;
			p += (vec2(px_noise(p * 0.7), px_noise(p * 0.7 + 9.0)) - 0.5) * 1.1;
			vec2 id = floor(p);
			float d1 = 9.0;
			float d2 = 9.0;
			float who = 0.0;
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 g = id + vec2(float(i), float(j));
					vec2 e = g + 0.15 + 0.7 * vec2(px_hash(g), px_hash(g + 31.0)) - p;
					float dd = dot(e, e);
					if (dd < d1) { d2 = d1; d1 = dd; who = px_hash(g + 5.0); } else if (dd < d2) { d2 = dd; }
				}
			}
			float gap = sqrt(d2) - sqrt(d1);
			float w = mix(0.60, 0.13, raft) * mix(0.7, 1.4, who) + pxm / size * 0.3;
			float solid = smoothstep(w, w + 0.05 + pxm / size * 0.5, gap);
			vec3 pc = mix(vec3(0.085, 0.050, 0.052), vec3(0.165, 0.100, 0.092), who);      // the plate, its edges still dull red
			pc *= 1.0 + 0.45 * step(0.62, px_noise(p * 3.1));
			pc = mix(pc, vec3(0.50, 0.055, 0.025), (1.0 - smoothstep(w, w + 0.26, gap)) * 0.8);
			float part = 1.0 - abs(a * 2.0 - 1.0);
			sum += mix(c, pc, solid) * part;
			crust += solid * part;
		}
		c = sum;
	}
	return vec4(c, crust);
}

// lava that has cooled: the crust that bridges it, and the bed it has left
vec3 sp_crust(vec2 nz, float pxm) {
	vec2 q = nz - floor(nz / 512.0) * 512.0;
	vec2 p = q / 1.9 + (vec2(px_noise(q / 2.6), px_noise(q / 2.6 + 9.0)) - 0.5) * 1.2;
	vec2 id = floor(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float who = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = id + vec2(float(i), float(j));
			vec2 e = g + 0.15 + 0.7 * vec2(px_hash(g), px_hash(g + 31.0)) - p;
			float dd = dot(e, e);
			if (dd < d1) { d2 = d1; d1 = dd; who = px_hash(g + 5.0); } else if (dd < d2) { d2 = dd; }
		}
	}
	float gap = sqrt(d2) - sqrt(d1);
	vec3 c = mix(vec3(0.150, 0.118, 0.118), vec3(0.250, 0.205, 0.198), who) * (1.0 + 0.30 * (px_noise(q / 0.34) - 0.5));
	float close_ = smoothstep(0.13, 0.05, pxm);      // close by: wrinkled skin, finer cracks, ash blown into the dips
	float w = px_noise(q / 0.9 + who * 9.0);
	c *= 1.0 + (step(fract(w * 7.0 + q.x * 0.3), 0.30) * 0.16 - step(0.70, fract(w * 7.0 + q.x * 0.3)) * 0.14) * close_;
	c *= 1.0 - 0.40 * close_ * (1.0 - smoothstep(0.012, 0.035, abs(px_noise(q / 0.62 + 4.0) - 0.5))) * step(0.5, px_noise(q / 1.1 + 40.0));
	c = mix(c, vec3(0.40, 0.38, 0.38), smoothstep(0.60, 0.74, px_noise(q / 1.4 + 70.0) + (px_noise(q / 0.16) - 0.5) * 0.25) * 0.55);
	return mix(c, c * 0.42, 1.0 - smoothstep(0.05, 0.05 + max(0.06, pxm * 0.4), gap));
}

// and the glow that still stands in its cracks, added to it by day as in the dark. near: metres to what still flows
vec3 sp_crust_glow(vec2 nz, float near, float t, float pxm) {
	float hot = exp(-near / 1.7);
	if (hot < 0.03) {
		return vec3(0.0);
	}
	vec2 q = nz - floor(nz / 512.0) * 512.0;
	float ck = abs(px_noise(q / 1.5 + 21.0) - 0.5) + abs(px_noise(q / 0.5) - 0.5) * 0.10;
	return sp_heat(0.28 + 0.4 * hot) * (1.0 - smoothstep(0.015, 0.045 + pxm * 0.05, ck)) * hot * (0.85 + 0.15 * sin(t * 1.7 + q.x));
}

// a hot spring: blue where it is deep, then the colours of what lives in the heat, ring by ring. d: depth, under 0 the
// metres from its shore; m: how much sinter and run-off lies there; c1 its sinter, c2 its rust
vec3 sp_spring(float d, float m, vec3 c1, vec3 c2, vec2 nz, vec3 land) {
	float w = (px_noise(nz / 2.1 + 3.0) - 0.5) * 0.9 + (px_noise(nz / 0.6) - 0.5) * 0.35;
	if (d > 0.0) {
		float q = d + w * 0.35;
		vec3 c = mix(vec3(0.86, 0.72, 0.30), vec3(0.42, 0.70, 0.42), smoothstep(0.1, 0.7, q));
		c = mix(c, vec3(0.16, 0.66, 0.68), smoothstep(0.7, 1.7, q));
		c = mix(c, vec3(0.07, 0.42, 0.66), smoothstep(1.9, 3.8, q));
		return mix(c, vec3(0.03, 0.20, 0.44), smoothstep(4.2, 7.5, q));
	}
	float o = -d + w * 2.2;
	vec3 c = mix(vec3(0.93, 0.66, 0.20), vec3(0.88, 0.42, 0.13), smoothstep(0.4, 2.6, o));
	c = mix(c, c2 * 0.92, smoothstep(2.4, 5.5, o));
	float run = smoothstep(0.50, 0.62, m);
	c = mix(c, c1 * (0.90 + 0.16 * px_noise(nz / 1.4)), smoothstep(4.5, 9.0, o) * (1.0 - run * 0.85));
	// each low step throws a thin shade and has a white lip
	return mix(land, c, smoothstep(0.10, 0.42, m + w * 0.16));
}

// rock of another make (the sight's own kind, sights.py): 8, 9 ice, 11 columns, 12 sinter, 13 thin swirling beds.
// u, y, pxm as in sp_cliff; c1, c2 the sight's colours
vec3 sp_own_rock(float kind, vec3 c, vec3 c1, vec3 c2, vec2 nz, float u, float y, float pxm) {
	if (kind < 9.5) {
		float a = px_noise(vec2(u / 1.1, y / 9.0)) * 0.6 + px_noise(vec2(u / 0.35, y / 4.0)) * 0.4;
		vec3 o = mix(vec3(0.22, 0.47, 0.70), vec3(0.50, 0.73, 0.87), smoothstep(0.25, 0.62, a));
		o = mix(o, vec3(0.83, 0.92, 0.97), smoothstep(0.60, 0.72, a));
		float bed = abs(fract(y / 2.7 + px_noise(nz / 19.0) * 1.3) - 0.5);
		return o * (kind < 8.5 ? 1.0 - 0.16 * smoothstep(0.44, 0.47, bed) : 1.0);
	}
	if (kind < 11.5) {
		// columns as thick as a man is tall, each its own grey, with a lit edge and a dark one, broken across now and then
		float w = u / 1.7 + (px_noise(vec2(u / 9.0, 3.0)) - 0.5) * 0.6;
		float id = floor(w);
		float f = w - id;
		float who = px_hash(vec2(id, 7.0));
		vec3 o = c1 * mix(0.78, 1.30, who);
		o *= f < 0.30 ? 0.72 : (f < 0.78 ? 1.0 : 1.26);
		float e = max(pxm / 1.7, 0.06);
		o *= 1.0 - 0.55 * step(f, e);
		float jy = y / mix(1.1, 2.6, px_hash(vec2(id, 9.0))) + who * 7.0;
		o *= 1.0 - 0.32 * step(fract(jy), max(pxm / 1.6, 0.07));
		return mix(o, o * vec3(1.18, 0.98, 0.72), smoothstep(0.62, 0.75, px_noise(vec2(u / 5.0, y / 6.0 + 9.0))) * 0.6);
	}
	if (kind < 12.5) {
		float a = px_noise(vec2(u / 0.55, y / 3.2));
		vec3 o = mix(c1 * 0.86, c1 * 1.04, smoothstep(0.3, 0.7, a));
		return mix(o, c2, smoothstep(0.58, 0.72, px_noise(vec2(u / 1.6, y / 7.0 + 5.0))) * 0.55);
	}
	float v = y + (px_noise(nz / 23.0) * 9.0 + px_noise(nz / 7.0 + 3.0) * 2.6 + px_noise(vec2(u / 2.6, y / 3.1)) * 0.5);
	float b = px_hash(vec2(floor(v / 0.62), 3.0));
	float big = px_noise(vec2(v / 4.6, 9.0));
	vec3 o = mix(vec3(0.60, 0.27, 0.19), vec3(0.88, 0.50, 0.29), smoothstep(0.25, 0.70, big));
	o = mix(o, vec3(0.93, 0.68, 0.45), smoothstep(0.70, 0.80, big));
	o = mix(o, vec3(0.47, 0.24, 0.27), smoothstep(0.24, 0.16, big));
	return o * mix(0.88, 1.10, b) * (1.0 - 0.14 * step(fract(v / 0.62), max(pxm / 0.62, 0.12)));
}

// m: a brine pool's own colour, 0..1
// what else may lie in a hollow: 3 ice, 4 brine, 5 mud, 6 milky water (PlanetSights.LIQUIDS). d: its depth
vec3 sp_pool(float liq, float d, float m, vec2 nz, vec3 c1, float t, float pxm, out float shine) {
	shine = 0.0;
	if (liq < 3.5) {
		float ck = abs(px_noise(nz / 5.0 + 9.0) - 0.5) + abs(px_noise(nz / 1.4) - 0.5) * 0.12;
		vec3 o = mix(vec3(0.58, 0.79, 0.90), vec3(0.20, 0.50, 0.70), smoothstep(0.1, 1.6, d + (px_noise(nz / 2.3) - 0.5) * 0.8));
		shine = 0.5;
		return mix(vec3(0.86, 0.94, 0.98), o, smoothstep(0.008, 0.022 + pxm * 0.05, ck));
	}
	if (liq < 4.5) {
		// every pool has its own colour, by what lives in the salt
		float w = mix(0.33, 0.64, clamp(m + (px_noise(nz / 9.0 + 7.0) - 0.5) * 0.10, 0.0, 1.0));
		vec3 a = mix(vec3(0.80, 0.33, 0.42), vec3(0.93, 0.56, 0.42), smoothstep(0.36, 0.44, w));
		a = mix(a, vec3(0.50, 0.72, 0.58), smoothstep(0.45, 0.50, w));
		a = mix(a, vec3(0.20, 0.64, 0.68), smoothstep(0.52, 0.60, w));
		float q = d + (px_noise(nz / 1.9) - 0.5) * 0.22;
		vec3 o = mix(mix(c1, a, 0.45), a, step(0.16, q));
		o = mix(o, a * vec3(0.80, 0.82, 0.88), step(0.55, q));
		shine = 0.55;
		return mix(o, a * vec3(0.62, 0.66, 0.78), step(1.05, q));
	}
	if (liq < 5.5) {
		// bubbles rise, swell, burst and leave their rings
		vec3 o = mix(vec3(0.44, 0.41, 0.38), vec3(0.56, 0.53, 0.49), px_noise(nz / 1.7 + t * 0.05));
		vec2 g = floor(nz / 1.35);
		for (int j = 0; j < 2; j++) {
			for (int i = 0; i < 2; i++) {
				vec2 q = floor(nz / 1.35 - 0.5) + vec2(float(i), float(j));
				float h = px_hash(q);
				float a = fract(t * mix(0.16, 0.45, h) + h * 9.0);
				vec2 m = (q + 0.5 + (vec2(px_hash(q + 3.0), px_hash(q + 8.0)) - 0.5) * 0.6) * 1.35;
				float r = distance(nz, m);
				if (a < 0.35) {
					float R = a * 1.25;
					o = r < R ? mix(o * 0.80, vec3(0.80, 0.78, 0.73), step(R * 0.35, dot(nz - m, normalize(vec2(-0.3, 0.9))) + R * 0.2) * 0.8) : o;
				} else {
					float R = (a - 0.35) * 1.3 + 0.12;
					o *= 1.0 - 0.28 * step(abs(r - R), max(pxm * 0.5, 0.05)) * (1.0 - a);
				}
			}
		}
		shine = 0.12;
		return o;
	}
	vec3 o = mix(vec3(0.74, 0.88, 0.86), vec3(0.36, 0.72, 0.76), smoothstep(0.05, 0.9, d + (px_noise(nz / 1.1) - 0.5) * 0.2));
	shine = 0.45;
	return o;
}
