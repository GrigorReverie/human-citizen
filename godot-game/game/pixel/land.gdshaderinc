// The land's pictures, one way to read them (Grow the map, 12-29). hmap and kmap each hold two pictures (built once by
// pixel/pixel_ground.gd):
//   rows 0..767     the valley, 2 m a texel (1536 x 768), as it always was
//   rows 768..1791  the land round it, 24 m a texel (1024 x 1024 = 24.6 km), pixel/wide/wide_map.gd
//                   and beside it (columns 1024..1535) the whole planet: the globe and its relief, pixel/planet/planet.gd
// Everything that needs the ground's height or kinds asks these functions, so nobody has to know which one it stands on.
// The far land is read through a cubic B-spline (its texels are big: plain mixing showed them as flat facets), which
// also gives the slope from the same 16 reads. Past its edge it is mirrored, so the land never ends in a smear.
uniform sampler2D hmap : filter_nearest, repeat_disable;
uniform sampler2D kmap : filter_linear, repeat_disable;
uniform float wide_on = 1.0;                                  // link wide=0: the valley's edge smeared on, as before

global uniform float planet_on;                               // past the wide land: 0 = mirrored on (link planet=0), 1 = the planet
global uniform vec2 planet_uv;                          // the globe's cell at x, z = 0 now (Planet.uv)

const vec4 VAL = vec4(-768.0, -768.0, 3072.0, 1536.0);        // the valley's world rect: x0, z0, width, depth (m)
const ivec2 VAL_N = ivec2(1536, 768);
const vec2 VAL_H = vec2(-20.0, 140.0);
const vec2 WIDE_0 = vec2(-12288.0, -12288.0);
const float WIDE_TEX = 24.0;
const int WIDE_N = 1024;
const float WIDE_H0 = -10.0;
const float WIDE_Q = 0.125;
const float LAND_JOIN = 48.0;
const vec2 KMAP_N = vec2(1536.0, 2048.0);

// 0 inside the valley, 1 outside, crossing over in its last metres
float land_wide(vec2 xz) {
	vec2 a = xz - VAL.xy;
	vec2 b = VAL.xy + VAL.zw - xz;
	return (1.0 - smoothstep(0.0, LAND_JOIN, min(min(a.x, a.y), min(b.x, b.y)))) * wide_on;
}

float val_px(ivec2 p) {
	vec4 c = texelFetch(hmap, clamp(p, ivec2(0), VAL_N - 1), 0);
	return VAL_H.x + (c.r * 255.0 * 256.0 + c.g * 255.0) / 65535.0 * (VAL_H.y - VAL_H.x);
}

float val_h(vec2 xz) {
	vec2 t = (xz - VAL.xy) / VAL.zw * vec2(VAL_N) - 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = t - floor(t);
	return mix(mix(val_px(i), val_px(i + ivec2(1, 0)), f.x), mix(val_px(i + ivec2(0, 1)), val_px(i + ivec2(1, 1)), f.x), f.y);
}

float wide_px(ivec2 p) {
	p = ivec2(p.x < 0 ? -1 - p.x : p.x, p.y < 0 ? -1 - p.y : p.y);
	p = ivec2(p.x >= WIDE_N ? 2 * WIDE_N - 1 - p.x : p.x, p.y >= WIDE_N ? 2 * WIDE_N - 1 - p.y : p.y);
	vec4 c = texelFetch(hmap, clamp(p, ivec2(0), ivec2(WIDE_N - 1)) + ivec2(0, VAL_N.y), 0);
	return WIDE_H0 + (c.r * 255.0 * 256.0 + c.g * 255.0) * WIDE_Q;
}


// ---- the planet (12-31): the same sums as Planet.ground (pixel/planet/planet.gd: change both)
#include "res://pixel/planet/sights.gdshaderinc"
const ivec2 PL_AT = ivec2(1024, 768);
const vec2 PL_N = vec2(510.0, 254.0);
const vec2 PL_CELL = vec2(1999.0214, 2006.8915);              // metres a cell, east and north
const float PL_SEA = 2.0;
const float PL_GLADE = 0.34;                                  // a glade's share of its forest's green floor (Planet.GLADE)

// 0 on the hand-made land, 1 out on the planet
float land_planet(vec2 xz) {
	return planet_on > 0.0 ? 1.0 - smoothstep(0.0, 2400.0, -WIDE_0.x - max(abs(xz.x), abs(xz.y))) : 0.0;
}

