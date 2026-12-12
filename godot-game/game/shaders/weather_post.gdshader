// Weather in the air: one full-screen pass on the camera after the thin lines. Reads depth, rebuilds the world
// position of every pixel, and lays over it: drifting cloud shadows, ground fog, blowing dust, the sandstorm
// wall rolling in along the wind, rain streaks slanted by the wind, the storm veil and the lightning flash.
// The air stays a little clearer around the captain so play never goes blind (old game rule).
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

#include "res://shaders/wx_common.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 wind_screen = vec2(0.6, 0.2);     // wind direction on screen (x right, y down)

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
	float drift = wind_vec.w * 5.0;
	float dist = length(p.xz - wx_focus.xz);
	vec3 c = vec3(0.0);
	float a = 0.0;
	float rain = wx_a.x;
	float dust = wx_a.y;
	float fog = wx_a.z;
	float storm = wx_a.w;
	float cloud = wx_b.z;
	// cloud shadows sliding over the land (broken cloud only; full overcast is in the sun colour)
	if (cloud > 0.02) {
		float cn = wx_fbm((p.xz - d * drift * 3.0) * 0.011);
		float sh = smoothstep(0.42, 0.62, cn) * cloud * (1.0 - smoothstep(0.7, 1.0, cloud));
		over(c, a, vec3(0.16, 0.15, 0.26), sh * 0.42);
	}
	if (storm > 0.01) {
		over(c, a, vec3(0.07, 0.09, 0.17), storm * 0.10);
	}
	if (fog > 0.01) {
		float bank = 0.65 + 0.35 * wx_fbm((p.xz - d * drift * 0.5) * 0.03);
		float fa = fog * (0.16 + 0.66 * smoothstep(6.0, 75.0, dist)) * bank * exp(-max(p.y - 5.0, 0.0) / 9.0);
		over(c, a, vec3(0.78, 0.80, 0.84), fa);
	}
	if (dust > 0.01) {
		vec2 q = vec2(dot(p.xz, d), dot(p.xz, vec2(-d.y, d.x)));
		float flow = wx_noise(vec2(q.x * 0.035 - drift * 0.5, q.y * 0.11)) * 0.6 + wx_noise(vec2(q.x * 0.09 - drift * 1.1, q.y * 0.3)) * 0.4;
		float da = dust * (0.12 + 0.66 * smoothstep(5.0, 65.0, dist)) * (0.55 + 0.45 * flow);
		over(c, a, vec3(0.78, 0.58, 0.38), da);
	}
	if (wx_front.w > 0.01) {
		vec2 fd = wx_front.xy;
		float sd = wx_front.z - dot(p.xz, fd);          // > 0: the wall has passed this spot
		vec2 q = vec2(dot(p.xz, fd), dot(p.xz, vec2(-fd.y, fd.x)));
		float billow = (wx_noise(q * 0.035 + vec2(-drift * 0.08, 0.0)) - 0.5) * 34.0 + (wx_noise(q * 0.13 + vec2(-drift * 0.3, 7.0)) - 0.5) * 10.0;
		float inside = smoothstep(-5.0, 9.0, sd + billow);
		float rim = inside * (1.0 - smoothstep(6.0, 30.0, sd + billow));
		float wa = inside * wx_front.w * (0.5 + 0.42 * smoothstep(0.0, 90.0, sd)) * (0.42 + 0.58 * smoothstep(4.0, 50.0, dist));
		vec3 wc = mix(vec3(0.66, 0.46, 0.30), vec3(0.88, 0.70, 0.48), rim);
		over(c, a, wc, wa);
	}
	if (rain > 0.01) {
		vec2 uv = SCREEN_UV * VIEWPORT_SIZE / VIEWPORT_SIZE.y;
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
	over(c, a, vec3(1.0, 0.98, 0.94), wx_b.y * 0.34);
	ALBEDO = c / max(a, 1e-4);
	ALPHA = a;
}
