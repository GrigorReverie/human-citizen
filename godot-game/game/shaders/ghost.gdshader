// Ghost captain: where the ship hides the captain, a soft cream silhouette shows through
// (project rule: nothing hides the captain). Draws only where something opaque is in front.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 ghost : source_color = vec4(0.94, 0.9, 0.82, 1.0);

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 vp = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vp.xyz /= vp.w;
	// something opaque is nearer than this fragment by more than 0.3 m -> we are hidden there
	float hidden = step(VERTEX.z + 0.3, vp.z);
	ALBEDO = ghost.rgb;
	ALPHA = hidden * 0.5;
}