// the globe's cell of a place (z: -1 where he has come over a pole and south is up)
vec3 pl_cell(vec2 xz) {
	vec2 c = planet_uv + vec2((xz.x + xz.y) / PL_CELL.x, (xz.y - xz.x) / PL_CELL.y) * 0.70710678;
	c.y = mod(c.y, PL_N.y * 2.0);
	float s = 1.0;
	if (c.y >= PL_N.y) {
		c = vec2(c.x + PL_N.x * 0.5, PL_N.y * 2.0 - c.y);
		s = -1.0;
	}
	return vec3(mod(c.x, PL_N.x), min(c.y, PL_N.y - 0.001), s);
}

float pl_px(ivec2 p) {
	vec2 c = texelFetch(hmap, PL_AT + p, 0).rg;
	return -100.0 + (c.r * 255.0 * 256.0 + c.g * 255.0) * WIDE_Q;
}

// how the ground is shaped here: metres of hills, ridges, dunes, steps
vec4 pl_shape(vec2 c) {
	vec2 t = c + 0.5;
	ivec2 i = PL_AT + ivec2(floor(t)) + ivec2(0, 512);
	t = fract(t);
	return mix(mix(texelFetch(kmap, i, 0), texelFetch(kmap, i + ivec2(1, 0), 0), t.x),
			mix(texelFetch(kmap, i + ivec2(0, 1), 0), texelFetch(kmap, i + ivec2(1, 1), 0), t.x), t.y) * 128.0;
}

// groves (x: 1 where trees stand together, 0 in a glade) and patches (y), as Planet.grove
vec2 pl_grove(vec2 xz) {
	vec2 t = xz / 8.0 - 0.5;
	ivec2 p = ivec2(floor(t));
	t = fract(t);
	ivec2 o = PL_AT + ivec2(256, 768);
	return mix(mix(texelFetch(hmap, o + (p & ivec2(255)), 0).rg, texelFetch(hmap, o + ((p + ivec2(1, 0)) & ivec2(255)), 0).rg, t.x),
			mix(texelFetch(hmap, o + ((p + ivec2(0, 1)) & ivec2(255)), 0).rg, texelFetch(hmap, o + ((p + 1) & ivec2(255)), 0).rg, t.x), t.y);
}

// how the ground is close up here, straight from the globe's cells (land_feel wanders with the lands' borders)
vec4 pl_feel(vec2 c) {
	vec2 t = c + 0.5;
	ivec2 i = PL_AT + ivec2(floor(t)) + ivec2(0, 768);
	t = fract(t);
	return mix(mix(texelFetch(kmap, i, 0), texelFetch(kmap, i + ivec2(1, 0), 0), t.x),
			mix(texelFetch(kmap, i + ivec2(0, 1), 0), texelFetch(kmap, i + ivec2(1, 1), 0), t.x), t.y);
}

// the water level over a swamp's hollows: this far under the land's own middle height (Planet.POOL)
float pl_pool(vec4 feel) {
	return mix(30.0, 1.3, feel.g);
}

// what the land makes of a river: x its level, y how deep it may cut, z how full it is, w how far its banks reach
// (mid: the land's middle height, s: pl_shape. Planet.river_of: change both)
vec4 pl_river(float mid, vec4 s, vec4 feel) {
	float steps = s.w / 90.0;
	return vec4(max(PL_SEA, mid - min(pl_pool(feel), 0.55 * s.x + 1.0 + 3.0 * steps)),
			clamp((s.x - 1.5) / 3.0, 0.0, 1.0) * (1.0 - clamp(s.z / 10.0, 0.0, 1.0)),
			clamp(smoothstep(0.12, 0.30, feel.x) + feel.z + steps + s.y / 30.0, 0.0, 1.0),
			mix(95.0, 42.0, clamp(steps, 0.0, 1.0)));
}

