// Long grass that stands (12-30, Grigor: "I want grass to be higher and also move and sway with me walking through and
// the winds"). One draw: a grid of tufts laid over the view and pinned to the land (pixel/plants/grass.gd). Each tuft
// finds its own cell, reads whether grass grows there (grass_mask.png) and how high the ground is, and leans with the
// wind, whoever walks through, the rover and the ship's downwash. Its light is worked out once per tuft, not per pixel,
// so a screen full of it stays cheap. Drawn after the captain's ghost: his legs go behind it without a ghost showing.
// (light_common isn't included: its nine pictures and these would be more than a phone's 16)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_always;
#include "res://pixel/land.gdshaderinc"

uniform sampler2D mask : filter_linear, repeat_disable;       // R thick and tall, G green (0 straw)
uniform sampler2D col : filter_nearest, repeat_disable;       // the tufts' blades, light and dark (tufts.png)
uniform vec4 grid;            // first cell (across, up the screen), cells across, metres between tufts
uniform vec2 ax_r = vec2(0.70711, 0.70711);         // screen right and screen up, on the ground (x, z)
uniform vec2 ax_f = vec2(0.70711, -0.70711);
uniform vec4 tuft[24];        // rects (uv) of the tufts: 0..3 low, 4..7 tall; then the same with dots twice, and four times as big
uniform vec4 tuft_m[24];       // width, height (m), anchor from the bottom (0..1), unused
uniform float show = 1.0;     // 0..1: sinks away as the view gets wide (the painted grass takes over)
uniform float reach = 60.0;   // the grass sinks away at this distance from the focus, sideways
uniform vec2 focus;
uniform vec4 wind = vec4(1.0, 0.0, 0.4, 0.0);
uniform vec4 pushers[4];      // the ship's downwash
uniform vec4 grade = vec4(1.0);
uniform vec3 haze_col = vec3(0.8, 0.72, 0.6);
uniform vec4 cloud = vec4(0.0);
uniform vec4 glow_p[16];
uniform vec4 glow_c[16];
uniform int glow_n = 0;
uniform sampler2D land : filter_nearest, repeat_disable;      // the planet's ground round the view (grass_land.gdshader)
uniform vec4 land_at = vec4(0.0);                             // x, z of its corner, metres a cell, cells
uniform float land_base = 0.0;
uniform vec4 clear_at[4];     // spots kept clear (the parked ship and such): x, z, radius

global uniform vec3 sun_dir;
global uniform vec4 sun_color;
global uniform vec4 sky_color;
global uniform vec4 shade_color;
global uniform vec4 bounce_color;
global uniform sampler2D hf_mask;
global uniform vec4 hf_mask_on;
global uniform vec4 hf_mask_rect;
#include "res://shaders/tree_sway.gdshaderinc"
#include "res://pixel/plants/plants.gdshaderinc"
global uniform vec4 wi_t;
global uniform vec4 lamp_on;
global uniform vec4 lp0;
global uniform vec4 lp1;
global uniform vec4 lp2;
global uniform vec4 lp3;
global uniform vec4 ld0;
global uniform vec4 ld1;
global uniform vec4 ld2;
global uniform vec4 ld3;
global uniform vec4 lc0;
global uniform vec4 lc1;
global uniform vec4 lc2;
global uniform vec4 lc3;
global uniform sampler2D trail_map : filter_nearest, repeat_disable;
global uniform vec4 trail_rect;
global uniform vec4 trail_c;

varying flat vec4 rect;
varying flat vec3 tint;
varying flat vec3 light;      // what falls on this tuft (sun, sky, shade)
varying flat vec3 lamps;
varying float up;             // 0 root .. 1 tip
varying float far;
varying flat float root;      // how dark the foot is: dark where it stands thick, the ground's own light at the ragged edge
varying flat float calm;       // 0 close up .. 1 where a blade is thinner than a dot of the picture: light and dark blades come closer

