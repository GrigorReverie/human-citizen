shader_type spatial;
// Heat shimmer below a burner: a camera-facing card that bends what is behind it.
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap_anisotropic;
uniform float strength = 0.0;
uniform float seed = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float m = smoothstep(1.0, 0.35, length(q * vec2(1.0, 0.8)));
	float t = TIME + seed;
	vec2 off = vec2(sin(UV.y * 38.0 - t * 9.0) + 0.6 * sin(UV.y * 21.0 + UV.x * 13.0 - t * 6.0),
		0.5 * cos(UV.y * 29.0 - t * 7.5)) * 0.0022 * strength * m;
	ALBEDO = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	ALPHA = m * clamp(strength * 3.0, 0.0, 1.0);
}
