// Ghost of a sprite person: where something opaque hides them, a soft cream silhouette shows through
// (project rule: nothing hides the captain).
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D col : source_color, filter_linear, repeat_disable;
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 ghost : source_color = vec4(0.94, 0.9, 0.82, 1.0);
uniform float strength = 0.28;   // Grigor 2026-12-14: ghost only, but less visible (was 0.5)
uniform float push = 0.7;
uniform sampler2D nrm : filter_linear, repeat_disable;   // b = height on him: what is sunk (water, snow) shows no ghost
uniform float sink = 0.0;

void vertex() {
	vec3 to_cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	VERTEX += (vec4(to_cam * push, 0.0) * MODEL_MATRIX).xyz;
}

void fragment() {
	float a = texture(col, frame.xy + UV * frame.zw).a;
	if (sink > 0.001 && -0.5 + texture(nrm, frame.xy + UV * frame.zw).b * 3.0 < sink) {
		discard;
	}
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 vp = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vp.xyz /= vp.w;
	float hidden = step(VERTEX.z + 0.08, vp.z);
	ALBEDO = ghost.rgb;
	ALPHA = hidden * strength * step(0.5, a);
}