// height, rise along x and z, and the water level there, before the water is laid over it
// riv: the river nearest to here: how far its middle (signed), half its width (0 = none), which way its far side lies
vec4 pl_bare(vec2 xz, out vec4 riv) {
	vec3 c = pl_cell(xz);
	ivec2 i = ivec2(floor(c.xy));
	vec2 f = c.xy - vec2(i) - 0.5;
	vec2 lo = 0.5 - f;
	vec2 hi = 0.5 + f;
	vec2 w[3] = vec2[3](0.5 * lo * lo, 0.75 - f * f, 0.5 * hi * hi);
	vec2 d[3] = vec2[3](-lo, -2.0 * f, hi);
	vec3 o = vec3(0.0);
	for (int b = 0; b < 3; b++) {
		for (int a = 0; a < 3; a++) {
			o += pl_px(i + ivec2(a, b)) * vec3(w[a].x * w[b].y, d[a].x * w[b].y, w[a].x * d[b].y);
		}
	}
	o.yz = vec2(o.y / PL_CELL.x - c.z * o.z / PL_CELL.y, o.y / PL_CELL.x + c.z * o.z / PL_CELL.y) * 0.70710678;
	vec4 s = pl_shape(c.xy);
	vec4 feel = pl_feel(c.xy);
	float lv = max(PL_SEA, o.x - pl_pool(feel));
	vec4 rp = pl_river(o.x, s, feel);
	vec2 t = xz / 32.0 - 0.5;
	ivec2 q = ivec2(floor(t));
	f = t - floor(t);
	vec2 g = 1.0 - f;
	vec2 w4[4] = vec2[4](g * g * g / 6.0, (3.0 * f * f * f - 6.0 * f * f + 4.0) / 6.0, (3.0 * g * g * g - 6.0 * g * g + 4.0) / 6.0, f * f * f / 6.0);
	vec2 d4[4] = vec2[4](-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f);
	bool two = s.z + s.w > 0.05;
	for (int b = 0; b < 4; b++) {
		for (int a = 0; a < 4; a++) {
			ivec2 p = q + ivec2(a - 1, b - 1);
			vec2 r = texelFetch(hmap, PL_AT + ivec2(0, 256) + (p & ivec2(511)), 0).rg;
			float v = (r.x - 0.5) * 2.0 * s.x + r.y * s.y;
			if (two) {
				v += dot(texelFetch(hmap, PL_AT + ivec2(0, 768) + (p & ivec2(255)), 0).rg, s.zw);
			}
			o += v * vec3(w4[a].x * w4[b].y, d4[a].x * w4[b].y / 32.0, w4[a].x * d4[b].y / 32.0);
		}
	}
	vec4 bare = vec4(o, lv);
	riv = vec4(0.0);
	if (rp.y > 0.0) {
		vec4 ck = rv_line(xz, 2.0, 32.0, 80.0);
		vec4 mn = rv_line(xz, 1.0, 64.0, 160.0);
		rv_cut(bare, ck, CK_W, rp, 2.2, min(rp.w, 42.0));
		rv_cut(bare, mn, RV_W, rp, 9.0, rp.w);
		ck.y *= CK_W;
		mn.y *= RV_W;
		riv = mn.y > 1.0 && abs(mn.x) - mn.y < abs(ck.x) - ck.y + 6.0 ? mn : ck;
	}
	sg_land(xz, bare);
	return bare;
}

// metres of water where the ground lies `over` under the level lv (under 0: dry, how far above it)
float pl_wet(float over, float lv) {
	return over > 0.0 && lv > PL_SEA ? 1.5 * over / (over + 1.5) : over;
}

// height, rise along x and z, depth of the water over it (under 0 on dry land: how far below the water level lies)
vec4 pl_ground(vec2 xz) {
	vec4 riv;
	vec4 b = pl_bare(xz, riv);
	float over = b.w - b.x;
	return over > 0.0 ? vec4(b.w, 0.0, 0.0, pl_wet(over, b.w)) : vec4(b.xyz, over);
}

// a rougher height, for looking at it from afar: the globe and the hills, 13 reads instead of 49; y: the water level
vec2 pl_quick(vec2 xz) {
	vec3 c = pl_cell(xz);
	vec2 t = c.xy + 0.5;
	ivec2 i = ivec2(floor(t));
	t = fract(t);
	float y = mix(mix(pl_px(i), pl_px(i + ivec2(1, 0)), t.x), mix(pl_px(i + ivec2(0, 1)), pl_px(i + ivec2(1, 1)), t.x), t.y);
	vec4 s = pl_shape(c.xy);
	ivec2 p = ivec2(floor(xz / 32.0));
	vec4 r = vec4(texelFetch(hmap, PL_AT + ivec2(0, 256) + (p & ivec2(511)), 0).rg, texelFetch(hmap, PL_AT + ivec2(0, 768) + (p & ivec2(255)), 0).rg);
	return vec2(y + dot(r * vec4(2.0, 1.0, 1.0, 1.0) - vec4(1.0, 0.0, 0.0, 0.0), s), max(PL_SEA, y - pl_pool(pl_feel(c.xy))));
}

