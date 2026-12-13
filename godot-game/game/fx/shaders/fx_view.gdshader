// How the world looks through how he feels (Grigor 2026-12-13): with a headache the colour drains a little
// and a soft dark vignette throbs in at random. One full-screen pass over the 3D picture, under the HUD.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float ache = 0.0;       // 0..1 how bad the headache is
uniform float pulse = 0.0;      // 0..1 the throb right now

void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l), ache * (0.42 + 0.12 * pulse));
	vec2 q = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length(q);
	float inner = mix(0.66, 0.54, pulse);
	float v = smoothstep(inner, inner + 0.42, r) * ache * (0.24 + 0.26 * pulse);
	c = mix(c, c * vec3(0.32, 0.22, 0.24), v);
	COLOR = vec4(c, 1.0);
}
