// Painted water for every WaterBody (mechanics/water): ponds, lakes, flooded caves (depth from the body's baked
// depth map) and rivers (vertex_depth: depth + flow ride on the ribbon's vertex colour, the sheen runs downstream).
// First made for the Halden seep pond, painted flat like the rest of the world (Grigor's rule: water is 2D, matter is painted):
// three flat tones by depth with a crisp wandering step between them (sandy shallows where the bed shows, green
// middle, dark deep), a pale lapping waterline, long light strokes of sky sheen, darker gust patches (cat's paws)
// that run downwind, and the shared effects lines on top (rings from steps and strokes, the wader's wake, rain
// rings) from fx_water.gdshaderinc. Opaque, so a wader is cut at the waterline and the line pass
// stays clean. Depth comes from the baked pond map (HaldenPond._bake): R = metres of water over the bed.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/light_common.gdshaderinc"
#include "res://shaders/wx_common.gdshaderinc"
#include "res://fx/shaders/fx_water.gdshaderinc"
#include "res://fx/shaders/fx_wash.gdshaderinc"

uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(0.0, 0.0, 30.0, 0.0);   // x0, z0, size (m), surface y
uniform vec2 pond_c = vec2(0.0);
uniform vec2 pond_u = vec2(1.0, 0.0);
// look (team pick 0 "seep", his call): 0 seep olive-green, 1 clear teal, 2 silty brown-green
uniform int palette = 0;
// rivers: COLOR.r = depth / 8 m, COLOR.gb = flow direction * 0.5 + 0.5, COLOR.a = flow speed / 4 m/s
uniform bool vertex_depth = false;

varying vec3 wp;
varying vec4 vflow;
varying vec2 vuv;                                  // rivers: metres along the channel, metres across it

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vflow = COLOR;
	vuv = UV;
}

vec3 pal(int i, int k) {
	// k: 0 shallow, 1 middle, 2 deep, 3 sheen
	if (i == 1) {
		vec3 c[4] = vec3[](vec3(0.62, 0.66, 0.52), vec3(0.30, 0.52, 0.52), vec3(0.15, 0.33, 0.38), vec3(0.72, 0.84, 0.86));
		return c[k];
	}
	if (i == 2) {
		vec3 c[4] = vec3[](vec3(0.62, 0.53, 0.37), vec3(0.42, 0.42, 0.29), vec3(0.26, 0.29, 0.22), vec3(0.70, 0.72, 0.64));
		return c[k];
	}
	vec3 c[4] = vec3[](vec3(0.60, 0.58, 0.40), vec3(0.36, 0.47, 0.36), vec3(0.20, 0.32, 0.30), vec3(0.70, 0.79, 0.76));
	return c[k];
}

// one layer of sky-sheen strokes: short tapered light strokes in cells along a1 (stroke length) and b1 (across).
// Each stroke lives on its own clock (Grigor 2026-12-14: the water should feel alive): it grows in, holds,
// shrinks away and rests a while, every stroke with its own period and phase, so the glints come and go.
float sheen_stroke(float a1, float b1, float t) {
	vec2 sk = vec2(floor(a1 / 3.2), floor(b1 / 0.75));
	if (wx_hash(sk + 5.0) >= 0.45) {
		return 0.0;
	}
	float per = mix(3.0, 7.5, wx_hash(sk + 9.1));
	float ph = fract(t / per + wx_hash(sk + 6.3));
	float life = smoothstep(0.0, 0.22, ph) * (1.0 - smoothstep(0.5, 0.75, ph));   // in, hold, out, then a rest
	if (life <= 0.001) {
		return 0.0;
	}
	float len = mix(0.5, 1.5, wx_hash(sk + 1.3)) * mix(0.45, 1.0, life);
	// it moves while it lives (Grigor 2026-12-15: lines should move a little, not only fade): a short drift along
	// its length over its life, a slow sideways sway, and a gentle bend travelling along it
	float hd = wx_hash(sk + 3.9);
	float drift = (ph - 0.35) * mix(0.35, 0.7, hd) * (hd < 0.5 ? -1.0 : 1.0);
	float sway = sin(t * mix(0.9, 1.6, wx_hash(sk + 8.2)) + hd * 6.28) * 0.05;
	float ca = (sk.x + 0.35 + 0.3 * wx_hash(sk + 2.7)) * 3.2 + drift;
	float cb = (sk.y + 0.3 + 0.4 * wx_hash(sk + 4.4)) * 0.75 + sway;
	float u_ = (a1 - ca) / len;
	cb += sin(u_ * 2.2 - t * 2.4 + hd * 9.0) * 0.025 * life;
	float wdt = 0.035 * (1.0 - u_ * u_);
	return life * step(abs(u_), 1.0) * (1.0 - smoothstep(wdt * 0.6, wdt, abs(b1 - cb)));
}

