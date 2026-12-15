// Tarrow Vale ground (forest round 1, greybox paint in the game's painted look): needle litter and moss under the
// firs, meadow grass in the open, wet dark banks and silt at the water, grey gravel bars, granite where the slope is
// too steep to hold soil, tawny alpine grass and scree above the treeline, snow above the snow line (patchy at its
// edge, blue in shade), and the landing terrace: compacted gravel with the Brask's 66 m ring.
// Vertex colour = masks painted by forest.gd: r wet ground, g gravel, b snow cover, a meadow (else forest floor).
// Weather on top: wet darkening, puddles, rain rings. Deep snow shows carved tracks (fx_deform).
shader_type spatial;
render_mode unshaded, world_vertex_coords;

#define MASK_ONE_TAP
#include "res://shaders/light_common.gdshaderinc"
#include "res://shaders/wx_common.gdshaderinc"
#include "res://fx/shaders/fx_deform.gdshaderinc"

uniform float treeline = 90.0;
uniform float snowline = 120.0;
uniform vec4 c_litter : source_color = vec4(0.36, 0.29, 0.21, 1.0);
uniform vec4 c_moss : source_color = vec4(0.31, 0.37, 0.22, 1.0);
uniform vec4 c_meadow : source_color = vec4(0.5, 0.55, 0.3, 1.0);
uniform vec4 c_meadow2 : source_color = vec4(0.6, 0.6, 0.36, 1.0);
uniform float contour_k = 1.0;   // approved by Grigor 2026-12-14 06:15Z. Faint height lines: every 10 m, slightly stronger every 50 m (Grigor 2026-12-14)
uniform vec4 c_alpine : source_color = vec4(0.5, 0.56, 0.4, 1.0);
uniform vec4 c_rock : source_color = vec4(0.53, 0.53, 0.52, 1.0);
uniform vec4 c_rock_dark : source_color = vec4(0.36, 0.37, 0.38, 1.0);
uniform vec4 c_gravel : source_color = vec4(0.62, 0.6, 0.55, 1.0);
uniform vec4 c_silt : source_color = vec4(0.3, 0.27, 0.22, 1.0);
uniform vec4 c_snow : source_color = vec4(0.93, 0.95, 0.98, 1.0);
uniform vec4 ring_dark : source_color = vec4(0.32, 0.32, 0.31, 1.0);
uniform vec4 hazard : source_color = vec4(0.84, 0.66, 0.2, 1.0);
uniform float ring_radius = 33.0;
uniform float apron_half = 52.5;

// plants melted into the ground (performance round 1): the foliage bakes their mean colour into the cover map
uniform sampler2D cover_map : filter_linear, repeat_disable;
uniform sampler2D cover_size : filter_linear, repeat_disable;
uniform vec4 cover_rect = vec4(-320.0, -320.0, 640.0, 0.0);
global uniform vec4 lod_px;

varying vec3 wp;
varying vec3 wn;
varying vec4 mk;
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec4 mask_rect = vec4(0.0, 0.0, 2.0, 0.0);   // x0, z0, node step, nodes (0 = use the vertex colours)

void vertex() {
	wp = VERTEX;
	wn = NORMAL;
	mk = COLOR;
}

float line(float v, float w) {
	float fw = fwidth(v);
	return 1.0 - smoothstep(w - fw, w + fw, abs(v));
}

