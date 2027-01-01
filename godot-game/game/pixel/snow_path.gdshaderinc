// Paths pushed through deep snow (12-31). TrailMap keeps them in the lower room of its tile picture (trail_any), so no
// shader needs another picture: rows 0..511 = the paths (0.25 m a texel over trail_rect), rows 512..575 = the 2 m tiles
// that hold any track. While nobody has walked in snow only the tiles are there (64 x 64).
//   R = metres inside a hole trodden to the bottom, G = metres inside the way ploughed by legs (0.5 = the edge, 0.8 m = 1)
// Read by the ground (it looks down into the way) and by people (the way's near side hides their legs, nothing else).
#ifndef SNOW_PATH
#define SNOW_PATH
global uniform sampler2D trail_any : filter_linear, repeat_disable;
global uniform vec4 trail_rect;          // x0, z0, size (m), now (s mod 256)

// how much legs plough in snow this deep: single holes in the shallow, one open way at the hips (TrailMap.plough: change both)
float snow_plough(float d) {
	return smoothstep(0.30, 0.62, d);
}

// metres dug out of the snow at xz; d = its depth untouched there; own = a walker's place (x, z, radius; the picture comes a moment later)
float snow_cut(vec2 xz, float d, vec3 own) {
	vec2 sd = vec2(-0.4);
	ivec2 ts = textureSize(trail_any, 0);
	vec2 uv = (xz - trail_rect.xy) / max(trail_rect.z, 1.0);
	if (ts.y > 512 && uv.x > 0.002 && uv.y > 0.002 && uv.x < 0.998 && uv.y < 0.998) {
		sd = (textureLod(trail_any, vec2(uv.x, uv.y * 512.0 / float(ts.y)), 0.0).rg - 0.5) * 0.8;
		vec2 e = min(uv, 1.0 - uv) * trail_rect.z;
		sd -= 0.4 * (1.0 - smoothstep(1.0, 6.0, min(e.x, e.y)));
	}
	if (own.z > 0.0) {
		sd = max(sd, vec2(own.z - distance(xz, own.xy)));
	}
	vec2 kk = smoothstep(vec2(-0.03), vec2(0.09), sd);
	return d * 0.92 * max(kk.x, kk.y * snow_plough(d));
}
#endif
