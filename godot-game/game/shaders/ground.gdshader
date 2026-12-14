// Halden Flats ground: 66 m landing ring in a ~105 m paved apron, dusty plain beyond.
// Same painted light and height-buffer shadows as everything else.
shader_type spatial;
render_mode unshaded;

#define MASK_ONE_TAP
#include "res://shaders/light_common.gdshaderinc"

uniform vec4 paving : source_color = vec4(0.62, 0.6, 0.56, 1.0);
uniform vec4 pad : source_color = vec4(0.55, 0.54, 0.52, 1.0);
uniform vec4 ring_dark : source_color = vec4(0.3, 0.3, 0.3, 1.0);
uniform vec4 hazard : source_color = vec4(0.84, 0.66, 0.2, 1.0);
uniform vec4 dust : source_color = vec4(0.74, 0.56, 0.4, 1.0);
uniform vec4 dust2 : source_color = vec4(0.64, 0.47, 0.33, 1.0);
uniform float ring_radius = 33.0;
uniform float apron_half = 52.5;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}

float line(float v, float w) {
	float fw = fwidth(v);
	return 1.0 - smoothstep(w - fw, w + fw, abs(v));
}

void fragment() {
	vec2 p = wp.xz;
	float r = length(p);
	float big = noise(p * 0.02) * 0.6 + noise(p * 0.11) * 0.3 + noise(p * 0.6) * 0.1;
	vec3 col = mix(dust2.rgb, dust.rgb, big);
	float in_apron = step(max(abs(p.x), abs(p.y)), apron_half);
	if (in_apron > 0.5) {
		vec2 cell = floor(p / 3.0);
		vec2 f = fract(p / 3.0);
		vec3 slab = paving.rgb * (0.975 + 0.035 * hash12(cell)) * (0.95 + 0.08 * big);
		float joint = max(line(f.x, 0.012), line(f.y, 0.012));
		slab = mix(slab, slab * 0.8, joint);
		slab *= 1.0 - 0.10 * smoothstep(0.55, 0.8, noise(p * 0.08 + 7.0));
		col = slab;
		float edge = apron_half - max(abs(p.x), abs(p.y));
		col = mix(col, ring_dark.rgb * 1.4, step(edge, 0.5));
	}
	if (r < ring_radius + 2.5) {
		vec3 inner = pad.rgb * (0.95 + 0.06 * big);
		inner = mix(inner, inner * 0.84, line(r - (ring_radius - 6.0), 0.12));
		inner = mix(inner, inner * 0.84, line(r - 6.0, 0.12));
		col = r < ring_radius ? inner : col;
		float band = step(ring_radius, r) * step(r, ring_radius + 2.5);
		float ang = atan(p.y, p.x) * ring_radius;
		float stripe = step(0.5, fract(ang / 2.4));
		float hz = step(ring_radius + 0.7, r) * step(r, ring_radius + 1.6);
		vec3 bandc = mix(ring_dark.rgb, mix(ring_dark.rgb * 0.6, hazard.rgb, stripe), hz);
		col = mix(col, bandc, band);
	}
	float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	ALBEDO = paint_light(col, vec3(0.0, 1.0, 0.0), vis) + col * lamp_light(wp, vec3(0.0, 1.0, 0.0));
}
