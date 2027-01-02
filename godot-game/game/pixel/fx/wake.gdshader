// The wake of anything that moves in water (pixel/fx/wake.gd): two arms of broken pale line that open behind it, churned
// white between them that thins out, and rings that go out from a hull that bobs. Hard art pixels lying on the water, in the
// water's own light. UV.x across (-1 left arm .. 1 right arm), UV.y = metres along; COLOR: r age 0..1, g how hard it was
// going, b half the hull's width as a share of the arm's distance, a how much water there is.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/light_common.gdshaderinc"
#include "res://pixel/pixel_common.gdshaderinc"
#include "res://pixel/fx/bit_light.gdshaderinc"
uniform float rings = 0.0;           // 1 = the quad round a hull: UV in metres from its middle, along and across
uniform vec2 half_hull = vec2(3.5, 2.0);
uniform float stir = 0.0;            // how much it bobs, 0..1

varying vec3 wp;
varying float across;
varying float half_m;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	across = UV2.x;
	half_m = UV2.y;
}

void fragment() {
	float a_m = clamp(px_lod.z > 0.0 ? px_lod.z : 0.08, 0.06, 0.30);      // an art pixel on the ground (m)
	vec2 cell = floor(wp.xz / (a_m * 1.5));
	float on = 0.0;
	float pale = 1.0;
	if (rings > 0.5) {
		vec2 q = abs(UV) - vec2(half_hull.x - half_hull.y * 0.75, half_hull.y * 0.25);      // (a hull with round corners)
		float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - half_hull.y * 0.62 - 0.45;      // metres from her side
		if (d < 0.0 || d > 2.6) {
			discard;
		}
		float u = d - TIME * 0.62;
		float n = floor(u / 0.85);
		float an = atan(UV.y, UV.x) * 3.7;
		float seg = px_hash(vec2(floor(an + n * 0.7), n));
		float r = abs(fract(u / 0.85 + (seg - 0.5) * 0.10) - 0.5) * 0.85;
		float keep = step(0.30 + d * 0.22 + (1.0 - stir) * 0.45, seg);
		on = step(r, max(a_m * 0.55, 0.035)) * keep * (0.5 - 0.15 * d);
		float r2 = abs(fract(u / 0.85 + 0.11 + (seg - 0.5) * 0.10) - 0.5) * 0.85;
		float dark = step(r2, max(a_m * 0.55, 0.035)) * keep * (0.22 - 0.06 * d);
		if (on < 0.02 && dark > 0.02) {
			pale = 0.0;
			on = dark;
		}
	} else {
		float age = COLOR.r;
		float hard = COLOR.g;
		float m = abs(across);                       // metres from the line she went
		float n1 = px_noise(wp.xz * 1.3 + vec2(0.0, TIME * 0.15));
		float n2 = px_hash(cell);
		// the arms: short strokes one behind the other, each turned a little out of the line, as a bow wave breaks up
		float off = m - half_m + (n1 - 0.5) * 0.45 * age;
		float w = max(a_m * (0.95 - 0.4 * age), 0.045);
		float gap = 1.15;
		for (int k = 0; k < 2; k++) {
			float id = floor(UV.y / gap + 0.5 * float(k)) + 0.5 - 0.5 * float(k);
			float lg = UV.y - id * gap;                       // metres along, from the stroke's middle
			float rnd = px_hash(vec2(id * 7.0, sign(across) * 3.0 + 5.0));
			if (abs(lg) > gap * (0.62 - 0.30 * age) * (0.55 + 0.45 * hard) || rnd < age * 1.15 - 0.10) {
				continue;
			}
			float o2 = off + lg * (0.30 + 0.16 * rnd) + (rnd - 0.5) * 0.25;
			if (abs(o2) < w) {
				on = max(on, (0.42 + 0.34 * hard) * (1.0 - 0.6 * age));
				pale = 1.0;
			} else if (on < 0.02 && o2 < 0.0 && o2 > -w * 3.0) {
				on = 0.26 - 0.18 * age;
				pale = 0.0;
			}
		}
		// the churn behind her: dense at first, then crumbs of it, gone in a few seconds
		float mid = COLOR.b * half_m;
		float body = 1.0 - smoothstep(mid * 0.40, mid * 0.90, m + (n1 - 0.5) * 0.7);
		float thick = body * hard * (1.0 - smoothstep(0.03, 0.48, age));
		float crumb = n2 * 0.55 + n1 * 0.45;
		if (crumb < thick * 0.58) {
			on = max(on, 0.40 + 0.35 * thick);
			pale = 1.0;
		}
		on *= COLOR.a * smoothstep(0.0, 0.08, 1.0 - age);
	}
	if (on < 0.02) {
		discard;
	}
	ALBEDO = bit_light(mix(vec3(0.05, 0.16, 0.19), vec3(0.80, 0.96, 1.04), pale), wp, FRAGCOORD.xy);
	ALPHA = clamp(on, 0.0, 1.0);
}
