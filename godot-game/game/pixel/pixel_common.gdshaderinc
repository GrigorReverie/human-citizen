// Pixel pivot: what every flat pixel piece and the pixel ground share on top of the game's light (light_common).
// Glow lamps: many cheap lamps without shadows (pad lamps, lanterns, nav lights, campfire), set per material by
// PixelWorld each frame (the 4 moving lamps with shadows stay in light_common: flashlight, landing lights).
// Wind: one shared field (direction, strength, gusts) every swaying thing reads, so grass, trees and dust lean together.
// Cloud shadows: soft blotches drifting with the wind over ground and pieces alike.

uniform vec4 glow_p[16];          // xyz position, w reach (m)
uniform vec4 glow_c[16];          // rgb colour x power, w flicker amount
uniform int glow_n = 0;
uniform int glow_sh = 0;           // bit i: glow lamp i casts traced shadows on the ground (the nearest few)
uniform vec4 wind = vec4(1.0, 0.0, 0.4, 0.0);     // xz direction, strength 0..1, gust phase
uniform vec4 cloud = vec4(0.0, 0.0, 0.0, 0.0);    // xz drift offset (m), cover 0..1, darkness
uniform vec4 pushers[4];          // xz position, radius (m), strength (captain, crew, ship downwash)
uniform vec4 grade = vec4(1.0, 1.0, 1.0, 0.0);    // colour grade by time and weather (rgb multiply), w haze 0..1
uniform vec3 haze_col = vec3(0.8, 0.72, 0.6);

// Trail map (Grigor 12-20: tracks, brush that the rover runs over and that springs back): a square of 0.25 m texels round
// the captain (pixel/trail_map.gd). R = when a track was laid (seconds, mod 256), G = how deep; B = when the plants
// there were run over, A = how hard. Ages come from trail_rect.w (now, mod 256), so nothing is faded on the CPU.
global uniform sampler2D trail_map : filter_nearest, repeat_disable;
global uniform vec4 trail_rect;          // x0, z0, size (m), now (s mod 256)
global uniform vec4 trail_c;             // the point the square follows (x, z), fade from .z to .w metres round it

// Grigor 12-21 "the snapping of tracks randomly": the square re-centres in steps, so tracks and flattened brush near
// its edge were cut off along a straight line that jumped. Now they fade out smoothly round the captain instead,
// well inside the square wherever it sits.
float trail_fade(vec2 xz) {
	return trail_c.w > 0.0 ? 1.0 - smoothstep(trail_c.z, trail_c.w, distance(xz, trail_c.xy)) : 1.0;
}

vec4 trail_at(vec2 xz) {
	if (trail_rect.z <= 0.0) {
		return vec4(0.0);
	}
	vec2 uv = (xz - trail_rect.xy) / trail_rect.z;
	if (uv.x <= 0.0 || uv.y <= 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return vec4(0.0);
	}
	return texture(trail_map, uv);
}

float trail_age(float enc) {
	return mod(trail_rect.w - enc * 255.0 + 512.0, 256.0);
}

// tyre tracks and footprints: full for two minutes, gone by four
float trail_track(vec2 xz) {
	vec4 t = trail_at(xz);
	return t.g * (1.0 - smoothstep(110.0, 230.0, trail_age(t.r))) * trail_fade(xz);
}

// run-over plants: flat at once, standing back up over about a minute and a half (eased: most of it near the end)
float trail_trample(vec2 xz) {
	vec4 t = trail_at(xz);
	float a = trail_age(t.b);
	float back = smoothstep(20.0, 95.0, a);
	return t.a * (1.0 - back) * step(a, 240.0) * trail_fade(xz);
}

float px_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float px_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(px_hash(i), px_hash(i + vec2(1.0, 0.0)), f.x), mix(px_hash(i + vec2(0.0, 1.0)), px_hash(i + vec2(1.0)), f.x), f.y);
}

// 1 = open sky, down to 1 - darkness under a cloud
float cloud_shade(vec2 xz) {
	if (cloud.z <= 0.001) {
		return 1.0;
	}
	vec2 p = (xz + cloud.xy) / 220.0;
	float n = px_noise(p) * 0.65 + px_noise(p * 2.3 + 11.0) * 0.35;
	float c = smoothstep(1.0 - cloud.z, 1.0 - cloud.z + 0.18, n);
	return 1.0 - c * cloud.w;
}