// Engine downwash on the water (2026-12-14 sketch): every pod's jet (fx_wash0..3: x, power, z, reach) works the
// surface under it. Soft (a ship high up): a dark ruffled patch whose roughness streams outward, and rings running
// out past it. Strong (hovering low): a pressed-flat dark dimple right under the jet, a ring of white churn round it,
// short pale dashes torn outward, rings racing away. Painted 2D marks only; the spray and mist are Fx particles.
// out: x = ruffle, y = dash, z = ring, w = churn; dim = the pressed dimple
vec4 wash_water(vec4 b, vec2 p, float t, inout float dim) {
	if (b.y <= 0.002) {
		return vec4(0.0);
	}
	vec2 q = p - b.xz;
	float dist = length(q) + 1e-3;
	float R = max(b.w, 1.0) * 1.5;                          // water carries the push further than dust
	float r = dist / R;
	if (r > 2.4) {
		return vec4(0.0);
	}
	float P = clamp(b.y, 0.0, 1.0);
	float a = atan(q.y, q.x);
	float arc = a * dist;                                   // metres along the circle
	// the gusts run outward in surges
	float surge = 0.75 + 0.25 * sin(t * 6.0 - dist * 0.9);
	float k = clamp(P * 2.6, 0.0, 1.0) * (1.0 - smoothstep(0.45, 1.25, r)) * surge;
	float g = wx_noise(vec2(a * 5.0, (dist - t * (3.0 + 6.0 * P)) * 0.35)) * 0.7 + wx_noise(vec2(a * 13.0, dist * 0.9 - t * 5.0)) * 0.3;
	float ruff = k * wx_step(0.62 - 0.35 * k, g);
	// short pale dashes in the rough water, pointing away from the jet and sliding out with it
	vec2 dir = q / dist;
	float spd = 3.0 + 8.0 * P;
	vec2 cs = vec2(1.1);
	vec2 pc = p - dir * fract(t * spd / 1.1) * 1.1;       // the dash field streams outward
	vec2 cell = floor(pc / cs);
	vec2 cc = (cell + 0.5 + 0.3 * (vec2(wx_hash(cell + 3.0), wx_hash(cell + 8.0)) - 0.5)) * cs;
	vec2 lo = pc - cc;
	float h = wx_hash(cell + 7.0);
	float along = dot(lo, dir);
	float across = dot(lo, vec2(-dir.y, dir.x));
	float len = mix(0.22, 0.45, wx_hash(cell + 1.7));
	float dash = (1.0 - smoothstep(0.02, 0.035, abs(across))) * (1.0 - smoothstep(len - 0.05, len, abs(along)));
	dash *= step(0.72 - 0.15 * P, h);
	// gusts: rough patches fanning out past the jet in surges, broken into sectors like squalls on a lake
	// (no drawn rings: Grigor 2026-12-14 found the long ring lines intrusive and unreal)
	float per = mix(9.0, 6.0, P);
	float fz = (dist - t * (3.0 + 5.0 * P)) / per;
	float fr = fract(fz);
	float fband = smoothstep(0.0, 0.12, fr) * (1.0 - smoothstep(0.3, 0.85, fr));
	float sector = wx_noise(vec2(a * 3.5 + floor(fz) * 2.3, floor(fz) * 1.7 + 0.5));
	float gz = clamp(P * 3.0, 0.0, 1.0) * smoothstep(0.3, 0.6, r) * (1.0 - smoothstep(0.95, 1.8, r));
	float g2 = wx_noise(vec2(a * 9.0, dist * 0.8 - t * 4.0)) * 0.6 + wx_noise(p * 0.9 + t * 0.3) * 0.4;
	float gust = fband * smoothstep(0.4, 0.62, sector) * gz * wx_step(0.42, g2);
	ruff = max(ruff, gust);
	float ring = 0.0;
	// strong: white churn round the jet, and the surface under it pressed flat and dark
	float strong = smoothstep(0.3, 0.75, P);
	float band = smoothstep(0.08, 0.16, r) * (1.0 - smoothstep(0.3, 0.55, r));
	float churn = strong * band * wx_step(0.48, wx_noise(vec2(a * 7.0, dist * 1.3 - t * 9.0)) * 0.7 + wx_noise(vec2(a * 17.0, dist * 3.0 - t * 14.0)) * 0.3);
	dim = max(dim, strong * (1.0 - smoothstep(0.07, 0.16, r)));
	return vec4(ruff, dash * step(0.5, ruff), ring, churn);
}

