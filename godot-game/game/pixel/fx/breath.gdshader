// Breath in cold air (12-31): a small soft cloud that opens and thins out. Custom data: x = how old 0..1, y = its own shape.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform vec4 sun_color;
global uniform vec4 sky_color;
varying vec2 k;

void vertex() {
	k = INSTANCE_CUSTOM.xy;
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	mw[3].xyz += INV_VIEW_MATRIX[2].xyz * 3.0;      // before the face it comes from, also when he stands deep in snow
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = k.y * 6.28;
	float r = length(p) + 0.14 * sin(atan(p.y, p.x) * 3.0 + a) + 0.08 * sin(atan(p.y, p.x) * 5.0 - a * 2.0);
	vec3 light = min(sun_color.rgb * 0.55 + sky_color.rgb * 0.75, vec3(1.05));
	ALBEDO = vec3(0.90, 0.94, 1.0) * light;
	ALPHA = (1.0 - smoothstep(0.15, 1.0, r)) * 0.42 * smoothstep(0.0, 0.12, k.x) * (1.0 - smoothstep(0.35, 1.0, k.x));
}
