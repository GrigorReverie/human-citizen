// Pixel pivot: what every flat pixel piece and the pixel ground share on top of the game's light (light_common).
// Glow lamps: many cheap lamps without shadows (pad lamps, lanterns, nav lights, campfire), set per material by
// PixelWorld each frame (the 4 moving lamps with shadows stay in light_common: flashlight, landing lights).
// Wind: one shared field (direction, strength, gusts) every swaying thing reads, so grass, trees and dust lean together.
// Cloud shadows: soft blotches drifting with the wind over ground and pieces alike.

uniform vec4 glow_p[16];          // xyz position, w reach (m)
uniform vec4 glow_c[16];          // rgb colour x power, w flicker amount
uniform int glow_n = 0;
uniform float glow_k[16];          // which channel of the still lamps' shadows is this lamp's, 1-4 (0 = none: it moves, or casts nothing)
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
global uniform sampler2D trail_prints : filter_nearest, repeat_disable;   // boot prints (TrailMap.pimg)
#include "res://pixel/snow_path.gdshaderinc"
global uniform vec4 px_lod;             // forest level of detail (12-24): x = canopy (0 trees drawn as pictures .. 1 the forest drawn from above as one canopy)
global uniform vec4 px_focus;           // the view's focus on the ground (x, y, z) and w = tree read-apart strength (0 off)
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

// 12-29 speed: is there any track or print near this point at all? (one read; most ground has none)
bool trail_near(vec2 xz) {
	if (trail_rect.z <= 0.0) {
		return false;
	}
	vec2 uv = (xz - trail_rect.xy) / trail_rect.z;
	if (uv.x <= 0.0 || uv.y <= 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return false;
	}
	return texelFetch(trail_any, ivec2(uv * 64.0) + ivec2(0, textureSize(trail_any, 0).y - 64), 0).r > 0.5;      // 1 = this 2 m tile holds a track or print (TrailMap.any)
}

// a 4 x 4 ordered dither, 0 .. 15/16 (the usual Bayer square, worked out from the pixel's bits: no table to index)
float px_bayer(vec2 frag) {
	int x = int(frag.x) & 3;
	int y = int(frag.y) & 3;
	int e = x ^ y;
	return float(((e & 1) << 3) | ((y & 1) << 2) | (e & 2) | (y >> 1)) / 16.0;
}

float trail_age(float enc) {
	return mod(trail_rect.w - enc * 255.0 + 512.0, 256.0);
}

// tyre tracks and footprints: full for two minutes, lasts by four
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

// a tyre's track (12-30, TrailMap.roll: "Tracks should be adapting to the terrain and surface"). Its texel keeps where the
// wheel's line runs, so the edge is worked out for this very point and is smooth in curves, and the tread keeps step.
//   a: x how strong (its age and the fade far off), y metres to the side of the line, z where in the tread's repeat
//      (0..1, chevrons), w how deep it was pressed
//   b: x sand, y mud, z water the tyre brought with it (0..1)
//   fw: the way it rolled
bool tyre_at(vec2 xz, out vec4 a, out vec3 b, out vec2 fw) {
	a = vec4(0.0);
	b = vec3(0.0);
	fw = vec2(1.0, 0.0);
	if (trail_rect.z <= 0.0) {
		return false;
	}
	ivec2 sz = textureSize(trail_prints, 0);
	float tx = trail_rect.z / float(sz.x);
	vec2 t = (xz - trail_rect.xy) / tx;
	ivec2 c = ivec2(floor(t));
	if (c.x < 0 || c.y < 0 || c.x >= sz.x || c.y >= sz.y) {
		return false;
	}
	vec4 P = texelFetch(trail_prints, c, 0);
	if (P.a <= 0.05 || P.a > 0.2) {
		return false;
	}
	vec4 T = texelFetch(trail_map, c, 0);
	float an = P.b * 6.2831853;
	fw = vec2(cos(an), sin(an));
	vec2 d = (t - vec2(c) - 0.5) * tx;
	a.x = (1.0 - smoothstep(110.0, 230.0, trail_age(T.r))) * trail_fade(xz);
	a.y = P.r - 0.50196 + dot(d, vec2(-fw.y, fw.x));
	a.z = fract((P.a * 255.0 - 13.5) / 32.0 + dot(d, fw) / 0.34 + abs(a.y) * 2.1);
	a.w = T.g;
	int g = int(P.g * 255.0 + 0.5);
	b = vec3(float(g >> 5) / 7.0, float((g >> 2) & 7) / 7.0, float(g & 3) / 3.0);
	return a.x > 0.0;
}

