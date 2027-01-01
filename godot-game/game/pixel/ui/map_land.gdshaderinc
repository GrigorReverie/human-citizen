// What grows and lies on the land, as the wrist map and the plan map draw it: woods as single crowns, long grass as
// tufts, stones, mud, cracked lava. Every land has it, Halden's and the planet's alike (Grigor 12-31: "even on the map
// ... all of it should be to the same level"). Needs pixel/land.gdshaderinc and planet/lava.gdshaderinc first. Signs keep their size on the map: the
// cells they stand in double as the map zooms out (sizes that divide 65536, so nothing moves when x, z jump).

float map_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// the lands that lie round home, as PlanetRecipe.LANDS has them: ground colour, and how it is close up (Planet.feel).
// The valley and the wide land have no picture of their own lands, only kinds: woods, bare rock, tracks, salt, red rock
const vec3 HOME_SAND = vec3(0.859, 0.643, 0.424);
const vec3 HOME_WOODS = vec3(0.365, 0.451, 0.251);
const vec3 HOME_SALT = vec3(0.863, 0.847, 0.824);
const vec3 HOME_RED = vec3(0.722, 0.412, 0.290);

// the colour of the land, and its feel (grass, mud, cinder, leaf litter). pl: land_planet, k: land_k, tint: land_tint
vec3 map_paint(vec2 w, float pl, vec4 k, float tint, out vec4 feel) {
	feel = vec4(0.0);
	vec3 c = vec3(0.0);
	if (pl < 1.0) {
		float wood = smoothstep(0.15, 0.75, k.r);
		c = mix(HOME_SAND, HOME_SALT, clamp(tint, 0.0, 1.0));
		c = mix(c, HOME_RED, clamp(-tint, 0.0, 1.0));
		c = mix(c, HOME_WOODS, wood);
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.06, 1.0, 0.94), k.b * 0.5);
		c = mix(c, c * 1.15 + 0.03, k.a * 0.6);
		feel = mix(vec4(0.10, 0.0, 0.0, 0.0) * (1.0 - abs(tint)), vec4(0.62, 0.0, 0.0, 0.85), wood);
	}
	if (pl > 0.0) {
		c = mix(c, land_paint(w).rgb, pl);
		feel = feel * (1.0 - pl) + land_feel(w);                   // (land_feel has pl in it)
	}
	return c;
}

