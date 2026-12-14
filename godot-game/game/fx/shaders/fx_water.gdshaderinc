// Water that reacts, drawn flat like an illustration: include this in any water or wet-ground
// shader, then register the material with Fx.register_water(material). Fx keeps the uniforms below
// up to date. No 3D shading: the surface is one flat painted colour with drawn lines on it.
//   fx_water_lines(world xz) -> x = light lines (ring crests, wind glints, rain rings)
//                               y = dark lines (the trough drawn just outside each crest)
//   fx_water_paint(world xz, base colour, sun visibility) -> finished flat water colour
// Rings spread from wherever Fx.ripple() was called (steps, wading, splashes, thruster wash);
// rain adds small rings everywhere; wind adds short dashes across the wind that drift downwind.

uniform vec4 fx_ripples[16];        // x, z, birth time, strength
uniform float fx_now = 0.0;
uniform vec4 fx_wx = vec4(1.0, 0.0, 0.0, 0.0);   // wind dir x, wind dir z, wind speed m/s, rain 0..1
uniform float fx_ice = 0.0;
uniform vec4 fx_trail[24];          // the wader's path in water: x, z, time, speed (newest first)
uniform vec4 fx_head = vec4(0.0);   // the wader now: x, z, velocity x, z
uniform float fx_head_depth = 0.0;  // water depth at the wader (0 = out)

