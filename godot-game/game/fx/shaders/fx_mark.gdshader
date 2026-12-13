// Marks pressed into the ground: boot prints, crawl drag marks, knee marks, landing gear dents,
// wet drips. Each one is a flat quad lying on the ground; the shape is drawn here.
// The mark darkens whatever ground is under it (so it works on any ground shader), has a lit and a
// shadowed rim that follow the sun, softens as it wears away, and can hold rain water or ice.
// CUSTOM = (kind, wear 0..1, water 0..1 (+2 when frozen), relief 0..1)   COLOR = print tint + strength
// kind 0 boot, 1 flat boot trace (wet / dirt on hard ground), 2 crawl drag, 3 knee mark, 4 gear pad, 5 blot,
// 6 deep boot hole (mud), 7 ploughed trench with the boot hole at its front end (deep snow; the fraction
// of kind - 7.25 is the hole's sideways offset), 8 ground swept by an engine blast.
// For kinds 6 and 7 CUSTOM.w is the depth in metres: the shader looks into the hole from the camera,
// so you see the far wall and, where the hole is wide enough, its floor, lit or shadowed by the sun.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled;

#include "res://shaders/light_common.gdshaderinc"

varying vec3 wp;
varying vec2 lp;            // metres in the mark's own frame (x across, y along, toe at +y)
varying vec2 half_size;
varying vec2 sun_l;         // sun direction in the mark's frame
varying vec4 cust;
varying vec4 tint;
varying vec2 view_l;        // camera forward along the ground, in the mark's frame
varying float tan_pitch;    // how steeply the camera looks down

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
	vec3 cf = -INV_VIEW_MATRIX[2].xyz;
	vec2 cfh = vec2(dot(cf, nx), -dot(cf, nz));
	view_l = cfh / max(length(cfh), 1e-4);
	tan_pitch = max(-cf.y, 0.15) / max(length(cf.xz), 0.05);
}

float sd_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float ellipse(vec2 p, vec2 r) {
	float k = length(p / r);
	return (k - 1.0) * min(r.x, r.y);
}

float boot_sd(vec2 p, float scl) {
	p /= scl;
	float heel = sd_box(p - vec2(0.0, -0.105), vec2(0.043, 0.04), 0.03);
	float sole = sd_box(p - vec2(0.0, 0.05), vec2(0.052, 0.095), 0.045);
	return min(heel, sole) * scl;
}

// a boot pulled out of mud: wider than the sole, edges slumped and uneven
float mud_sd(vec2 p) {
	float w = 0.011 * sin(p.x * 23.0 + p.y * 17.0) + 0.007 * sin(p.y * 31.0 - p.x * 13.0);
	return boot_sd(p, 1.45) + w;
}

// a hole seen from the camera: returns (0 ground, 1 far wall, 2 floor, 3 deeper wall, 4 deeper floor)
// plus how far down that point is and whether the floor there is in shadow
vec3 look_in(vec2 p, float kind, vec2 hs, float depth, float hx) {
	vec2 off = view_l / tan_pitch;
	vec2 sun_off = sun_l / max(sun_dir.y, 0.12);
	if (kind < 6.5) {
		// one deep boot hole (mud): a boot pressed in and worked loose, so a little wider than the sole
		if (mud_sd(p) > 0.0) return vec3(0.0);
		vec2 f = p + off * depth;
		if (mud_sd(f) > 0.0) return vec3(1.0, depth, 0.0);
		return vec3(2.0, depth, step(0.0, mud_sd(f + sun_off * depth)));
	}
	// trench ploughed by the shins (open at both ends: segments join up) with the boot hole in front
	float tw = hs.x * 0.72 * (1.0 + 0.09 * sin(wp.x * 6.1 + wp.z * 4.3) + 0.05 * sin(wp.x * 13.7 - wp.z * 11.1));
	float d1 = depth * 0.55;
	if (abs(p.x) > tw) return vec3(0.0);
	vec2 hc = vec2(hx, hs.y - 0.19);
	vec2 hr = vec2(0.13, 0.2);
	vec2 f1 = p + off * d1;
	if (abs(f1.x) > tw) return vec3(1.0, d1, 0.0);
	if (ellipse(f1 - hc, hr) > 0.0) {
		return vec3(2.0, d1, step(tw, abs(f1.x + sun_off.x * d1)));
	}
	vec2 f2 = p + off * depth;
	if (ellipse(f2 - hc, hr) > 0.0) return vec3(3.0, depth, 0.0);
	return vec3(4.0, depth, step(0.0, ellipse(f2 + sun_off * depth - hc, hr)));
}

