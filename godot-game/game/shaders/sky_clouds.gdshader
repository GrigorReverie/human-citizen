// The climb lab's painted clouds (pipeline-lab/climb, Grigor approved 2026-12-11 "Layered cut-outs"), ported as one
// full-screen pass on the game camera: puffs as 3 flat painted cards (1.3-1.9 km), the sheet as 3 cards (4.0-4.3 km)
// and one cirrus card (9.5 km), each at its real height, each shadowing the one below and the ground. Reads depth, so
// a card only covers what lies below it (the ship above a deck stays in front). Cards above the ship fade to 35% and
// come back over the last 1.1 km under them; nothing shows in low flight (he only senses them from ~500 m).
// Holes are tunnels cut only where the ship flew through; the trail is a still, thin drag out of the cloud.
// High up the ground beyond the streamed land is a painted far picture of the map, then a fake globe + stars.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D far_a : filter_linear, repeat_disable;     // painted map around the ship (rect far_ra)
uniform sampler2D far_b : filter_linear, repeat_disable;     // painted whole map (rect far_rb)
uniform sampler2D far_n : filter_linear, repeat_disable;     // painted 8 km round the ship for low flight (rect far_rn)
uniform vec4 far_rn = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec4 far_ra = vec4(0.0, 0.0, 1.0, 0.0);               // centre x, z (local m), span (m), on
uniform vec4 far_rb = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec3 far_col = vec3(0.62, 0.55, 0.43);
uniform vec4 ship = vec4(0.0);                                 // x, y, z, ground y under her (y above base_y)
uniform vec3 sun = vec3(-0.4, 0.75, 0.5);                      // towards the sun
uniform float cover = 0.6;                                     // 0 clear .. 1 heavy
uniform float card_k = 0.0;                                    // 0 = no cards (low or on foot)
uniform float shade_k = 0.0;                                   // ground shadows from the cards
uniform float globe_k = 0.0;                                   // 0 flat land .. 1 the planet as a disc in space
uniform float mpp = 0.1;                                       // metres per screen pixel
uniform float view_h = 72.0;                                   // metres of screen height
uniform vec2 drift = vec2(0.0);
uniform float dbg = 0.0;
uniform float mesh_on = 0.0;                                   // the far-land mesh draws the land: only empty depth is sky
uniform float lake_y = -1.0e9;                                 // the flat lake stand-in sheet (above base_y): not real land
uniform float base_y = 0.0;                                    // world y of the landing ground (cloud heights start here)
uniform vec4 holes[12];                                        // x, z, radius, y (radius 0 = off)
uniform vec4 trail[12];                                        // x, y, z, strength 0..1

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + 1.0), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.55 + vn(p * 2.03 + 17.0) * 0.3 + vn(p * 4.1 + 41.0) * 0.15; }

float hole_at(vec2 xz, float z) {
	float m = 0.0;
	for (int i = 0; i < 12; i++) {
		vec4 h = holes[i];
		if (h.z <= 0.0) continue;
		float d = length(xz - h.xy) + (vn(xz / h.z * 1.7) - 0.5) * h.z * 0.5;
		m = max(m, (1.0 - smoothstep(h.z * 0.45, h.z, d)) * (1.0 - smoothstep(250.0, 500.0, abs(z - h.w))));
	}
	return m;
}

// cloud top heights (m): puffs 1200 + t*1200, sheet 4000 + t*500. Far up the fine shapes give way to the masses.
float cov(vec2 xz, float sd) {
	float m = smoothstep(0.18, 0.5, vn(xz / 23000.0 + sd) * 0.6 + vn(xz / 9000.0 + sd * 3.0) * 0.4 + (cover - 0.5) * 0.7);
	return mix(m, 0.75 + 0.25 * cover, exp(-dot(xz, xz) / 2.4e8));     // like the lab: always a deck to climb through near home
}
float puff_t(vec2 xz) {
	vec2 p = xz - drift;
	float fine = 1.0 - smoothstep(18.0, 90.0, mpp);
	float n = mix(vn(p / 12000.0 + 3.0), fbm(p / 1900.0), fine);
	n *= smoothstep(0.3, 0.5, mix(0.5, vn(p / 5200.0 + 7.0), fine));      // no tiny cloud specks
	return clamp((n - 0.38) * 3.6, 0.0, 1.0) * cov(xz, 0.0);
}
float sheet_t(vec2 xz) {
	vec2 p = xz - drift * 0.7 + vec2(3100.0, -900.0);
	float fine = 1.0 - smoothstep(50.0, 220.0, mpp);
	float n = mix(vn(p / 30000.0 + 9.0), fbm(p / 6500.0), fine);
	return clamp((n - 0.5) * 2.4, 0.0, 1.0) * cov(xz, 3.0);
}
float cir_t(vec2 xz) {
	vec2 p = xz - drift * 2.5;
	p = vec2(p.x * 0.94 + p.y * 0.34, -p.x * 0.34 + p.y * 0.94);
	return smoothstep(0.55, 0.8, fbm(vec2(p.x / 14000.0, p.y / 3200.0))) * cov(xz, 5.0);
}
float band4(float t) { t = clamp(t, 0.0, 0.999) * 4.0; float f = floor(t); return (f + smoothstep(0.3, 0.7, t - f)) / 4.0; }

