shader_type spatial;
// The V1-feel pass (Grigor 12-22 07:02Z "Yes, try it on my phone"), the light version: a screen-filling quad drawn last
// inside the world's own low-resolution picture, so it runs once per ART pixel (~262 x 568), not per phone pixel,
// before the engine scales the picture up. Same look as shaders/v1_feel.gdshader (the still): V1's colours, a thin
// ink edge on the dark side of strong edges, drifting dust. Switch: valley_main.set_v1().
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 drift = vec2(0.0);
uniform float ink = 1.0;
uniform float grade_k = 1.0;
uniform float dust = 1.0;

float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

vec3 v1_grade(vec3 c) {
	float l = lum(c);
	c = mix(vec3(l), c, 0.74);
	c *= vec3(0.95, 1.02, 1.10);
	float sh = 1.0 - smoothstep(0.12, 0.50, l);
	c = mix(c, c * vec3(0.80, 0.90, 1.12), sh * 0.55);
	float hi = smoothstep(0.45, 0.85, l);
	c *= mix(vec3(1.0), vec3(1.05, 1.0, 0.90), hi);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.35);
	return c;
}

void fragment() {
	vec2 vs = VIEWPORT_SIZE;
	vec2 px = floor(SCREEN_UV * vs);
	vec3 c = texture(screen_tex, (px + 0.5) / vs).rgb;
	float l = lum(c);
	float e = 0.0;
	vec2 os[4] = vec2[4](vec2(1, 0), vec2(-1, 0), vec2(0, 1), vec2(0, -1));
	for (int k = 0; k < 4; k++) {
		vec3 n = texture(screen_tex, (px + 0.5 + os[k]) / vs).rgb;
		vec3 n2 = texture(screen_tex, (px + 0.5 + os[k] * 2.0) / vs).rgb;
		float dl = lum(n) - l;
		float wide = step(length(n2 - n), 0.12);
		e = max(e, step(0.0, dl) * wide * smoothstep(0.16, 0.30, length(n - c) + dl * 0.6));
	}
	vec3 g = mix(c, v1_grade(c), grade_k);
	g = mix(g, g * vec3(0.30, 0.26, 0.24), e * ink * 0.85);
	vec2 wp = px + drift;
	float hz = vn(wp * vec2(0.018, 0.035) + vec2(TIME * 0.05, 0.0)) * vn(wp * 0.06 - vec2(TIME * 0.11, TIME * 0.02));
	g = mix(g, vec3(0.86, 0.76, 0.60), hz * 0.16 * dust);
	float m = step(0.9985, h21(floor(wp * 0.5 + vec2(TIME * 3.0, TIME * 0.6))));
	g = mix(g, vec3(1.0, 0.93, 0.80), m * 0.55 * dust);
	ALBEDO = g;
	ALPHA = 1.0;
}
