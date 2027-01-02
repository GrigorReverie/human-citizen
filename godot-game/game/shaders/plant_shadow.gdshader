// Shadow tier 1 (2026-12-14): small plants are NOT in the height buffer. Each one lays a painted contact shadow on
// the ground, cut from its own card picture (the same atlas the plant cards use), stretched away from the sun and
// multiplied over the ground. It follows the sun live (no rebake), costs one quad per plant in a few draw calls,
// and needs nothing rendered per world: it comes with the library piece.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, blend_mul, fog_disabled, shadows_disabled;

#include "res://shaders/light_common.gdshaderinc"

uniform sampler2D card_paint : filter_linear_mipmap, repeat_disable;
uniform vec4 cards[64];          // per plant: cell size (m), cell centre right / up of the base (m), height scale
uniform vec3 grid = vec3(16.0, 21.0, 80.0);
global uniform vec4 lod_px;      // render pixels per metre, card below (px), melt below (px), on

varying vec2 uvc;
varying vec2 cuv;
varying flat float keep;
varying float along;

void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 cd = INSTANCE_CUSTOM;
	int cell = int(cd.r + 0.5);
	vec4 ci = cards[cell / 8];
	float W = ci.x * s;
	float px = cd.g * lod_px.x;
	keep = (lod_px.w < 0.5 || px >= lod_px.z) && sun_dir.y > 0.06 ? 1.0 : 0.0;
	// the card cell is W metres square; the plant's base sits ci.z below the cell centre, ci.y left of it
	float v_base = clamp(0.5 + ci.z / ci.x, 0.05, 1.0);
	float u_base = 0.5 - ci.y / ci.x;
	vec2 L = sun_dir.xz;
	float ll = max(length(L), 1e-3);
	vec2 dir = -L / ll;                        // away from the sun, along the ground
	vec2 perp = vec2(-dir.y, dir.x);
	float cot = min(ll / max(sun_dir.y, 0.06), 6.0);
	float h = UV.y * v_base * W;              // height on the plant this row of the shadow comes from
	vec2 xz = b.xz + perp * (UV.x - 0.5) * W + dir * (h * cot + 0.15 * W * (UV.y - 0.15));
	float gy = hf_ground_rect.w > 0.5 ? texture(hf_ground, (xz - hf_ground_rect.xy) / hf_ground_rect.z).r : b.y;
	VERTEX = keep > 0.5 ? vec3(xz.x, gy + 0.06, xz.y) : b;
	cuv = vec2(u_base + (UV.x - 0.5), v_base - UV.y * v_base);
	vec2 cxy = vec2(float(cell % int(grid.x)), float(cell / int(grid.x)));
	vec2 inset = clamp(cuv, 0.0, 1.0) * (1.0 - 2.0 / grid.z) + 1.0 / grid.z;
	uvc = (cxy + inset) / grid.xy;
	along = UV.y;
}

void fragment() {
	if (keep < 0.5 || cuv.x < 0.0 || cuv.x > 1.0 || cuv.y < 0.0) {
		discard;
	}
	float a = textureLod(card_paint, uvc, 1.0).a;
	if (a < 0.5) {
		discard;
	}
	// already in a baked shadow (a rock, a building): don't darken twice
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lit = 1.0;
	if (hf_mask_on.x > 0.5) {
		vec2 uv = (wp.xz - hf_mask_rect.xy) / hf_mask_rect.z;
		if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
			lit = texture(hf_mask, abs(hf_mask_on.w - 1.0) < 0.5 ? vec2(uv.x * 0.5, uv.y) : uv).r;
			if (hf_mask_on.z > 0.001) {
				lit = mix(lit, texture(hf_mask_prev, uv).r, hf_mask_on.z);
			}
		}
	}
	ALBEDO = mix(vec3(1.0), CAST_SHADOW, lit);
}