vec3 glow_light(vec3 wp, vec3 n, float t) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 16; i++) {
		if (i >= glow_n) {
			break;
		}
		vec3 to = glow_p[i].xyz - wp;
		float d = length(to);
		float r = glow_p[i].w;
		if (d < r) {
			float fall = 1.0 / (1.0 + d * d * 9.0 / (r * r)) * (1.0 - smoothstep(r * 0.6, r, d));
			float ndl = smoothstep(-0.2, 0.6, dot(n, to / max(d, 0.01))) * 0.7 + 0.3;
			float fl = 1.0 - glow_c[i].w * (0.5 + 0.5 * sin(t * 13.0 + float(i) * 7.1) * sin(t * 7.3 + float(i)));
			sum += glow_c[i].rgb * fall * ndl * fl;
		}
	}
	return sum;
}

// sideways sway of a point h metres up a swaying thing at xz (m on the picture plane)
float wind_sway(vec2 xz, float t) {
	float g = 0.6 + 0.4 * sin(t * 0.7 + wind.w) * sin(t * 0.23 + xz.x * 0.01);
	return wind.z * g * (0.55 + 0.45 * sin(t * 2.1 + xz.x * 0.37 + xz.y * 0.23));
}

// push away from the nearest pushers (people walking through, the ship's downwash)
vec2 push_bend(vec2 xz) {
	vec2 b = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 d = xz - pushers[i].xy;
		float r = pushers[i].z;
		float l = length(d);
		if (r > 0.0 && l < r) {
			b += normalize(d + vec2(0.001)) * (1.0 - l / r) * pushers[i].w;
		}
	}
	return b;
}

vec3 px_grade(vec3 c, float far) {
	c *= grade.rgb;
	// V3 drama: a gentle S-curve and a little more colour, so light and shadow part further (cheap, every pixel)
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float ls = l * l * (3.0 - 2.0 * clamp(l, 0.0, 1.0));
	c *= mix(1.0, ls / max(l, 1e-3), 0.45);
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.06);
	return mix(c, haze_col, clamp(far * grade.w, 0.0, 0.85));
}

// sun visibility that fades to open sky at the edge of the height buffer (outside it the buffer knows nothing)
float px_sun(vec3 wp, vec3 n, vec2 frag) {
	vec2 uv = (wp.xz - hf_rect.xy) / hf_rect.z;
	float e = min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y));
	if (e <= 0.0) {
		return 1.0;
	}
	return mix(1.0, sun_visibility(wp, n, frag), smoothstep(0.0, 0.05, e));
}

// the same without the people's shadows (see sun_vis_core)
float px_sun_np(vec3 wp, vec3 n, vec2 frag) {
	vec2 uv = (wp.xz - hf_rect.xy) / hf_rect.z;
	float e = min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y));
	if (e <= 0.0) {
		return 1.0;
	}
	return mix(1.0, sun_vis_core(wp, n, frag, 0.0), smoothstep(0.0, 0.05, e));
}


// Contact darkening (light beauty, Grigor's lighting study "soft contact shadows under ship & rocks"): ground next to
// anything standing in the height buffer gets less sky light, the way real ambient occlusion pools at wall feet,
// under the parked ship, round rocks and crates. 8 taps of the buffer at art-pixel rate. 1 = open, down to ~0.35.
float px_contact_ao(vec3 p) {
	if (hf_mode < 0.5) {
		return 1.0;
	}
	vec2 uv = (p.xz - hf_rect.xy) / hf_rect.z;
	if (uv.x < 0.01 || uv.y < 0.01 || uv.x > 0.99 || uv.y > 0.99) {
		return 1.0;
	}
	float occ = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854 + 0.39;
		float rad = (i % 2 == 0) ? 1.1 : 2.6;
		vec2 q = p.xz + vec2(cos(a), sin(a)) * rad;
		float h = hf_dec(texture(hf_top, (q - hf_rect.xy) / hf_rect.z).rg);
		occ += clamp((h - p.y - 0.2) / (rad * 1.3), 0.0, 1.0);
	}
	return 1.0 - clamp(occ / 8.0, 0.0, 1.0) * 0.65 * (1.0 - 0.7 * px_clean.y);
}

