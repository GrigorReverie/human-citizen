// Rain itself: the brown creek coming up, puddles that mirror the sky and the lamps, rings where drops land, small
// splashes on the ground, and the falling streaks. Drawn per art pixel, laid over the picture.
shader_type spatial;
render_mode blend_premul_alpha;
#include "res://pixel/fx/rain_common.gdshaderinc"

uniform vec4 glow_p[16];
uniform vec4 glow_c[16];
uniform int glow_n = 0;
uniform float squall = 0.0;               // a gust drives a fourth sheet of streaks in from the side

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void over_(inout vec3 c, inout float a, vec3 lc, float la) {
	c = c * (1.0 - la) + lc * la;
	a = a * (1.0 - la) + la;
}

// a ring that widens and fades where a drop landed: one drop per cell at its own moment
float ring(vec2 xz, float cell, float sp, float px) {
	vec2 id = floor(xz / cell);
	float r0 = h21(id);
	float ph = st * sp + r0 * 7.0;
	vec2 at = (id + 0.5 + (vec2(h21(id + floor(ph) * 1.7), h21(id + floor(ph) * 2.9 + 5.0)) - 0.5) * 0.5) * cell;
	float f = fract(ph);
	float d = abs(length(xz - at) - f * cell * 0.42);
	return step(d, px * 0.55) * (1.0 - f) * step(h21(id + floor(ph) * 0.7), 0.03 + 0.22 * rain);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	vec3 pv;
	vec3 p = world_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, pv);
	vec3 fwd = -normalize(INV_VIEW_MATRIX[2].xyz);
	float px = view_m / VIEWPORT_SIZE.y;           // m per art pixel
	float b = bayer(floor(FRAGCOORD.xy));
	float al = allowed(p);
	float h0 = max(p.y - land(p.xz), 0.0);
	float ground = step(h0, 0.22) * al;
	vec4 k = textureLod(kmap, (p.xz - rect.xy) / rect.zw, 0.0);
	vec3 c = vec3(0.0);
	float a = 0.0;
	float close = 1.0 - smoothstep(70.0, 130.0, view_m);      // rings and splashes are too small from high up
	vec3 skyc = mix(vec3(0.60, 0.72, 0.84), vec3(0.56, 0.62, 0.68), clamp(over + soak * 0.3, 0.0, 1.0)) * day_k + flash * 0.35;
	float open = 0.0;            // open water here
	if (ground > 0.0) {
		float cw = creek_up > 0.004 ? creek_at(p.xz) : 0.0;
		float wet = smoothstep(0.02, 0.06, k.g);
		if (creek_up > 0.004) {
			float cb = cw + (nz(p.xz / 14.0) - 0.5) * 0.12 * smoothstep(0.0, 0.05, cw);
			float up = smoothstep(0.03, 0.05, cb);
			float dzx = 70.0 / 340.0 * cos(p.x / 340.0 + 0.6) + 28.0 / 97.0 * cos(p.x / 97.0 + 2.0);
			vec2 fs = vec2(-p.x, (p.z - creek_z(p.x)) * inversesqrt(1.0 + dzx * dzx));     // the creek's own frame: along, across
			float run = nz(vec2(fs.x / 34.0 - st * 0.075, fs.y / 5.0));
			vec3 mud = mix(vec3(0.27, 0.215, 0.16), vec3(0.47, 0.40, 0.31), floor(run * 4.0 + b) / 4.0) * day_k;
			float m = creek_up / 0.25;
			over_(c, a, mud, up * mix(0.84, 0.74, wet) * smoothstep(0.0, 0.3, m) * mix(0.6, 1.0, m));
			float lip = step(abs(cb - 0.055), 0.016) * step(0.4, nz(p.xz / 9.0 + st * 0.02));
			over_(c, a, vec3(0.72, 0.68, 0.60) * day_k, lip * 0.55 * m * close);
			open = max(open, up);
		}
		open = max(open, wet);
		float pu = puddle(p.xz, k) * (1.0 - open);
		if (pu > 0.01) {
			// darker rim of soaked ground, then the mirror
			float deep = step(0.35 + 0.3 * (b - 0.5), pu);
			over_(c, a, vec3(0.13, 0.12, 0.13) * day_k, (1.0 - deep) * min(pu * 1.2, 0.35));
			float wob = nz(p.xz / 2.3 + vec2(st * 0.06, -st * 0.04)) - 0.5;
			vec3 mir = mix(skyc * vec3(0.46, 0.45, 0.46), skyc * vec3(0.70, 0.70, 0.71), floor(clamp(0.5 + wob * 1.3, 0.0, 1.0) * 3.0 + b) / 3.0);
			over_(c, a, mir, deep * 0.78);
			open = max(open, deep);
		}
		// lamps standing on their heads in the water, and a duller streak on the soaked ground
		float shine = max(open, 0.22 * soak * (1.0 - k.r));
		if (shine > 0.02 && glow_n > 0) {
			vec3 R = normalize(vec3(fwd.x, -fwd.y, fwd.z));
			vec3 q0 = p + vec3((nz(p.xz * 0.9 + st * 0.11) - 0.5) * 1.2, 0.0, (nz(p.xz * 0.8 - st * 0.09) - 0.5) * 1.2);
			vec3 g = vec3(0.0);
			for (int i = 0; i < 16; i++) {
				if (i >= glow_n) {
					break;
				}
				vec3 to = glow_p[i].xyz - q0;
				float al2 = dot(to, R);
				if (al2 > 0.0 && al2 < 26.0) {
					vec3 off = to - R * al2;
					off.y *= 0.35;                      // rough water draws the light out long
					g += glow_c[i].rgb * exp(-dot(off, off) * 1.6) * (1.0 - al2 / 26.0);
				}
			}
			c += floor(min(g * shine * 0.6, vec3(1.0)) * 8.0 + b) / 8.0 * (1.0 - 0.0);
		}
	}
	if (rain > 0.01) {
		float surf = al * smoothstep(0.0, 0.2, rain);
		if (close > 0.01) {
			if (open > 0.5) {
				float r = max(ring(p.xz, max(0.9, px * 7.0), 1.3, px), ring(p.xz + 3.7, max(1.4, px * 10.0), 0.9, px));
				over_(c, a, skyc * 1.1 + 0.04, r * 0.5 * surf * close);
			} else {
				// a drop breaking: two or three light pixels for a blink
				float cell = max(0.55, px * 5.0);
				vec2 sp = vec2(pv.x, pv.y) - (VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
				vec2 id = floor(sp / cell);
				float ph = st * 3.2 + h21(id) * 9.0;
				vec2 at = (id + 0.2 + 0.6 * vec2(h21(id + floor(ph) * 1.3), h21(id + floor(ph) * 2.1 + 3.0))) * cell;
				vec2 q = abs(sp - at) / px;
				float f = fract(ph);
				float dot_ = f < 0.16 ? step(max(q.x, q.y), 0.6) : f < 0.34 ? step(abs(q.x - 1.5), 0.6) * step(q.y, 0.6) : 0.0;
				over_(c, a, mix(vec3(0.80, 0.84, 0.88), skyc, 0.4) * max(day_k, vec3(0.35)), dot_ * step(h21(id + floor(ph) * 0.9), (0.05 + 0.26 * rain) * (1.0 - 0.65 * k.r)) * 0.33 * surf * close);
			}
		}
		// the streaks: three sheets, the near one longer, faster and rarer; they lean with the wind
		float haze = (0.05 + 0.10 * rain) * rain * al;
		over_(c, a, vec3(0.60, 0.66, 0.72) * day_k, haze);
		vec2 g = floor((pv.xy - (VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy) / px + 0.5);
		for (int i = 0; i < 4; i++) {
			if (i == 3 && squall < 0.02) {
				break;
			}
			float fi = i == 3 ? 1.5 : float(i);
			float lean = i == 3 ? 0.62 : 0.13 + 0.03 * fi;
			float w = 5.0 + 3.0 * fi;
			float xx = g.x + floor(g.y * -lean);
			float lane = floor(xx / w);
			float r1 = h21(vec2(lane, 11.0 + fi * 7.0));
			float len = 5.0 + 5.0 * fi + 4.0 * r1;
			float per = 60.0 + 50.0 * r1 + 30.0 * fi;
			float yy = g.y + st * (300.0 + 90.0 * fi + 60.0 * r1) + r1 * 977.0;
			float n = floor(yy / per);
			float r2 = h21(vec2(lane + 0.5, n + fi * 31.0));
			float hit = step(mod(yy, per), len) * step(abs(mod(xx, w) - floor(r2 * w)), 0.4) * step(r2 * 1.02, i == 3 ? squall * 0.9 : rain * (0.95 - 0.2 * fi) + 0.05);
			over_(c, a, mix(vec3(0.74, 0.80, 0.87), vec3(0.88, 0.92, 0.96), fi * 0.5) * max(day_k, vec3(0.42)), hit * (0.20 + 0.10 * fi) * al);
		}
	}
	c += vec3(0.62, 0.70, 0.86) * flash * 0.30 * al;
	ALBEDO = c;
	ALPHA = a;
}
