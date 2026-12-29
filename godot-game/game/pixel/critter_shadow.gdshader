// Grigor 12-22 NOTE ("... Fauna animals too"): each grazer's shadow is its own frame laid on the ground away from the
// sun, the same way people's are (CaptainSprite._place_shadow). Same instances as the grazers' MultiMesh: transform
// basis = picture size, COLOR.b = anchor, INSTANCE_CUSTOM = frame rect.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"

uniform sampler2D col : filter_nearest, repeat_disable;
uniform float k = 0.0;

varying vec4 rect;
varying vec3 wp;

void vertex() {
	rect = INSTANCE_CUSTOM;
	vec3 base = MODEL_MATRIX[3].xyz;
	float w = length(MODEL_MATRIX[0].xyz);
	float hp = length(MODEL_MATRIX[1].xyz);
	float flip = sign(dot(MODEL_MATRIX[2].xyz, vec3(1.0)) + 0.0001);
	vec3 R = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 axr = normalize(vec3(R.x, 0.0, R.z));
	float cos_e = max(INV_VIEW_MATRIX[1].y, 0.3);
	vec3 L = sun_dir;
	vec2 run = -L.xz / max(L.y, 0.12) / cos_e;
	float rl = length(run);
	run *= min(1.0, 3.2 / max(rl, 0.001));
	// the picture's width lies across the sun (a side light would squash it to a line)
	vec2 perp = rl > 0.05 ? normalize(vec2(-run.y, run.x)) : axr.xz;
	perp *= sign(dot(perp, axr.xz) + 0.0001);
	axr = normalize(vec3(mix(axr.xz, perp, clamp((rl - 0.05) / 0.3, 0.0, 1.0)), 0.0).xzy);
	float vy = VERTEX.y - COLOR.b;
	vec3 g = base + axr * (VERTEX.x * w) + vec3(run.x, 0.0, run.y) * (vy * hp);
	g.y = base.y + 0.04;
	wp = g;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(g, 1.0));
	UV = vec2(flip < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
}

void fragment() {
	vec4 c = texture(col, rect.xy + UV * rect.zw);
	if (c.a < 0.5) {
		discard;
	}
	float kk = k * sun_visibility(wp + vec3(0.0, 0.05, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	ALBEDO = mix(vec3(1.0), CAST_SHADOW, kk);
}