// the planet's ground at a place: height, metres of water (pl_ground's x and w), and what grows in which colour
void land_read(vec2 xz, out vec2 hw, out vec4 grow) {
	vec2 t = clamp((xz - land_at.xy) / land_at.z - 0.5, vec2(0.0), vec2(land_at.w - 1.001));
	ivec2 i = ivec2(t);
	t -= vec2(i);
	vec4 w = vec4((1.0 - t.x) * (1.0 - t.y), t.x * (1.0 - t.y), (1.0 - t.x) * t.y, t.x * t.y);
	vec4 a = texelFetch(land, i, 0) * w.x + texelFetch(land, i + ivec2(1, 0), 0) * w.y
			+ texelFetch(land, i + ivec2(0, 1), 0) * w.z + texelFetch(land, i + ivec2(1, 1), 0) * w.w;
	hw = (a.rb * 65280.0 + a.ga * 255.0) / 65535.0 * vec2(256.0, 64.0) + vec2(land_base, -32.0);
	i.x += int(land_at.w);
	grow = texelFetch(land, i, 0) * w.x + texelFetch(land, i + ivec2(1, 0), 0) * w.y
			+ texelFetch(land, i + ivec2(0, 1), 0) * w.z + texelFetch(land, i + ivec2(1, 1), 0) * w.w;
}

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float n21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0)), f.x), f.y);
}

// run over or walked down (pixel_common trail_trample: change both)
float trample(vec2 xz) {
	vec2 uv = (xz - trail_rect.xy) / max(trail_rect.z, 0.001);
	if (trail_rect.z <= 0.0 || uv.x <= 0.0 || uv.y <= 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return 0.0;
	}
	vec4 t = textureLod(trail_map, uv, 0.0);
	float a = mod(trail_rect.w - t.b * 255.0 + 512.0, 256.0);
	return t.a * (1.0 - smoothstep(20.0, 95.0, a)) * step(a, 240.0) * (1.0 - smoothstep(trail_c.z, trail_c.w, distance(xz, trail_c.xy)));
}

vec3 torch(vec3 p, vec4 lp, vec4 ld, vec4 lc) {
	vec3 to = lp.xyz - p;
	float R = abs(lp.w);
	float d = length(to);
	if (d >= R || d < 0.01) {
		return vec3(0.0);
	}
	float cone = ld.w < -0.99 ? 1.0 : smoothstep(ld.w, lc.w, dot(-to / d, ld.xyz));
	return lc.rgb * cone * cone / (1.0 + max(d * d, 1.0) * 9.6 / (R * R)) * (1.0 - smoothstep(R * 0.7, R, d)) * 0.8;
}

