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

float fx_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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
		float d = length(p - r.xy);
		float R = 0.2 + 0.85 * age;
		float fade = clamp(r.w, 0.0, 1.5) * (1.0 - smoothstep(1.5, 4.0, age)) * (1.0 - smoothstep(0.0, 6.0, d));
		float w = 0.018 + 0.006 * age;
		light = max(light, fx_line(d - R, w) * fade);
		dark = max(dark, fx_line(d - R - 0.07, w * 0.8) * fade * 0.7);
		if (R > 0.4) {
			light = max(light, fx_line(d - R + 0.3, w * 0.8) * fade * 0.55);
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
