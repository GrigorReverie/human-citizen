shader_type canvas_item;
// Pixel look (Grigor 2026-12-17, "pixel art 3"): the world is drawn at a low resolution (Viewport.scaling_3d_scale),
// then every screen pixel takes the colour at the centre of its low-res texel, so the bilinear upscale comes back
// as crisp square pixels. shift = the camera's sub-texel remainder, so pixels glide instead of popping.
// Then the Gemini colour pass from a 32x32x32 lookup table. The HUD sits on higher canvas layers and stays sharp.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D lut : filter_nearest, repeat_disable;
uniform vec2 low_size = vec2(450.0, 250.0);
uniform vec2 shift = vec2(0.0);
uniform float pix_on = 1.0;
uniform float lut_mix = 0.0;          // 0 = the game's own colours, 1 = the full Gemini pass

vec3 grade(vec3 c) {
	vec3 q = floor(clamp(c, 0.0, 1.0) * 31.0 + 0.5);
	vec2 uv = vec2((q.b * 32.0 + q.r + 0.5) / 1024.0, (q.g + 0.5) / 32.0);
	return texture(lut, uv).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (pix_on > 0.5) {
		vec2 p = floor(uv * low_size + shift) + 0.5;
		uv = clamp(p / low_size, vec2(0.0), vec2(1.0));
	}
	vec3 c = texture(screen_tex, uv).rgb;
	if (lut_mix > 0.001) {
		c = mix(c, grade(c), lut_mix);
	}
	COLOR = vec4(c, 1.0);
}