void vertex() {
	POSITION = vec4(2.0, 2.0, 2.0, 1.0);          // (nothing grows here: all its corners in one point off the screen)
	float pxm = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	calm = smoothstep(0.03, 0.09, pxm);
	int nx = int(grid.z);
	vec2 cell = grid.xy + vec2(float(INSTANCE_ID % nx), float(INSTANCE_ID / nx));
	vec2 hc = mod(cell, 2048.0);
	float a = h21(hc);
	float b = h21(hc + 311.0);
	vec2 q = (cell + 0.5 + (vec2(a, b) - 0.5) * 0.9) * grid.w;
	vec2 xz = ax_r * q.x + ax_f * q.y;
	vec2 m = textureLod(mask, (xz - VAL.xy) / VAL.zw, 0.0).rg;
	// out on the planet each land has its own (PlanetRecipe "feel"), in the greens and straw of its ground
	vec4 own = vec4(0.0);
	vec2 pg = vec2(0.0);
	if (land_at.w > 0.0 && land_planet(xz) > 0.5) {
		land_read(xz, pg, own);
		m = vec2(own.a, 1.0);
		m.r *= step(pg.y, -0.2) * (pg.x + pg.y > PL_SEA + 0.1 ? 1.0 : smoothstep(2.0, 4.0, -pg.y));
		own.a = 1.0;
	}
	if (m.r > 0.05 && show > 0.01) {              // (most of the desert: nothing more to work out)
		float patchy = n21(mod(xz, 1024.0) / 2.6);
		float thick = m.r * 1.25 - mix(0.75, 0.45, m.g) * patchy;      // (dry grass stands in looser clumps)
		float c1 = h21(hc + 97.0);
		bool grows = thick > 0.06 && c1 < thick * mix(1.25, 2.2, m.g) + 0.1 && show > 0.01;
		float open_k = 1.0;
		for (int i = 0; i < 4; i++) {
			if (clear_at[i].z > 0.0) {
				open_k *= smoothstep(clear_at[i].z, clear_at[i].z + 1.5, distance(xz, clear_at[i].xy));
			}
		}
		float side = 1.0 - smoothstep(reach - 6.0, reach, abs(dot(xz - focus, ax_r)));
		float size = show * open_k * side * (1.0 - smoothstep(0.02, 0.3, wi_t.y));
		if (grows && size > 0.05) {
			int id = int(c1 * 977.0) % 4 + (thick > 0.35 ? 4 : 0);
			rect = tuft[id];
			root = mix(0.95, 0.5, smoothstep(0.1, 0.5, thick));
			id += pxm < 0.034 ? 0 : (pxm < 0.068 ? 8 : 16);       // (a dot of it is never much smaller than the screen's)
			vec4 tm = tuft_m[id];
			float stand = (0.72 + 0.5 * smoothstep(0.1, 0.9, thick)) * (0.82 + 0.36 * b) * size;
			float H = tm.y * stand;
			float W = tm.x * (0.9 + 0.25 * a) * min(1.0, size * 1.5);
			float down = trample(xz);
			H *= 1.0 - 0.62 * down;
			W *= 1.0 + 0.3 * down;
			vec3 base = vec3(xz.x, own.a > 0.0 ? pg.x : val_h(xz), xz.y);
			// what moves it
			vec3 push = plant_push(xz);
			vec2 L = push.xy * 1.1 + plant_wind(xz, tree_wind.w, b, wind, min(calm * 1.8, 1.0));
			L += vec2(sin(tree_wind.w * 21.0 + a * 40.0), cos(tree_wind.w * 18.0 + b * 40.0)) * push.z * 0.10;
			for (int i = 0; i < 4; i++) {
				vec2 d = xz - pushers[i].xy;
				float l = length(d);
				if (pushers[i].z > 0.0 && l < pushers[i].z) {
					float s = (1.0 - l / pushers[i].z) * pushers[i].w;
					L += d / max(l, 0.1) * s * (0.85 + 0.3 * sin(tree_wind.w * 17.0 + l * 1.7 + a * 6.0));
				}
			}
			float vy = VERTEX.y - tm.z;
			up = clamp(vy / (1.0 - tm.z), 0.0, 1.0);
			vec3 R = INV_VIEW_MATRIX[0].xyz;
			vec3 U = INV_VIEW_MATRIX[1].xyz;
			vec3 B = INV_VIEW_MATRIX[2].xyz;
			float flip = c1 * 57.0 - floor(c1 * 57.0) < 0.5 ? -1.0 : 1.0;
			vec3 wv = base + R * (VERTEX.x * W * flip) + U * (vy * H) + plant_move(L, up, H);
			wv += B * (max(-vy, 0.0) * H * 1.43 + 0.15);
			vec4 vp = VIEW_MATRIX * vec4(wv, 1.0);
			far = clamp((-vp.z - 40.0) / 900.0, 0.0, 1.0);
			POSITION = PROJECTION_MATRIX * vp;
			// colour: straw gold to meadow green, in soft patches, no two tufts quite alike
			float lush = n21(mod(xz, 1024.0) / 7.0 + 11.0);
			vec3 straw = mix(vec3(0.55, 0.43, 0.20), vec3(0.43, 0.37, 0.19), lush);
			vec3 green = mix(vec3(0.33, 0.44, 0.13), vec3(0.20, 0.34, 0.10), lush);
			tint = mix(straw, green, smoothstep(0.1, 0.8, m.g + (a - 0.5) * 0.22)) * (0.9 + 0.2 * mix(b, 0.5, 0.7 * calm));
			if (own.a > 0.0) {
				float dry = smoothstep(0.50, 0.80, n21(mod(xz, 1024.0) / 12.0 + 41.0));
				tint = own.rgb * mix(mix(vec3(0.76, 0.76, 0.60), vec3(0.55, 0.66, 0.46), lush), vec3(0.98, 0.84, 0.68), dry * 0.85) * (0.88 + 0.24 * mix(b, 0.5, 0.7 * calm));
			}
			// a lean shows: grass laid over by a gust or a boot turns its paler side up
			// (from afar that is what shows: broad pale bands rolling through the grass with the gusts)
			tint *= 1.0 + 0.30 * min(length(L), 1.0) - 0.12 * down + calm * min(wind.z, 1.0) * 0.36 * (wind_gust(xz, tree_wind.w, wind.xy) - 0.35);
			// light, once per tuft: the ground's still shade at its foot, clouds, sky
			float vis = 1.0;
			vec2 muv = (xz - hf_mask_rect.xy) / hf_mask_rect.z;
			if (hf_mask_on.x > 0.5 && muv.x > 0.002 && muv.y > 0.002 && muv.x < 0.998 && muv.y < 0.998) {
				muv = shade_at(muv);
				vis = textureLod(hf_mask, abs(hf_mask_on.w - 1.0) < 0.5 ? vec2(muv.x * 0.5, muv.y) : muv, 0.0).r;
			}
			if (cloud.z > 0.001) {
				vec2 p = (xz + cloud.xy) / 220.0;
				vis *= 1.0 - cloud.w * smoothstep(1.0 - cloud.z, 1.0 - cloud.z + 0.18, n21(p) * 0.65 + n21(p * 2.3 + 11.0) * 0.35);
			}
			vec3 amb = mix(bounce_color.rgb, sky_color.rgb, 0.92) * 0.54;
			light = (sun_color.rgb + amb) * mix(vec3(0.40, 0.44, 0.66), vec3(1.0), vis);
			lamps = vec3(0.0);
			vec3 lp = base + vec3(0.0, H * 0.6, 0.0);
			if (lamp_on.x > 0.5) { lamps += torch(lp, lp0, ld0, lc0); }
			if (lamp_on.x > 1.5) { lamps += torch(lp, lp1, ld1, lc1); }
			if (lamp_on.x > 2.5) { lamps += torch(lp, lp2, ld2, lc2); }
			if (lamp_on.x > 3.5) { lamps += torch(lp, lp3, ld3, lc3); }
			for (int i = 0; i < 16; i++) {
				if (i >= glow_n) {
					break;
				}
				float d = distance(glow_p[i].xyz, lp);
				float r = glow_p[i].w;
				if (d < r) {
					lamps += glow_c[i].rgb * 0.8 / (1.0 + d * d * 9.0 / (r * r)) * (1.0 - smoothstep(r * 0.6, r, d));
				}
			}
		}
	}
}

