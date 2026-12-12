// Painted look for the ship and props: real material colours, soft painted light, live height-buffer
// shadows (light_common), livery wear (fade, grime, rust, swapped panels) and zone damage decals.
// Positions for paint noise and decals are in SHIP REST SPACE (rest_from_world), so marks stay on a
// pod or a wing while it tilts or droops.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/light_common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float metal = 0.0;          // 0 paint, 1 bare metal (cooler, a touch of sheen)
uniform float emission = 0.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.6, 0.25, 1.0);
uniform float paint_zone = 0.0;     // 1 = livery paint (gets wear, fade, grime, swaps)
uniform float wear = 0.0;
uniform float grime = 0.0;
uniform float rust = 0.0;
uniform float fade = 0.0;
uniform float swap = 0.0;
uniform float grain = 0.035;
uniform mat4 rest_from_world = mat4(1.0);
global uniform vec4 indoor_min;     // xyz world box of the shown ship interior, w = 1 while the cutaway is up
global uniform vec4 indoor_max;
uniform float ramp_open = 0.0;     // 1 = the stern ramp is down: cut the closed ramp out of the hull (greybox, until the glb has a real ramp)
// zone decals: a = centre.xyz + kind, b = dir.xyz + length, c = radius/width, alpha, half.y, half.z
uniform vec4 dec_a[8];
uniform vec4 dec_b[8];
uniform vec4 dec_c[8];
uniform int dec_n = 0;

varying vec3 wp;
varying vec3 rp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rp = (rest_from_world * vec4(wp, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i.xy + i.z * 17.0);
	float b = hash12(i.xy + vec2(1.0, 0.0) + i.z * 17.0);
	float c = hash12(i.xy + vec2(0.0, 1.0) + i.z * 17.0);
	float d = hash12(i.xy + vec2(1.0, 1.0) + i.z * 17.0);
	float e = hash12(i.xy + (i.z + 1.0) * 17.0);
	float f2 = hash12(i.xy + vec2(1.0, 0.0) + (i.z + 1.0) * 17.0);
	float g = hash12(i.xy + vec2(0.0, 1.0) + (i.z + 1.0) * 17.0);
	float h = hash12(i.xy + vec2(1.0, 1.0) + (i.z + 1.0) * 17.0);
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), mix(mix(e, f2, f.x), mix(g, h, f.x), f.y), f.z);
}

float seg_dist(vec3 p, vec3 a, vec3 b, out float s) {
	vec3 ba = b - a;
	s = clamp(dot(p - a, ba) / max(dot(ba, ba), 1e-4), 0.0, 1.0);
	return length(p - a - ba * s);
}

vec3 apply_decals(vec3 col, vec3 p, inout float met) {
	for (int i = 0; i < 8; i++) {
		if (i >= dec_n) {
			break;
		}
		vec4 A = dec_a[i];
		vec4 B = dec_b[i];
		vec4 C = dec_c[i];
		int kind = int(A.w + 0.5);
		vec3 c = A.xyz;
		float nz = n3(p * 1.7 + float(i) * 3.1);
		if (kind == 1) {            // scorch: burnt black-brown, ragged edge
			float d = length(p - c) / C.x;
			float a = 1.0 - smoothstep(0.35, 1.0, d + (nz - 0.5) * 0.45);
			col = mix(col, mix(vec3(0.05, 0.04, 0.035), vec3(0.22, 0.13, 0.07), smoothstep(0.2, 0.9, d)), a * 0.92);
		} else if (kind == 2 || kind == 3) {   // soot streak / scrape along dir
			float s;
			float d = seg_dist(p, c, c + B.xyz * B.w, s);
			float a = (1.0 - smoothstep(C.x * 0.25, C.x * 0.5, d + (nz - 0.5) * 0.3)) * (1.0 - s * 0.85) * C.y;
			if (kind == 2) {
				col = mix(col, vec3(0.06, 0.055, 0.05), a);
			} else {
				float lines = smoothstep(0.55, 0.9, n3(vec3(dot(p, cross(B.xyz, vec3(0.0, 1.0, 0.0))) * 9.0, s * 2.0, 0.0)));
				col = mix(col, vec3(0.62, 0.62, 0.6), a * (0.4 + 0.6 * lines));
				met = max(met, a * 0.8);
			}
		} else if (kind == 4) {     // bare: paint gone down to metal
			float d = length(p - c) / C.x;
			float a = 1.0 - smoothstep(0.55, 1.0, d + (nz - 0.5) * 0.5);
			col = mix(col, vec3(0.56, 0.56, 0.58) * (0.9 + 0.2 * nz), a);
			met = max(met, a);
		} else if (kind == 5) {     // graze: a few bright scratches across the dir
			float d = length(p - c) / C.x;
			vec3 dir = length(B.xyz) > 0.1 ? normalize(B.xyz) : vec3(1.0, 0.0, 0.0);
			float st = abs(fract(dot(p - c, dir) * 3.2 + nz * 0.6) - 0.5);
			float a = (1.0 - smoothstep(0.6, 1.0, d)) * smoothstep(0.38, 0.47, st);
			col = mix(col, vec3(0.7, 0.69, 0.66), a * 0.85);
		} else if (kind == 6) {     // primer patch (box, half extents)
			vec3 h = vec3(C.x, C.z, C.w);
			vec3 q = abs(p - c) - h;
			float a = 1.0 - smoothstep(-0.04, 0.04, max(max(q.x, q.y), q.z));
			col = mix(col, vec3(0.40, 0.43, 0.38) * (0.95 + 0.1 * nz), a);
		}
	}
	return col;
}