// the lands do not meet in soft smears 2 km wide: their borders wander with the hills
vec2 pl_wob(vec2 xz) {
	vec2 t = xz / 32.0 - 0.5;
	ivec2 p = ivec2(floor(t));
	t = fract(t);
	ivec2 o = PL_AT + ivec2(0, 256);
	vec2 r = mix(mix(texelFetch(hmap, o + (p & ivec2(511)), 0).rg, texelFetch(hmap, o + ((p + ivec2(1, 0)) & ivec2(511)), 0).rg, t.x),
			mix(texelFetch(hmap, o + ((p + ivec2(0, 1)) & ivec2(511)), 0).rg, texelFetch(hmap, o + ((p + 1) & ivec2(511)), 0).rg, t.x), t.y);
	return (r - vec2(0.5, 0.3)) * vec2(1.3, 1.1);
}

// (w = pl_wob there. A pixel of the ground asks for four of these pictures: it works the wobble out once)
vec2 pl_kuv_w(vec2 xz, vec2 w, float row) {
	vec2 c = pl_cell(xz).xy + w;
	c.y = clamp(c.y, 0.0, PL_N.y);
	return (vec2(PL_AT) + vec2(mod(c.x, PL_N.x), c.y) + vec2(1.0, 1.0 + row)) / KMAP_N;
}

vec2 pl_kuv(vec2 xz, float row) {
	return pl_kuv_w(xz, pl_wob(xz), row);
}

// ---- snow (12-31): the same sums as Planet.snow_at / snow_depth (change both)
vec2 pl_tile(vec2 t) {
	t -= 0.5;
	ivec2 p = ivec2(floor(t));
	t = fract(t);
	ivec2 o = PL_AT + ivec2(0, 256);
	return mix(mix(texelFetch(hmap, o + (p & ivec2(511)), 0).rg, texelFetch(hmap, o + ((p + ivec2(1, 0)) & ivec2(511)), 0).rg, t.x),
			mix(texelFetch(hmap, o + ((p + ivec2(0, 1)) & ivec2(511)), 0).rg, texelFetch(hmap, o + ((p + 1) & ivec2(511)), 0).rg, t.x), t.y);
}

// how much of the snow land a spot is, 0..1
float land_snow_w(vec2 xz, vec2 w) {
	float p = land_planet(xz);
	return p <= 0.0 ? 0.0 : smoothstep(0.30, 0.75, textureLod(kmap, pl_kuv_w(xz, w, 0.0), 0.0).g) * p;
}

float land_snow(vec2 xz) {
	return land_planet(xz) <= 0.0 ? 0.0 : land_snow_w(xz, pl_wob(xz));
}

// metres of snow there, untouched; s = land_snow, rise = the ground's steepness (m per m), y = its height
float snow_depth(vec2 xz, float s, float rise, float y) {
	float t = smoothstep(0.30, 0.76, pl_tile(xz * 0.5).x * 0.62 + pl_tile(xz * 4.0).x * 0.38);
	t *= 1.0 - 0.85 * smoothstep(0.22, 0.60, rise);
	float d = mix(0.10, 1.0, pow(t, 1.25)) * s;
	return y <= PL_SEA + 0.001 ? min(d, 0.10) : d;
}

// the plain ground's own colour out there, and how much of the sand it covers
vec4 land_paint_w(vec2 xz, vec2 w) {
	float p = land_planet(xz);
	if (p <= 0.0) {
		return vec4(0.0);
	}
	vec4 c = textureLod(kmap, pl_kuv_w(xz, w, 256.0), 0.0);
	return vec4(c.rgb, c.a * p);
}

vec4 land_paint(vec2 xz) {
	return land_planet(xz) <= 0.0 ? vec4(0.0) : land_paint_w(xz, pl_wob(xz));
}