// engine blast: swept-clean centre, radial streaks, the dust piled up in a ring at the edge
float sw_h(float n) { return fract(sin(n * 91.7 + 3.1) * 43758.5453); }
float sw_n(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	float a = sw_h(dot(i, vec2(1.0, 57.0)));
	float b = sw_h(dot(i + vec2(1.0, 0.0), vec2(1.0, 57.0)));
	float c = sw_h(dot(i + vec2(0.0, 1.0), vec2(1.0, 57.0)));
	float d = sw_h(dot(i + vec2(1.0, 1.0), vec2(1.0, 57.0)));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// ground an engine blast has swept (Grigor 2026-12-13: the pale ring looked too basic, make it more art):
// painted brush strokes flung out from the pod, curling a little, of every length and two tones; the middle
// scoured to the firmer ground under the dust, mottled; the dust that was blown out dropped in broken
// clumps and fans along an uneven edge, darker than the ground, never a clean ring
vec4 swept(vec2 p, vec2 hs, float wear, vec3 base) {
	float r = length(p) / hs.x;
	if (r > 1.0) return vec4(0.0);
	float a = atan(p.y, p.x);
	float seed = sw_h(floor(base.r * 97.0) + floor(wp.x * 0.25) * 7.0 + floor(wp.z * 0.25) * 13.0);
	// uneven outline: lobes and fans
	float edge = 0.66 + 0.1 * sin(a * 3.0 + seed * 6.3) + 0.07 * sin(a * 5.0 + seed * 17.0) + 0.05 * sin(a * 9.0 + seed * 29.0);
	edge += 0.14 * pow(sw_n(vec2(a * 2.6 + seed * 9.0, seed * 5.0)), 3.0);
	vec3 light = mix(base, vec3(1.0, 0.97, 0.9), 0.16);
	vec3 dark = base * vec3(0.66, 0.6, 0.56);
	vec3 deep = base * vec3(0.8, 0.72, 0.64);
	vec3 col = base;
	float al = 0.0;
	// the scoured middle: firmer, darker ground in soft blotches
	float mid = (1.0 - smoothstep(0.08, 0.42 * edge / 0.66, r)) * (0.55 + 0.45 * sw_n(p / hs.x * 6.0 + seed * 11.0));
	col = mix(col, deep, smoothstep(0.0, 0.6, mid));
	al = max(al, mid * 0.42);
	// brush strokes, two layers, curling with distance
	for (int L = 0; L < 2; L++) {
		float N = L == 0 ? 26.0 : 43.0;
		float a2 = a + (0.28 + 0.12 * float(L)) * r + seed * 3.0 + float(L) * 0.37;
		float cell = a2 * N / 6.2832;
		float id = floor(cell) + float(L) * 100.0;
		float u = fract(cell) - 0.5;
		float h1 = sw_h(id + seed * 13.0);
		float h2 = sw_h(id * 1.7 + 5.0 + seed * 7.0);
		float h3 = sw_h(id * 2.3 + 9.0);
		if (h1 < 0.32) continue;                          // gaps between strokes
		float r0 = 0.12 + 0.2 * h2;
		float r1 = min(edge * (0.75 + 0.45 * h3), 0.98);
		float t = clamp((r - r0) / max(r1 - r0, 0.05), 0.0, 1.0);
		float w = (0.36 - 0.12 * float(L)) * mix(1.0, 0.25, t) * (0.6 + 0.6 * h1);
		float m = smoothstep(w, w * 0.45, abs(u)) * smoothstep(r0, r0 + 0.06, r) * (1.0 - smoothstep(r1 - 0.12, r1, r));
		m *= 0.7 + 0.3 * sw_n(vec2(r * 14.0, id));
		vec3 sc = h2 > 0.55 ? light : dark;
		col = mix(col, sc, m * 0.85);
		al = max(al, m * (h2 > 0.55 ? 0.38 : 0.5));
	}
	// blown dust dropped along the edge: broken clumps, soft, darker
	float band = 1.0 - smoothstep(0.0, 0.09, abs(r - edge));
	float clump = smoothstep(0.42, 0.75, sw_n(vec2(a * 7.0 + seed * 21.0, r * 9.0)));
	float dep = band * clump * (1.0 - smoothstep(edge, edge + 0.08, r));
	col = mix(col, mix(dark, deep, 0.5), dep);
	al = max(al, dep * 0.45);
	al *= 1.0 - smoothstep(0.88, 1.0, r);
	return vec4(col, al * (1.0 - smoothstep(0.4, 1.0, wear)));
}

// dry sand: the walls ran in as the boot came out, so only a soft, slightly wider dish is left,
// its outline uneven, no sole shape at all
float slump_sd(vec2 p) {
	float a = atan(p.y, p.x);
	float seed = fract(sin(dot(floor(wp.xz * 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	float wob = 0.012 * sin(a * 3.0 + seed * 19.0) + 0.008 * sin(a * 7.0 + seed * 41.0) + 0.004 * sin(a * 13.0 + seed * 7.0);
	vec2 q = p * vec2(0.92, 1.0);
	float heel = ellipse(q - vec2(0.0, -0.085), vec2(0.07, 0.075));
	float sole = ellipse(q - vec2(0.0, 0.06), vec2(0.078, 0.12));
	float k = 0.05;
	float h = clamp(0.5 + 0.5 * (sole - heel) / k, 0.0, 1.0);
	return mix(sole, heel, h) - k * h * (1.0 - h) + wob;
}

float shape(vec2 p, float kind, vec2 hs) {
	if (kind > 8.5) {
		return slump_sd(p);
	}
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
	if (kind > 9.5) {
		// a drop of blood: a round splat with a few flecks thrown off it, a short tail along the way he walked
		// (the quad is stretched along it). Fresh = deep red with a wet glint, drying = darker and browner, then gone.
		float sd0 = cust.w * 97.0;
		vec2 q = lp / max(half_size.x, 1e-4);
		q.y *= half_size.y / max(half_size.x, 1e-4);
		float ang = atan(q.y, q.x);
		float d = length(q) - 0.42 * (1.0 + 0.12 * sin(ang * 5.0 + sd0) + 0.06 * sin(ang * 9.0 + sd0 * 2.0));
		float stretch = half_size.y / max(half_size.x, 1e-4);
		if (stretch > 1.15) {
			// tail: a tapering smear behind the drop
			vec2 t = q - vec2(0.0, -0.1);
			float u = clamp(-t.y / (stretch * 0.85), 0.0, 1.0);
			d = min(d, length(vec2(t.x, t.y + u * stretch * 0.85)) - 0.3 * (1.0 - u) - 0.04);
		}
		for (int i = 0; i < 4; i++) {
			float h1 = fract(sin(sd0 + float(i) * 12.7) * 4375.85);
			float h2 = fract(sin(sd0 * 1.3 + float(i) * 7.1) * 2531.13);
			if (h2 < 0.25) continue;
			float a2 = h1 * 6.2832;
			vec2 c = vec2(cos(a2), sin(a2)) * (0.62 + 0.3 * h2);
			d = min(d, length(q - c) - (0.05 + 0.09 * h2));
		}
		float px = fwidth(d) * 1.2 + 1e-4;
		float ins = 1.0 - smoothstep(-px, px, d);
		float dry = smoothstep(0.0, 0.45, wear);
		vec3 bc = mix(tint.rgb, tint.rgb * vec3(0.55, 0.7, 0.6) + vec3(0.06, 0.03, 0.01), dry);
		float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
		vec3 col = paint_light(bc, vec3(0.0, 1.0, 0.0), vis);
		// wet glint on a fresh drop: a small bright crescent off-centre
		float glint = (1.0 - dry) * (1.0 - smoothstep(0.0, 0.08, abs(length(q - vec2(-0.1, 0.12)) - 0.16))) * step(length(q), 0.4);
		col += sun_color.rgb * glint * 0.25 * vis;
		float a = ins * 0.92 * (1.0 - smoothstep(0.55, 1.0, wear));
		ALBEDO = col * a;
		ALPHA = a;
	} else
	if (kind > 5.5 && kind < 8.5) {
		float vis0 = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
		if (kind > 7.5) {
			vec4 sw = swept(lp, half_size, wear, tint.rgb);
			vec3 sc = paint_light(sw.rgb, vec3(0.0, 1.0, 0.0), vis0);
			ALBEDO = sc * sw.a;
			ALPHA = sw.a;
		} else {
			float depth = cust.w * (1.0 - 0.85 * wear);
			float hx = kind > 6.5 ? kind - 7.25 : 0.0;
			vec3 li = look_in(lp, kind, half_size, depth, hx);
			float fade = 1.0 - smoothstep(0.6, 1.0, wear);
			// face colours: the far wall faces the camera (lit or shaded by the sun), the floor is deeper
			bool mud = kind < 6.5;
			float wall_sun = clamp(dot(-view_l, normalize(sun_l + vec2(1e-5))), -1.0, 1.0) * clamp(length(sun_l) * 1.6, 0.0, 1.0);
			vec3 t = tint.rgb;
			vec3 c_wall_lit = mud ? t * 1.5 : mix(t, vec3(1.0), 0.6);
			vec3 c_wall_dark = mud ? t * 0.8 : t * 0.74;
			vec3 c_wall = mix(c_wall_dark, c_wall_lit, smoothstep(-0.3, 0.3, wall_sun));
			vec3 c_floor = mud ? t * 0.72 : mix(t, vec3(1.0), 0.3);
			vec3 col = vec3(0.0);
			float a = 0.0;
			if (li.x > 0.5) {
				bool deeper = li.x > 2.5;
				bool floor_ = li.x > 1.5 && li.x < 2.5 || li.x > 3.5;
				col = floor_ ? c_floor : c_wall;
				if (deeper) col = floor_ ? t * 0.62 : c_wall * 0.8;
				if (floor_ && li.z > 0.5) col *= mud ? 0.72 : 0.66;     // the sun-side wall shades the floor
				// wet mud shines at the bottom; rain water or ice stands in it
				if (mud && floor_) {
					float sheen = smoothstep(0.55, 0.9, sin(lp.x * 40.0 + lp.y * 25.0) * 0.5 + 0.5) * 0.3;
					col = mix(col, mix(col, sky_color.rgb, 0.5), sheen);
				}
				if (floor_ && water > 0.01) {
					vec3 wc = mix(mix(vec3(0.12, 0.15, 0.17), sky_color.rgb, 0.55), vec3(0.86, 0.9, 0.95), frozen * 0.7);
					col = mix(col, wc, smoothstep(0.0, 0.2, water) * 0.85);
				}
				col = paint_light(col, vec3(0.0, 1.0, 0.0), mix(1.0, vis0, 0.7));
				a = mix(0.97, 0.55, wear) * fade;
				// the top edge of the far wall catches the light: a thin bright line (wet gloss on mud)
				float dd_in = mud ? -mud_sd(lp) : 0.0;
				if (mud && li.x < 1.5 && dd_in < 0.012) {
					col = mix(col, vec3(0.9, 0.88, 0.82), 0.45 * smoothstep(0.0, 0.3, wall_sun + 0.2));
				}
			}
			// the lip pushed up around the hole: lit on the side facing the sun, shaded on the other
			float dd;
			vec2 nn;
			if (mud) {
				dd = mud_sd(lp);
				nn = normalize(vec2(mud_sd(lp + vec2(0.004, 0.0)) - dd, mud_sd(lp + vec2(0.0, 0.004)) - dd) + 1e-5);
			} else {
				float tw = half_size.x * 0.72 * (1.0 + 0.09 * sin(wp.x * 6.1 + wp.z * 4.3) + 0.05 * sin(wp.x * 13.7 - wp.z * 11.1));
				dd = abs(lp.x) - tw;
				nn = vec2(sign(lp.x), 0.0);
			}
			float lip_w = 0.04 + depth * 0.22;
			float lip = step(0.0, dd) * (1.0 - smoothstep(lip_w * 0.4, lip_w, dd));
			if (li.x < 0.5 && lip > 0.0) {
				float face = dot(nn, normalize(sun_l + vec2(1e-5)));
				vec3 lc = face > 0.0 ? (mud ? t * 1.9 : vec3(1.0)) : (mud ? t * 1.1 : t * 1.08);
				lc = paint_light(lc, vec3(0.0, 1.0, 0.0), vis0);
				float la = lip * (0.35 + 0.4 * abs(face)) * fade * clamp(depth * 5.0, 0.0, 1.0);
				col = lc;
				a = la;
			}
			ALBEDO = col * a;
			ALPHA = a;
		}
	} else {
	float relief = cust.w * (1.0 - wear * 0.8);
	bool slump = kind > 8.5;
	float d = shape(lp, kind, half_size);
	float px = max(fwidth(d), 0.0008);
	float soft = px + (slump ? 0.03 : 0.004) + 0.03 * wear;
	float inside = 1.0 - smoothstep(-soft, soft, d);
	// rim: the wall on the sun side lies in shadow, the far wall catches the light
	vec2 gr = vec2(shape(lp + vec2(0.004, 0.0), kind, half_size) - d, shape(lp + vec2(0.0, 0.004), kind, half_size) - d);
	vec2 n = normalize(gr + vec2(1e-5));
	if (slump) {
		n = normalize(lp / vec2(0.085, 0.19) + vec2(1e-5));     // a smooth dish: no creases from the outline
	}
	float side = dot(n, normalize(sun_l + vec2(1e-5)));
	float rim_w = (slump ? 0.045 : 0.018) + 0.03 * relief + px;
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
	if (slump) {
		// grains spilled over the rim and run down inside: fine speckle, no line anywhere
		vec2 gq = lp / 0.014;
		vec2 gc = floor(gq);
		float gh = fract(sin(dot(gc + floor(wp.xz * 7.0), vec2(41.3, 289.1))) * 15731.743);
		float zone = (1.0 - smoothstep(-0.01, 0.08, d)) * smoothstep(-0.05, 0.0, d) * fade;
		zone *= 0.5 + 0.5 * sin(gc.x * 1.7 + gc.y * 2.3 + gh * 6.0);
		if (gh < 0.22 * zone) {
			float gd = length(gq - gc - 0.5);
			float g = 1.0 - smoothstep(0.25, 0.42, gd);
			bool lite = fract(gh * 7.31) > 0.3;
			vec3 gcol = lite ? sun_color.rgb * 0.22 : lit_tint * 0.6;
			col = mix(col, gcol * (lite ? 1.0 : 0.6), g * 0.7);
			a = max(a, g * 0.55 * fade);
		}
	}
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
}
