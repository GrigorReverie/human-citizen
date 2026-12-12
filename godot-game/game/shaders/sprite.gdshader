// A person drawn from pre-rendered sprites (8 directions, colour + normal/height atlases), shown on a
// quad that faces the fixed camera, exactly as it was rendered (35 degrees down). Lit live with the same
// painted light and height-buffer shadows as the world.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;   // fog off: distance fog washed him out far more than the ground under him
#include "res://shaders/light_common.gdshaderinc"

uniform sampler2D col : source_color, filter_linear, repeat_disable;
uniform sampler2D nrm : filter_linear, repeat_disable;
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);   // uv rectangle of the current frame
uniform vec3 foot = vec3(0.0);                   // world position of the feet
uniform float indoor = 0.0;                      // 1 inside the ship (the picture's own baked light)
uniform float sink = 0.0;                        // metres of leg hidden (deep snow, mud, water)
uniform float push = 0.7;                        // metres towards the camera, so the ground never cuts the feet

void vertex() {
	vec3 to_cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	VERTEX += (vec4(to_cam * push, 0.0) * MODEL_MATRIX).xyz;
}

void fragment() {
	vec2 uv = frame.xy + UV * frame.zw;
	vec4 c = texture(col, uv);
	if (c.a < 0.5) {
		discard;
	}
	vec3 t = texture(nrm, uv).rgb;
	vec2 nxy = t.xy * 2.0 - 1.0;
	float nz = sqrt(max(0.0, 1.0 - dot(nxy, nxy)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nxy, nz, 0.0)).xyz);
	float h = clamp(-0.5 + t.b * 3.0, 0.0, 2.0);
	if (sink > 0.001 && -0.5 + t.b * 3.0 < sink) {
		discard;
	}
	vec3 wp = foot + vec3(0.0, h, 0.0);
	vec3 lit = c.rgb;
	if (indoor < 0.5) {
		float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
		lit = paint_light(c.rgb, n, vis) * 1.12;
	} else {
		lit = c.rgb * vec3(1.0, 0.96, 0.9) * (0.98 + 0.2 * n.y + 0.1 * nz);
	}
	ALBEDO = lit;
}