void fragment() {
	vec2 p = wp.xz;
	float n1 = wx_noise(p * 0.03);
	float n2 = wx_noise(p * 0.12 + 11.0);
	float n3 = wx_noise(p * 0.8 + 5.0);
	float n4 = wx_noise(p * 3.1);
	vec3 nrm = normalize(wn);
	vec4 m4 = mk;
	if (mask_rect.w > 0.5) {
		m4 = texture(mask_tex, ((wp.xz - mask_rect.xy) / mask_rect.z + 0.5) / mask_rect.w);
	}
	float wet = m4.r;
	float grav = m4.g;
	float snow = m4.b;
	float meadow = m4.a;
	// ---- forest floor: needles, moss in drifts, darker under the crowns
	vec3 col = mix(c_litter.rgb, c_moss.rgb, smoothstep(0.35, 0.7, n2 * 0.7 + n3 * 0.3));
	col *= 0.9 + 0.12 * n1;
	// ---- meadow: grass in flat painted patches with a crisp wandering edge
	vec3 mead = mix(c_meadow.rgb, c_meadow2.rgb, wx_step(0.62, n2 + (n3 - 0.5) * 0.12) * 0.6);
	float mk_m = wx_step(0.5, meadow + (n3 - 0.5) * 0.25);
	col = mix(col, mead, mk_m);
	// ---- above the treeline: tawny alpine grass and scree
	float alp = smoothstep(treeline - 6.0, treeline + 10.0, wp.y + (n1 - 0.5) * 10.0);
	vec3 alpc = mix(c_alpine.rgb, c_meadow2.rgb * 0.92, wx_step(0.6, n3 + (n1 - 0.5) * 0.2) * 0.55);
	alpc = mix(alpc, c_rock.rgb * 0.95, wx_step(0.68, n2) * 0.75);
	col = mix(col, alpc, alp * 0.9);
	// ---- rock where it is too steep for soil: grey granite with dark cracks and ledges
	float steep = 1.0 - smoothstep(0.66, 0.8, nrm.y + (n3 - 0.5) * 0.08);
	vec3 rock = mix(c_rock.rgb, c_rock_dark.rgb, smoothstep(0.45, 0.8, n2) * 0.6);
	// flat granite planes plus short broken cracks down the fall line (no long wavy lines: they read as map contours)
	rock = mix(rock, rock * 1.1, wx_step(0.55, wx_noise(vec2(p.x + wp.y, p.y - wp.y) * 0.18 + 7.0)) * 0.6);
	vec2 cc = vec2(p.x * 0.45 + p.y * 0.2, wp.y * 0.28);
	vec2 ci = floor(cc);
	vec2 cf = fract(cc) - 0.5;
	float ch = wx_hash(ci + 11.0);
	float cd = abs(cf.x + cf.y * (wx_hash(ci + 5.0) - 0.5) * 0.8 + (ch - 0.5) * 0.5);
	float crack = step(0.8, ch) * (1.0 - smoothstep(0.02, 0.05, cd)) * (1.0 - smoothstep(0.15, 0.35, abs(cf.y)));
	// ledges: short level shelves, a lit lip over a dark underside
	float lh = wx_hash(ci + 23.0);
	float ledge = step(0.7, lh) * (1.0 - smoothstep(0.25, 0.4, abs(cf.x + (lh - 0.85) * 0.6)));
	rock = mix(rock, c_rock_dark.rgb * 0.75, crack * 0.5);
	rock = mix(rock, rock * 1.14, ledge * (1.0 - smoothstep(0.0, 0.05, abs(cf.y - 0.05))));
	rock = mix(rock, c_rock_dark.rgb * 0.85, ledge * (1.0 - smoothstep(0.0, 0.06, abs(cf.y + 0.04))) * 0.6);
	col = mix(col, rock, wx_step(0.5, steep));
	// ---- gravel bars and the landing terrace
	vec2 pc = floor(p * 5.0);
	float peb = wx_hash(pc);
	vec3 gcol = c_gravel.rgb * (0.9 + 0.16 * n3);
	gcol = mix(gcol, gcol * mix(0.7, 1.18, wx_hash(pc + 3.0)), step(0.72, peb) * (1.0 - smoothstep(0.22, 0.42, length(fract(p * 5.0) - 0.5))));
	col = mix(col, gcol, wx_step(0.5, grav + (n3 - 0.5) * 0.2));
	// ---- wet banks: darker, then glossy silt right at the water
	col = mix(col, col * vec3(0.72, 0.72, 0.7), wx_step(0.35, wet + (n3 - 0.5) * 0.15) * 0.9);
	col = mix(col, c_silt.rgb * (0.92 + 0.12 * n3), wx_step(0.82, wet + (n4 - 0.5) * 0.1) * 0.85);
	// ---- the landing terrace: compacted gravel, the 66 m ring and its hazard band
	float edge = apron_half - max(abs(p.x), abs(p.y));
	if (edge > 0.0) {
		float r = length(p);
		vec3 pad = c_gravel.rgb * 0.92 * (0.95 + 0.08 * n1);
		pad = mix(pad, pad * mix(0.8, 1.12, wx_hash(floor(p * 4.0))), step(0.8, wx_hash(floor(p * 4.0) + 7.0)) * 0.5);
		pad = mix(pad, ring_dark.rgb * 1.3, step(edge, 0.5));
		if (r < ring_radius + 2.5) {
			pad = mix(pad, pad * 0.86, line(r - (ring_radius - 6.0), 0.12));
			pad = mix(pad, pad * 0.86, line(r - 6.0, 0.12));
			float band = step(ring_radius, r) * step(r, ring_radius + 2.5);
			float ang = atan(p.y, p.x) * ring_radius;
			float stripe = step(0.5, fract(ang / 2.4));
			float hz = step(ring_radius + 0.7, r) * step(r, ring_radius + 1.6);
			vec3 bandc = mix(ring_dark.rgb, mix(ring_dark.rgb * 0.6, hazard.rgb, stripe), hz);
			pad = mix(pad, bandc, band);
		}
		col = pad;
	}
	// ---- snow: flat white with a hand-drawn patchy edge, rock showing through on the steepest steps
	float sn = wx_step(0.5, snow + (n3 - 0.5) * 0.35 + (n4 - 0.5) * 0.12);
	sn *= 1.0 - wx_step(0.55, steep + (n2 - 0.5) * 0.3) * 0.75;
	// ---- weather on top (additive on the clean base)
	float wetw = wx_b.x;
	float flat_k = smoothstep(0.985, 0.999, nrm.y);
	float low = smoothstep(0.66, 0.76, wx_noise(p * 0.06 + 31.0) * 0.7 + wx_noise(p * 0.21 + 9.0) * 0.3 + wet * 0.2);
	float puddle = low * flat_k * smoothstep(0.45, 0.9, wetw) * (1.0 - sn);
	col *= 1.0 - (0.22 + 0.08 * n3) * wetw * (1.0 - sn);
	vec3 water = mix(col * 0.6, sky_color.rgb * 0.8, 0.5);
	float rain = wx_a.x;
	float rings = 0.0;
	if (rain > 0.02) {
		for (int i = 0; i < 2; i++) {
			vec2 q = p * (1.7 + float(i) * 0.9) + float(i) * 13.7;
			vec2 c = floor(q);
			float h1 = wx_hash(c + 0.5);
			float t = fract(TIME * (1.1 + h1 * 0.6) + h1 * 9.0);
			vec2 o = vec2(wx_hash(c + 1.7), wx_hash(c + 4.1)) * 0.6 + 0.2;
			float d = length(fract(q) - o);
			float ring = (1.0 - smoothstep(0.0, 0.035, abs(d - t * 0.38))) * (1.0 - t) * step(h1, rain * 1.2);
			rings = max(rings, ring);
		}
	}
	col = mix(col, water, puddle * 0.85);
	col += vec3(0.5, 0.55, 0.62) * rings * (0.1 + 0.35 * puddle) * smoothstep(0.1, 0.5, wetw + rain) * (1.0 - sn);
	if (cover_rect.w > 0.5 && lod_px.w > 0.5) {
		vec2 cuv = (p - cover_rect.xy) / cover_rect.z;
		vec4 cv = texture(cover_map, cuv);
		float px = texture(cover_size, cuv).r * 4.0 * lod_px.x;
		float melt = 1.0 - smoothstep(lod_px.z * 0.7, lod_px.z * 1.15, px);
		col = mix(col, cv.rgb, cv.a * melt * (1.0 - sn));
	}
	// snow keeps its form: faces turned from the sky and hollows go a cool blue-grey, wind-packed patches a touch brighter
	vec3 snc = c_snow.rgb * (0.95 + 0.06 * wx_step(0.6, n2));
	snc = mix(snc, snc * vec3(0.8, 0.86, 0.96), (1.0 - smoothstep(0.55, 0.95, nrm.y)) * 0.9);
	col = mix(col, snc, sn);
	if (contour_k > 0.0) {
		// thin lines of equal height, a constant hair's width on screen; they fade where they would crowd (steep
		// ground seen from far out) and off the flat pad
		float fy = max(fwidth(wp.y), 1e-5);
		float d10 = abs(fract(wp.y / 10.0 + 0.5) - 0.5) * 10.0 / fy;
		float d50 = abs(fract(wp.y / 50.0 + 0.5) - 0.5) * 50.0 / fy;
		float l10 = 1.0 - smoothstep(0.35, 1.1, d10);
		float l50 = 1.0 - smoothstep(0.7, 1.6, d50);
		float room = smoothstep(5.0, 12.0, 10.0 / fy);
		float k = max(l10 * 0.1, l50 * 0.17) * room * contour_k * (1.0 - 0.35 * sn) * step(0.5, -edge);
		col *= 1.0 - k;
	}
	float vis = sun_visibility(wp, nrm, FRAGCOORD.xy);
	vec3 lit = paint_light(col, nrm, vis);
	if (sn > 0.5) {
		// snow in shade turns blue, not grey; deep snow shows the carved tracks
		lit = mix(lit, lit * vec3(0.86, 0.92, 1.08), (1.0 - vis) * 0.6);
		vec3 dcol;
		if (fx_deform_paint(wp, lit, min(paint_light(col, nrm, 0.0), lit * vec3(0.76, 0.81, 0.93)), vec3(0.78, 0.85, 1.0), INV_VIEW_MATRIX, dcol)) {
			lit = dcol;
		}
	}
	ALBEDO = lit;
}
