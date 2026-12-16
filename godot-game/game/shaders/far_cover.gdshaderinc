// Plants for ground that has no 3D plants on it (the coarse chunks and the baked far land): same look as the near ground,
// so there is no visible edge between the detailed patch and the land beyond (Grigor 12-16). Needs wx_hash from wx_common.
// p = local metres, col = the ground colour (linear), disp = the biome's GROUND colour (display values, the palette the near ground uses), ppm = render px per metre.
// Close up: sparse painted bushes (a lit top, a dark foot) at the same spacing and size as the real ones; when a bush is under
// ~1 px it melts into a faint tint of its paint, so the ground never goes flat and never shimmers.
vec3 far_veg(vec2 p, vec3 col, vec3 disp, float ppm) {
	float lum = dot(disp, vec3(0.299, 0.587, 0.114));
	float dens = 0.0;
	vec3 pc = vec3(0.07, 0.08, 0.04);
	if (lum > 0.8) {
		return col;                                       // snow, salt: nothing grows
	} else if (disp.g >= disp.r) {
		dens = 0.55;                                      // forest: dark crowns
		pc = vec3(0.02, 0.045, 0.028);
	} else if (disp.g > disp.r * 0.85 && disp.b < disp.r * 0.85) {
		dens = 0.32;                                      // dry scrub: olive
		pc = vec3(0.11, 0.12, 0.05);
	} else {
		dens = 0.16;                                      // desert, canyon, cold desert: the odd dark bush
	}
	const float CELL = 8.0;
	vec2 q = p / CELL;
	vec2 c = floor(q);
	vec2 f = fract(q);
	float present = step(wx_hash(c + 3.1), dens);
	vec2 o = vec2(wx_hash(c + 7.7), wx_hash(c + 13.3)) * 0.5 + 0.25;
	float r = 0.8 + 1.0 * wx_hash(c + 21.0);              // bush radius (m)
	vec2 dv = (f - o) * CELL;
	float d = length(dv);
	float rpx = r * ppm;
	float seen = smoothstep(0.7, 1.4, rpx);
	float body = (1.0 - smoothstep(r * 0.82, r, d)) * present * seen;
	float lit = clamp(0.5 - dv.y / (2.0 * r), 0.0, 1.0);  // the top of the crown catches the light
	vec3 top = mix(pc * 0.8, pc * 2.4 + 0.015, lit);
	col = mix(col, top, body * 0.92);
	float cover = dens * 3.14159 * (r * r) / (CELL * CELL);
	col = mix(col, pc * 1.5, cover * (1.0 - seen) * 0.8);
	return col;
}
