// The Halden sandstorm (weather round 1, 12-28), from the tappable mock-up Grigor tuned: a wall of dust that comes
// down the valley from the north side (world -z), then streaky blowing dust behind it. Everything is worked out per
// art pixel from the depth picture: no new art, no particles.
#ifdef OVER_GROUND
#ifdef OVER_SHIP
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#else
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#endif
#else
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#endif

uniform sampler2D noise_tex : filter_linear, repeat_enable;
#include "res://pixel/land.gdshaderinc"
global uniform sampler2D hf_top;
global uniform vec4 hf_rect;
global uniform vec4 hf_z;
#define SCENE_LAND(xz) land_h(xz)
#include "res://pixel/fx/scene_point.gdshaderinc"
global uniform vec4 wi_box;
global uniform vec4 wi_t;

uniform float st = 0.0;             // storm clock (s)
uniform float front = -9999.0;      // world z the wall has reached
uniform float aboard = 0.0;         // 1: the room he stands in is the ship
uniform float amt = 0.0;            // 0..1 fades out as it passes
uniform float pre = 0.0;            // the air browning everywhere before the wall is there
uniform float windk = 0.0;          // sand running over the ground
uniform float ext = 1.0;            // how thick (light .55, heavy 1, blackout 1.7)
uniform float topm = 38.0;          // how high the wall stands (m)
uniform float laid = 0.0;           // fresh sand lying about after it passed
uniform vec3 day_k = vec3(1.0);      // how much light there is for the dust to catch (night: dark blue-brown)
uniform vec2 east = vec2(1230.0, 1420.0);   // it dies out where the forest begins

float bayer(vec2 p) {
	ivec2 i = ivec2(p) & ivec2(3);
	int v = i.x ^ i.y;
	return (float(((v & 1) << 3) | ((i.y & 1) << 2) | (v & 2) | ((i.y & 2) >> 1)) + 0.5) / 16.0;
}

float nz(vec2 p) {
	return textureLod(noise_tex, p, 0.0).r;
}

float n3(vec3 p) {
	return clamp(((nz(p.xy + p.z * vec2(0.23, 0.31)) + nz(p.zy + p.x * vec2(0.27, -0.19) + 0.4) + nz(p.xz + p.y * 0.2 + 0.7)) / 3.0 - 0.5) * 1.7 + 0.5, 0.0, 1.0);
}

float land(vec2 xz) {
	return land_h(xz);              // the valley, or the wide land round it (pixel/land.gdshaderinc)
}

// something tall just upwind: the ground behind it lies in its lee
float lee_at(vec2 xz, float g) {
	float k = 0.0;
	for (int i = 0; i < 4; i++) {
		float d = 1.2 + float(i) * 1.9;
		vec2 uv = (xz + vec2(0.0, -d) - hf_rect.xy) / hf_rect.z;
		if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
			ivec2 ts = textureSize(hf_top, 0);
			vec2 tr = texelFetch(hf_top, ivec2(uv * vec2(ts)), 0).rg;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
			tr = floor(tr * 255.0 + 0.5) / 255.0;
#endif
			float t = hf_z.x + (tr.r * 255.0 * 256.0 + tr.g * 255.0) / 65535.0 * (hf_z.y - hf_z.x);
			k = max(k, smoothstep(0.9, 2.2, t - g) * (1.0 - float(i) * 0.16));
		}
	}
	return k;
}

// 0 where the storm must not draw: the room he stands in, the cave, the forest end of the valley
float allowed(vec3 p) {
	float k = 1.0 - smoothstep(east.x, east.y, p.x);
	if (p.x > wi_box.x - 0.35 && p.x < wi_box.z + 0.35 && p.z > wi_box.y - 0.35 && p.z < wi_box.w + 0.35) {
		// (the ship's box also holds bare pad round her hull: the storm goes on there)
		k *= 1.0 - wi_t.x * (aboard > 0.5 ? smoothstep(0.35, 0.6, p.y - land(p.xz)) : 1.0);
	}
	return k * (1.0 - wi_t.y);
}