// how the ground is close up out there: x grass, y mud, z cinder, w leaf litter (Planet.feel)
vec4 land_feel_w(vec2 xz, vec2 w) {
	float p = land_planet(xz);
	return p > 0.0 ? textureLod(kmap, pl_kuv_w(xz, w, 768.0), 0.0) * p : vec4(0.0);
}

// which painted covers it lays: x tall dry grass (not short green), y needles and moss (not leaves), z stones (not earth),
// w crust (GroundKits.COVER)
vec4 land_cover_w(vec2 xz, vec2 w) {
	return textureLod(kmap, pl_kuv_w(xz, w, 1024.0), 0.0);
}

vec4 land_feel(vec2 xz) {
	return land_planet(xz) > 0.0 ? land_feel_w(xz, pl_wob(xz)) : vec4(0.0);
}

// where grass covers the ground, 0..1
float land_grass(float feel_x, vec2 grove) {
	return smoothstep(0.08, 0.50, feel_x * 1.1 + (grove.y - 0.5) * 0.5 - grove.x * 0.10);
}

// and how high it stands: up to the waist in patches, ankle high between them (Planet.grass_at)
float land_long(float feel_x, vec2 grove) {
	return smoothstep(0.30, 0.95, feel_x * 1.1 + (grove.y - 0.5) * 0.9 - grove.x * 0.12) * mix(0.30, 1.0, smoothstep(0.35, 0.80, grove.y));
}

// mud, 0..1: m the land's own, w metres of water (under 0: above it), patch_k from pl_grove (Planet.mud_of: change both)
float land_mud(float m, float w, float patch_k) {
	return max(smoothstep(-0.42, -0.04, w + (patch_k - 0.5) * 0.7) * smoothstep(0.2, 0.6, m), smoothstep(1.06 - 0.24 * m, 1.18 - 0.24 * m, patch_k))
			* (1.0 - smoothstep(0.5, 1.0, w)) * smoothstep(0.05, 0.3, m);
}

// the wide land's own height, and how it rises along x and z (m per m), without the planet round it
vec3 wide_own(vec2 xz) {
	vec2 t = (xz - WIDE_0) / WIDE_TEX - 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = t - floor(t);
	vec2 g = 1.0 - f;
	vec2 w[4] = vec2[4](g * g * g / 6.0, (3.0 * f * f * f - 6.0 * f * f + 4.0) / 6.0, (3.0 * g * g * g - 6.0 * g * g + 4.0) / 6.0, f * f * f / 6.0);
	vec2 d[4] = vec2[4](-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f);
	vec3 s = vec3(0.0);
	for (int b = 0; b < 4; b++) {
		vec2 r = vec2(0.0);
		for (int a = 0; a < 4; a++) {
			float h = wide_px(i + ivec2(a - 1, b - 1));
			r += h * vec2(w[a].x, d[a].x);
		}
		s += vec3(r.x * w[b].y, r.y * w[b].y / WIDE_TEX, r.x * d[b].y / WIDE_TEX);
	}
	return s;
}

// height, and how it rises along x and z (m per m)
vec3 wide_hs(vec2 xz) {
	float pl = land_planet(xz);
	vec3 far_s = pl > 0.0 ? pl_ground(xz).xyz : vec3(0.0);
	return pl >= 1.0 ? far_s : mix(wide_own(xz), far_s, pl);
}

float land_h(vec2 xz) {
	float w = land_wide(xz);
	if (w <= 0.0) {
		return val_h(xz);
	}
	float o = wide_hs(xz).x;
	return w >= 1.0 ? o : mix(val_h(xz), o, w);
}

// a rougher height for long marches (water's mirror): 4 reads out there instead of 16
float land_h_quick(vec2 xz) {
	if (land_wide(xz) < 1.0) {
		return val_h(xz);
	}
	float pl = land_planet(xz);
	vec2 fq = pl > 0.0 ? pl_quick(xz) : vec2(0.0);
	float far_h = max(fq.x, fq.y);
	if (pl >= 1.0) {
		return far_h;
	}
	vec2 t = (xz - WIDE_0) / WIDE_TEX - 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = t - floor(t);
	return mix(mix(mix(wide_px(i), wide_px(i + ivec2(1, 0)), f.x), mix(wide_px(i + ivec2(0, 1)), wide_px(i + ivec2(1, 1)), f.x), f.y), far_h, pl);
}