void fragment() {
	if (ramp_open > 0.5) {
		// the closed leaf + toe lie in the 43 degree stern underside behind x = -22 (a2.py SLOPE_*), 8.4 m wide
		float slope_y = 4.3 + (-22.0 - rp.x) * 0.972;
		if (rp.x < -21.95 && rp.x > -27.3 && abs(rp.z) < 4.3 && rp.y > slope_y - 0.7 && rp.y < slope_y + 1.0) {
			discard;
		}
	}
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	if (dot(n, v) < 0.0) {
		n = -n;
	}
	vec3 col = albedo.rgb;
	float met = metal;
	// painted grain so big plates are not dead flat
	float g = n3(rp * 0.9) * 0.6 + n3(rp * 3.1) * 0.4;
	col *= 1.0 - grain + grain * 2.0 * g;
	if (paint_zone > 0.5) {
		// panel cells about 1.6 m, each a slightly different batch of paint
		vec3 cell = floor(rp / vec3(1.7, 1.3, 1.5));
		float hc = hash12(cell.xy * 1.3 + cell.z * 7.7);
		col *= 0.965 + 0.07 * hc;
		// swapped panels (salvaged, primer or another ship's paint)
		float hs = hash12(cell.zy * 3.1 + cell.x * 0.7 + 11.0);
		if (hs < swap) {
			col = hs < swap * 0.5 ? vec3(0.42, 0.45, 0.40) * (0.9 + 0.2 * hc) : mix(col, vec3(0.36, 0.38, 0.38), 0.6);
		}
		// sun fade: paler and less saturated
		float lum = dot(col, vec3(0.3, 0.55, 0.15));
		col = mix(col, vec3(lum) * vec3(1.05, 1.0, 0.94) + 0.03, fade * 0.5);
		// grime: low down and in streaks running down the sides
		float low = 1.0 - smoothstep(2.5, 9.0, rp.y);
		float streak = n3(vec3(rp.x * 2.2, rp.y * 0.25, rp.z * 2.2));
		col *= 1.0 - grime * (0.22 * low + 0.12 * smoothstep(0.55, 0.85, streak));
		// rust bloom and chipped edges
		float rn = n3(rp * 2.3 + 5.0) * 0.6 + n3(rp * 7.0) * 0.4;
		col = mix(col, vec3(0.4, 0.24, 0.13), rust * 0.45 * smoothstep(0.74, 0.84, rn) * (0.4 + 0.6 * low));
		float chip = n3(rp * 6.0);
		float chips = wear * smoothstep(0.86, 0.93, chip);
		col = mix(col, vec3(0.55, 0.55, 0.56), chips * 0.7);
		met = max(met, chips);
	}
	if (dec_n > 0) {
		col = apply_decals(col, rp, met);
	}
	// bare metal: a bit cooler and with a soft sky sheen on the up faces
	col = mix(col, col * vec3(0.96, 0.98, 1.03), met);
	float vis = sun_visibility(wp, n, FRAGCOORD.xy);
	vec3 lit = paint_light(col, n, vis);
	if (indoor_min.w > 0.5 && all(greaterThan(wp, indoor_min.xyz)) && all(lessThan(wp, indoor_max.xyz))) {
		// inside the cutaway: the picture's own lamp light, not the sun
		float k = 0.66 + 0.26 * (n.y * 0.5 + 0.5) + 0.16 * max(dot(n, normalize(vec3(-0.5, 0.3, 0.8))), 0.0);
		lit = col * vec3(1.0, 0.96, 0.9) * k;
	}
	float sheen = met * pow(clamp(dot(reflect(-v, n), sun_dir), 0.0, 1.0), 12.0) * vis;
	lit += sun_color.rgb * sheen * 0.35;
	lit += emission_color.rgb * emission;
	ALBEDO = lit;
}
