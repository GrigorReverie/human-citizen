// Pixel pivot: one flat library piece (plant, tree, rock, prop, landmark) drawn many times by a MultiMesh.
// The picture faces the fixed camera, its ground anchor on the ground point, and is lit live from its normal + height
// map with the game's own sun, height-buffer shadows, the 4 moving lamps and the glow lamps. Swaying pieces bend
// with the shared wind and away from people and the ship's downwash; the bend grows with height up the picture.
// Instance transform: origin = ground point, basis x = width (m), y = picture height (m, along the camera's up),
// z = flip (-1 mirrors). INSTANCE_CUSTOM = atlas rect (u0, v0, du, dv). COLOR: r sway, g phase, b anchor height (0..1
// of the picture), a real height / 64 m.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_prepass_alpha;
#include "res://shaders/light_common.gdshaderinc"
#include "res://pixel/pixel_common.gdshaderinc"

uniform sampler2D col : filter_linear_mipmap, repeat_disable;
uniform sampler2D nh : filter_linear_mipmap, repeat_disable;
uniform float lit = 1.0;

varying vec4 rect;
varying vec3 base;
varying vec3 axr;
varying float hgt;
varying float far;
varying float local_x;

void vertex() {
	rect = INSTANCE_CUSTOM;
	base = MODEL_MATRIX[3].xyz;
	float w = length(MODEL_MATRIX[0].xyz);
	float hp = length(MODEL_MATRIX[1].xyz);
	float flip = sign(dot(MODEL_MATRIX[2].xyz, vec3(1.0)) + 0.0001);
	float sway = COLOR.r;
	float anchor = COLOR.b;
	hgt = COLOR.a * 64.0;
	vec3 R = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 U = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 B = normalize(INV_VIEW_MATRIX[2].xyz);
	axr = normalize(vec3(R.x, 0.0, R.z));
	// VERTEX: unit quad x -0.5..0.5, y 0..1 (bottom of the picture = 0)
	float vy = VERTEX.y - anchor;          // picture units above the anchor
	float up = max(vy, 0.0);
	float k = up * up;
	float t = TIME;
	vec2 bend = push_bend(base.xz) * 0.9;
	float sx = wind_sway(base.xz, t + COLOR.g * 6.28) * sway * 0.35;
	vec3 wv = base + R * (VERTEX.x * w) + U * (vy * hp);
	wv += (axr * (sx + dot(bend, axr.xz))) * k * hp * 0.25;
	wv.y -= length(bend) * k * hp * 0.12;
	// below the anchor (front pebbles, roots) the picture comes towards the camera so the ground never cuts it
	wv += B * (max(-vy, 0.0) * hp * 1.43 + 0.25);
	local_x = VERTEX.x * w;
	vec4 vp = VIEW_MATRIX * vec4(wv, 1.0);
	far = clamp((-vp.z - 40.0) / 900.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vp;
	UV = vec2(flip < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
}

void fragment() {
	vec2 uv = rect.xy + UV * rect.zw;
	vec4 c = texture(col, uv);
	if (c.a < 0.5) {
		discard;
	}
	// see-through where a piece stands between the camera and the captain: an ordered dither, so the pixel look holds
	if (cap0.w > 0.0) {
		vec3 cp = (VIEW_MATRIX * vec4(cap0.xyz + vec3(0.0, 0.9, 0.0), 1.0)).xyz;
		vec3 bp = (VIEW_MATRIX * vec4(base, 1.0)).xyz;
		vec2 dxy = VERTEX.xy - cp.xy;
		float r = length(dxy * vec2(1.0, 0.75));
		if (bp.z > cp.z + 0.3 && r < 2.6) {
			int fx = int(FRAGCOORD.x) % 4;
			int fy = int(FRAGCOORD.y) % 4;
			const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
			float bayer = BAYER[fy * 4 + fx] / 16.0;
			float keep = mix(0.3, 1.0, smoothstep(1.4, 2.6, r));
			if (bayer >= keep) {
				discard;
			}
		}
	}
	vec4 t = texture(nh, uv);
	vec2 nxy = t.xy * 2.0 - 1.0;
	float nz = sqrt(max(0.0, 1.0 - dot(nxy, nxy)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nxy, nz, 0.0)).xyz);
	vec3 wp = base + axr * local_x + vec3(0.0, t.b * hgt + 0.15, 0.0);
	vec3 albedo = c.rgb;
	vec3 o = albedo;
	if (lit > 0.5) {
		float vis = px_sun(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy) * cloud_shade(wp.xz);
		o = paint_light(albedo, n, vis) + albedo * (lamp_light(wp, n) + glow_light(wp, n, TIME));
	}
	ALBEDO = px_grade(o, far);
	ALPHA = 1.0;
}