// one ellipse of the sole: its metric (1 on the edge) and that metric's slope
vec3 boot_ell(vec2 l, vec2 c, vec2 r) {
	vec2 q = (l - c) / r;
	float m = max(length(q), 1e-4);
	return vec3(m, q / (r * m));
}

// Boot prints (Grigor 12-23: "less simple and with more effect, since pixel dot doesn't do it for me"; and "consider
// this level of detail for other materials characters walk on"). Every pressed texel of the trail map can hold one
// print (TrailMap.boot): a sole 0.30 m by 0.11 m (heel and forefoot, a waist between), pressed in, with the ground it
// pushed aside raised round it and, in loose ground, kicked out past the toe. Any surface can call this and say how
// its material takes a print:
//   damp  0 dry .. 1 wet: wet ground of any kind keeps a crisp edge
// returns x = how far pressed in (0..1, the walls and floor of the print), y = pushed-up and kicked-out ground (0..1),
//         zw = the slope of the print's surface (pressed in = down, rim = up) in world x, z per metre of depth 1.
// own = 1 when this texel holds a print (so the old dark texel is not drawn under it).
// who = the print that counts most here (01-01): x what it was pressed into (GroundKind: 0 sand 1 trodden earth 2 salt 3 ash
//   4 leaves 5 grass 6 mud 7 snow 8 hard 9 red sand on stone), y its load 0..7 (how much of a run; on hard ground what the
//   boots brought along, V3Steps.C_...), z how much of the ground round the boot is stirred (0..1), w seconds old
// Each kind has its own size, softness and stirred patch: ash a big soft hole, salt a broken plate, grass laid flat ...
const float PRINT_SOFT[10] = float[10](0.44, 0.18, 0.13, 0.62, 0.40, 0.45, 0.11, 0.20, 0.08, 0.20);
const float PRINT_SIZE[10] = float[10](1.0, 0.94, 0.96, 1.08, 0.96, 1.0, 1.04, 1.0, 0.94, 0.94);
vec4 trail_prints_at(vec2 xz, float damp, out float own, out vec4 who) {
	own = 0.0;
	who = vec4(0.0);
	float top_k = 0.0;
	vec4 o = vec4(0.0);
	if (trail_rect.z <= 0.0) {
		return o;
	}
	ivec2 sz = textureSize(trail_map, 0);
	float tx = trail_rect.z / float(sz.x);
	vec2 t = (xz - trail_rect.xy) / tx;
	ivec2 c0 = ivec2(floor(t));
	if (c0.x < 1 || c0.y < 1 || c0.x >= sz.x - 1 || c0.y >= sz.y - 1) {
		return o;
	}
	float fade = trail_fade(xz);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = c0 + ivec2(i, j);
			vec4 P = texelFetch(trail_prints, c, 0);
			if (P.a <= 0.2) {          // empty, or a tyre rut's texel (drawn by tyre_at)
				continue;
			}
			vec4 T = texelFetch(trail_map, c, 0);
			int code = int(P.a * 255.0 + 0.5);
			bool hoof = code < 96;
			int kd = hoof ? (code - 53) / 4 : ((code - 96) % 80) / 8;
			kd = clamp(kd, 0, 9);
			float age = trail_age(T.r);
			float ld = hoof ? 0.0 : float((code - 96) % 8);
			// (water a boot brought in dries within a minute, laid grass stands up again)
			float lasts = kd == 8 && ld > 5.5 && ld < 6.5 ? 1.0 - smoothstep(8.0, 40.0, age) : (kd == 5 ? 1.0 - smoothstep(25.0, 110.0, age) : 1.0 - smoothstep(110.0, 230.0, age));
			float st = min(T.g * 1.8, 1.0) * lasts * fade;
			if (st <= 0.0) {
				continue;
			}
			if (i == 0 && j == 0) {
				own = 1.0;
			}
			float a = P.b * 6.2831853;
			vec2 fw = vec2(cos(a), sin(a));
			float side = code >= 176 ? 1.0 : -1.0;
			vec2 rt = vec2(-fw.y, fw.x) * side;      // the sole's outer side (a left and a right boot are mirrored)
			vec2 d = xz - (trail_rect.xy + (vec2(c) + P.rg) * tx);
			vec2 l = vec2(dot(d, fw), dot(d, rt));
			if (dot(l, l) > 0.16) {
				continue;
			}
			float soft = mix(PRINT_SOFT[kd], 0.12, damp);
			// the ground stirred round the boot, its edge frayed in grains
			vec2 hq = floor(xz / 0.055);
			float gr = fract(sin(dot(hq - floor(hq / 512.0) * 512.0, vec2(41.31, 17.77))) * 24634.63);
			float hr = length((l - vec2(0.02, 0.0)) / (kd == 5 ? vec2(0.235, 0.135) : (kd == 2 ? vec2(0.185, 0.13) : (kd == 4 ? vec2(0.225, 0.155) : vec2(0.20, 0.145))))) * (hoof ? 2.2 : 1.0);
			float halo = (1.0 - smoothstep(0.45, 1.0, hr + (gr - 0.5) * 0.55)) * st;
			if (halo > top_k || top_k <= 0.0) {
				top_k = max(halo, 1e-4);
				who = vec4(float(kd), ld, halo, age);
			}
			l /= PRINT_SIZE[kd];
			vec3 m;
			if (hoof) {
				// an animal's cloven hoof: two small halves side by side
				vec3 h = boot_ell(vec2(l.x, abs(l.y)), vec2(0.0, 0.019), vec2(0.040, 0.016));
				m = h;
			} else {
				// heel and forefoot (the forefoot a little to the outside, like a real sole)
				vec3 h = boot_ell(l, vec2(-0.085, 0.0), vec2(0.058, 0.044));
				vec3 f = boot_ell(l, vec2(0.045, 0.008), vec2(0.098, 0.054));
				m = h.x < f.x ? h : f;
			}
			// pressed in: full inside, the wall slumps over soft..crisp
			float w0 = 1.0 - soft;
			float w1 = 1.0 + soft * 0.35;
			float e = clamp((m.x - w0) / (w1 - w0), 0.0, 1.0);
			float pin = 1.0 - e * e * (3.0 - 2.0 * e);
			float dpin = -6.0 * e * (1.0 - e) / (w1 - w0);
			// pushed up round it (most at the sides and past the toe, where the foot shoved the ground)
			float r0 = 1.0;
			float r1 = 1.35 + soft * 0.5;
			float u = clamp((m.x - r0) / (r1 - r0), 0.0, 1.0);
			float rim = sin(u * 3.14159) * step(0.0, m.x - r0);
			float drim = cos(u * 3.14159) * 3.14159 / (r1 - r0) * step(0.0, m.x - r0) * step(m.x, r1);
			float toe = 0.3 + 0.7 * smoothstep(-0.05, 0.14, l.x);
			rim *= toe;
			drim *= toe;
			vec2 gl = m.yz * (-dpin + drim * 0.45);    // slope in the sole's frame (height = -pin + 0.45 rim)
			vec2 gw = fw * gl.x + rt * gl.y;
			o.x = max(o.x, pin * st);
			// loose ground kicked out past the toe: a spray of grains, more the softer the ground
			float kk = 0.0;
			if (l.x > 0.12 && l.x < 0.32 && abs(l.y) < 0.03 + (l.x - 0.12) * 0.45) {
				vec2 g = floor(xz / 0.06);
				float hh = fract(sin(dot(g, vec2(12.9898, 78.233))) * 43758.5453);
				kk = step(hh, soft * (kd == 8 ? 0.0 : 0.7 + 0.09 * ld) * (1.0 - smoothstep(0.14, 0.32, l.x))) * 0.8;
			}
			o.y = max(o.y, max(rim, kk) * st);
			o.zw += gw * st;
		}
	}
	return o;
}

