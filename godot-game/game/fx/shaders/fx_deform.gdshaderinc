// Tracks carved into deep ground (snow), seen from the camera. Include in a ground shader after
// light_common.gdshaderinc and register the material with Fx.register_ground(material).
//   fx_deform_paint(world pos, colour of the untouched ground, out colour) -> true where there is a track
// The ground stays a flat sheet: this looks down the view ray into the carved depth map, so you see the
// far wall of each hole and, where it is wide enough, its floor; the sun lights one side, the other wall
// throws a shadow inside; the snow pushed up around the edge catches the light.

uniform sampler2D fx_def_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec4 fx_def_win = vec4(0.0, 0.0, 25.6, 0.0);   // origin x, z, size (m), on
const float FX_DEF_MAX = 0.5;

float fx_carve(vec2 p) {
	vec2 uv = (p - fx_def_win.xy) / fx_def_win.z;
	if (fx_def_win.w < 0.5 || uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 0.0;
	}
	vec2 hl = textureLod(fx_def_tex, uv, 0.0).rg;
	return (hl.r * 65280.0 + hl.g * 255.0) / 65535.0 * FX_DEF_MAX;
}

// shade = colour of the same ground in shadow (painted shadow colour), cold = tint deep inside
bool fx_deform_paint(vec3 wp, vec3 lit, vec3 shade, vec3 cold, mat4 inv_view, out vec3 col) {
	vec2 p = wp.xz;
	float c0 = fx_carve(p);
	// the lip: snow pushed up around a track (a few samples around the point)
	float e = 0.07;
	float ring = (fx_carve(p + vec2(e, 0.0)) + fx_carve(p - vec2(e, 0.0)) + fx_carve(p + vec2(0.0, e)) + fx_carve(p - vec2(0.0, e))) * 0.25;
	if (c0 < 0.004) {
		if (ring < 0.006) {
			return false;
		}
		vec2 g = vec2(fx_carve(p + vec2(e, 0.0)) - fx_carve(p - vec2(e, 0.0)), fx_carve(p + vec2(0.0, e)) - fx_carve(p - vec2(0.0, e)));
		vec2 out_dir = -normalize(g + vec2(1e-5));          // away from the track
		float face = dot(out_dir, normalize(sun_dir.xz + vec2(1e-5)));
		float k = smoothstep(0.006, 0.04, ring);
		col = mix(lit, face < 0.0 ? mix(lit, vec3(1.0), 0.7) : mix(lit, shade, 0.55), k);
		return true;
	}
	// march down the view ray until it meets the carved surface
	vec3 cf = -inv_view[2].xyz;
	vec2 dir = cf.xz / max(-cf.y, 0.15);
	float t = 0.0;
	float dt = 0.016;
	vec2 q = p;
	float prev_gap = c0;
	for (int i = 0; i < 34; i++) {
		float tn = t + dt;
		vec2 qn = p + dir * tn;
		float gap = fx_carve(qn) - tn;
		if (gap <= 0.0) {
			// narrow it down between the last step above the snow and this one below it
			float a = t;
			float b = tn;
			for (int k = 0; k < 5; k++) {
				float m = 0.5 * (a + b);
				if (fx_carve(p + dir * m) - m > 0.0) {
					a = m;
				} else {
					b = m;
				}
			}
			t = 0.5 * (a + b);
			q = p + dir * t;
			break;
		}
		t = tn;
		q = qn;
		prev_gap = gap;
	}
	// surface normal of the carved ground there
	// (two widths averaged: the map is bilinear, so a single narrow difference ripples texel by texel)
	vec3 n = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		float h = k == 0 ? 0.06 : 0.11;
		n += normalize(vec3(fx_carve(q + vec2(h, 0.0)) - fx_carve(q - vec2(h, 0.0)), 2.0 * h,
			fx_carve(q + vec2(0.0, h)) - fx_carve(q - vec2(0.0, h))));
	}
	n = normalize(n);
	// does the near wall shade this spot? march toward the sun
	float lit_k = 1.0;
	vec2 sd = sun_dir.xz / max(sun_dir.y, 0.12);
	for (int j = 1; j <= 12; j++) {
		float u = float(j) * 0.03;
		if (u > t + 0.02) {
			break;
		}
		// soft: how far below the snow surface the sun ray passes there
		lit_k = min(lit_k, clamp((fx_carve(q + sd * u) - (t - u)) / 0.04 + 1.0, 0.0, 1.0));
	}
	float lam = dot(n, sun_dir) * lit_k;
	// painted two-tone: lit faces, shaded faces, colder and darker with depth
	col = mix(shade, lit, smoothstep(0.25, 0.85, lam));
	// deeper = colder and darker (snow holes go blue inside, like mud holes go dark)
	float deep = clamp((t - 0.06) / 0.26, 0.0, 1.0);
	col = mix(col, col * cold * 0.6, deep);
	// a fine drawn line where the track breaks the surface
	float edge = 1.0 - smoothstep(0.0, 0.01, abs(c0 - 0.012));
	col = mix(col, shade * 0.8, edge * 0.6);
	return true;
}