// the ground's normal (the valley from 2 m steps, as before)
vec3 land_n(vec2 xz) {
	float w = land_wide(xz);
	vec2 s = vec2(0.0);
	if (w < 1.0) {
		// (2 m is one texel: the four heights share their texels, so 12 reads do instead of 16; the same numbers)
		vec2 t = (xz - VAL.xy) / VAL.zw * vec2(VAL_N) - 0.5;
		ivec2 i = ivec2(floor(t));
		vec2 f = t - floor(t);
		float a = val_px(i);
		float b = val_px(i + ivec2(1, 0));
		float c = val_px(i + ivec2(0, 1));
		float d = val_px(i + ivec2(1, 1));
		float e0 = mix(val_px(i + ivec2(2, 0)) - b, val_px(i + ivec2(2, 1)) - d, f.y);      // texel i+2 less i+1 ...
		float w0 = mix(a - val_px(i + ivec2(-1, 0)), c - val_px(i + ivec2(-1, 1)), f.y);
		float mx = mix(b - a, d - c, f.y);
		float s0 = mix(val_px(i + ivec2(0, 2)) - c, val_px(i + ivec2(1, 2)) - d, f.x);
		float n0 = mix(a - val_px(i + ivec2(0, -1)), b - val_px(i + ivec2(1, -1)), f.x);
		float mz = mix(c - a, d - b, f.x);
		s = vec2(mix(w0, e0, f.x) + mx, mix(n0, s0, f.y) + mz) / 4.0;
	}
	if (w > 0.0) {
		s = mix(s, wide_hs(xz).yz, w);
	}
	return normalize(vec3(-s.x, 1.0, -s.y));
}

vec4 wide_k(vec2 xz) {
	float pl = land_planet(xz);
	vec4 far_k = vec4(0.0);
	if (pl > 0.0) {
		far_k = textureLod(kmap, pl_kuv(xz, 0.0), 0.0);
		vec2 fq = pl_quick(xz);
		float dp = far_k.g > 0.525 ? -1.0 : fq.y - fq.x;       // (in the snow the sea is frozen)
		far_k.g = clamp(dp * 0.5, 0.0, 1.0);
		far_k.r *= step(dp, 0.0) * mix(PL_GLADE, 1.0, pl_grove(xz).x);
		if (pl >= 1.0) {
			return far_k;
		}
	}
	vec2 u = (xz - WIDE_0) / (WIDE_TEX * float(WIDE_N));
	u = 1.0 - abs(1.0 - abs(u));                              // mirrored past the edge
	vec2 p = clamp(u * float(WIDE_N), vec2(0.5), vec2(float(WIDE_N) - 0.5)) + vec2(0.0, float(VAL_N.y));
	return mix(textureLod(kmap, p / KMAP_N, 0.0), far_k, pl);
}

// ground kinds: r forest, g water depth / 2, b bare rock, a worn path (none far out)
vec4 land_k(vec2 xz) {
	float w = land_wide(xz);
	vec4 k = vec4(0.0);
	if (w < 1.0) {
		vec2 p = clamp((xz - VAL.xy) / VAL.zw * vec2(VAL_N), vec2(0.5), vec2(VAL_N) - 0.5);
		k = textureLod(kmap, p / KMAP_N, 0.0);
	}
	if (w > 0.0) {
		k = mix(k, vec4(wide_k(xz).rgb, 0.0), w);
	}
	return k;
}

// the colour of the land out there: -1 red canyon country .. 0 plain sand .. 1 white salt
float land_tint_w(vec2 xz, vec2 wob) {
	float w = land_wide(xz);
	if (land_planet(xz) >= 1.0) {
		return (textureLod(kmap, pl_kuv_w(xz, wob, 0.0), 0.0).a * 255.0 - 5.0) / 125.0 - 1.0;
	}
	return w <= 0.0 ? 0.0 : ((wide_k(xz).a * 255.0 - 5.0) / 250.0 * 2.0 - 1.0) * w;
}

float land_tint(vec2 xz) {
	return land_tint_w(xz, land_planet(xz) > 0.0 ? pl_wob(xz) : vec2(0.0));
}

