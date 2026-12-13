// Bits floating on the pond (Grigor 2026-12-13: "small leaves and things that move away as I swim through"):
// leaves, dry leaves, duckweed clumps, reed bits, seed fluff. Painted flat like the water (matter = painted 2D):
// two tones split along the midrib, soft edges, no outline. One quad each, lying on the surface.
// COLOR.rgb = base colour, COLOR.a = (kind + seed) / 8.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
#include "res://shaders/light_common.gdshaderinc"

varying vec3 wp;
varying vec4 tint;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = COLOR;
}

float h1(float n) {
	return fract(sin(n * 91.345) * 43758.5453);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;                     // -1..1, the bit's length along y
	float k8 = tint.a * 8.0;
	int kind = int(floor(k8 + 0.001));
	float seed = fract(k8);
	float aa = fwidth(q.y) * 1.6;
	float inside = 0.0;
	float side = 0.0;                              // -1..1 across, for the lit / shade split
	if (kind <= 1) {
		// a leaf: pointed oval, a little lopsided, with a thin midrib
		float w = 0.40 * pow(max(1.0 - q.y * q.y, 0.0), 0.75) * (1.0 + 0.12 * q.x * q.y);
		inside = 1.0 - smoothstep(-aa, aa, abs(q.x) - w);
		side = q.x / max(w, 0.01);
	} else if (kind == 2) {
		// duckweed: a clump of small round fronds
		for (int i = 0; i < 9; i++) {
			float fi = float(i);
			vec2 cpos = (vec2(h1(seed * 13.0 + fi), h1(seed * 7.0 + fi * 1.7)) - 0.5) * 1.3;
			float r = 0.16 + 0.12 * h1(seed * 3.0 + fi * 2.3);
			float d = length(q - cpos) - r;
			float on = 1.0 - smoothstep(-aa, aa, d);
			if (on > inside) {
				inside = on;
				side = (q.x - cpos.x) / r;
			}
		}
	} else if (kind == 3) {
		// a broken reed bit: a thin bent strip
		float bend = 0.12 * (q.y * q.y - 0.3) * (seed - 0.5) * 2.0;
		float w = 0.09 * (1.0 - 0.3 * abs(q.y));
		inside = (1.0 - smoothstep(-aa, aa, abs(q.x - bend) - w)) * (1.0 - smoothstep(0.9, 1.0, abs(q.y)));
		side = (q.x - bend) / w;
	} else {
		// seed fluff / petal: small soft oval
		float d = length(q * vec2(1.0, 0.75)) - 0.55;
		inside = 1.0 - smoothstep(-aa * 2.0, aa * 2.0, d);
		side = q.x / 0.55;
	}
	if (inside < 0.02) {
		discard;
	}
	vec3 base = tint.rgb * mix(0.82, 1.1, step(0.0, side));   // shade side / lit side
	if (kind <= 1) {
		base = mix(base, base * 0.7, 1.0 - smoothstep(0.0, 0.06, abs(side) * 0.4));   // midrib
	}
	float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	ALBEDO = paint_light(base, vec3(0.0, 1.0, 0.0), vis);
	ALPHA = inside * 0.95;
}
