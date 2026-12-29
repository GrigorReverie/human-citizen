// The light going brown and dim under the storm: multiplies what is already drawn (storm_common has the story).
shader_type spatial;
render_mode blend_mul;
#include "res://pixel/fx/storm_common.gdshaderinc"

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, textureLod(depth_tex, SCREEN_UV, 0.0).r) * 2.0 - 1.0, 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float sh = min(smoothstep(-34.0, 16.0, front - p.z) * amt * clamp(ext * 0.9 + 0.1, 0.0, 1.1), 1.0) * allowed(p);
	sh *= 1.0 - smoothstep(topm * 0.5, topm * 1.2, p.y - land(p.xz));       // what flies above the dust stays in the sun
	ALBEDO = mix(vec3(1.0), vec3(0.60, 0.42, 0.31), sh);
}
