// Halden Flats ground: the paved apron with the 66 m landing ring (as before), and around it the desert
// from the biome kit palette: sand, salt crust, gravel, red soil, pale bleach, dry wash bed.
// Vertex colour = masks painted by halden.gd (r wash bed, g gravel, b crust, a road).
// Weather on top of the clean base: wet darkening, puddles in low spots, rain rings, sand blowing over the ground.
shader_type spatial;
render_mode unshaded, world_vertex_coords;

#define MASK_ONE_TAP
#include "res://shaders/light_common.gdshaderinc"
#include "res://shaders/wx_common.gdshaderinc"
#include "res://shaders/far_cover.gdshaderinc"
#include "res://fx/shaders/fx_deform.gdshaderinc"      // deep-snow tracks (planet snow ground)

uniform vec4 paving : source_color = vec4(0.62, 0.6, 0.56, 1.0);
uniform vec4 pad : source_color = vec4(0.55, 0.54, 0.52, 1.0);
uniform vec4 ring_dark : source_color = vec4(0.3, 0.3, 0.3, 1.0);
uniform vec4 hazard : source_color = vec4(0.84, 0.66, 0.2, 1.0);
uniform vec4 c_sand : source_color = vec4(0.827, 0.647, 0.42, 1.0);
uniform vec4 c_crust : source_color = vec4(0.788, 0.604, 0.4, 1.0);
uniform vec4 c_gravel : source_color = vec4(0.647, 0.518, 0.4, 1.0);
uniform vec4 c_soil : source_color = vec4(0.604, 0.373, 0.243, 1.0);
uniform vec4 c_bleach : source_color = vec4(0.878, 0.788, 0.635, 1.0);
uniform vec4 c_bed : source_color = vec4(0.718, 0.463, 0.314, 1.0);
uniform float ring_radius = 33.0;
uniform float apron_half = 52.5;
// the seep pond's bank (only on the pond's ground patch): baked map (r water depth, g metres out from the shore)
// over the rectangle x0, z0, size; w = water level
uniform sampler2D pond_map : filter_linear, repeat_disable;
uniform vec4 pond_rect = vec4(0.0);

// plants melted into the ground (performance round 1): below ~3 render px a plant group stops drawing and its
// painted mean colour is laid into the ground here instead (foliage.gd bakes the cover map from the scatter)
uniform sampler2D cover_map : filter_linear, repeat_disable;    // rgb = mean plant paint (linear), a = cover
uniform sampler2D cover_size : filter_linear, repeat_disable;   // r = typical plant size / 4 m
uniform vec4 cover_rect = vec4(-320.0, -320.0, 640.0, 0.0);     // x0, z0, size, on
global uniform vec4 lod_px;
#include "res://shaders/ground_detail.gdshaderinc"   // the terrain library: ground detail layers

varying vec3 wp;
varying vec3 wn;
varying vec4 mk;
varying vec3 bt;
varying float dryv;
// generated planet chunks (world/planet): UV, UV2.x = the biome's ground colour r, g, b (display values), use_bt = 1
uniform float use_bt = 0.0;
uniform float shore_y = -1.0e9;   // local y of the lake surface (planet ground): the shore sand band sits just above it
uniform float veg_on = 0.0;      // coarse chunks only: painted bushes where no 3D plants stand (far_cover.gdshaderinc)

void vertex() {
	wp = VERTEX;
	wn = NORMAL;
	mk = COLOR;
	bt = pow(vec3(UV.x, UV.y, UV2.x), vec3(2.2));
	dryv = UV2.y;
}

float line(float v, float w) {
	float fw = fwidth(v);
	return 1.0 - smoothstep(w - fw, w + fw, abs(v));
}

