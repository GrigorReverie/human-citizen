// Weather in the air: one full-screen pass on the camera after the thin lines. Reads depth, rebuilds the world
// position of every pixel, and lays over it: drifting cloud shadows, ground fog, blowing dust, the sandstorm
// wall rolling in along the wind, rain streaks slanted by the wind, the storm veil and the lightning flash.
// The air stays a little clearer around the captain so play never goes blind (old game rule).
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

#include "res://shaders/wx_common.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 wind_screen = vec2(0.6, 0.2);     // wind direction on screen (x right, y down)
// Cloud shadows OFF for now (Grigor 2026-12-18 "not really working as I want"). Set true to bring them back.
uniform bool cloud_shadows = false;
// screen shift (in screen heights) that keeps rain + snow pinned to the ground as the camera moves (weather.gd)
uniform vec2 air_off = vec2(0.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void over(inout vec3 c, inout float a, vec3 lc, float la) {
	la = clamp(la, 0.0, 1.0);
	c = c * (1.0 - la) + lc * la;
	a = a * (1.0 - la) + la;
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
	vec2 d = wind_vec.xy;
	if (length(d) < 0.01) d = vec2(1.0, 0.0);
	float drift = wind_vec.w * 5.0;
	float dist = length(p.xz - wx_focus.xz);
	vec3 c = vec3(0.0);
	float a = 0.0;
	float rain = wx_a.x;
	float dust = wx_a.y;
	float fog = wx_a.z;
	float storm = wx_a.w;
	float cloud = wx_b.z;
	float st = fx_style;
	// Air patterns (wind lines, sand ribbons, the sandstorm's bands) live on a flat sheet of air just above the
	// ground, found along the view ray, so they never wrap round the ship's shape (Grigor 2026-12-13).
	vec3 vdir = -normalize(INV_VIEW_MATRIX[2].xyz);
	float h0 = wx_focus.y + 0.6;
	vec3 pa = p + vdir * ((h0 - p.y) / min(vdir.y, -0.05));
	vec2 qw = vec2(dot(pa.xz, d), dot(pa.xz, vec2(-d.y, d.x)));   // along / across the wind (m)
	// brush strokes run along the wind: long in x, thin in y
	float brush = wx_noise(vec2(qw.x * 0.06 - drift * 0.6, qw.y * 0.9)) * 0.6 + wx_noise(vec2(qw.x * 0.15 - drift, qw.y * 2.4)) * 0.4;
	// cloud shadows sliding over the land (broken cloud only; full overcast is in the sun colour)
	if (cloud_shadows && cloud > 0.02) {
		float cn = wx_fbm((p.xz - d * drift * 3.0) * 0.011);
		float sk = cloud * (1.0 - smoothstep(0.7, 1.0, cloud));
		if (st < 0.5) {
			over(c, a, vec3(0.16, 0.15, 0.26), smoothstep(0.42, 0.62, cn) * sk * 0.42);
		} else {
			// painted: flat shadow shapes with a crisp, wandering edge (brush: ragged dry edge)
			float e = cn + (wx_noise(p.xz * 0.09) - 0.5) * 0.05;
			if (st < 1.5) e += (brush - 0.5) * 0.12;
			over(c, a, vec3(0.16, 0.15, 0.28), wx_step(0.53, e) * sk * 0.34);
		}
	}
	if (storm > 0.01) {
		over(c, a, vec3(0.07, 0.09, 0.17), storm * 0.10);
	}
	if (fog > 0.01) {
		float bank = 0.65 + 0.35 * wx_fbm((p.xz - d * drift * 0.5) * 0.03);
		float hk = exp(-max(p.y - 5.0, 0.0) / 9.0);
		if (st < 0.5) {
			float fa = fog * (0.16 + 0.66 * smoothstep(6.0, 75.0, dist)) * bank * hk;
			over(c, a, vec3(0.78, 0.80, 0.84), fa);
		} else {
			// painted: two flat layers of fog that drift, each with a soft-wobbly hard edge, clear around him
			float fn = wx_fbm((p.xz - d * drift * 0.5) * 0.05) + (wx_noise(p.xz * 0.25 - drift * 0.2) - 0.5) * 0.07;
			if (st < 1.5) fn += (brush - 0.5) * 0.14;
			float clear = smoothstep(6.0, 40.0, dist);
			float v1 = fn + clear * 0.35 - 0.45 + fog * 0.25;
			float l1 = smoothstep(0.1, 0.4, v1);              // ground fog keeps soft edges (Grigor 2026-12-13)
			float l2 = smoothstep(0.38, 0.7, v1);
			float fa = fog * hk * (l1 * 0.3 + l2 * 0.26);
			over(c, a, mix(vec3(0.74, 0.77, 0.84), vec3(0.88, 0.90, 0.93), l2), fa);
		}
	}
	if (dust > 0.01) {
		float flow = wx_noise(vec2(qw.x * 0.035 - drift * 0.5, qw.y * 0.11)) * 0.6 + wx_noise(vec2(qw.x * 0.09 - drift * 1.1, qw.y * 0.3)) * 0.4;
		if (st < 0.5) {
			float da = dust * (0.12 + 0.66 * smoothstep(5.0, 65.0, dist)) * (0.55 + 0.45 * flow);
			over(c, a, vec3(0.78, 0.58, 0.38), da);
		} else {
			// painted: blowing sand as long flat ribbons along the wind, two tones, a thin light lip on top
			float far = 0.25 + 0.75 * smoothstep(5.0, 60.0, dist);
			float rb = wx_noise(vec2(qw.x * 0.018 - drift * 0.7, qw.y * 0.16)) * 0.7 + wx_noise(vec2(qw.x * 0.05 - drift * 1.4, qw.y * 0.45)) * 0.3;
			if (st < 1.5) rb += (brush - 0.5) * 0.18;
			float th = 0.72 - dust * 0.5;
			float r1 = wx_step(th, rb);
			float r2 = wx_step(th + 0.1, rb);
			float dk = min(dust * 3.0, 1.0) * far;
			over(c, a, vec3(0.80, 0.60, 0.40), dk * 0.34 * r1);
			over(c, a, vec3(0.93, 0.80, 0.60), dk * 0.42 * r2);
			if (st > 1.5) over(c, a, vec3(0.55, 0.36, 0.22), dk * wx_line(th, rb, 1.5) * 0.5);
		}
	}
	// wind lines: thin calligraphic strokes skimming over the ground in strong wind (painted styles only)
	float wk = smoothstep(0.24, 0.6, wind_vec.z) * step(0.5, st) * (1.0 - smoothstep(60.0, 110.0, dist));
	if (wk > 0.0) {
		float rowh = 2.6;                              // metres between lanes across the wind
		float row = floor(qw.y / rowh);
		float rh = wx_hash(vec2(row, 3.7));
		float per = 26.0 + rh * 20.0;
		float len = 5.0 + rh * 6.0;
		float spd = 25.0 * wind_vec.z * (0.9 + rh * 0.4);
		float u = mod(qw.x - TIME * spd + rh * 97.0, per);
		float seg = floor((qw.x - TIME * spd + rh * 97.0) / per);
		float on = step(wx_hash(vec2(row, seg)), wk * 0.85);
		float t = clamp(u / len, 0.0, 1.0);
		float bend = sin(t * 3.1 + rh * 6.0 + seg) * 0.35;
		float yy = qw.y - row * rowh - rowh * 0.5 - bend;
		float half_w = 0.07 * sin(3.14159 * t) * step(u, len);
		float ink = (1.0 - smoothstep(half_w * 0.6, half_w + 0.012, abs(yy))) * step(0.004, half_w);
		if (st < 1.5) ink *= step(0.35, wx_noise(vec2(u * 1.7 + seg * 13.0, row)));       // dry brush: broken strokes
		ink *= on;
		over(c, a, vec3(0.99, 0.94, 0.84), ink * 0.75 * wk);
	}
	if (wx_front.w > 0.01) {
		vec2 fd = wx_front.xy;
		float sd = wx_front.z - dot(pa.xz, fd);          // > 0: the wall has passed this spot
		vec2 q = vec2(dot(pa.xz, fd), dot(pa.xz, vec2(-fd.y, fd.x)));
		float billow = (wx_noise(q * 0.035 + vec2(-drift * 0.08, 0.0)) - 0.5) * 34.0 + (wx_noise(q * 0.13 + vec2(-drift * 0.3, 7.0)) - 0.5) * 10.0;
		float near = 0.42 + 0.58 * smoothstep(4.0, 50.0, dist);
		if (st < 0.5) {
			float inside = smoothstep(-5.0, 9.0, sd + billow);
			float rim = inside * (1.0 - smoothstep(6.0, 30.0, sd + billow));
			float wa = inside * wx_front.w * (0.5 + 0.42 * smoothstep(0.0, 90.0, sd)) * near;
			vec3 wc = mix(vec3(0.66, 0.46, 0.30), vec3(0.88, 0.70, 0.48), rim);
			over(c, a, wc, wa);
		} else {
			// painted: the wall as layered flat bands of sand with curling, crisp edges
			float v = sd + billow;
			if (st < 1.5) v += (brush - 0.5) * 16.0;
			float b0 = wx_step(0.0, v);                     // front rim (light, where the sun hits the wall)
			float b1 = wx_step(14.0, v + (wx_noise(q * 0.07 + 3.0) - 0.5) * 14.0);
			float b2 = wx_step(55.0, v + (wx_noise(q * 0.04 + 9.0) - 0.5) * 30.0);
			vec3 wc = vec3(0.92, 0.75, 0.52);
			wc = mix(wc, vec3(0.76, 0.54, 0.34), b1);
			wc = mix(wc, vec3(0.62, 0.42, 0.28), b2);
			float wa = wx_front.w * near * (b0 * 0.62 + b1 * 0.14 + b2 * 0.12);
			over(c, a, wc, wa);
			if (st > 1.5) {
				float ln = wx_line(0.0, v, 1.6) * 0.8 + wx_line(14.0, v + (wx_noise(q * 0.07 + 3.0) - 0.5) * 14.0, 1.4) * b0 * 0.5;
				over(c, a, vec3(0.45, 0.28, 0.17), wx_front.w * near * ln);
			} else {
				// brush: streaks combed along the wind inside the wall
				float comb = wx_step(0.62, wx_noise(vec2(q.x * 0.05 - drift * 2.0, q.y * 1.3)));
				over(c, a, vec3(0.97, 0.85, 0.64), wx_front.w * near * b0 * comb * 0.35);
			}
		}
	}
	if (rain > 0.01) {
		vec2 uv = SCREEN_UV * VIEWPORT_SIZE / VIEWPORT_SIZE.y - air_off;
		float slant = wind_screen.x * wind_vec.z * 0.9;
		float ra = 0.0;
		for (int i = 0; i < 3; i++) {
			float sc = 46.0 + float(i) * 30.0;
			vec2 g = uv * sc;
			g.x -= g.y * slant;
			float colx = floor(g.x);
			float h = wx_hash(vec2(colx, float(i) * 7.0));
			float t = fract(g.y / 7.0 - TIME * (2.6 + h * 1.4) * (1.5 - float(i) * 0.25) + h * 11.0);
			float ln = 1.0 - smoothstep(0.04, 0.16, abs(fract(g.x) - 0.5));
			ra = max(ra, ln * smoothstep(0.7, 1.0, t) * step(1.0 - rain * 0.6, wx_hash(vec2(colx, 3.0 + float(i)))) * (1.0 - float(i) * 0.22));
		}
		over(c, a, vec3(0.80, 0.85, 0.94), ra * 0.36);
		over(c, a, vec3(0.55, 0.60, 0.70), rain * 0.04 * (0.4 + 0.6 * smoothstep(8.0, 70.0, dist)));
	}
	float snowfall = wx_b.w;
	if (snowfall > 0.01) {
		// falling snow: flat painted flakes drifting down and sideways with the wind, three depths
		vec2 uv = SCREEN_UV * VIEWPORT_SIZE / VIEWPORT_SIZE.y - air_off;
		float fa = 0.0;
		for (int i = 0; i < 3; i++) {
			float sc = 14.0 + float(i) * 9.0;
			float sp = 0.22 - float(i) * 0.04;
			vec2 g = uv * sc + vec2(-wind_screen.x * wind_vec.z * 0.08 * TIME * sc * sp, -TIME * sc * sp);
			vec2 ci = floor(g);
			float h = wx_hash(ci + float(i) * 13.0);
			vec2 f = fract(g) - 0.5 + (vec2(wx_hash(ci + 3.1), wx_hash(ci + 7.7)) - 0.5) * 0.6;
			f.x += sin(TIME * (1.3 + h) + h * 20.0) * 0.12;
			float r = 0.07 - float(i) * 0.015;
			fa = max(fa, (1.0 - smoothstep(r * 0.6, r, length(f))) * step(1.0 - snowfall * 0.7, h) * (1.0 - float(i) * 0.2));
		}
		over(c, a, vec3(0.97, 0.98, 1.0), fa * 0.85);
		over(c, a, vec3(0.86, 0.89, 0.95), snowfall * 0.06 * (0.4 + 0.6 * smoothstep(8.0, 70.0, dist)));
	}
	over(c, a, vec3(1.0, 0.98, 0.94), wx_b.y * 0.34);
	ALBEDO = c / max(a, 1e-4);
	ALPHA = a;
}
