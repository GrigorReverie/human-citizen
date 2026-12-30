// A faint line round the captain in thick dust or fog (Grigor 12-30: "let's try not having a halo at all. And instead
// have a faint outline of my character"). His own exception to the no-outlines rule, for him in bad weather only.
// Drawn after the storm (render_priority 112), one art pixel wide, just outside his shape.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D col : source_color, filter_nearest, repeat_disable;
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 line : source_color = vec4(1.0, 0.93, 0.80, 1.0);
uniform float strength = 0.0;
uniform float push = 0.7;
uniform float body = 0.0;          // how much of himself shows through the dust again, inside the line
uniform vec3 light = vec3(1.0);

void vertex() {
	vec3 to_cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	VERTEX += (vec4(to_cam * push, 0.0) * MODEL_MATRIX).xyz;
}

float him(vec2 uv) {
	return uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0 ? step(0.5, textureLod(col, frame.xy + uv * frame.zw, 0.0).a) : 0.0;
}

void fragment() {
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float near = max(max(him(UV + dx), him(UV - dx)), max(him(UV + dy), him(UV - dy)));
	if (him(UV) > 0.5 && body > 0.01) {
		ALBEDO = textureLod(col, frame.xy + UV * frame.zw, 0.0).rgb * light;
		ALPHA = body;
	} else if (strength < 0.01 || near < 0.5 || him(UV) > 0.5) {
		discard;
	} else {
		ALBEDO = line.rgb;
		ALPHA = strength;
	}
}
