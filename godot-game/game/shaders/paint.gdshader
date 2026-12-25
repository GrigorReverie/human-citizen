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
// art pass (round 16): baked crease shadows + the Blender paint recipe. Off (0) = the plain round 15 look.
uniform float art = 0.0;
uniform sampler2D bake_map : hint_default_white, filter_linear_mipmap, repeat_disable;   // R form shadow, G crease dirt, B flatness
uniform int bake_src = 0;           // where this surface reads its bake: 0 nowhere, 1 the atlas (UV), 2 vertex colours
uniform float ship_lift = 2.4;      // rest space y = Blender z + lift
uniform float ground_h = 0.0;       // world height of the ground under the ship (bounce light)
// merged (pixel game): many parts drawn as one mesh; each vertex names its material in UV2.x, the material's
// values live in mat_lut, 8-bit (row 0 albedo + paint_zone, row 1 metal, emission/8, bake_src/4, grain*10, row 2 emission colour)
uniform float merged = 0.0;
uniform sampler2D mat_lut : filter_nearest, repeat_disable;
varying flat vec4 m_a;
varying flat vec4 m_b;
varying flat vec4 m_e;

varying vec3 wp;
varying vec3 rp;
varying vec3 wn;
varying float gsun;     // art pass: 1 = the ground right under this point lies in the sun (bounce light onto bellies)

// 1 = the ground straight below p is in the sun, 0 = in the ship's own shadow (a few height-buffer taps, per vertex)
float ground_sun(vec3 p) {
	if (hf_mode < 0.5) {
		return 1.0;
	}
	vec3 g = vec3(p.x, ground_h, p.z);
	float occ = 0.0;
	for (int i = 0; i < 5; i++) {
		float y = 1.2 + float(i) * (2.4 + float(i) * 0.7);      // 1.2 .. 22 m up the sun line, as the old 8 taps
		vec3 q = g + sun_dir * (y / max(sun_dir.y, 0.26));
		vec2 uv = (q.xz - hf_rect.xy) / hf_rect.z;
		if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
			break;
		}
		ivec2 ts = textureSize(hf_top, 0);
		vec2 tr = texelFetch(hf_top, clamp(ivec2(uv * vec2(ts)), ivec2(0), ts - 1), 0).rg;
		if (tr.r + tr.g > 0.0) {
			ivec2 bs = textureSize(hf_bot, 0);
			vec2 bt = texelFetch(hf_bot, clamp(ivec2(vec2(uv.x, 1.0 - uv.y) * vec2(bs)), ivec2(0), bs - 1), 0).rg;
			float bot = (bt.r + bt.g > 0.0) ? hf_dec(bt) : -1.0;
			occ = max(occ, smoothstep(0.0, 0.6, hf_dec(tr) - q.y) * smoothstep(-0.6, 0.0, q.y - bot));
		}
	}
	return 1.0 - occ;
}