float fx_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float fx_vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(fx_hash(i), fx_hash(i + vec2(1.0, 0.0)), f.x), mix(fx_hash(i + vec2(0.0, 1.0)), fx_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// a crisp line of half-width w (metres) where v crosses 0, one pixel of anti-aliasing
float fx_line(float v, float w) {
	float aa = fwidth(v);
	return 1.0 - smoothstep(w - aa, w + aa, abs(v));
}

vec2 fx_water_lines(vec2 p) {
	float light = 0.0;
	float dark = 0.0;
	float live = 1.0 - fx_ice;
	float t = fx_now;
	// rings from steps, wading, splashes: a bright crest with a dark trough line behind it,
	// and a fainter second ring trailing inside
	for (int i = 0; i < 16; i++) {
		vec4 r = fx_ripples[i];
		float age = t - r.z;
		if (r.w <= 0.0 || age < 0.0 || age > 4.0) {
			continue;
		}
		vec2 rv = p - r.xy;
		float d = length(rv);
		float ang = atan(rv.y, rv.x);
		float seed = fx_hash(r.xy * 13.1 + r.z);
		// never a perfect circle: the ring wobbles, and it breaks into a few arcs that come and go
		vec2 ac = vec2(cos(ang), sin(ang)) * 1.6 + seed * 31.0;
		float R = 0.2 + 0.85 * age + (fx_vnoise(ac + age * 0.4) - 0.5) * (0.05 + 0.05 * age);
		float arcs = smoothstep(0.3, 0.55, fx_vnoise(ac * 1.3 + 7.0));
		float rfade = clamp(r.w, 0.0, 1.5) * (1.0 - smoothstep(1.2, 3.2, age)) * (1.0 - smoothstep(0.0, 6.0, d)) * arcs;
		float w = 0.016 + 0.005 * age;
		light = max(light, fx_line(d - R, w) * rfade);
		dark = max(dark, fx_line(d - R - 0.06, w * 0.8) * rfade * 0.6);
		if (R > 0.45) {
			light = max(light, fx_line(d - R + 0.26, w * 0.7) * rfade * 0.4 * smoothstep(0.4, 0.6, fx_vnoise(ac * 2.1 + 3.0)));
		}
	}
	// the wader's wake: two arms spreading out behind (wider when slow, longer and sharper when fast),
	// cross-ripples between them that travel with the body, churned water close behind, a bow wave ahead
	if (fx_trail[0].z > t - 6.0) {
		vec2 hd = fx_head.xy;
		float h_on = step(0.04, fx_head_depth);
		vec2 prev = fx_trail[0].xy;
		float prev_t = fx_trail[0].z;
		float prev_v = fx_trail[0].w;
		// the newest stretch runs from the wader himself, while he is in the water
		if (h_on > 0.5) {
			prev = hd;
			prev_t = t;
			prev_v = fx_trail[0].w;
		}
		float best = 1e6;
		float s_at = 0.0;
		float age_at = 0.0;
		float v_at = 0.0;
		float side = 1.0;
		float acc = 0.0;
		int best_i = 0;
		float best_u = 0.5;
		float best_out = 0.0;
		int last_i = -1;
		for (int i = 0; i < 24; i++) {
			vec4 tp = fx_trail[i];
			if (tp.z < 0.0 || t - tp.z > 6.0) {
				break;
			}
			vec2 ab = tp.xy - prev;
			float l2 = dot(ab, ab);
			if (l2 > 1e-6) {
				float u_raw = dot(p - prev, ab) / l2;
				float u = clamp(u_raw, 0.0, 1.0);
				vec2 q = prev + ab * u;
				float dd = length(p - q);
				if (dd < best) {
					best = dd;
					s_at = acc + sqrt(l2) * u;
					age_at = t - mix(prev_t, tp.z, u);
					v_at = mix(prev_v, tp.w, u);
					side = sign(ab.x * (p - prev).y - ab.y * (p - prev).x);
					best_i = i;
					best_u = u;
					best_out = max(-u_raw, u_raw - 1.0) * sqrt(l2);
				}
				acc += sqrt(l2);
				last_i = i;
			}
			prev = tp.xy;
			prev_t = tp.z;
			prev_v = tp.w;
		}
		// beyond either end of the path (ahead of him, behind where the wake began) the arm curls round the
		// end and fades out (Grigor 2026-12-13: a hard cut there left a straight line where the wake stopped)
		bool past_end = (best_i == 0 && best_u <= 0.0) || (best_i == last_i && best_u >= 1.0);
		if (best < 4.0 && last_i >= 0) {
			float c = 0.28 + 0.22 * v_at;                         // how fast the wake spreads sideways
			float L = 0.22 + c * age_at;
			float strong = smoothstep(0.08, 0.5, v_at) * (1.0 - smoothstep(2.2, 5.5, age_at));
			if (past_end) {
				strong *= 1.0 - smoothstep(0.0, 0.55 * L + 0.05, max(best_out, 0.0));
			}
			float wob = (fx_vnoise(vec2(s_at * 2.7, side * 9.0 + 3.0)) - 0.5) * (0.04 + 0.03 * age_at);
			float x = best - L - wob;
			float brk = smoothstep(0.22, 0.5, fx_vnoise(vec2(s_at * 1.9 - t * 0.2, side * 5.0)));
			float w = 0.017 + 0.012 * smoothstep(0.5, 2.5, v_at);
			// main arm: a bright crest, its dark trough just outside, a fainter echo just inside
			light = max(light, fx_line(x, w) * strong * mix(0.55, 1.0, brk));
			dark = max(dark, fx_line(x - 0.065, w * 0.8) * strong * 0.6 * brk);
			light = max(light, fx_line(x + 0.17 + 0.05 * v_at, w * 0.7) * strong * 0.45 * smoothstep(0.35, 0.6, fx_vnoise(vec2(s_at * 3.3, side * 2.0 + 8.0))));
			// cross-ripples between the arms, curving back toward them; only when he really moves
			float lam = 0.32 + 0.22 * v_at;
			float cr = fract((s_at + best * best * 0.6 / max(L, 0.2)) / lam);
			float inside = 1.0 - smoothstep(0.55, 0.9, best / max(L, 0.01));
			float cross = fx_line((cr - 0.5) * lam, 0.012) * inside * smoothstep(0.6, 1.4, v_at) * (1.0 - smoothstep(0.6, 2.6, age_at));
			light = max(light, cross * 0.5 * smoothstep(0.3, 0.6, fx_vnoise(p * 2.3)));
			// churned water right behind the legs: broken pale patches, more and longer the faster he goes
			float churn_len = 0.25 + 0.9 * v_at;
			float churn_w = 0.1 + 0.07 * v_at + 0.12 * s_at;
			float churn = (1.0 - smoothstep(churn_len * 0.6, churn_len, s_at)) * (1.0 - smoothstep(churn_w * 0.6, churn_w, best)) * smoothstep(0.2, 0.7, v_at);
			float foam = smoothstep(0.55, 0.7, fx_vnoise(p * 8.0 + vec2(t * 0.7, -t * 0.4)) + 0.25 * fx_vnoise(p * 19.0 - t));
			light = max(light, foam * churn * (1.0 - smoothstep(0.4, 1.6, age_at)) * 0.85);
		}
		// bow wave: a crescent pushed ahead of the legs while moving
		float hs = length(fx_head.zw);
		if (h_on > 0.5 && hs > 0.12) {
			vec2 rel = p - hd;
			float r = length(rel);
			vec2 fd = fx_head.zw / hs;
			float front = smoothstep(-0.2, 0.55, dot(rel, fd) / max(r, 1e-3));
			float R = 0.24 + 0.08 * hs + 0.012 * sin(t * 9.0 + r * 20.0);
			float k = smoothstep(0.12, 0.7, hs) * front;
			light = max(light, fx_line(r - R, 0.02 + 0.01 * hs) * k);
			dark = max(dark, fx_line(r - R - 0.06, 0.014) * k * 0.6);
			light = max(light, fx_line(r - R - 0.16, 0.012) * k * 0.4 * smoothstep(0.6, 1.4, hs));
		}
	}
	// wind: short dashes lying across the wind, drifting downwind, coming and going
	vec2 wd = fx_wx.xy;
	vec2 wc = vec2(-wd.y, wd.x);
	float ws = clamp(fx_wx.z / 14.0, 0.0, 1.0);
	vec2 q = vec2(dot(p, wc), dot(p, wd) - t * (0.35 + 1.4 * ws));
	vec2 cs = vec2(1.6, 0.55);
	vec2 cell = floor(q / cs);
	vec2 f = q / cs - cell;
	float h = fx_hash(cell);
	float dens = 0.05 + 0.6 * ws;
	if (h < dens) {
		vec2 c = vec2(0.2 + 0.6 * fx_hash(cell + 3.1), 0.3 + 0.4 * fx_hash(cell + 7.7));
		vec2 dv = (f - c) * cs;
		float len = mix(0.25, 0.55, fx_hash(cell + 1.9)) * (0.6 + 0.6 * ws);
		float pulse = 0.5 + 0.5 * sin(t * (1.2 + h * 2.0) + h * 40.0);
		float dash = fx_line(dv.y, 0.016 + 0.01 * ws) * (1.0 - smoothstep(len * 0.5, len * 0.5 + 0.05, abs(dv.x)));
		light = max(light, dash * smoothstep(0.25, 0.8, pulse) * 0.8);
	}
	// rain: little crisp rings popping everywhere
	float rain = fx_wx.w;
	if (rain > 0.01) {
		for (int l = 0; l < 2; l++) {
			float s = l == 0 ? 0.55 : 0.83;
			vec2 rq = p / s + float(l) * 17.3;
			vec2 rc = floor(rq);
			float rh = fx_hash(rc);
			if (fx_hash(rc + 5.1) < rain * 0.75) {
				float ph = fract(t * (1.1 + 0.5 * rh) + rh * 7.0);
				vec2 c = rc + 0.25 + 0.5 * vec2(fx_hash(rc + 1.3), fx_hash(rc + 2.9));
				float dd = length(rq - c) * s;
				light = max(light, fx_line(dd - ph * 0.24, 0.012) * (1.0 - ph));
			}
		}
	}
	return vec2(light, dark) * live;
}

// Older name kept for shaders that used it: z = the light lines, no slope (the water is flat now).
vec3 fx_water_waves(vec2 p) {
	return vec3(0.0, 0.0, fx_water_lines(p).x);
}

// Flat painted water: base colour lit flat (shadows still fall on it), the lines drawn on top,
// ice as a pale sheet with a few crack lines.
vec3 fx_water_paint(vec2 p, vec3 base, vec3 lit_base) {
	vec2 ln = fx_water_lines(p);
	vec3 crest = mix(lit_base, vec3(0.93, 0.96, 0.98), 0.62);
	vec3 trough = lit_base * 0.72;
	vec3 col = mix(lit_base, trough, ln.y);
	col = mix(col, crest, ln.x);
	if (fx_ice > 0.01) {
		vec3 ice = mix(lit_base, vec3(0.84, 0.89, 0.93), 0.8);
		vec2 c = floor(p * 0.6);
		float crack = 0.0;
		for (int k = 0; k < 2; k++) {
			vec2 o = c + vec2(float(k), 0.0);
			vec2 n = normalize(vec2(fx_hash(o) - 0.5, fx_hash(o + 4.2) - 0.5) + 1e-3);
			crack = max(crack, fx_line(dot(p - (o + 0.5) / 0.6, n), 0.008) * step(fx_hash(o + 9.1), 0.6));
		}
		ice = mix(ice, ice * 0.78, crack);
		col = mix(col, ice, fx_ice);
	}
	return col;
}

// standing puddles on wet ground: the same low spots every time. level 0..1 (Fx.puddles)
float fx_puddle_mask(vec2 p, float level) {
	p += 0.7 * vec2(sin(p.y * 0.83 + 0.4), sin(p.x * 0.71 + 2.1));
	float f = sin(p.x * 0.9 + 1.3) * sin(p.y * 1.1 + 0.7) + 0.5 * sin(p.x * 2.3 + p.y * 1.7);
	float th = mix(1.5, 0.75, level);
	return smoothstep(th, th + 0.06, f) * step(0.02, level);
}