void fragment() {
	vec2 p = wp.xz;
	float r = length(p);
	float n1 = wx_noise(p * 0.035);
	float n2 = wx_noise(p * 0.13 + 11.0);
	float n3 = wx_noise(p * 0.9 + 5.0);
	float n4 = mix(0.5, wx_noise(p * 3.7), g_lod(0.27));      // (fades to its mean when its 27 cm grain is under a few pixels)
	float big = n1 * 0.6 + n2 * 0.3 + n3 * 0.1;
	float bed = use_bt > 0.5 ? 0.0 : mk.r;
	float grav = mk.g;
	float crust = mk.b;
	float relief = 0.0;          // height (m) the library layers add, turned into a bumped normal below
	float road = use_bt > 0.5 ? 0.0 : mk.a;     // planet ground carries the real-crater shade in alpha instead
	vec3 nrm = normalize(wn);
	// ---- desert
	vec3 col = mix(c_sand.rgb, c_bleach.rgb, smoothstep(0.5, 0.8, n1) * 0.55);
	col = mix(col, c_soil.rgb, smoothstep(0.45, 0.9, n2 * 0.5 + n1 * 0.5) * 0.3);
	col = mix(col, c_crust.rgb * 1.04, crust * smoothstep(0.25, 0.6, n2 + 0.15));
	col = mix(col, c_gravel.rgb, clamp(grav * (0.5 + 0.9 * n3), 0.0, 1.0));
	col = mix(col, c_bed.rgb, clamp(bed * 1.25 - 0.1 + (n3 - 0.5) * 0.4, 0.0, 1.0));
	col = mix(col, c_gravel.rgb * 0.92, road * 0.75);
	if (use_bt > 0.5) {
		// the biome's own ground colour, keeping this shader's mask shading (gravel, crust, noise) as light and dark
		vec3 lw = vec3(0.299, 0.587, 0.114);
		col = bt * clamp(dot(col, lw) / dot(c_sand.rgb, lw), 0.35, 1.5);
	}
	vec2 wd = normalize(vec2(0.9, 0.44));
	float open_sand = (1.0 - grav) * (1.0 - bed) * (1.0 - road);
	float along = dot(p, wd) + 1.6 * wx_noise(p * 0.22);
	float rip = mix(0.5, sin(along * 8.0) * 0.5 + 0.5, g_lod(0.785));
	col *= 1.0 - 0.075 * rip * open_sand * smoothstep(0.3, 0.6, n2);
	relief += 0.035 * rip * open_sand * smoothstep(0.3, 0.6, n2);      // sand ripples stand up a few cm
	float cr = abs(wx_noise(p * 1.6 + 3.0) - 0.5);
	float crack = g_band(cr, 0.015, 0.015, g_mpp() * 1.6 * 1.4) * max(crust * 0.65, bed * 0.55);
	col = mix(col, col * 0.6, crack);
	vec2 pc = floor(p * 6.0);
	float pk = wx_hash(pc);
	float peb = step(0.95 - 0.14 * grav - 0.08 * bed, pk) * g_band(length(fract(p * 6.0) - 0.5), 0.31, 0.11, g_mpp() * 6.0);
	col = mix(col, col * mix(0.62, 1.22, wx_hash(pc + 3.0)), peb * (0.35 + 0.6 * grav));
	col *= 0.94 + 0.12 * n4;
	// ---- terrain library layers (generated planet ground only; Halden keeps its hand-set look)
	if (use_bt > 0.5) {
		float flat_p = smoothstep(0.93, 0.99, nrm.y);
		float basin = smoothstep(0.4, 0.75, n2 * 0.6 + n1 * 0.4);
		col = g_plates(col, p, floor(dryv) / 15.0, flat_p, crust, basin, relief);
		col = g_gully(col, p, nrm, floor(dryv) / 15.0, relief);
		col = g_scree(col, p, nrm, grav, relief);
		col = g_stones(col, p, grav, smoothstep(0.96, 0.85, nrm.y), relief);
		float lum_b = dot(bt, vec3(0.299, 0.587, 0.114));
		col = g_forest_floor(col, p, smoothstep(0.65, 0.95, 1.0 - floor(dryv) / 15.0) * step(lum_b, 0.5), nrm, relief);
		float yi = floor(dryv);
		float cold_k = clamp((dryv - yi) / 0.99, 0.0, 1.0);
		float dry_k = yi / 15.0;
		float cshade = clamp((mk.a - 0.5) * 2.0, -1.0, 1.0);      // real crater: dark floor, lit rim
		col *= 1.0 + 0.28 * cshade;
		col = g_tundra(col, p, cold_k, nrm, relief);
		col = g_snow(col, p, dot(bt, vec3(0.299, 0.587, 0.114)), relief);
		col = g_craters(col, p, max(cold_k, mk.r) * flat_p, relief);
		col = g_lava_rock(col, p, mk.r, nrm, relief);
		col = g_shore(col, p, wp.y, shore_y, relief);
	}
	// tyre ruts on the road
	float rut = road * (line(fract(mk.a * 3.0) - 0.5, 0.02));
	col *= 1.0 - 0.0 * rut;
	// ---- paved apron + landing ring (flat)
	float edge = apron_half - max(abs(p.x), abs(p.y));
	if (edge > 0.0) {
		vec2 cell = floor(p / 3.0);
		vec2 f = fract(p / 3.0);
		vec3 slab = paving.rgb * (0.975 + 0.035 * wx_hash(cell)) * (0.95 + 0.08 * big);
		float joint = max(line(f.x, 0.012), line(f.y, 0.012));
		slab = mix(slab, slab * 0.8, joint);
		slab *= 1.0 - 0.10 * smoothstep(0.55, 0.8, wx_noise(p * 0.08 + 7.0));
		slab = mix(slab, ring_dark.rgb * 1.4, step(edge, 0.5));
		if (r < ring_radius + 2.5) {
			vec3 inner = pad.rgb * (0.95 + 0.06 * big);
			inner = mix(inner, inner * 0.84, line(r - (ring_radius - 6.0), 0.12));
			inner = mix(inner, inner * 0.84, line(r - 6.0, 0.12));
			slab = r < ring_radius ? inner : slab;
			if (use_bt > 0.5 && r < ring_radius) {
				slab = g_pad_wear(slab, p, ring_radius);
			}
			float band = step(ring_radius, r) * step(r, ring_radius + 2.5);
			float ang = atan(p.y, p.x) * ring_radius;
			float stripe = step(0.5, fract(ang / 2.4));
			float hz = step(ring_radius + 0.7, r) * step(r, ring_radius + 1.6);
			vec3 bandc = mix(ring_dark.rgb, mix(ring_dark.rgb * 0.6, hazard.rgb, stripe), hz);
			slab = mix(slab, bandc, band);
		}
		// sand drifts onto the paving from the windward edges
		float dv = wx_noise(p * 0.16 + 23.0) * 0.55 + (1.0 - smoothstep(0.0, 11.0, edge)) * 0.8;
		float drift = smoothstep(0.78, 1.05, dv);
		if (fx_style > 0.5) {       // painted: flat drift shapes with a crisp wandering edge, a thinner skin in front
			dv += (wx_noise(p * 0.9 + 5.0) - 0.5) * 0.06;
			drift = wx_step(0.86, dv) * 0.55 + wx_step(0.97, dv) * 0.45;
		}
		col = mix(slab, col, drift * 0.8);
		crust = 0.0;
		open_sand = drift;
	}
	// ---- weather layers (additive on the clean base)
	float wet = wx_b.x;
	float flat_k = smoothstep(0.985, 0.999, nrm.y);
	float low = smoothstep(0.66, 0.76, wx_noise(p * 0.06 + 31.0) * 0.7 + wx_noise(p * 0.21 + 9.0) * 0.3 + bed * 0.12);
	float puddle = low * flat_k * smoothstep(0.45, 0.9, wet);
	col *= 1.0 - (0.26 + 0.08 * n3) * wet;
	vec3 water = mix(col * 0.6, sky_color.rgb * 0.8, 0.5);
	// rain rings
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
			float ring = g_band(abs(d - t * 0.38), 0.0175, 0.0175, g_mpp() * (1.7 + float(i) * 0.9)) * (1.0 - t) * step(h1, rain * 1.2);
			rings = max(rings, ring);
		}
	}
	col = mix(col, water, puddle * 0.85);
	col += vec3(0.5, 0.55, 0.62) * rings * (0.10 + 0.35 * puddle) * smoothstep(0.1, 0.5, wet + rain);
	// sand blowing over the ground in strong wind (dry ground only)
	float s = wind_vec.z;
	vec2 d2 = wind_vec.xy;
	vec2 q2 = vec2(dot(p, d2), dot(p, vec2(-d2.y, d2.x)));
	float streak = wx_noise(vec2(q2.x * 0.05 - wind_vec.w * 2.2, q2.y * 0.8)) * 0.65 + wx_noise(vec2(q2.x * 0.13 - wind_vec.w * 3.6, q2.y * 2.1)) * 0.35;
	float st = smoothstep(0.56, 0.85, streak) * smoothstep(0.38, 0.85, s) * (1.0 - wet);
	if (fx_style > 0.5) {       // painted: crisp ribbons of moving sand, a lighter core, not soft smears
		float sv = streak + (fx_style < 1.5 ? (wx_noise(vec2(q2.x * 0.6, q2.y * 6.0)) - 0.5) * 0.1 : 0.0);
		st = (wx_step(0.64, sv) * 0.6 + wx_step(0.74, sv) * 0.4) * smoothstep(0.38, 0.85, s) * (1.0 - wet);
	}
	col = mix(col, c_bleach.rgb * 1.03, st * 0.55);
	// ---- pond bank: damp sand darkening down to the water in flat painted bands, a pale mineral line where the
	// water stood higher, glossy dark silt right at the waterline (the water itself cuts the shore)
	if (pond_rect.z > 0.0) {
		vec2 puv = (p - pond_rect.xy) / pond_rect.z;
		if (puv.x > 0.0 && puv.y > 0.0 && puv.x < 1.0 && puv.y < 1.0) {
			float out_m = texture(pond_map, puv).g + (wx_noise(p * 0.9) - 0.5) * 0.5 + (wx_noise(p * 3.3 + 2.0) - 0.5) * 0.15;
			float damp = 1.0 - wx_step(1.5, out_m);
			float silt = 1.0 - wx_step(0.4, out_m);
			float salt = (wx_step(0.85, out_m) - wx_step(1.0, out_m)) * smoothstep(0.35, 0.6, wx_noise(p * 0.8 + 3.0));
			col = mix(col, col * vec3(0.8, 0.77, 0.74), damp * 0.8);
			col = mix(col, vec3(0.38, 0.31, 0.23) * (0.92 + 0.12 * n3), silt * 0.88);
			col = mix(col, c_bleach.rgb * 1.06, salt * 0.55);
		}
	}
	if (cover_rect.w > 0.5 && lod_px.w > 0.5) {
		vec2 cuv = (p - cover_rect.xy) / cover_rect.z;
		vec4 cv = texture(cover_map, cuv);
		float px = texture(cover_size, cuv).r * 4.0 * lod_px.x;
		float melt = 1.0 - smoothstep(lod_px.z * 0.7, lod_px.z * 1.15, px);
		col = mix(col, cv.rgb, cv.a * melt);
	}
	if (veg_on > 0.5 && use_bt > 0.5) {
		col = far_veg(p, col, pow(bt, vec3(1.0 / 2.2)), lod_px.x);
	}
	// bumped normal from the library's relief (screen-space derivatives of the height, so it costs two instructions per pixel)
	vec3 nrm_l = nrm;
	if (use_bt > 0.5) {
		vec3 dpx = dFdx(wp) + nrm * dFdx(relief);
		vec3 dpy = dFdy(wp) + nrm * dFdy(relief);
		vec3 nb = normalize(cross(dpx, dpy));
		nb = dot(nb, nrm) < 0.0 ? -nb : nb;
		nrm_l = normalize(mix(nrm, nb, 0.7 * g_lod(1.0)));      // far out the bumps are under a pixel: their lighting only sparkled
	}
	float vis = sun_visibility(wp, nrm_l, FRAGCOORD.xy);
	vec3 lit_c = paint_light(col, nrm_l, vis);
	vec3 outc = lit_c;
	// pale ground (snow): the tracks, the cleared path and the banks he has made, carved into the fx depth map
	if (use_bt > 0.5 && dot(bt, vec3(0.299, 0.587, 0.114)) > 0.6) {
		vec3 dcol;
		vec3 lit_s = mix(lit_c, lit_c * vec3(0.86, 0.92, 1.08), (1.0 - vis) * 0.6);
		if (fx_deform_paint(wp, lit_s, min(paint_light(col, nrm_l, 0.0), lit_s * vec3(0.76, 0.81, 0.93)), vec3(0.78, 0.85, 1.0), INV_VIEW_MATRIX, dcol)) {
			outc = dcol;
		}
	}
	ALBEDO = outc + col * lamp_light(wp, nrm);
}