void fragment() {
	vec2 p = wp.xz;
	vec2 uv = (p - map_rect.xy) / map_rect.z;
	float d;
	vec2 fdir = vec2(0.0);
	float fspd = 0.0;
	if (vertex_depth) {
		d = vflow.r * 8.0;
		fdir = vflow.gb * 2.0 - 1.0;
		fspd = vflow.a * 4.0;
		if (d < 0.005) {
			discard;
		}
	} else {
		d = texture(depth_map, uv).r;
		if (d < -0.04 || uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
			discard;                       // dry ground: the terrain's own depth cuts the exact shoreline
		}
	}
	float t = fx_now;
	// flat tones with a hand-drawn step: the boundary wanders a little so it never reads as a contour line
	float wob = (wx_noise(p * 0.7) - 0.5) * 0.12 + (wx_noise(p * 2.3 + 4.0) - 0.5) * 0.05;
	float dd = d + wob;
	vec3 base = pal(palette, 0);
	base = mix(base, mix(pal(palette, 0), pal(palette, 1), 0.5), wx_step(0.16, dd));
	base = mix(base, pal(palette, 1), wx_step(0.38, dd));
	base = mix(base, pal(palette, 2), wx_step(1.0, dd));
	// sky sheen: a few short light strokes lying across the screen, tapered at both ends, drifting slowly, only
	// over deeper water (a painter's touch, not stripes)
	vec2 sc = vec2(0.7071, 0.7071);                   // screen-right on the ground
	vec2 sn = vec2(0.7071, -0.7071);                  // screen-up
	float stroke;
	if (vertex_depth && fspd > 0.02) {
		// running water: the strokes lie in the ribbon's own along/across metres (so they follow the bends and never
		// twist), and slide downstream in two crossfaded layers that restart every few seconds, so the slide never
		// shears where the speed changes along the river
		float T = 4.0;
		float ph0 = fract(t / T);
		float ph1 = fract(t / T + 0.5);
		float k0 = 1.0 - abs(2.0 * ph0 - 1.0);
		float s0 = sheen_stroke(vuv.x - max(fspd, 0.25) * T * ph0, vuv.y, t);
		float s1 = sheen_stroke(vuv.x - max(fspd, 0.25) * T * ph1 + 1.6, vuv.y + 0.37, t + 2.3);
		stroke = s0 * k0 + s1 * (1.0 - k0);
	} else {
		stroke = sheen_stroke(dot(p, sc) + t * 0.06, dot(p, sn), t);
	}
	base = mix(base, pal(palette, 3), stroke * 0.32 * max(smoothstep(0.5, 1.0, d), 0.8 * step(0.02, fspd)) * (1.0 - wx_b.z * 0.6));
	// cat's paws: gusts darken and roughen patches of the surface that run downwind
	vec2 wd = fx_wx.xy;
	float ws = clamp((fx_wx.z - 3.0) / 10.0, 0.0, 1.0);
	vec2 q = vec2(dot(p, vec2(-wd.y, wd.x)), dot(p, wd) - t * (1.2 + 3.0 * ws));
	float gust = wx_noise(q * vec2(0.22, 0.13)) * 0.7 + wx_noise(q * vec2(0.6, 0.4) + 9.0) * 0.3;
	float paw = wx_step(0.72 - 0.16 * ws, gust) * ws;
	base = mix(base, base * 0.82, paw * 0.8);
	// engine downwash (see wash_water)
	float dim = 0.0;
	vec4 ww = wash_water(fx_wash0, p, t, dim) + wash_water(fx_wash1, p, t, dim) + wash_water(fx_wash2, p, t, dim) + wash_water(fx_wash3, p, t, dim);
	ww = clamp(ww, 0.0, 1.0);
	base = mix(base, mix(base, pal(palette, 3), 0.36), ww.x);   // roughened water scatters the sky: a silvery patch
	base = mix(base, pal(palette, 2) * 0.8, dim * 0.85);
	// rain dulls the water towards the grey sky
	base = mix(base, base * 0.88 + vec3(0.04, 0.05, 0.06), wx_a.x * 0.6);
	float vis = sun_visibility(wp, vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	vec3 lit = paint_light(base, vec3(0.0, 1.0, 0.0), vis);
	vec3 col = fx_water_paint(p, base, lit);
	col = mix(col, mix(lit, vec3(0.93, 0.96, 0.97), 0.6), ww.y);
	col = mix(col, mix(lit, vec3(0.93, 0.96, 0.97), 0.65), ww.z * 0.85);
	col = mix(col, vec3(0.9, 0.94, 0.95), ww.w * 0.92);
	// waterline: a pale lapping line where the water meets the bank, breathing in and out, and a faint
	// second line a hand's width out
	vec2 rel = p - pond_c;
	float ang = vertex_depth ? dot(p, vec2(0.37, 0.61)) * 0.4 : atan(rel.y, rel.x);
	float lap = 0.025 + 0.012 * sin(t * 1.3 + ang * 6.0) + 0.006 * sin(t * 2.1 + ang * 15.0);
	float edge = fx_line(d - lap, 0.008);
	float edge2 = fx_line(d - lap - 0.07 - 0.02 * sin(t * 0.9 + ang * 4.0), 0.006) * 0.45 * smoothstep(0.35, 0.6, wx_noise(p * 1.4 + t * 0.1));
	col = mix(col, mix(lit, vec3(0.95, 0.96, 0.92), 0.7), clamp(edge + edge2, 0.0, 1.0) * (1.0 - fx_ice));
	ALBEDO = col;
}
