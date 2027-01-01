// one pass over the small picture: bright things glow into the air round them, and the low sun hangs in the dust
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float lit = 0.0;
uniform float night = 0.0;
global uniform vec3 sun_dir;
global uniform vec4 sun_color;
varying vec2 sun2;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	sun2 = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xy;
}
vec3 hot(vec2 p, float cut) {
	vec3 c = textureLod(scr, p, 0.0).rgb;
	float l = max(c.r, max(c.g, c.b));
	return c * smoothstep(cut, cut + 0.25, l);
}
void fragment() {
	vec2 px = vec2(1.0) / vec2(textureSize(scr, 0));
	float cut = mix(0.86, 0.60, night);
	vec3 s = vec3(0.0);
	vec2 d = vec2(1.0, 0.0);
	for (int i = 0; i < 6; i++) {
		s += hot(SCREEN_UV + d * px * 2.5, cut) * 1.0;
		s += hot(SCREEN_UV + vec2(d.y, -d.x) * px * 6.5, cut) * 0.55;
		d = vec2(d.x * 0.5 - d.y * 0.8660254, d.x * 0.8660254 + d.y * 0.5);
	}
	s *= mix(vec3(1.0), vec3(1.0, 0.80, 0.58), night);
	s *= (1.0 / 9.3) * mix(0.14, 0.30, night);
	// the dusty air on the sun's side of the picture
	float low = (1.0 - smoothstep(0.25, 0.75, sun_dir.y)) * smoothstep(-0.02, 0.10, sun_dir.y) * (1.0 - night);
	float sd = dot((SCREEN_UV - 0.5) * 2.0, normalize(vec2(sun2.x, abs(sun2.y)) + 1e-4));
	s += vec3(1.0, 0.72, 0.42) * smoothstep(-0.1, 1.3, sd) * 0.11 * low;
	ALBEDO = s;
}