float px_hash(vec2 p) {
	// (12-29: kilometres out the sine's number grew past what a phone holds and the speckle broke up. Past 16384, which
	// nothing in the valley reaches, the pattern starts over; the valley's own stays pixel for pixel what it was)
	p -= step(16384.0, max(abs(p.x), abs(p.y))) * floor(p / 4096.0 + 0.5) * 4096.0;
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

// which still lamps this spot sees (shadow_lamps.gdshader), all four at once
vec4 lamp_mask(vec3 p) {
	vec2 muv = (p.xz - hf_mask_rect.xy) / hf_mask_rect.z;
	if (hf_mask_on.x < 0.5 || abs(hf_mask_on.w - 1.0) > 0.5 || min(min(muv.x, muv.y), min(1.0 - muv.x, 1.0 - muv.y)) < 0.003) {
		return vec4(1.0);
	}
	return texture(hf_mask, vec2(0.5 + 0.5 * muv.x, muv.y));
}

float lamp_seen(vec4 m, float k) {
	return k < 0.5 ? 1.0 : 0.03 + 0.97 * smoothstep(0.12, 0.88, dot(m, vec4(lessThan(abs(vec4(k) - vec4(1.0, 2.0, 3.0, 4.0)), vec4(0.5)))));
}

vec3 glow_light_m(vec3 wp, vec3 n, float t, vec4 see) {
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
			sum += glow_c[i].rgb * fall * ndl * fl * lamp_seen(see, glow_k[i]);
		}
	}
	return sum;
}