void fragment() {
	vec4 c = textureLod(col, rect.xy + vec2(UV.x, UV.y) * rect.zw, 0.0);
	if (c.a < 0.5) {
		discard;
	}
	// the tuft's own blades (light and dark from its picture), dark at the root where the blades stand close
	float l = dot(c.rgb, vec3(0.35, 0.55, 0.10));
	// (01-01, Grigor: "it flickers .. pixel by pixel": from afar single dark and light blades jumped from dot to dot)
	vec3 al = tint * mix(clamp(0.30 + l * 1.55, 0.35, 1.30), 1.10, 0.74 * calm) * mix(mix(root, 0.92, 0.8 * calm), 1.15, smoothstep(0.0, 0.8, up));
	vec3 o = al * light + al * lamps / (1.0 + 0.6 * max(max(lamps.r, lamps.g), lamps.b));
	// the picture's last steps, as everything else (pixel_common px_grade: change both)
	o *= grade.rgb;
	float g = dot(o, vec3(0.3, 0.59, 0.11));
	float gs = g * g * (3.0 - 2.0 * clamp(g, 0.0, 1.0));
	o *= mix(1.0, gs / max(g, 0.001), 0.45);
	o = mix(vec3(dot(o, vec3(0.3, 0.59, 0.11))), o, 1.06);
	ALBEDO = mix(o, haze_col, clamp(far * grade.w, 0.0, 0.85));
	ALPHA = 1.0;
}
