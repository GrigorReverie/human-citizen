// Water that reacts: include this in any water or wet-ground shader, then register the material
// with Fx.register_water(material). Fx keeps the uniforms below up to date.
//   fx_water_waves(world xz) -> xy = surface slope, z = bright ring lines (rain drops)
// Rings spread from wherever Fx.ripple() was called (steps, wading, splashes, thruster wash);
// rain adds small rings everywhere; wind adds travelling ripples.

uniform vec4 fx_ripples[16];        // x, z, birth time, strength
uniform float fx_now = 0.0;
uniform vec4 fx_wx = vec4(1.0, 0.0, 0.0, 0.0);   // wind dir x, wind dir z, wind speed m/s, rain 0..1
uniform float fx_ice = 0.0;

float fx_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 fx_water_waves(vec2 p) {
	vec2 slope = vec2(0.0);
	float live = 1.0 - fx_ice;
	for (int i = 0; i < 16; i++) {
		vec4 r = fx_ripples[i];
		float age = fx_now - r.z;
		if (r.w <= 0.0 || age < 0.0 || age > 5.0) {
			continue;
		}
		vec2 dv = p - r.xy;
		float d = length(dv);
		float x = d - 0.75 * age;
		float env = exp(-x * x / (0.05 + 0.22 * age));
		float amp = r.w * exp(-age * 0.6) / (1.0 + 0.8 * d);
		slope += dv / max(d, 0.01) * amp * env * cos(x * 14.0);
	}
	// wind ripples travel downwind; stronger wind, shorter and busier
	vec2 wd = fx_wx.xy;
	vec2 wc = vec2(-wd.y, wd.x);
	float ws = clamp(fx_wx.z / 16.0, 0.0, 1.0);
	float t = fx_now;
	float w1 = sin(dot(p, wd) * 5.0 - t * (2.0 + 4.0 * ws) + sin(dot(p, wc) * 1.7 + t * 0.3) * 1.5);
	float w2 = sin(dot(p, wd * 0.8 + wc * 0.6) * 8.0 - t * (3.0 + 5.0 * ws) + 1.7);
	float patch = 0.55 + 0.45 * sin(dot(p, wc) * 0.37 + t * 0.21) * sin(dot(p, wd) * 0.23 - t * 0.33);
	slope += wd * (w1 * 0.6 + w2 * 0.4) * (0.012 + 0.14 * ws) * patch;
	// rain rings
	float rings = 0.0;
	float rain = fx_wx.w;
	if (rain > 0.01) {
		for (int l = 0; l < 2; l++) {
			float s = l == 0 ? 0.55 : 0.83;
			vec2 q = p / s + float(l) * 17.3;
			vec2 cell = floor(q);
			float h = fx_hash(cell);
			if (fx_hash(cell + 5.1) < rain * 0.75) {
				float ph = fract(t * (1.1 + 0.5 * h) + h * 7.0);
				vec2 c = cell + 0.25 + 0.5 * vec2(fx_hash(cell + 1.3), fx_hash(cell + 2.9));
				float dd = length(q - c) * s;
				rings += (1.0 - smoothstep(0.0, 0.03, abs(dd - ph * 0.26))) * (1.0 - ph);
			}
		}
	}
	return vec3(slope * live, rings * live);
}

// standing puddles on wet ground: the same low spots every time. level 0..1 (Fx.puddles)
float fx_puddle_mask(vec2 p, float level) {
	p += 0.7 * vec2(sin(p.y * 0.83 + 0.4), sin(p.x * 0.71 + 2.1));
	float f = sin(p.x * 0.9 + 1.3) * sin(p.y * 1.1 + 0.7) + 0.5 * sin(p.x * 2.3 + p.y * 1.7);
	float th = mix(1.5, 0.75, level);
	return smoothstep(th, th + 0.06, f) * step(0.02, level);
}
