// A floating weed clump drawn as what it is (Grigor 2026-12-13: "what that blob is, it's not really clear"):
// a cluster of round water-lily pads, each with its notch, lit side and shade side, faint veins and a pale rim,
// older pads going yellow at the edge, and now and then a small white flower. Painted flat, soft edges, no outline.
// COLOR.r = seed (per clump), COLOR.g = 1: a duckweed carpet instead (the algae slicks along the waterline): an oval
// raft of tiny round fronds with a ragged edge, thinning out at the rim.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
#include "res://shaders/light_common.gdshaderinc"

varying vec3 wp;
varying float seed;
varying float mode;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seed = COLOR.r;
	mode = COLOR.g;
}

float h1(float n) {
	return fract(sin(n * 78.233 + 12.9898) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = h1(i.x + i.y * 57.0);
	float b = h1(i.x + 1.0 + i.y * 57.0);
	float c = h1(i.x + (i.y + 1.0) * 57.0);
	float d = h1(i.x + 1.0 + (i.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float aa = fwidth(q.x) * 1.5;
	float cover = 0.0;
	vec3 col = vec3(0.0);
	if (mode > 0.5) {
		// duckweed raft: fronds in a jittered grid inside a ragged oval, sparser towards the rim
		float edge = length(q / vec2(0.95, 0.42)) + (vn(q * 4.0 + seed * 40.0) - 0.5) * 0.45;
		float dens = 1.0 - smoothstep(0.55, 1.0, edge);
		vec2 g = q / 0.055;
		vec2 cell = floor(g);
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 cc = cell + vec2(float(i), float(j));
				float hh = h1(cc.x * 13.7 + cc.y * 71.3 + seed * 91.0);
				vec2 cpos = (cc + 0.5 + (vec2(hh, h1(hh * 37.0)) - 0.5) * 0.7) * 0.055;
				float ce = length(cpos / vec2(0.95, 0.42)) + (vn(cpos * 4.0 + seed * 40.0) - 0.5) * 0.45;
				if (h1(hh * 11.0) > 1.0 - smoothstep(0.55, 1.0, ce) * 0.95 || ce > 1.0) {
					continue;
				}
				float r = 0.022 + 0.012 * h1(hh * 5.0);
				vec2 d = q - cpos;
				float on = 1.0 - smoothstep(r - aa, r + aa, length(d));
				if (on > 0.01) {
					vec3 fr = mix(vec3(0.36, 0.52, 0.12), vec3(0.46, 0.58, 0.16), h1(hh * 3.0));
					fr *= mix(0.82, 1.1, step(0.0, dot(d, vec2(0.6, -0.8))));
					col = mix(col, fr, on);
					cover = max(cover, on);
				}
			}
		}
	} else {
	int n = 6 + int(h1(seed * 3.1) * 4.0);
	for (int i = 0; i < 10; i++) {
		if (i >= n) {
			break;
		}
		float fi = float(i) + seed * 17.0;
		float ang0 = h1(fi * 1.3) * 6.2832;
		float rr = sqrt(h1(fi * 2.7)) * 0.52;
		vec2 c = vec2(cos(ang0), sin(ang0)) * rr;
		float r = mix(0.2, 0.34, h1(fi * 4.1));
		vec2 d = q - c;
		float dist = length(d);
		// the notch: a thin wedge cut from the rim to the centre
		float nang = h1(fi * 5.9) * 6.2832;
		float da = abs(mod(atan(d.y, d.x) - nang + 3.1416, 6.2832) - 3.1416);
		float notch = (1.0 - smoothstep(0.12, 0.2, da)) * smoothstep(0.08 * r, 0.25 * r, dist);
		float on = (1.0 - smoothstep(r - aa, r + aa, dist)) * (1.0 - notch);
		if (on < 0.01) {
			continue;
		}
		float age = h1(fi * 7.7);
		vec3 pad = mix(vec3(0.20, 0.36, 0.10), vec3(0.28, 0.42, 0.13), h1(fi * 8.3));
		// old pads yellow and brown at the rim
		pad = mix(pad, vec3(0.52, 0.44, 0.14), smoothstep(0.6, 1.0, age) * smoothstep(0.5 * r, r, dist));
		// lit side towards the sun (screen up-right), shade side away: two flat tones
		float lit = step(0.0, dot(d, vec2(0.6, -0.8)));
		pad *= mix(0.84, 1.1, lit);
		// faint veins from the centre and a pale rim just inside the edge
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(sin(atan(d.y, d.x) * 7.0 + fi)));
		pad = mix(pad, pad * 1.18, vein * 0.35 * smoothstep(0.1 * r, 0.8 * r, dist));
		float rim = smoothstep(r - 0.05, r - 0.02, dist) * (1.0 - smoothstep(r - 0.02, r, dist));
		pad = mix(pad, pad * 1.35 + vec3(0.03), rim * 0.6);
		col = mix(col, pad, on);
		cover = max(cover, on);
	}
	// a flower or two on top: white petals round a yellow heart
	int fl = int(h1(seed * 9.3) * 2.6);
	for (int k = 0; k < 2; k++) {
		if (k >= fl) {
			break;
		}
		float fk = float(k) + seed * 31.0;
		vec2 c = (vec2(h1(fk * 1.9), h1(fk * 3.3)) - 0.5) * 0.7;
		vec2 d = q - c;
		float a = atan(d.y, d.x);
		float r = 0.11 * (0.75 + 0.25 * abs(cos(a * 4.0 + fk)));
		float on = 1.0 - smoothstep(r - aa, r + aa, length(d));
		vec3 pet = mix(vec3(0.92, 0.88, 0.84), vec3(0.95, 0.72, 0.76), h1(fk * 5.1) * 0.6);
		pet *= mix(0.86, 1.06, step(0.0, dot(d, vec2(0.6, -0.8))));
		float heart = 1.0 - smoothstep(0.025, 0.035, length(d));
		pet = mix(pet, vec3(0.95, 0.75, 0.2), heart);
		col = mix(col, pet, on);
		cover = max(cover, on);
	}
	}
	if (cover < 0.02) {
		discard;
	}
	float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	ALBEDO = paint_light(col / max(cover, 0.001), vec3(0.0, 1.0, 0.0), vis);
	ALPHA = cover;
}