void vertex() {
	if (merged > 0.5) {
		int mi = int(UV2.x + 0.5);
		m_a = texelFetch(mat_lut, ivec2(mi, 0), 0);
		m_b = texelFetch(mat_lut, ivec2(mi, 1), 0) * vec4(1.0, 8.0, 4.0, 0.1);    // 8-bit packing (brask.gd _merge_sync)
		m_e = texelFetch(mat_lut, ivec2(mi, 2), 0);
	} else {
		m_a = vec4(albedo.rgb, paint_zone);
		m_b = vec4(metal, emission, float(bake_src), grain);
		m_e = emission_color;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rp = (rest_from_world * vec4(wp, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// only faces that look down get bounce from the ground (paint_light mixes it out above n.y 0.84)
	gsun = (art > 0.5 && wn.y < 0.75) ? ground_sun(wp) : 1.0;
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

// ---------------------------------------------------------------- art pass helpers
float fbm2(vec3 p) {
	return n3(p) * 0.65 + n3(p * 2.13 + 3.7) * 0.35;
}

float fbm3(vec3 p) {
	return n3(p) * 0.55 + n3(p * 2.13 + 3.7) * 0.3 + n3(p * 4.4 + 9.1) * 0.15;
}

// Blender's brick texture (offset 0.5 every second row): returns the seam mask, id = one number per panel.
// fw = size of a pixel in the panel plane, so a seam thinner than a pixel fades instead of flickering.
float panel_grid(vec2 p, vec2 fw, vec2 size, float seam, out vec2 id) {
	float row = floor(p.y / size.y);
	float x = p.x + (mod(row, 2.0) > 0.5 ? size.x * 0.5 : 0.0);
	float bn = floor(x / size.x);
	id = vec2(bn, row);
	x -= size.x * bn;
	float y = p.y - size.y * row;
	float dx = min(x, size.x - x);
	float dy = min(y, size.y - y);
	float sx = 1.0 - smoothstep(seam - 0.5 * fw.x, seam + 0.5 * fw.x, dx);
	float sy = 1.0 - smoothstep(seam - 0.5 * fw.y, seam + 0.5 * fw.y, dy);
	return max(sx, sy);
}

// soft steps: painted shadow shapes instead of a smooth 3D gradient
float steps_soft(float v, float n) {
	float x = clamp(v, 0.0, 1.0) * n;
	return (floor(x) + smoothstep(0.3, 0.7, fract(x))) / n;
}

// The ship's light. Art pass off: the shared painted light. On: the same sun, plus baked form shadow on the fill light,
// crease shadow under the sun, warm bounce from sunlit ground onto down faces, and less fill inside the ship's own shadow.
vec3 ship_light(vec3 alb, vec3 n, float vis, vec4 a, float gs, float h) {
	if (art < 0.5) {
		return paint_light(alb, n, vis);
	}
	// Light is added up in linear, like the Blender stills (the round 15 path multiplies display values, which is why
	// it looked washed out), then turned into display values. Sun: Lambert in soft painted steps.
	float ndl = dot(n, key_dir());
	float lit = smoothstep(-0.04, 0.14, ndl);
	float lam = pow(clamp(ndl, 0.0, 1.0), 0.6);   // V3 drama: a low sun still reads on the hull tops
	float sunf = 1.22 * lit * mix(lam, steps_soft(lam, 5.0), 0.6);
	float form = steps_soft(a.x, 5.0);
	vec3 direct = sun_color.rgb * sunf * vis * mix(0.45, 1.0, smoothstep(0.2, 0.75, a.y));
	float up = n.y * 0.5 + 0.5;
	// fill: sky from above; from below the pad, warm where it lies in the sun, nearly dark in the ship's own shadow
	float near = 1.0 / (1.0 + (h * h) / 140.0);
	vec3 sky = sky_color.rgb * 0.64;
	vec3 gnd = bounce_color.rgb * 0.9 * mix(0.25, 1.0, gs) * near + sky * 0.12;
	vec3 amb = mix(gnd, sky, smoothstep(0.08, 0.92, up)) * mix(0.12, 1.0, form);
	amb = mix(amb, shade_color.rgb * 0.5 * mix(0.2, 1.0, form), (1.0 - lit * vis) * 0.2);
	return pow(alb * (direct + amb), vec3(1.0 / 2.2));
}


// from here on the ship's own light stands in for the shared painted light (art pass; a_bake, gsun, a_h are fragment locals)
#define paint_light(c, nn, vv) ship_light(c, nn, vv, a_bake, gsun, a_h)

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
	vec3 col = m_a.rgb;
	float pz = m_a.w;
	float emi = m_b.y;
	int bsrc = int(m_b.z + 0.5);
	float met = m_b.x;
	vec4 a_bake = vec4(1.0, 1.0, 0.0, 0.0);      // form shadow, crease, edge, edge shine
	float a_h = max(wp.y - ground_h, 0.0);
	if (art > 0.5) {
		// ---------------------------------------------------------------- art pass: the Blender paint recipe (art_look.py)
		col = pow(col, vec3(2.2));      // the recipe and the ship's light work in linear, like Blender
		vec3 bk = vec3(1.0);
		if (bsrc == 1) {
			bk = texture(bake_map, UV).rgb;
		} else if (bsrc == 2) {
			bk = vec3(COLOR.rg, 1.0);
		}
		a_bake = vec4(bk.r, bk.g, 1.0 - bk.b, 0.0);
		vec3 q = vec3(rp.x, -rp.z, rp.y - ship_lift);                 // Blender model coords (x forward, y left, z up)
		vec3 rn = normalize(mat3(rest_from_world) * n);
		vec3 qn = vec3(rn.x, -rn.z, rn.y);
		vec3 fq = fwidth(q);
		// pixel rule: noise finer than a pixel is drawn as its average (same look from afar, much cheaper)
		float mpp = max(fq.x, max(fq.y, fq.z));         // metres per pixel here
		float lod_chip = smoothstep(0.12, 0.2, mpp);     // chips (4.6 / m) melt once a pixel is ~0.2 m
		float chipn = lod_chip > 0.99 ? 0.5 : mix(fbm3(q * 4.6), 0.5, lod_chip);
		float crease = 1.0 - smoothstep(0.35, 1.0, bk.g);
		if (pz > 0.5) {
			// panels: 2.9 x 1.45 m on the sides, 2.9 x 1.9 m on top, 1.9 x 1.45 m on the ends
			vec2 pc = q.xz + vec2(0.37, 0.259);
			vec2 fw = fq.xz;
			vec2 size = vec2(2.9, 1.45);
			float salt = 1.0;
			if (abs(qn.z) > 0.62) {
				pc = q.xy + vec2(1.11, 0.777);
				fw = fq.xy;
				size = vec2(2.9, 1.9);
				salt = 2.0;
			} else if (abs(qn.x) > 0.62) {
				pc = q.yz + vec2(0.73, 0.511);
				fw = fq.yz;
				size = vec2(1.9, 1.45);
				salt = 3.0;
			}
			vec2 id;
			float seam = panel_grid(pc, fw, size, 0.028, id);
			float tint = hash12(id * 1.37 + salt * 19.1);
			// swapped panels: primer, old factory white, grey
			float pick = hash12(id * 2.11 + salt * 7.3 + 41.0);
			if (pick > 1.0 - swap) {
				float which = hash12(id.yx * 3.3 + salt * 3.1 + 5.0);
				col = which < 0.45 ? vec3(0.40, 0.45, 0.33) : (which < 0.8 ? vec3(0.62, 0.61, 0.57) : vec3(0.36, 0.37, 0.38));
			}
			// sun fade on the up faces
			col = mix(col, mix(col, vec3(0.80, 0.78, 0.72), 0.45), smoothstep(0.1, 0.9, qn.z) * fade);
			// mottling: big soft patches
			col *= mix(0.86 - 0.04 * wear, 1.07, smoothstep(0.3, 0.7, fbm2(q * 0.42)));
			// panels: every plate its own batch of paint, a dark seam between
			col *= mix(vec3(1.0), vec3(0.86, 0.86, 0.85), tint);
			col *= mix(vec3(1.0), vec3(0.30, 0.27, 0.25), seam * 0.9);
			// grime streaks running down
			float lod_gr = smoothstep(0.16, 0.26, mpp);
			float gn = lod_gr > 0.99 ? 0.0 : smoothstep(0.56, 0.8, fbm3(q * vec3(3.5, 3.5, 0.26)));
			float gs = mix(gn, 0.1, lod_gr) * (0.12 + 0.3 * grime) * (1.0 - 0.7 * abs(qn.z));
			col = mix(col, col * vec3(0.55, 0.47, 0.38), gs);
			// road dust under the belly
			col = mix(col, vec3(0.55, 0.45, 0.35), smoothstep(-0.2, -0.9, qn.z) * (0.1 + 0.25 * grime));
			// chips, and paint worn off the edges down to bare metal
			col = mix(col, vec3(0.34, 0.35, 0.31), smoothstep(0.76 - 0.03 * wear, 0.785 - 0.03 * wear, chipn) * (0.25 + 0.6 * wear));
			float bare = smoothstep(0.16 - 0.07 * wear, 0.3 - 0.07 * wear, a_bake.z * (0.4 + chipn)) * (0.3 + 0.7 * wear);
			// rust runs
			if (rust > 0.0) {
				float lod_ru = smoothstep(0.08, 0.14, mpp);
				float rn_ = lod_ru > 0.99 ? 0.06 : mix(smoothstep(0.7, 0.84, fbm2(q * vec3(7.0, 7.0, 0.35) + vec3(3.1, 7.7, 1.3))), 0.06, lod_ru);
				col = mix(col, vec3(0.50, 0.28, 0.14), rn_ * 0.55 * rust * (1.0 - 0.85 * smoothstep(0.3, 0.8, abs(qn.z))));
			}
			col = mix(col, vec3(0.52, 0.52, 0.54), bare);
			met = max(met, bare * 0.7);
			a_bake.w = bare;
			if (dec_n > 0) {       // decal colours are display values
				col = pow(apply_decals(pow(col, vec3(1.0 / 2.2)), rp, met), vec3(2.2));
			}
			// dirt in the creases, primer on the inside of torn skin
			col = mix(col, vec3(0.16, 0.12, 0.09), crease * (0.45 + 0.1 * grime));
			if (!FRONT_FACING) {
				col = vec3(0.40, 0.45, 0.33) * (0.9 + 0.2 * chipn);
			}
		} else {
			// plain materials (steel, plate, decking, frames): a little life, dirt in the creases
			col *= mix(0.9, 1.06, smoothstep(0.3, 0.7, fbm2(q * 0.9)));
			col = mix(col, col * vec3(0.55, 0.47, 0.38), smoothstep(0.62, 0.85, chipn) * (0.08 + 0.14 * grime));
			if (dec_n > 0) {
				col = pow(apply_decals(pow(col, vec3(1.0 / 2.2)), rp, met), vec3(2.2));
			}
			col = mix(col, vec3(0.16, 0.12, 0.09), crease * (0.3 + 0.1 * grime) * (1.0 - emi));
			a_bake.w = a_bake.z * met * 0.6;
		}
	} else {
		// painted grain so big plates are not dead flat
		float g = n3(rp * 0.9) * 0.6 + n3(rp * 3.1) * 0.4;
		col *= 1.0 - m_b.w + m_b.w * 2.0 * g;
		if (pz > 0.5) {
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
	}
	// bare metal: a bit cooler and with a soft sky sheen on the up faces
	col = mix(col, col * vec3(0.96, 0.98, 1.03), met);
	// V3 drama: a low sun marches long and flat over her own height picture; read the light a little above the hull
	float vis = sun_visibility(wp + vec3(0.0, 0.3 + 1.2 * (1.0 - smoothstep(0.25, 0.7, sun_dir.y)), 0.0), n, FRAGCOORD.xy);
	vec3 lit = paint_light(col, n, vis) + col * lamp_light(wp, n);
	if (indoor_min.w > 0.5 && all(greaterThan(wp, indoor_min.xyz)) && all(lessThan(wp, indoor_max.xyz))) {
		// inside the cutaway: the picture's own lamp light, not the sun
		float k = 0.66 + 0.26 * (n.y * 0.5 + 0.5) + 0.16 * max(dot(n, normalize(vec3(-0.5, 0.3, 0.8))), 0.0);
		lit = (art > 0.5 ? pow(col, vec3(1.0 / 2.2)) : col) * vec3(1.0, 0.96, 0.9) * k;   // art pass keeps col linear
	}
	float sheen = met * pow(clamp(dot(reflect(-v, n), sun_dir), 0.0, 1.0), 12.0) * vis;
	lit += sun_color.rgb * sheen * 0.35;
	lit += m_e.rgb * emi;
	// art pass: worn edges catch the sun
	lit += sun_color.rgb * a_bake.w * vis * smoothstep(0.0, 0.5, dot(n, sun_dir)) * 0.10 * art;
	ALBEDO = lit;
}
