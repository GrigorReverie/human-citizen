// The land's pictures, one way to read them (Grow the map, 12-29). hmap and kmap each hold two pictures (built once by
// pixel/pixel_ground.gd):
//   rows 0..767     the valley, 2 m a texel (1536 x 768), as it always was
//   rows 768..1791  the land round it, 24 m a texel (1024 x 1024 = 24.6 km), pixel/wide/wide_map.gd
// Everything that needs the ground's height or kinds asks these functions, so nobody has to know which one it stands on.
// The far land is read through a cubic B-spline (its texels are big: plain mixing showed them as flat facets), which
// also gives the slope from the same 16 reads. Past its edge it is mirrored, so the land never ends in a smear.
uniform sampler2D hmap : filter_nearest, repeat_disable;
uniform sampler2D kmap : filter_linear, repeat_disable;
uniform float wide_on = 1.0;                                  // link wide=0: the valley's edge smeared on, as before

const vec4 VAL = vec4(-768.0, -768.0, 3072.0, 1536.0);        // the valley's world rect: x0, z0, width, depth (m)
const ivec2 VAL_N = ivec2(1536, 768);
const vec2 VAL_H = vec2(-20.0, 140.0);
const vec2 WIDE_0 = vec2(-12288.0, -12288.0);
const float WIDE_TEX = 24.0;
const int WIDE_N = 1024;
const float WIDE_H0 = -10.0;
const float WIDE_Q = 0.125;
const float LAND_JOIN = 48.0;
const vec2 KMAP_N = vec2(1536.0, 1792.0);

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

// height, and how it rises along x and z (m per m)
vec3 wide_hs(vec2 xz) {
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
	vec2 t = (xz - WIDE_0) / WIDE_TEX - 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = t - floor(t);
	return mix(mix(wide_px(i), wide_px(i + ivec2(1, 0)), f.x), mix(wide_px(i + ivec2(0, 1)), wide_px(i + ivec2(1, 1)), f.x), f.y);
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
	vec2 u = (xz - WIDE_0) / (WIDE_TEX * float(WIDE_N));
	u = 1.0 - abs(1.0 - abs(u));                              // mirrored past the edge
	vec2 p = clamp(u * float(WIDE_N), vec2(0.5), vec2(float(WIDE_N) - 0.5)) + vec2(0.0, float(VAL_N.y));
	return textureLod(kmap, p / KMAP_N, 0.0);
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
float land_tint(vec2 xz) {
	float w = land_wide(xz);
	return w <= 0.0 ? 0.0 : ((wide_k(xz).a * 255.0 - 5.0) / 250.0 * 2.0 - 1.0) * w;
}

// where the groves' picture (the valley's) is read for a place: mirrored on past the valley (ValleyScatter.grove_at)
vec2 land_grove_uv(vec2 xz) {
	vec2 u = (xz - VAL.xy) / VAL.zw;
	return abs(mod(u + 1.0, 2.0) - 1.0);
}
