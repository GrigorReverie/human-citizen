// The dark in Lowhollow (cave round 9): what he cannot see from where he stands is black. One full-screen pass over the
// finished picture, like the storm's tint: each art pixel's place comes from the depth picture, and a small sight map
// (pixel/play/v3_cave_dark.gd, 0.35 m a cell) says how much of it shows. Only drawn while he is in the cave.
shader_type spatial;
render_mode blend_mul, unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D sight_a : filter_linear, repeat_disable;     // the sight map before
uniform sampler2D sight_b : filter_linear, repeat_disable;     // ... and now
uniform float mixk = 1.0;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);      // x0, z0, width, depth (m)
uniform float amt = 0.0;                           // the walk-in fade
uniform float floor_y = 0.0;                       // the cave's base floor
uniform float him = 0.0;                           // unused spare
global uniform sampler2D hf_top;
global uniform vec4 hf_rect;
global uniform vec4 hf_z;
#define SCENE_LAND(xz) floor_y
#include "res://pixel/fx/scene_point.gdshaderinc"

float bayer(vec2 p) {
	ivec2 i = ivec2(p) & ivec2(3);
	int v = i.x ^ i.y;
	return (float(((v & 1) << 3) | ((i.y & 1) << 2) | (v & 2) | ((i.y & 2) >> 1)) + 0.5) / 16.0;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	vec3 pv;
	vec3 p = scene_point(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, pv);
	vec2 uv = (p.xz - area.xy) / area.zw;
	float s = 0.0;
	if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		s = mix(textureLod(sight_a, uv, 0.0).r, textureLod(sight_b, uv, 0.0).r, mixk);
	}
	// stepped and dithered like the rest of the picture, never a smooth grey ramp
	s = clamp(floor(s * 7.0 + bayer(floor(FRAGCOORD.xy))) / 7.0, 0.0, 1.0);
	ALBEDO = vec3(mix(1.0, s, amt));
}
