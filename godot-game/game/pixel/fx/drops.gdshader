// Water drops and mud clods thrown up by feet (12-29): small hard-edged pixels in two tones, no see-through blur.
// CPUParticles3D quads; COLOR = the drop's colour.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

#include "res://shaders/light_common.gdshaderinc"
#include "res://pixel/pixel_common.gdshaderinc"
#include "res://pixel/fx/bit_light.gdshaderinc"

varying flat vec3 mid_at;

void vertex() {
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	mid_at = MODEL_MATRIX[3].xyz;
	mw[3].xyz += INV_VIEW_MATRIX[2].xyz * 0.9;      // a little nearer the camera: the ground never cuts them
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (dot(p, p) > 1.0) {
		discard;
	}
	ALBEDO = bit_light(COLOR.rgb * mix(0.78, 1.12, step(p.y, 0.1)), mid_at, FRAGCOORD.xy);
}
