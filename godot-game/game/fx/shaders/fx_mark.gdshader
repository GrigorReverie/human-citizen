// Marks pressed into the ground: boot prints, crawl drag marks, knee marks, landing gear dents,
// wet drips. Each one is a flat quad lying on the ground; the shape is drawn here.
// The mark darkens whatever ground is under it (so it works on any ground shader), has a lit and a
// shadowed rim that follow the sun, softens as it wears away, and can hold rain water or ice.
// CUSTOM = (kind, wear 0..1, water 0..1 (+2 when frozen), relief 0..1)   COLOR = print tint + strength
// kind 0 boot, 1 flat boot trace (wet / dirt on hard ground), 2 crawl drag, 3 knee mark, 4 gear pad, 5 blot
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;

#include "res://shaders/light_common.gdshaderinc"

varying vec3 wp;
varying vec2 lp;            // metres in the mark's own frame (x across, y along, toe at +y)
varying vec2 half_size;
varying vec2 sun_l;         // sun direction in the mark's frame
varying vec4 cust;
varying vec4 tint;

void vertex() {
	vec3 ax = MODEL_MATRIX[0].xyz;
	vec3 az = MODEL_MATRIX[2].xyz;
	half_size = vec2(length(ax), length(az)) * 0.5;
	lp = vec2(VERTEX.x, -VERTEX.z) * half_size * 2.0;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 nx = normalize(ax);
	vec3 nz = normalize(az);
	sun_l = vec2(dot(sun_dir, nx), -dot(sun_dir, nz));
	cust = INSTANCE_CUSTOM;
	tint = COLOR;
}

float sd_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float shape(vec2 p, float kind, vec2 hs) {
	if (kind < 1.5) {
		// boot sole 0.11 x 0.29 m: heel block + forefoot, small gap at the arch
		float heel = sd_box(p - vec2(0.0, -0.105), vec2(0.043, 0.04), 0.03);
		float sole = sd_box(p - vec2(0.0, 0.05), vec2(0.052, 0.095), 0.045);
		return min(heel, sole);
	}
	if (kind < 2.5) {
		// crawl: body smear + two knee furrows
		float body = sd_box(p, vec2(0.2, hs.y), 0.05) + 0.03 * sin(p.y * 40.0 + p.x * 9.0);
		float k1 = sd_box(p - vec2(0.13, 0.0), vec2(0.045, hs.y), 0.03);
		float k2 = sd_box(p + vec2(0.13, 0.0), vec2(0.045, hs.y), 0.03);
		return min(body + 0.04, min(k1, k2));
	}
	if (kind < 3.5) {
		// one knee down, the other boot beside it, toe of the kneeling leg behind
		float knee = length((p - vec2(-0.1, 0.12)) / vec2(0.07, 0.09)) * 0.07 - 0.07;
		float toe = length((p - vec2(-0.1, -0.22)) / vec2(0.045, 0.05)) * 0.045 - 0.045;
		float boot = min(sd_box(p - vec2(0.11, 0.0), vec2(0.043, 0.04), 0.03), sd_box(p - vec2(0.11, 0.155), vec2(0.052, 0.095), 0.045));
		return min(knee, min(toe, boot));
	}
	if (kind < 4.5) {
		return sd_box(p, hs * 0.86, min(hs.x, hs.y) * 0.3);
	}
	return length(p) - min(hs.x, hs.y) * 0.8;
}

void fragment() {
	float kind = cust.x;
	float wear = cust.y;
	float frozen = step(1.5, cust.z);
	float water = cust.z - frozen * 2.0;
	float relief = cust.w * (1.0 - wear * 0.8);
	float d = shape(lp, kind, half_size);
	float px = max(fwidth(d), 0.0008);
	float soft = px + 0.004 + 0.03 * wear;
	float inside = 1.0 - smoothstep(-soft, soft, d);
	// rim: the wall on the sun side lies in shadow, the far wall catches the light
	vec2 gr = vec2(shape(lp + vec2(0.004, 0.0), kind, half_size) - d, shape(lp + vec2(0.0, 0.004), kind, half_size) - d);
	vec2 n = normalize(gr + vec2(1e-5));
	float side = dot(n, normalize(sun_l + vec2(1e-5)));
	float rim_w = 0.018 + 0.03 * relief + px;
	float band_in = inside * smoothstep(-rim_w, 0.0, d);
	float band_out = (1.0 - inside) * (1.0 - smoothstep(0.0, rim_w * 0.8, d));
	float fade = 1.0 - smoothstep(0.55, 1.0, wear);
	float a = tint.a * inside * (0.75 + 0.25 * relief);
	a += band_in * max(side, 0.0) * relief * 0.45;
	a = clamp(a, 0.0, 0.9) * fade;
	float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	vec3 lit_tint = paint_light(tint.rgb, vec3(0.0, 1.0, 0.0), vis);
	vec3 col = lit_tint * a;
	// lit far rim (pushed-up edge)
	float hi = (band_out * 0.8 + band_in * 0.5) * max(-side, 0.0) * relief * fade * (0.25 + 0.75 * vis);
	col += sun_color.rgb * hi * 0.16;
	// rain water or ice standing in the print
	if (water > 0.01) {
		float fill = (1.0 - smoothstep(-soft, soft, d + 0.03 * (1.0 - water))) * fade;
		vec3 wcol = mix(vec3(0.12, 0.15, 0.17), sky_color.rgb, 0.55);
		wcol = mix(wcol, vec3(0.86, 0.9, 0.95), frozen * 0.7);
		wcol = paint_light(wcol, vec3(0.0, 1.0, 0.0), vis) + sky_color.rgb * 0.12;
		float wa = fill * mix(0.72, 0.85, frozen) * smoothstep(0.0, 0.15, water);
		col = col * (1.0 - wa) + wcol * wa;
		a = a * (1.0 - wa) + wa;
	}
	ALBEDO = col;
	ALPHA = a;
}