void over(inout vec3 c, inout float a, vec3 lc, float la) {
	la = clamp(la, 0.0, 1.0);
	c = c * (1.0 - la) + lc * la;
	a = a * (1.0 - la) + la;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	float dpt = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, dpt) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, dpt);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 vdir = -normalize(INV_VIEW_MATRIX[2].xyz);
	p.y -= base_y;                                  // cloud heights are above the landing ground
	vec3 L = normalize(sun);
	vec2 k = L.xz / max(L.y, 0.15);                 // ground offset per metre of height, towards the sun
	float day = smoothstep(0.25, 0.7, L.y);
	vec3 lit = vec3(1.0, 0.985, 0.95) * mix(vec3(1.0, 0.84, 0.68), vec3(1.0), day);
	vec3 shd = mix(vec3(0.47, 0.46, 0.60), vec3(0.50, 0.57, 0.74), day);
	vec3 c = vec3(0.0);
	float a = 0.0;
	// the ground plane under the ship, along this pixel's view line
	vec3 g = p + vdir * ((ship.w - p.y) / min(vdir.y, -0.05));
	// past the streamed land (1.1 km) the picture is the painted far land (high up the depth there is not to be trusted)
	bool sky = mesh_on > 0.5 ? dpt >= 0.99999 : dpt >= 0.999 || ((far_ra.w > 0.5 || far_rn.w > 0.5) && (length(g.xz - ship.xz) > 1050.0 || ((abs(p.y - lake_y) < 0.6 || p.y < ship.w - 80.0) && length(p.xz - ship.xz) > 250.0)));
	if (sky) {
		vec3 col = far_col;
		vec2 ua = (g.xz - far_ra.xy) / far_ra.z + 0.5;
		vec2 ub = (g.xz - far_rb.xy) / far_rb.z + 0.5;
		if (far_rb.w > 0.5 && ub.x > 0.0 && ub.y > 0.0 && ub.x < 1.0 && ub.y < 1.0) col = texture(far_b, ub).rgb;
		if (far_ra.w > 0.5) {
			float ea = 1.0 - smoothstep(0.42, 0.5, max(abs(ua.x - 0.5), abs(ua.y - 0.5)));
			col = mix(col, texture(far_a, clamp(ua, 0.0, 1.0)).rgb, ea);
		}
		if (far_rn.w > 0.5) {
			vec2 un = (g.xz - far_rn.xy) / far_rn.z + 0.5;
			float en = 1.0 - smoothstep(0.42, 0.5, max(abs(un.x - 0.5), abs(un.y - 0.5)));
			col = mix(col, texture(far_n, clamp(un, 0.0, 1.0)).rgb, en);
		}
		col = pow(col, vec3(0.9, 1.25, 1.8));                // warm it towards the painted land shader
		col *= 0.9 + 0.12 * vn(g.xz / 140.0) + 0.08 * vn(g.xz / 37.0);   // a little ground grain, never flat
		over(c, a, col, 1.0);
		p = g;
	}
	// cloud shadows on the land (and on anything lower than the clouds)
	if (shade_k > 0.0 && p.y < 1100.0) {
		float sp = smoothstep(0.05, 0.3, puff_t(p.xz + k * (1600.0 - p.y)));
		float ss = smoothstep(0.05, 0.3, sheet_t(p.xz + k * (4150.0 - p.y)));
		float s = 1.0 - (1.0 - 0.5 * sp) * (1.0 - 0.42 * ss);
		over(c, a, vec3(0.16, 0.15, 0.28), s * 0.55 * shade_k);
	}
	// the globe: high up the land becomes a disc on the screen, round, with an atmosphere rim and stars beyond
	float inside = 1.0;
	if (globe_k > 0.0) {
		vec3 rgt = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz;
		vec3 dv = g - vec3(ship.x, ship.w, ship.z);
		float r = length(vec2(dot(dv, rgt), dot(dv, up)));
		float R = 0.42 * view_h / max(globe_k, 0.02);
		float e = r / R;
		inside = 1.0 - smoothstep(0.97, 1.0, e);
		vec3 space = vec3(0.015, 0.02, 0.05);
		vec2 sp2 = floor(FRAGCOORD.xy / 2.0);
		float st = step(0.996, h21(sp2)) * h21(sp2 + 3.1);
		space += vec3(st);
		vec3 rim = vec3(0.45, 0.65, 1.0);
		float limb = smoothstep(0.55, 1.0, e);
		over(c, a, vec3(0.02, 0.03, 0.08), limb * 0.55 * globe_k);
		over(c, a, rim, (smoothstep(0.86, 0.995, e) - smoothstep(0.995, 1.06, e)) * 0.7 * globe_k);
		over(c, a, space, smoothstep(1.0, 1.02, e) * globe_k);
	}
	// the cards, lowest first, each only where it lies in front of what is already drawn
	if (card_k > 0.0) {
		vec2 sd = normalize(L.xz + vec2(1e-4));
		for (int i = 0; i < 7; i++) {
			float Z0 = i < 3 ? 1200.0 : (i < 6 ? 4000.0 : 9500.0);
			float R = i < 3 ? 1200.0 : (i < 6 ? 500.0 : 1.0);
			float f = i < 3 ? float(i) / 2.0 : (i < 6 ? float(i - 3) / 2.0 : 0.0);
			float zk = i < 6 ? Z0 + R * (0.08 + 0.54 * f) : Z0;
			if (zk < p.y) continue;
			vec3 q = p + vdir * ((zk - p.y) / min(vdir.y, -0.05));
			vec2 xz = q.xz;
			float al, tn;
			if (i == 6) {
				al = cir_t(xz) * 0.45;
				tn = 0.95;
			} else {
				float top = i < 3 ? Z0 + R * puff_t(xz) : Z0 + R * sheet_t(xz);
				float br = (vn(xz / (R * 0.07)) - 0.5) * R * 0.05;
				al = smoothstep(zk - R * 0.015, zk + R * 0.015, top + br);
				if (al < 0.003) continue;
				vec2 xs = xz + k * R * 0.22;
				float ts = i < 3 ? Z0 + R * puff_t(xs) : Z0 + R * sheet_t(xs);
				float sh = smoothstep(zk + R * 0.1, zk + R * 0.28, ts);
				tn = (0.8 + 0.2 * f) * (1.0 - 0.3 * sh);
				if (i < 3) tn *= 1.0 - 0.35 * smoothstep(0.05, 0.3, sheet_t(xz + k * (4150.0 - zk)));
				al *= 1.0 - hole_at(xz - drift, zk);
			}
			// above the ship: 35%, back to full over the last 1.1 km below the layer
			float gh = mix(1.0, 0.35, smoothstep(ship.y - 60.0, ship.y + 200.0, zk));
			gh = mix(gh, 1.0, smoothstep(Z0 - 1100.0, Z0 - 40.0, ship.y));
			vec3 col = mix(shd, lit, band4(smoothstep(0.12, 0.88, tn)));
			over(c, a, col, al * gh * card_k * inside);
		}
		// the trail: a still, thin drag out of the cloud where the ship came out, fading where it ends
		for (int i = 0; i < 12; i++) {
			vec4 t = trail[i];
			if (t.w <= 0.0 || t.y < p.y) continue;
			vec3 q = p + vdir * ((t.y - p.y) / min(vdir.y, -0.05));
			float w = max(6.0, mpp * 2.0);
			float d = length(q.xz - t.xz) + (vn(q.xz / 9.0) - 0.5) * w * 0.6;
			over(c, a, mix(shd, lit, 0.75), (1.0 - smoothstep(w * 0.4, w, d)) * t.w * 0.6 * card_k);
		}
	}
	// a small mark on the ship once she is too small to see (nothing may hide her)
	float big = smoothstep(4.0, 14.0, mpp);
	if (big > 0.0) {
		float dl = length(cross(ship.xyz - p, vdir)) / mpp;
		over(c, a, vec3(0.08, 0.07, 0.06), (1.0 - smoothstep(4.0, 5.5, dl)) * big);
		over(c, a, vec3(1.0, 0.82, 0.45), (1.0 - smoothstep(2.2, 3.4, dl)) * big);
	}
	ALBEDO = a > 0.0 ? c / a : vec3(0.0);
	ALPHA = a;
	if (dbg > 1.5) { ALBEDO = vec3(clamp((p.y - ship.w) / 200.0 + 0.5, 0.0, 1.0), dpt > 0.999 ? 1.0 : 0.0, sky ? 1.0 : 0.0); ALPHA = 1.0; }
	else if (dbg > 2.5) { ALBEDO = vec3(clamp(abs(g.x - ship.x) / 5000.0, 0.0, 1.0), clamp(abs(g.z - ship.z) / 5000.0, 0.0, 1.0), isnan(g.x) || isinf(g.x) ? 1.0 : 0.0); ALPHA = 1.0; }
	else if (dbg > 0.5) { ALBEDO = vec3(sky ? 1.0 : 0.0, clamp(p.y / 10000.0, 0.0, 1.0), dpt > 0.999 ? 1.0 : 0.0); ALPHA = 1.0; }
}
