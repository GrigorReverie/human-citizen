// An animal's shadow: its own picture laid on the ground away from the sun, as critter_shadow.gdshader does for the
// shalebuck (and CaptainSprite for people). The same instances as fauna.gdshader; what flies drops it on the ground below.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform float k = 0.0;

varying vec4 rect;
varying vec3 wp;
varying float soft;

void vertex() {
	rect = INSTANCE_CUSTOM;
	float high = COLOR.b;
	float sink = mod(COLOR.r, 8.0);
	vec3 base = MODEL_MATRIX[3].xyz;
	base.y += sink - high;
	vec3 R = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 axr = normalize(vec3(R.x, 0.0, R.z));
	float cos_e = max(INV_VIEW_MATRIX[1].y, 0.3);
	vec2 away = -sun_dir.xz / max(sun_dir.y, 0.12);
	float al = length(away);
	away *= min(1.0, 3.2 / max(al, 0.001));
	float x = MODEL_MATRIX[2].x + (VERTEX.x + 0.5) * MODEL_MATRIX[0].x;
	float y = MODEL_MATRIX[2].y + VERTEX.y * MODEL_MATRIX[1].y;
	vec3 g;
	if (high > 0.5) {
		// from the air it is seen flat on the land, as it is on the screen
		g = base + axr * x + vec3(away.x, 0.0, away.y) * high * 0.5 + normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z)) * -y * 1.6;
	} else {
		vec2 run = away / cos_e;
		float rl = length(run);
		vec2 perp = rl > 0.05 ? normalize(vec2(-run.y, run.x)) : axr.xz;
		perp *= sign(dot(perp, axr.xz) + 0.0001);
		axr = normalize(vec3(mix(axr.xz, perp, clamp((rl - 0.05) / 0.3, 0.0, 1.0)), 0.0).xzy);
		g = base + axr * x + vec3(run.x, 0.0, run.y) * (y - sink * cos_e);
	}
	g.y = base.y + 0.05;
	soft = (high > 0.5 ? 0.7 : 1.0) * COLOR.a;
	wp = g;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(g, 1.0));
}

void fragment() {
	vec2 sz = vec2(abs(rect.z), rect.w);
	vec2 p = min(vec2(rect.z < 0.0 ? 1.0 - UV.x : UV.x, UV.y) * sz, sz - 0.5);
	if (texelFetch(sheet, ivec2(rect.xy + p), 0).r < 0.001) {
		discard;
	}
	float kk = k * soft * sun_visibility(wp + vec3(0.0, 0.05, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	ALBEDO = mix(vec3(1.0), CAST_SHADOW, kk);
}