// w: the place, east/north: the map's right and up in the world, e: metres a map pixel, col: the bare map there,
// k: land_k, lc, feel: map_paint, over: metres of water (under 0: above it), shade: the hill's own light,
// lav: lava (lv_at)
vec3 map_dress(vec2 w, vec2 east, vec2 north, float e, vec3 col, vec4 k, vec3 lc, vec4 feel, float over, float shade, vec4 lav) {
	float lit = 0.45 + 0.85 * shade;
	vec2 gr = pl_grove(w);
	float near = 1.0 - smoothstep(14.0, 40.0, e);             // patches under a few pixels only sparkle
	float grass = land_grass(feel.x, gr);
	float dry = step(over, 0.0);
	vec2 mw = mod(w, 65536.0);
	// the ground's own patches, in three tones; quieter on bare sand, where names and roads have to read
	float lush = smoothstep(0.10, 0.45, feel.x);
	col *= mix(1.0, 1.0 - mix(0.07, 0.16, lush) * (1.0 - floor(gr.y * 2.99)), near);
	col = mix(col, col * vec3(1.42, 1.40, 1.05), grass * (1.0 - gr.x) * near * mix(0.45, 1.0, lush));
	float mud = land_mud(feel.y, over, gr.y) * near;
	col = mix(col, vec3(0.150, 0.120, 0.095) * lit, step(0.5, mud) * 0.85);
	// lava (01-01, Grigor: "on the map, if I see yellow or red, it should be visually what I see as well"): lav is what the
	// ground itself paints there (lv_at). Yellow: a wide one, nobody crosses it. Red: a stream a runner leaps, a map pixel
	// wide at least. Dark: cold crust, the line a stream has left and the bridges over the rivers
	if (lav.z < 90.0) {
		col = mix(col, col * 0.62, step(lav.z, max(e * 1.1, 1.2)) * near);
	}
	if (lav.y > 0.0) {
		if (lav.y <= LV_THIN) {
			col = mix(col, vec3(0.90, 0.13, 0.06), step(-0.55 * e, lav.x) * (1.0 - smoothstep(9.0, 26.0, e)));
		} else {
			col = mix(col, vec3(0.50, 0.13, 0.05), step(-1.6 * e, lav.x) * 0.8);
			col = mix(col, vec3(1.00, 0.47, 0.08), step(-0.5 * e, lav.x));
			col = mix(col, vec3(1.00, 0.78, 0.24), step(0.6 * e, lav.x));
		}
	}
	// small signs: a tuft of grass or a stone in some cells
	float c = exp2(ceil(log2(max(e * 4.0, 4.0))));
	vec2 id = floor(mw / c);
	float r = map_hash(id);
	vec2 at = (id + 0.25 + 0.5 * vec2(map_hash(id + 7.3), map_hash(id + 3.1))) * c;
	vec2 d = vec2(dot(mw - at, east), dot(mw - at, north)) / e;       // map pixels from the sign's foot
	if (dry > 0.5) {
		if (r < grass * 0.42) {
			float v = step(abs(abs(d.x) - max(d.y, 0.0) * 0.6), 0.6) * step(-0.5, d.y) * step(d.y, 2.0);
			col = mix(col, col * vec3(1.42, 1.44, 1.12), v);
		} else if (r > 0.86 + 0.10 * grass) {
			float bare = (1.0 - grass) * (1.0 - smoothstep(0.3, 0.8, k.r));
			float s = step(dot(d, d), 1.7);
			float under = step(dot(d - vec2(1.0, -1.0), d - vec2(1.0, -1.0)), 1.7) * (1.0 - s);
			col = mix(col, col * 1.42 + 0.018, s * bare);
			col = mix(col, col * 0.60, under * bare);
		}
	}
	// trees: single crowns where the woods stand, a lone one here and there on grass
	c = exp2(ceil(log2(max(e * 5.0, 8.0))));
	vec2 g = mw / c - 0.5;
	id = floor(g);
	float best = 9.0;
	vec3 crown = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 q = mod(id + vec2(float(i & 1), float(i >> 1)), 65536.0 / c);
		float a = map_hash(q + 17.7);
		vec2 jit = vec2(0.5) + 0.44 * (vec2(map_hash(q + 1.9), map_hash(q + 5.7)) - 0.5);
		vec2 off = mw - (id + vec2(float(i & 1), float(i >> 1)) + jit) * c;
		vec2 dm = vec2(dot(off, east), dot(off, north)) / c;
		bool cone = map_hash(q + 11.3) < 0.45;
		float rad = 0.30 + 0.14 * map_hash(q + 23.1);
		float far = cone ? max((abs(dm.x) * 1.9 + dm.y * 0.95) / rad, -dm.y / rad * 1.15) : length(dm) / rad;
		if (far > 1.45 || dm.y > best) {
			continue;
		}
		vec2 there = w - off;
		vec4 kt = land_k(there);
		float wood = smoothstep(0.38, 0.80, kt.r) * step(kt.g, 0.02);
		float lone = 0.05 * smoothstep(0.4, 0.8, land_planet(there) > 0.0 ? land_feel(there).x : 0.62 * smoothstep(0.15, 0.75, kt.r)) * step(kt.g, 0.02);
		if (a > max(wood, lone)) {
			continue;
		}
		if (far > 1.0) {
			if (best > 8.0 && dm.x > 0.0) {
				col *= 0.62;                                      // its shadow, to the lower right
			}
			continue;
		}
		best = dm.y;
		vec3 leaf = mix(vec3(0.105, 0.150, 0.085), lc * vec3(0.30, 0.38, 0.26), 0.6);
		leaf *= cone ? vec3(0.78, 0.92, 1.05) : vec3(1.0);
		leaf *= 0.85 + 0.35 * map_hash(q + 29.9);
		float side = cone ? step(dm.x, 0.0) : step(dot(dm, vec2(0.75, -0.65)), 0.02 * rad);
		crown = leaf * mix(0.62, 1.55, side) * mix(0.8, 1.1, shade);
	}
	return best < 8.0 ? crown : col;
}