vec3 glow_light(vec3 wp, vec3 n, float t) {
	return glow_light_m(wp, n, t, lamp_mask(wp));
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
	if (px_rich.x > 0.5) {
		float m = max(c.r, max(c.g, c.b));       // a lamp's pool keeps its warm colour at night instead of running into white
		float over = max(m - 0.60, 0.0) * px_rich.y;
		c *= (m - over + over / (1.0 + over * 1.5)) / max(m, 1e-3);
		c *= mix(vec3(1.0), vec3(1.0, 0.90, 0.74), clamp(over * 1.6, 0.0, 1.0));
		vec3 hi = max(c - 0.66, vec3(0.0));      // bright sand keeps its colours and its detail (it ran into flat orange before)
		c = min(c, vec3(0.66)) + hi / (1.0 + hi * 1.35);
	}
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
	vec2 dir = vec2(0.92490906, 0.38018842);      // 0.39 rad
	if (hf_mode < 0.5) {
		return 1.0;
	}
	vec2 uv = (p.xz - hf_rect.xy) / hf_rect.z;
	if (uv.x < 0.01 || uv.y < 0.01 || uv.x > 0.99 || uv.y > 0.99) {
		return 1.0;
	}
	float occ = 0.0;
	for (int i = 0; i < 8; i++) {
		float rad = (i & 1) == 0 ? 1.1 : 2.6;
		vec2 q = p.xz + dir * rad;
		dir = vec2(dir.x - dir.y, dir.x + dir.y) * 0.70710678;      // an eighth of a turn on
		float h = hf_dec(texture(hf_top, (q - hf_rect.xy) / hf_rect.z).rg);
		occ += clamp((h - p.y - 0.2) / (rad * 1.3), 0.0, 1.0);
	}
	if (px_rich.x > 0.5) {
		// a tight dark line right where things meet the ground, and the wider pool back at half its old strength
		float near = 0.0;
		for (int i = 0; i < 6; i++) {
			vec2 q = p.xz + dir * (i < 3 ? 0.28 : 0.55);
			dir = vec2(dir.x * 0.5 - dir.y * 0.8660254, dir.x * 0.8660254 + dir.y * 0.5);
			near += clamp((hf_dec(texture(hf_top, (q - hf_rect.xy) / hf_rect.z).rg) - p.y - 0.12) / 0.5, 0.0, 1.0);
		}
		return (1.0 - clamp(occ / 8.0, 0.0, 1.0) * 0.30) * (1.0 - clamp(near / 6.0, 0.0, 1.0) * 0.40);
	}
	return 1.0 - clamp(occ / 8.0, 0.0, 1.0) * 0.65 * (1.0 - 0.7 * px_clean.y);
}

