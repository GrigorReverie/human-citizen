// a lit window's light lying on the ground in front of it: as wide as the window at the wall, wider and softer farther out
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float lit = 0.0;
uniform float night = 0.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp + INV_VIEW_MATRIX[2].xyz * 0.12, 1.0));
}
void fragment() {
	float v = UV.y;
	float soft = mix(0.28, 0.95, v);
	float k = 1.0 - smoothstep(1.0 - soft, 1.0, abs(UV.x));
	k *= smoothstep(0.0, 0.06, v) * (1.0 - v) * (1.0 - v * 0.55);
	k *= 1.0 - 0.45 * (1.0 - smoothstep(0.02, 0.05 + 0.10 * v, abs(UV.x))) * (1.0 - v);   // the bar in the middle of the frame
	ALBEDO = COLOR.rgb * vec3(1.0, 0.86, 0.72) * k * COLOR.a * lit * 0.46;
}
