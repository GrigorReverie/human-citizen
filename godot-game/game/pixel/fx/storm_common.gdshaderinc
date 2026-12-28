// The Halden sandstorm (weather round 1, 12-28), from the tappable mock-up Grigor tuned: a wall of dust that comes
// down the valley from the north side (world -z), then streaky blowing dust behind it. Everything is worked out per
// art pixel from the depth picture: no new art, no particles.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D hmap : filter_nearest, repeat_disable;     // the valley's height picture (ground.gdshader)
uniform vec4 rect = vec4(-768.0, -768.0, 3072.0, 1536.0);
uniform vec2 hrange = vec2(-20.0, 140.0);
global uniform sampler2D hf_top;
global uniform vec4 hf_rect;
global uniform vec4 hf_z;
global uniform vec4 wi_box;
global uniform vec4 wi_t;

uniform float st = 0.0;             // storm clock (s)
uniform float front = -9999.0;      // world z the wall has reached
uniform float amt = 0.0;            // 0..1 fades out as it passes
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

float h_at(ivec2 p) {
	ivec2 s = textureSize(hmap, 0);
	vec4 c = texelFetch(hmap, clamp(p, ivec2(0), s - 1), 0);
	return hrange.x + (c.r * 255.0 * 256.0 + c.g * 255.0) / 65535.0 * (hrange.y - hrange.x);
}

float land(vec2 xz) {
	vec2 t = (xz - rect.xy) / rect.zw * vec2(textureSize(hmap, 0)) - 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = t - floor(t);
	return mix(mix(h_at(i), h_at(i + ivec2(1, 0)), f.x), mix(h_at(i + ivec2(0, 1)), h_at(i + ivec2(1, 1)), f.x), f.y);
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
		k *= 1.0 - wi_t.x;
	}
	return k * (1.0 - wi_t.y);
}
