shader_type canvas_item;
// "Middle way" look test (Grigor 12-22 06:54Z "Ok let's try that way and a still"): today's pixel art kept, with V1's
// feel laid over it in one screen pass: V1's colours (tan sand, cool blue-grey shade, warm light), a thin ink edge one
// art pixel wide on the dark side of strong colour edges, and dust drifting in the air. Link v1look=1 (test only).
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 low_size = vec2(262.0, 568.0);
uniform float ink = 1.0;
uniform float grade_k = 1.0;
uniform float dust = 1.0;
uniform vec2 drift = vec2(0.0);      // the camera's place in art pixels, so the dust stays in the world

float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
vec3 at(vec2 px, vec2 o) { return texture(screen_tex, (px + 0.5 + o) / low_size).rgb; }

vec3 v1_grade(vec3 c) {
	float l = lum(c);
	// V1's sand was a muted tan, not a hot orange: pull warm saturation down and the hue toward yellow-tan
	c = mix(vec3(l), c, 0.74);
	c *= vec3(0.95, 1.02, 1.10);
	// shade cools to blue-grey, light warms a little
	float sh = 1.0 - smoothstep(0.12, 0.50, l);
	c = mix(c, c * vec3(0.80, 0.90, 1.12), sh * 0.55);
	float hi = smoothstep(0.45, 0.85, l);
	c *= mix(vec3(1.0), vec3(1.05, 1.0, 0.90), hi);
	// a gentle S-curve so it reads like a painted page, not a photo
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.35);
	return c;
}

void fragment() {
	vec2 px = floor(SCREEN_UV * low_size);
	vec3 c = at(px, vec2(0.0));
	float l = lum(c);
	// ink: this art pixel is the darker side of a strong edge (to any of its 4 neighbours)
	float e = 0.0;
	vec2 os[4] = vec2[4](vec2(1, 0), vec2(-1, 0), vec2(0, 1), vec2(0, -1));
	for (int k = 0; k < 4; k++) {
		vec3 n = at(px, os[k]);
		float dl = lum(n) - l;
		float dc = length(n - c);
		// a speck (one art pixel of pebble or glint) gets no rim: the far side must be part of the same lighter shape
		vec3 n2 = at(px, os[k] * 2.0);
		float wide = step(length(n2 - n), 0.12);
		e = max(e, step(0.0, dl) * wide * smoothstep(0.16, 0.30, dc + dl * 0.6));
	}
	vec3 g = mix(c, v1_grade(c), grade_k);
	g = mix(g, g * vec3(0.30, 0.26, 0.24), e * ink * 0.85);
	// dust in the air: slow warm haze in drifting bands, and a few bright motes
	vec2 wp = px + drift;
	float hz = vn(wp * vec2(0.018, 0.035) + vec2(TIME * 0.05, 0.0)) * vn(wp * 0.06 - vec2(TIME * 0.11, TIME * 0.02));
	g = mix(g, vec3(0.86, 0.76, 0.60), hz * 0.16 * dust);
	float m = step(0.9985, h21(floor(wp * 0.5 + vec2(TIME * 3.0, TIME * 0.6))));
	g = mix(g, vec3(1.0, 0.93, 0.80), m * 0.55 * dust);
	COLOR = vec4(g, 1.0);
}
