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
uniform float night = 0.0;         // 0 day .. 1 night: lit windows and door lamps (nh alpha below 1) glow

varying vec4 rect;
varying vec3 base;
varying vec3 axr;
varying float hgt;
varying float far;
varying float local_x;
varying float front;
varying float stiff;

void vertex() {
	rect = INSTANCE_CUSTOM;
	base = MODEL_MATRIX[3].xyz;
	float w = length(MODEL_MATRIX[0].xyz);
	float hp = length(MODEL_MATRIX[1].xyz);
	float flip = sign(dot(MODEL_MATRIX[2].xyz, vec3(1.0)) + 0.0001);
	front = length(MODEL_MATRIX[2].xyz) - 1.0;
	float sway = COLOR.r;
	stiff = 1.0 - step(0.01, sway);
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
	if (front > 0.01) {
		// a building: its visible walls and roof edge stand out towards the camera (ground direction of the view)
		vec3 tc = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
		wp += tc * (front * (1.0 - smoothstep(0.0, 1.0, abs(local_x) / max(front * 1.6, 0.1)) * 0.5) + 0.6);
	}
	vec3 albedo = c.rgb;
	vec3 o = albedo;
	if (lit > 0.5) {
		// V3 drama: a low sun marches long and flat, so a picture's own small height error would shade its own roof;
		// read the light a little above the surface (more the lower the sun)
		float sbias = 0.35 + 1.1 * (1.0 - smoothstep(0.25, 0.7, sun_dir.y));
		float vis = px_sun(wp + vec3(0.0, sbias, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy) * cloud_shade(wp.xz);
		o = paint_light(albedo, n, vis) + albedo * (lamp_light(wp, n) + glow_light(wp, n, TIME));
		// bounce light: sunlit ground throws warm light back up onto walls and undersides, strongest near the ground
		float low = 1.0 - smoothstep(0.0, 5.0, t.b * hgt);
		float sun_up = clamp(sun_dir.y * 1.4, 0.0, 1.0);
		o += albedo * sun_color.rgb * vec3(1.0, 0.80, 0.58) * 0.26 * (1.0 - max(n.y, 0.0)) * (0.35 + 0.65 * low) * sun_up * stiff;
		o += px_rim(albedo, n, INV_VIEW_MATRIX[2].xyz, vis) * (0.15 + 0.85 * stiff);
	}
	// windows, door lamps and signs (baked glow mask = 1 - nh alpha): warm light from inside, on as dusk falls
	float gm = 1.0 - t.a;
	if (gm > 0.01) {
		o = mix(o, albedo * 0.35 + vec3(1.0, 0.74, 0.42) * 1.15, gm * smoothstep(0.15, 0.6, night));
	}
	ALBEDO = px_grade(o, far);
	ALPHA = 1.0;
}