// where the groves' picture (the valley's) is read for a place: mirrored on past the valley (ValleyScatter.grove_at)
vec2 land_grove_uv(vec2 xz) {
	vec2 u = (xz - VAL.xy) / VAL.zw;
	return abs(mod(u + 1.0, 2.0) - 1.0);
}

// Health round 1 (12-31, his phone read 17 pictures a second in Redstair and out on the planet, 30 on the pad): out
// there every pixel of the ground worked out the land's shape for itself, 16 reads of the height picture on the wide
// land and about 50 on the planet. The shape is soft (its finest bumps are 24 and 32 m wide), and the ground's grid,
// 2 m a cell close by, works it out in every corner anyway: the pixels now take it from the corners.
// x, y: rise along x and z; z: the planet's water level less its ground, w: that level (both only past the wide land)
// returns the height (land_h, the same number)
float land_corner(vec2 xz, out vec4 shape, out vec2 wob, out vec4 riv) {
	shape = vec4(0.0);
	riv = vec4(0.0);
	wob = vec2(0.0);
	float w = land_wide(xz);
	if (w <= 0.0) {
		return val_h(xz);
	}
	float pl = land_planet(xz);
	float o = 0.0;
	if (pl > 0.0) {
		vec4 b = pl_bare(xz, riv);
		shape = vec4(b.yz, b.w - b.x, b.w);
		wob = pl_wob(xz);
		o = max(b.x, b.w);
	}
	if (pl < 1.0) {
		vec3 s = wide_own(xz);
		// (the pixels ask for the one or the other, never for the mix between them: that they work out themselves)
		if (pl <= 0.0) {
			shape.xy = s.yz;
		}
		o = mix(s.x, o, pl);
	}
	return w >= 1.0 ? o : mix(val_h(xz), o, w);
}

// kinds and normal of the ground under one pixel, worked out together: out on the planet both come from the same reads,
// and the water's edge is exact
// (over: metres of water, under 0 how far above it; grove: pl_grove; both only out there)
// corner: 1 = take the shape from the grid's corners (shape, wob: land_corner), 0 = work it out here (big cells)
// ink, c1, c2, st: the sight that stands here (sg_ink); riv: the river (pl_bare)
void land_kn(vec2 xz, float corner, inout vec4 shape, inout vec2 wob, inout vec4 riv, out vec4 k, out vec3 n, out float over, out vec2 grove, out vec4 ink, out vec4 c1, out vec4 c2, out vec2 st) {
	ink = vec4(0.0);
	c1 = vec4(0.0);
	c2 = vec4(0.0);
	st = vec2(0.0);
	over = -99.0;
	grove = vec2(0.0);
	float pl = land_planet(xz);
	if (corner < 0.5) {
		wob = pl > 0.0 ? pl_wob(xz) : vec2(0.0);
	}
	if (pl >= 1.0) {
		if (corner < 0.5) {
			vec4 b = pl_bare(xz, riv);
			shape = vec4(b.yz, b.w - b.x, b.w);
		}
		ink = sg_ink(xz, c1, c2, st);
		if (ink.w > 0.5) {
			float kd = c1.a * 255.0;
			if (ink.x > 0.0 && (kd < 0.5 || kd > 2.5) && !(kd > 8.5 && kd < 9.5) && length(shape.xy) > 0.5) {
				ink.x = -0.4;          // (the foot of a wall, not water standing on end)
			}
			shape.z = ink.x > 0.0 ? ink.x : ink.x * 0.15;      // (its shore comes from its own picture, finer than the grid)
		}
		float deep = pl_wet(shape.z, shape.w);
		n = shape.z > 0.0 ? vec3(0.0, 1.0, 0.0) : normalize(vec3(-shape.x, 1.0, -shape.y));
		k = vec4(textureLod(kmap, pl_kuv_w(xz, wob, 0.0), 0.0).rgb, 0.0);
		deep *= step(k.g, 0.525);                              // (in the snow the sea is frozen: snow_at 0.5)
		k.g = clamp(deep * 0.5, 0.0, 1.0);
		grove = pl_grove(xz);
		k.r *= step(deep, 0.0) * mix(PL_GLADE, 1.0, grove.x);
		over = deep;
	} else {
		k = land_k(xz);
		n = corner > 0.5 && pl <= 0.0 && land_wide(xz) >= 1.0 ? normalize(vec3(-shape.x, 1.0, -shape.y)) : land_n(xz);
	}
}
