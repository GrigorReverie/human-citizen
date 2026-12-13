// Tracks carved into deep ground (snow), seen from the camera. Include in a ground shader after
// light_common.gdshaderinc and register the material with Fx.register_ground(material).
//   fx_deform_paint(world pos, colour of the untouched ground, out colour) -> true where there is a track
// The ground stays a flat sheet: this looks down the view ray into the carved depth map, so you see the
// far wall of each hole and, where it is wide enough, its floor; the sun lights one side, the other wall
// throws a shadow inside; the snow pushed up around the edge catches the light.

uniform sampler2D fx_def_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec4 fx_def_win = vec4(0.0, 0.0, 25.6, 0.0);   // origin x, z, size (m), on
const float FX_DEF_MAX = 1.3;      // FxDeform.MAX_DEPTH
const float FX_DEF_PILE = 0.3;     // FxDeform.PILE_MAX

vec3 fx_def_tap(vec2 p) {
	vec2 uv = (p - fx_def_win.xy) / fx_def_win.z;
	if (fx_def_win.w < 0.5 || uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec3(0.0);
	}
	return textureLod(fx_def_tex, uv, 0.0).rgb;
}

// how far below the untouched surface the ground is here (m): carved depth minus snow pushed up
float fx_carve(vec2 p) {
	vec3 c = fx_def_tap(p);
	return (c.r * 65280.0 + c.g * 255.0) / 65535.0 * FX_DEF_MAX - c.b * FX_DEF_PILE;
}

float fx_pile(vec2 p) {
	return fx_def_tap(p).b * FX_DEF_PILE;
}

float fx_def_hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

float fx_def_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(fx_def_hash(i), fx_def_hash(i + vec2(1.0, 0.0)), f.x),
		mix(fx_def_hash(i + vec2(0.0, 1.0)), fx_def_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// the snow around a track: pushed up a little, broken into crumbs, no clean rim
vec3 fx_def_lip(vec2 p, float ring, vec3 lit, vec3 shade) {
	float e = 0.11;
	vec2 g = vec2(fx_carve(p + vec2(e, 0.0)) - fx_carve(p - vec2(e, 0.0)), fx_carve(p + vec2(0.0, e)) - fx_carve(p - vec2(0.0, e)));
	vec2 out_dir = -normalize(g + vec2(1e-5));          // away from the track
	vec2 sun2 = normalize(sun_dir.xz + vec2(1e-5));
	float face = dot(out_dir, sun2);
	float k = smoothstep(0.004, 0.07, ring) * (0.55 + 0.45 * fx_def_noise(p * 9.0));
	vec3 col = mix(lit, face < 0.0 ? mix(lit, vec3(1.0), 0.35) : mix(lit, shade, 0.3), k * abs(face));
	// kicked-out crumbs of snow lying beside the track, each lit on top with a small shadow
	vec2 cp = p / 0.07;
	vec2 cell = floor(cp);
	float h = fx_def_hash(cell);
	float near = smoothstep(0.003, 0.05, ring);
	if (h < 0.3 * near) {
		vec2 ctr = cell + 0.5 + (vec2(fx_def_hash(cell + 7.1), fx_def_hash(cell + 3.3)) - 0.5) * 0.5;
		float rad = 0.16 + 0.16 * fx_def_hash(cell + 1.9);
		float d = length(cp - ctr);
		float ds = length(cp - ctr + sun2 * 0.22);
		col = mix(col, mix(col, shade, 0.45), (1.0 - smoothstep(rad * 0.6, rad, ds)) * 0.6);
		col = mix(col, mix(col, vec3(1.0), 0.5), 1.0 - smoothstep(rad * 0.55, rad, d));
	}
	return col;
}

// shade = colour of the same ground in shadow (painted shadow colour), cold = tint deep inside
bool fx_deform_paint(vec3 wp, vec3 lit, vec3 shade, vec3 cold, mat4 inv_view, out vec3 col) {
	// a little wobble so the track edge is never a clean drawn line
	vec2 p = wp.xz + (vec2(fx_def_noise(wp.xz * 6.0), fx_def_noise(wp.zx * 6.0 + 17.0)) - 0.5) * 0.05;
	float c0 = fx_carve(p);
	float ring = (max(fx_carve(p + vec2(0.1, 0.0)), 0.0) + max(fx_carve(p - vec2(0.1, 0.0)), 0.0) + max(fx_carve(p + vec2(0.0, 0.1)), 0.0) + max(fx_carve(p - vec2(0.0, 0.1)), 0.0)) * 0.25;
	vec3 cf = -inv_view[2].xyz;
	vec2 dir = cf.xz / max(-cf.y, 0.15);
	// snow pushed up nearby, between here and the camera, can stand in front of this spot
	float near_pile = max(fx_pile(p), max(fx_pile(p - dir * 0.15), max(fx_pile(p - dir * 0.3), fx_pile(p - dir * 0.45))));
	if (abs(c0) < 0.004 && ring < 0.003 && near_pile < 0.004) {
		return false;
	}
	vec3 rim = fx_def_lip(p, ring, lit, shade);
	if (abs(c0) < 0.004 && near_pile < 0.004) {
		col = rim;
		return true;
	}
	// march the view ray from just above the highest mound down until it meets the snow
	float t = -FX_DEF_PILE;
	float dt = 0.03;
	vec2 q = p + dir * t;
	for (int i = 0; i < 56; i++) {
		float tn = t + dt;
		vec2 qn = p + dir * tn;
		float gap = fx_carve(qn) - tn;
		if (gap <= 0.0) {
			// narrow it down between the last step above the snow and this one below it
			float a = t;
			float b = tn;
			for (int k = 0; k < 6; k++) {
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
	for (int j = 1; j <= 20; j++) {
		float u = float(j) * 0.04;
		if (u > t + FX_DEF_PILE) {
			break;
		}
		// soft: how far below the snow surface the sun ray passes there
		lit_k = min(lit_k, clamp((fx_carve(q + sd * u) - (t - u)) / 0.04 + 1.0, 0.0, 1.0));
	}
	float lam = dot(n, sun_dir) * lit_k;
	// painted two-tone: lit faces, shaded faces, colder and darker with depth
	// snow throws light into its own holes: shaded walls stay fairly light
	vec3 sh2 = mix(shade, lit, 0.3);
	col = mix(sh2, lit, smoothstep(0.1, 0.95, lam));
	// pressed snow is a touch greyer than fresh, so even an ankle-deep print reads
	col = mix(col, col * vec3(0.84, 0.88, 0.95), smoothstep(0.004, 0.03, t) * (1.0 - smoothstep(0.1, 0.4, t)));
	// deeper = colder and darker (snow holes go blue inside, like mud holes go dark)
	float deep = clamp((t - 0.06) / 0.6, 0.0, 1.0);
	col = mix(col, col * cold * 0.82, deep);
	// the slope eases in from the untouched snow: shading grows with depth, no line where it starts
	col = mix(rim, col, smoothstep(0.004, 0.07, max(abs(c0), near_pile)));
	return true;
}
