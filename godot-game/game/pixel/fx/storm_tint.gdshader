// The light going brown and dim under the storm: multiplies what is already drawn (storm_common has the story).
shader_type spatial;
render_mode blend_mul;
#define SCENE_LAND(xz) land_h_quick(xz)        // (only a soft shade: the rough land will do)
#include "res://pixel/fx/storm_common.gdshaderinc"

uniform float him_y = 0.0;            // the level he stands on: where the way down to the land begins

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	// a soft shade over tens of metres: two steps to the rough land will do, and what stands there only counts in a room
	vec4 e = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.0, 1.0);
	vec3 back = normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 p = (INV_VIEW_MATRIX * vec4(e.xy / e.w, 0.0, 1.0)).xyz;
	if (wi_t.x > 0.01) {
		vec3 pv;
		p = scene_point(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, pv);
	} else {
		p -= back * ((p.y - him_y) / back.y);
		for (int i = 0; i < 2; i++) {
			p += back * ((land_h_quick(p.xz) - p.y) / back.y);
		}
	}
	float sh = min(smoothstep(-34.0, 16.0, front - p.z) * amt * clamp(ext * 0.9 + 0.1, 0.0, 1.1), 1.0);
	sh = max(sh, pre * 0.45) * allowed(p) * sandy(p.xz);
	ALBEDO = mix(vec3(1.0), vec3(0.70, 0.53, 0.43), sh);
}
