// Effects test range ground (greybox): five strips of ground types, a paved strip, an indoor floor,
// a shallow pool basin, a landing field. Same painted light and height-buffer shadows as the game.
// Gets wet in the rain and grows puddles in the low spots (Fx.wet / Fx.puddles).
shader_type spatial;
render_mode unshaded;

#include "res://shaders/light_common.gdshaderinc"
#include "res://fx/shaders/fx_water.gdshaderinc"
#include "res://fx/shaders/fx_deform.gdshaderinc"

uniform vec4 cols[8] : source_color;    // snow, salt, sand, dust, mud, paving, moon dust, indoor floor
uniform float strip_x0 = -42.0;
uniform float strip_w = 14.0;
uniform float strip_zh = 16.0;
uniform float pave_x1 = 44.0;
uniform vec4 indoor_rect = vec4(44.0, -3.5, 54.0, 3.5);
uniform vec2 pool_c = vec2(21.0, 30.0);
uniform vec2 pool_r = vec2(12.0, 8.5);
uniform float pool_depth = 0.95;
uniform vec2 field_c = vec2(0.0, -64.0);
uniform float field_r = 33.0;
uniform float moon = 0.0;
uniform float wet = 0.0;
uniform float puddles = 0.0;
uniform float cut_pool = 0.0;       // the wide flat sheet leaves a square hole where the fine sheet (with the basin) lies

varying vec3 wp;

float basin(vec2 p) {
	float r = length((p - pool_c) / pool_r);
	return -pool_depth * (1.0 - smoothstep(0.35, 1.0, r));
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += basin(w.xz) * (1.0 - cut_pool);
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

// the plots' borders wander (same as FxLab.edge_off)
float edge_off(float x, float z) {
	return 0.35 * sin(z * 1.7 + x * 0.3) + 0.2 * sin(z * 4.3 + 1.1) + 0.12 * sin(x * 5.1 + z * 3.7);
}

int sid(vec2 p) {
	if (p.x > indoor_rect.x && p.x < indoor_rect.z && p.y > indoor_rect.y && p.y < indoor_rect.w) {
		return 7;
	}
	float xo = p.x + edge_off(p.x, p.y);
	float zo = abs(p.y) + 0.6 * edge_off(p.y * 1.3, p.x);
	if (zo < strip_zh && xo >= strip_x0 && xo < pave_x1) {
		int i = int(floor((xo - strip_x0) / strip_w));
		if (i >= 5) {
			return 5;
		}
		return moon > 0.5 ? 6 : i;
	}
	if (moon > 0.5) {
		return 6;
	}
	if (length((p - pool_c) / pool_r) < 1.3) {
		return 4;
	}
	return 3;
}

void fragment() {
	vec2 p = wp.xz;
	if (cut_pool > 0.5 && max(abs(p.x - pool_c.x), abs(p.y - pool_c.y)) < 35.9) {
		discard;
	}
	int id = sid(p);
	vec3 col = cols[id].rgb;
	float big = noise(p * 0.05) * 0.6 + noise(p * 0.45) * 0.4;
	col *= 0.93 + 0.12 * big;
	if (id == 5 || id == 7) {
		vec2 f = fract(p / 3.0);
		col = mix(col, col * 0.82, max(line(f.x, 0.012), line(f.y, 0.012)));
	}
	// where two grounds meet they mix: patches and specks of the neighbour, thinning out over ~0.6 m
	if (id < 6 && moon < 0.5) {
		float near_d = 1e3;
		int other = id;
		for (int k = 0; k < 4; k++) {
			vec2 o = vec2(k == 0 ? 0.6 : (k == 1 ? -0.6 : 0.0), k == 2 ? 0.6 : (k == 3 ? -0.6 : 0.0));
			int j = sid(p + o);
			if (j != id && j < 6) {
				// how far is the border that way (two steps of bisection is plenty)
				float a = 0.0;
				float b = 0.6;
				for (int m = 0; m < 7; m++) {
					float c = 0.5 * (a + b);
					if (sid(p + o * (c / 0.6)) == id) {
						a = c;
					} else {
						b = c;
					}
				}
				if (b < near_d) {
					near_d = b;
					other = j;
				}
			}
		}
		if (other != id) {
			float w = 1.0 - smoothstep(0.0, 0.6, near_d);
			float patch = smoothstep(0.5, 0.62, noise(p * 2.2 + float(other) * 3.1) * 0.7 + noise(p * 9.0) * 0.45 + w * 0.35 - 0.2);
			vec3 oc = cols[other].rgb * (0.93 + 0.12 * big);
			col = mix(col, oc, patch * w);
			col = mix(col, mix(col, oc, 0.5), w * 0.5);
		}
	}
	float fr = length(p - field_c);
	col = mix(col, col * 0.72, max(line(fr - field_r, 0.12), line(fr - 6.0, 0.08)));
	bool indoor = id == 7;
	if (!indoor && moon < 0.5) {
		float dark = id == 5 ? 0.72 : (id == 3 ? 0.62 : (id == 2 ? 0.7 : (id == 1 ? 0.82 : (id == 4 ? 0.74 : 0.93))));
		col *= mix(1.0, dark, wet);
	}
	vec3 n = normalize(cross(dFdy(wp), dFdx(wp)));
	if (n.y < 0.0) {
		n = -n;
	}
	float vis = sun_visibility(wp, n, FRAGCOORD.xy);
	vec3 lit = paint_light(col, n, vis);
	if (id == 0 && moon < 0.5) {
		// deep snow: tracks carved into the depth map
		vec3 dcol;
		if (fx_deform_paint(wp, lit, min(paint_light(col, n, 0.0), lit * vec3(0.76, 0.81, 0.93)), vec3(0.78, 0.85, 1.0), INV_VIEW_MATRIX, dcol)) {
			lit = dcol;
		}
	}
	if (!indoor && moon < 0.5 && (id == 5 || id == 4 || id == 1 || id == 3)) {
		float m = fx_puddle_mask(p, puddles);
		if (m > 0.001) {
			// flat puddle: sky colour on the wet ground, drawn rings on top, a dark wet edge around it
			vec3 base = mix(col * 0.45, sky_color.rgb, 0.62);
			vec3 wl = paint_light(base, vec3(0.0, 1.0, 0.0), vis);
			vec3 wcol = fx_water_paint(p, base, wl);
			lit = mix(lit, wcol, m * 0.92);
			lit *= 1.0 - 0.25 * m * (1.0 - m) * 4.0;
		}
	}
	ALBEDO = lit;
}
