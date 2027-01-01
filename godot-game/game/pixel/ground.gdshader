// Pixel pivot: the ground, drawn flat-painted from the land's height picture (no textures): sand, dry wash, cracked
// clay, path, rock, forest floor and the creek's water, each a small palette with world-pinned stipple so it holds
// still under the pixel camera. Lit by the game's sun + height-buffer shadows, the moving lamps and the glow lamps;
// faint height lines every 10 m (darker every 50 m) fade out as the camera widens. A grid mesh that follows the camera
// is pushed up to the land's height in the vertex shader (one draw for everything near, one for the far ring).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"
#include "res://pixel/pixel_common.gdshaderinc"
#include "res://pixel/land.gdshaderinc"
#include "res://pixel/snow_ground.gdshaderinc"
#include "res://pixel/planet/sights_paint.gdshaderinc"
#include "res://pixel/planet/lava.gdshaderinc"

// 12-25: 1 grove, 0 glade (valley_scatter.grove_map). 01-01: it lies in the blue of the creeks' picture (smap 2, PlanetSights.set_grove):
// with a picture of its own this drawing read 17, and a phone refuses more than 16 (app/glcheck.m)
uniform float grove_thin = 0.0;       // 0 = no glades in the far canopy (link fthin=0)
uniform float far_canopy = 1.0;     // 12-24: the canopy past the height buffer's square, from the forest map (link farcano=0 = off)
uniform float sink = 0.0;            // the far ring sits a little lower so the near grid always wins
// the far ring's coarse cells (48 m+) bridge dips like the creek channel and stood above the real ground there,
// hiding low pieces and the captain: the far ring draws nothing where the near grid already is (x0, z0, x1, z1)
uniform vec4 hole = vec4(1.0e6, 1.0e6, -1.0e6, -1.0e6);
uniform float lines = 1.0;           // height lines strength (fades with zoom)
uniform float view_m = 72.0;         // metres of screen height (detail fades out wide)
uniform float time_k = 1.0;
uniform vec3 meadow = vec3(1900.0, 140.0, 42.0);   // the forest clearing: x, z, radius
uniform sampler2D wear : filter_linear, repeat_disable;   // Halden's worn ground (TownWear): R pressed ruts, G packed paths
uniform vec4 wear_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 road_seg[20];            // the worn roads out in the wide land: the stretches nearest to him (Roads.show)
uniform float road_kind[20];         // 0 main road, 1 back road, 2 path, 3 walking path (Roads.KINDS)
uniform float road_wear[20];         // how much of it there is today: 0 gone, 1 as wide as its kind, more where many go (WayUse)
uniform int road_n = 0;
uniform float pad_lit = 0.0;         // pad edge lights on (dusk to dawn)
uniform float sand_v2 = 1.0;         // 12-23 sand detail + boot prints (link sand=0: the old flat sand and dots)
uniform float ruts = 1.0;            // 12-24 tyre ruts as relief + tread, prints readable zoomed out (link ruts=0 = old)

// 12-29 mud and rings (V3Surface): how wet rain has left the land; the newest rings on the water (x, z, age s, strength)
uniform float mud_soak = 0.0;
uniform float mud_on = 1.0;          // link mud=0: the dry banks as they were
uniform vec4 ring_p[8];
uniform int ring_n = 0;
// 12-31 hot air over dry ground (V3Mood): art pixels it swims, metres an art pixel shows, clock, metres of picture height
uniform vec4 heat = vec4(0.0);
uniform vec2 heat_at = vec2(0.0);    // him: the ground at his feet keeps still

uniform float corner = 0.0;          // 1 = the pixels take the far land's shape from the grid's corners (land_corner; link corner=0)
varying vec4 v_shape;
varying vec2 v_wob;
varying vec4 v_riv;                   // the river here (land_corner): how far its middle, half its width, which way its far side lies

varying vec3 wpos;
varying float far;
varying float crk;                    // metres north (-) or south (+) of the creek's line; far off it past its ends

uniform vec4 ship_box[3];          // the ships that stand here: middle, half size (ShipGround)
uniform float ship_back[3];        // how far the land under each steps back, so a slope never covers her ramp or gear
uniform vec2 ledge_at[4];          // the middles of the cave ledges (PixelGround._ledges; Lowhollow is the first)

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 shape;
	vec2 wob;
	vec4 riv;
	w.y = land_corner(w.xz, shape, wob, riv) - sink;
	v_riv = riv;      // the valley, or the wide land round it (land.gdshaderinc)
	v_shape = shape;
	v_wob = wob;
	wpos = w;
	vec4 vp = VIEW_MATRIX * vec4(w, 1.0);
	far = clamp((-vp.z - 40.0) / 900.0, 0.0, 1.0);
	crk = w.x > -590.0 && w.x < 2900.0 ? w.z - 205.0 - 70.0 * sin(w.x / 340.0 + 0.6) - 28.0 * sin(w.x / 97.0 + 2.0) : 999.0;
	// in the walk-in cave the valley's ground is only the dark behind the picture: pushed back in depth (the view is
	// flat-on, nothing moves), so the cave's sunken floors and pools, which lie below it, are not covered by it
	vp.z -= 11.0 * smoothstep(0.3, 0.9, max(wi_t.y, wi_t.w));      // (w: in a house with a cellar)
	// round every cave's ledge too: its cut goes down below the land, and the picture of it stands that much deeper
	float ld = 99.0;
	for (int i = 0; i < 4; i++) {
		ld = min(ld, length(w.xz - ledge_at[i]));
	}
	vp.z -= 3.0 * (1.0 - smoothstep(13.0, 19.0, ld));
	for (int i = 0; i < 3; i++) {
		if (ship_back[i] > 0.0) {
			vec2 e = abs(w.xz - ship_box[i].xy) - ship_box[i].zw;
			vp.z -= ship_back[i] * (1.0 - smoothstep(0.0, 3.0, max(e.x, e.y)));
		}
	}
	POSITION = PROJECTION_MATRIX * vp;
}

// mud on the low banks, 0..1: the same shape as ValleyMap.mud (change both)
float mud_band(float e, float patch_k) {
	float m = smoothstep(0.15, 0.55, patch_k + mud_soak * 0.5);
	float w = mix(1.2, 4.5, m) + mud_soak;
	return m * (1.0 - smoothstep(w - 0.5, w + 1.0, e)) * smoothstep(-3.5, -2.0, e);
}

float mud_k(vec2 xz) {
	float o = 0.0;
	if (abs(crk) < 17.0) {
		float sd = sign(crk);
		float bend = -(0.2035 * sin(xz.x / 340.0 + 0.6) + sin(xz.x / 97.0 + 2.0));
		float pk = 0.55 * sd * bend + 0.5 * sin(xz.x * 0.061 + 1.7 + sd * 2.0) + 0.35 * sin(xz.x * 0.143 + sd);
		o = mud_band(abs(crk) - 7.5 - 2.0 * sin(xz.x * 0.03) + (px_noise(xz / 1.3) - 0.5) * 1.1, pk);
	}
	vec2 pl = xz - vec2(-560.0, 250.0);
	float r = length(pl);
	if (r < 56.0) {
		float a = atan(pl.y, pl.x);
		o = max(o, mud_band(r - 46.0 + (px_noise(xz / 1.3) - 0.5) * 1.1, 0.3 + 0.6 * sin(a * 3.0 + 1.0) + 0.3 * sin(a * 7.0)));
	}
	return o;
}

// a hash that holds its randomness on phone GPUs for the meadow's fine cells (no sin of big numbers)
float gr_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 lin(vec3 c) {
	return pow(c, vec3(2.2));
}

// the glow lamps lighting the ground; the nearest few street lamps, floodlights and fires (bits of glow_sh) trace
// their rays through the height buffer like the torch, so the truck, barrels and benches under a street lamp throw a
// shadow across the ground (Grigor 12-21 NOTE "some objects don't cast shadows like the truck and the barrels or the
// bench"). 14 steps: these lamps reach 7-18 m
vec3 glow_light_sh(vec3 wp, vec3 n, float t) {
	vec3 sum = vec3(0.0);
	vec4 see = glow_n > 0 ? lamp_mask(wp) : vec4(1.0);
	bool still = hf_mask_on.w > 0.5 && hf_mask_on.x > 0.5;
	for (int i = 0; i < 16; i++) {
		if (i >= glow_n) {
			break;
		}
		vec3 to = glow_p[i].xyz - wp;
		float d = length(to);
		float r = glow_p[i].w;
		if (d < r) {
			vec3 L = to / max(d, 0.01);
			float fall = 1.0 / (1.0 + d * d * 9.0 / (r * r)) * (1.0 - smoothstep(r * 0.6, r, d));
			float ndl = smoothstep(-0.2, 0.6, dot(n, L)) * 0.7 + 0.3;
			float fl = 1.0 - glow_c[i].w * (0.5 + 0.5 * sin(t * 13.0 + float(i) * 7.1) * sin(t * 7.3 + float(i)));
			vec3 add = glow_c[i].rgb * fall * ndl * fl;
			if (still && glow_k[i] > 0.5) {
				add *= lamp_seen(see, glow_k[i]);
			} else if (((glow_sh >> i) & 1) == 1 && dot(add, vec3(1.0)) > 0.01) {
				vec3 o = wp + n * 0.25 + L * 0.35;
				add *= mix(0.12, 1.0, lamp_ray_n(o, glow_p[i].xyz - o, max(d - 0.35, 0.01), 14, 1.5));
			}
			sum += add;
		}
	}
	return sum;
}

// how much of a dot w wide at f (0..1, repeating) lies between a and b
float stripe(float f, float a, float b, float w) {
	float lo = f - w * 0.5;
	float hi = f + w * 0.5;
	return (max(min(hi, b) - max(lo, a), 0.0) + max(min(hi, b + 1.0) - max(lo, a + 1.0), 0.0) + max(min(hi, b - 1.0) - max(lo, a - 1.0), 0.0)) / w;
}

// Grigor 12-23: "give the desert the same logical treatment as what you did for the grass? Something that makes it
// less flat and uniform". Sand drawn the way a pixel artist draws a desert floor, all world-pinned (the camera snaps
// to the art pixel grid, so nothing shimmers), all real size:
//   patches  - fresh wind-laid sand (paler, smooth), lag gravel (a darker skin of packed pebbles where the wind took the
//              fines), and crusted hollows (greyer, cracked into plates)
//   ripples  - small wind ripples a third of a metre apart: a lit crest line and a shaded lee, broken into fields that
//              bend with the wind and die out on gravel and crust
//   pebbles  - stones 4 to 18 cm, each with a lit top and its own shadow at its foot, a few colours of rock, thick on
//              the gravel, scattered everywhere else; now and then a bigger stone, a dry twig or a tuft's dead stalks
// out grav / crust: how much of each patch is here (prints and ripples use them)
vec3 sand_detail(vec3 sand, vec2 xz, float b1, float b2, float detail, vec2 sr, vec2 su, float pxm, float g, out float grav, out float crust) {
	vec2 wq = xz - floor(xz / 512.0) * 512.0;       // small numbers: the hashes hold on phone GPUs
	vec2 sv = vec2(dot(wq, sr), dot(wq, su));
	grav = smoothstep(0.60, 0.80, px_noise(xz / 6.5 + 37.0 + b2 * 1.3));
	float drift = smoothstep(0.42, 0.68, px_noise(xz / 8.0 + 53.0)) * (1.0 - grav);
	crust = smoothstep(0.68, 0.84, px_noise(xz / 11.0 + 97.0 - b1)) * (1.0 - grav) * (1.0 - drift);
	sand = mix(sand, sand * vec3(1.04, 1.03, 1.01) + vec3(0.02, 0.018, 0.012), drift * 0.7 * detail);
	sand = mix(sand, sand * vec3(0.88, 0.83, 0.80), grav * 0.6 * detail);
	sand = mix(sand, sand * vec3(0.90, 0.89, 0.88) + vec3(0.0, 0.004, 0.01), crust * 0.75 * detail);
	if (px_rich.x > 0.5) {
		// not one orange: broad tongues of pale blown sand over redder ground, long streaks the wind has combed out
		vec2 wl = vec2(dot(xz, vec2(0.93, -0.36)), dot(xz, vec2(0.36, 0.93)));          // (not wq: turned, its step every 512 m showed as a straight line)
		float ton = px_noise(wl / vec2(19.0, 6.5) + vec2(b2 * 1.5, 11.0)) * 0.62 + px_noise(wl / vec2(6.0, 1.7) + 23.0) * 0.38;
		sand = mix(sand, sand * vec3(0.90, 0.80, 0.72), (1.0 - smoothstep(0.30, 0.50, ton)) * 0.75);
		sand = mix(sand, sand * vec3(1.02, 1.09, 1.20), smoothstep(0.52, 0.72, ton) * 0.85);
		// a fine, even bed of grit between the stones: three shades, one art pixel each
		float g2 = gr_hash(floor(sv / max(pxm, 0.03)) + 71.0);
		sand *= 1.0 + (step(0.93, g2) * 0.07 - step(g2, 0.075) * 0.10) * detail * (0.45 + grav);
	}
	// fine grain: one art pixel a shade either way (screen-aligned cells, so no diamond grid)
	float gh = gr_hash(floor(sv / (vec2(0.06, 0.1) * g)));
	sand *= 1.0 + (gh - 0.5) * 0.045 * detail;
	// small wind ripples
	vec2 wd = vec2(0.36, 0.93);
	float rw = dot(xz, wd) / 0.34 + px_noise(xz / 1.9 + 5.0) * 2.4 + b1 * 3.0;
	float rf = fract(rw);
	float ramp = (1.0 - grav) * (1.0 - crust) * (0.3 + 0.7 * drift) * smoothstep(0.32, 0.6, px_noise(xz / 3.2 + 7.0 + b2));
	// (how much of this dot each of them covers: they are thinner than a dot from a 20 m view on, and used to blink)
	float rpx = clamp(pxm / 0.34 * 0.9, 0.02, 1.0);
	float crest = stripe(rf, 0.0, 0.15, rpx);
	float lee = stripe(rf, 0.15, 0.40, rpx);
	sand *= 1.0 + (crest * 0.075 - lee * 0.065) * ramp * detail;
	// crust plates: cracks where two cells of a jittered grid meet
	if (crust > 0.05) {
		vec2 cq = wq / 0.42;
		vec2 ci = floor(cq);
		float d1 = 9.0;
		float d2 = 9.0;
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 cc = ci + vec2(float(i), float(j));
				vec2 pp = cc + vec2(gr_hash(cc + 1.0), gr_hash(cc + 2.0));
				float dd = length(cq - pp);
				if (dd < d1) { d2 = d1; d1 = dd; } else if (dd < d2) { d2 = dd; }
			}
		}
		float crack = (1.0 - smoothstep(0.035, max(0.09, pxm / 0.42), d2 - d1)) * (1.0 - smoothstep(0.12, 0.30, pxm) * 0.6);
		sand = mix(sand, sand * 0.80, crack * crust * detail);
		sand = mix(sand, sand * 1.04, (1.0 - crack) * smoothstep(0.1, 0.25, d2 - d1) * crust * 0.5 * detail);  // plate tops catch light
	}
	// pebbles: one chance in each 0.22 m cell, drawn in screen-aligned metres (round in the world, squashed by the view)
	vec2 pcs = vec2(0.22, 0.22);
	vec2 pc = floor(sv / pcs);
	float ph = gr_hash(pc + 3.0);
	float dens = 0.035 + grav * 0.32 + crust * 0.03;
	float r = mix(0.025, 0.07, gr_hash(pc + 11.0) * gr_hash(pc + 12.0)) * (1.0 + grav * 0.3);
	// stones smaller than an art pixel are left out when the view is wide (they turned to speckle noise)
	float pv = smoothstep(0.9, 1.6, 2.0 * r / pxm);
	if (ph < dens * detail * pv) {
		vec2 cen = (pc + 0.25 + vec2(gr_hash(pc + 5.0), gr_hash(pc + 8.0)) * 0.5) * pcs;
		vec2 dq = sv - cen;
		vec2 er = vec2(r * mix(0.8, 1.35, gr_hash(pc + 15.0)), r * 0.8);
		float body = step(length(dq / er), 1.0);
		float shad = step(length((dq + vec2(-0.25 * r, 0.75 * r)) / (er * vec2(1.25, 1.0))), 1.0) * (1.0 - body);
		float hue = gr_hash(pc + 13.0);
		vec3 pebc = hue < 0.35 ? vec3(0.56, 0.37, 0.26) : (hue < 0.6 ? vec3(0.74, 0.62, 0.50) : (hue < 0.85 ? vec3(0.50, 0.44, 0.40) : vec3(0.91, 0.83, 0.68)));
		pebc *= 0.92 + 0.12 * gr_hash(pc + 17.0);
		float top = step(0.35 * er.y, dq.y + 0.15 * dq.x);
		pebc *= mix(0.86, 1.12, top);
		sand = mix(sand, sand * 0.74, shad * detail);
		sand = mix(sand, pebc, body * detail);
	}
	// now and then: a bigger stone, or a dry twig
	vec2 bcs = vec2(1.1, 1.1);
	vec2 bc = floor(sv / bcs);
	float bh = gr_hash(bc + 31.0);
	if (bh < 0.06 + grav * 0.08) {
		vec2 cen = (bc + 0.3 + vec2(gr_hash(bc + 33.0), gr_hash(bc + 35.0)) * 0.4) * bcs;
		vec2 dq = sv - cen;
		if (bh < 0.035 + grav * 0.06) {
			float r = mix(0.09, 0.17, gr_hash(bc + 37.0));
			vec2 er = vec2(r * mix(1.0, 1.5, gr_hash(bc + 39.0)), r * 0.75);
			float body = step(length(dq / er), 1.0);
			float shad = step(length((dq + vec2(-0.3 * r, 0.6 * r)) / (er * vec2(1.3, 1.05))), 1.0) * (1.0 - body);
			float hue = gr_hash(bc + 41.0);
			vec3 stc = hue < 0.5 ? vec3(0.62, 0.44, 0.33) : vec3(0.55, 0.50, 0.46);
			float top = smoothstep(-0.2, 0.6, (dq.y + 0.2 * dq.x) / er.y);
			stc *= mix(0.80, 1.16, top);
			stc *= 0.96 + 0.08 * gr_hash(floor(sv / 0.06) + 3.0);      // a little texture on its face
			sand = mix(sand, sand * 0.7, shad * detail);
			sand = mix(sand, stc, body * detail);
		} else {
			// a twig: a thin dark line, a pale lit edge along its top
			float a = gr_hash(bc + 43.0) * 3.14159;
			vec2 tdir = vec2(cos(a), sin(a) * 0.6);
			float along = dot(dq, normalize(tdir));
			float acr = dot(dq, vec2(-normalize(tdir).y, normalize(tdir).x));
			float tw = step(abs(along), 0.16) * step(abs(acr), 0.018);
			sand = mix(sand, sand * 0.78, step(abs(along), 0.17) * step(abs(acr + 0.035), 0.02) * detail);
			sand = mix(sand, vec3(0.50, 0.40, 0.30), tw * detail);
		}
	}
	return sand;
}

// the floor of the planet's lands that sand and grass don't make: fallen leaves and twigs under the trees of the forest and
// the jungle (feel.w), and the lava's own ground (feel.z): ropy crust cracked into plates, clinker, drifts of ash, rust
vec3 land_floor(vec3 c, vec2 wq, vec2 sv, vec4 feel, vec2 gro, vec3 own, float b1, float b2, float rk, float detail, float pxm, float g) {
	if (feel.z > 0.05) {
		// 01-01 (Grigor: "I figured it would be ashes on the floor"): grey ash lies in drifts over the black crust, thick in the
		// hollows (PlanetSights.ash: the same), blown into low ripples, and what stands out of it is ropy rock and clinker
		float a = px_noise(wq / 2.6 + vec2(b1, b2) * 1.6 + 5.0);
		float fine = px_noise(wq / 0.9 + 13.0);
		float fold = fract(dot(wq, vec2(0.62, 0.38)) / 0.42 + px_noise(wq / 1.3) * 2.6 + a * 3.0);
		float wrk = smoothstep(0.42, 0.62, px_noise(wq / 4.2 + 17.0)) * smoothstep(0.35, 0.12, pxm);
		float crack = (1.0 - smoothstep(0.02, 0.02 + max(0.035, pxm * 0.35), abs(px_noise(wq / 2.7 + 31.0) - 0.5))) * smoothstep(0.42, 0.56, px_noise(wq / 1.5 + 71.0));
		float deep = mix(0.25, 1.0, smoothstep(0.28, 0.55, gro.y));
		float lie = deep + (a - 0.5) * 0.9 + (fine - 0.5) * 0.35;
		float ash = smoothstep(0.36, 0.56, lie);
		float speck = gr_hash(floor(sv / (vec2(0.07, 0.10) * g)));
		vec3 l = own * mix(0.72, 1.06, floor(a * 5.0 + speck * 0.9) / 5.0);
		l *= 1.0 + (step(fold, 0.30) * 0.26 - step(0.62, fold) * 0.30) * wrk;
		l = mix(l, own * vec3(1.42, 0.92, 0.74), smoothstep(0.64, 0.82, b2 + (a - 0.5) * 0.4) * 0.5);      // rusted
		l = mix(l, own * 0.36, crack);
		// the drift: its edge has a thin shade on the far side, its back a lighter one
		float rip = sin(dot(wq, vec2(0.84, 0.54)) * 6.5 + a * 7.0 + fine * 1.6);
		float near_ = smoothstep(0.17, 0.09, pxm);
		vec3 as = mix(vec3(0.235, 0.240, 0.262), vec3(0.395, 0.402, 0.425), smoothstep(0.35, 1.25, lie));
		as *= 1.0 + (smoothstep(0.35, 0.95, rip) * 0.075 - smoothstep(-0.3, -0.95, rip) * 0.065) * smoothstep(0.30, 0.10, pxm) * smoothstep(0.55, 0.9, lie);
		as *= 1.0 + (speck - 0.5) * 0.085;
		as = mix(as, vec3(0.140, 0.130, 0.135), step(0.988, speck) * 0.65 * near_);                // cinders
		as = mix(as, vec3(0.56, 0.56, 0.58), step(speck, 0.012) * 0.45 * near_);                   // pale flakes
		l *= 1.0 - 0.30 * smoothstep(0.20, 0.36, lie) * (1.0 - ash);
		l = mix(l, as, ash);
		c = mix(c, l, smoothstep(0.1, 0.8, feel.z) * mix(0.55, 0.96, detail));
		// clinker: sharp little stones, a lit top and a shadow; half sunk where the ash is deep
		vec2 pc = floor(sv / 0.20);
		float ph = gr_hash(pc + 3.0);
		float r = mix(0.03, 0.085, gr_hash(pc + 11.0) * gr_hash(pc + 12.0));
		if (ph < (0.07 + 0.26 * smoothstep(0.35, 0.6, gro.y)) * (1.0 - ash * 0.8) * feel.z * detail * smoothstep(1.2, 2.2, 2.0 * r / pxm)) {
			vec2 dq = sv - (pc + 0.3 + vec2(gr_hash(pc + 5.0), gr_hash(pc + 8.0)) * 0.4) * 0.20;
			float bd = step(abs(dq.x) + abs(dq.y) * 1.3, r);
			float sh = step(abs(dq.x - 0.3 * r) + abs(dq.y + 0.6 * r) * 1.3, r * 1.1) * (1.0 - bd);
			c *= 1.0 - 0.4 * sh;
			c = mix(c, own * (gr_hash(pc + 13.0) < 0.3 ? vec3(1.55, 0.95, 0.75) : vec3(1.15)) * mix(0.75, 1.35, step(0.1 * r, dq.y)), bd);
		}
	}
	float lt = feel.w * smoothstep(0.10, 0.70, gro.x + (b1 - 0.5) * 0.5) * (1.0 - rk) * detail;
	if (lt > 0.02) {
		c = mix(c, c * vec3(0.96, 0.84, 0.70), lt * 0.6);
		vec2 lc = vec2(0.14, 0.11);
		float lg = max(g * 0.5, 1.0);      // (leaves too are never smaller than a dot of the picture)
		for (int i = 0; i < 2; i++) {
			vec2 q = sv / lg + float(i) * vec2(0.071, 0.049);
			vec2 id = floor(q / lc) + float(i) * 53.0;
			float h = gr_hash(id);
			float sz = mix(0.030, 0.052, gr_hash(id + 4.0));
			if (h < lt * 0.42 * smoothstep(0.9, 1.8, 2.0 * sz * lg / pxm)) {
				vec2 d = q - (id - float(i) * 53.0 + 0.5 + (vec2(gr_hash(id + 5.0), gr_hash(id + 8.0)) - 0.5) * 0.35) * lc;
				float t = gr_hash(id + 9.0) * 3.14;
				d = vec2(d.x * cos(t) + d.y * sin(t), d.y * cos(t) - d.x * sin(t)) / vec2(sz, sz * 0.5);
				float hue = gr_hash(id + 13.0);
				vec3 lf = hue < 0.35 ? vec3(0.52, 0.33, 0.17) : (hue < 0.6 ? vec3(0.64, 0.46, 0.21) : (hue < 0.8 ? vec3(0.38, 0.27, 0.17) : own * vec3(1.35, 1.40, 0.95)));
				float bd = step(dot(d, d), 1.0);
				c = mix(c, c * 0.72, step(dot(d + vec2(0.0, 0.7), d + vec2(0.0, 0.7)), 1.3) * (1.0 - bd));
				c = mix(c, lf * (0.88 + 0.24 * gr_hash(id + 17.0)) * (abs(d.y) < 0.25 ? 1.12 : 1.0), bd * 0.92);
			}
		}
		// a twig here and there
		vec2 bc = floor(sv / 0.8);
		float bh = gr_hash(bc + 31.0);
		if (bh < 0.22 * lt * smoothstep(0.08, 0.04, pxm)) {
			vec2 d = sv - (bc + 0.3 + vec2(gr_hash(bc + 33.0), gr_hash(bc + 35.0)) * 0.4) * 0.8;
			float t = gr_hash(bc + 43.0) * 3.14;
			vec2 dir = normalize(vec2(cos(t), sin(t) * 0.6));
			float al = dot(d, dir);
			float ac = dot(d, vec2(-dir.y, dir.x)) + al * al * 0.6;
			c = mix(c, c * 0.72, step(abs(al), 0.22) * step(abs(ac + 0.035), 0.022));
			c = mix(c, vec3(0.42, 0.33, 0.24), step(abs(al), 0.21) * step(abs(ac), 0.02));
		}
	}
	return c;
}

// The blades, clumps, clover and flowers of a meadow. g = how many times bigger than close up they are painted (1, 2, 4 ..):
// Grigor 01-01 ("The texture of the grass terrain is weird to me. If flickers and I think it is because it is pixel by
// pixel"): a blade is 0.06 m wide, and at a 50 m view a dot of the picture covers 0.1 m, so every dot hit some blade or
// other and a third of them jumped to another one with each step of the zoom. Now a blade is never thinner than a dot.
vec3 sward(vec3 gr, vec3 own, bool planet, vec2 sv, vec2 mq, float g, float lush, float dry, float tall, float bare, float detail, float pxm) {
	// columns one blade wide; each column is a run of strokes, short ones or long ones by patch
	float colw = 0.06 * g;
	float ci = floor(sv.x / colw);
	float long_col = step(gr_hash(vec2(ci, 7.0)), tall * 0.85);
	float vv = sv.y / (mix(0.13, 0.30, long_col) * g) + gr_hash(vec2(ci, 3.0)) * 5.0;
	float seg = floor(vv);
	float ft = fract(vv);                              // 0 at the root (screen down), 1 at the tip
	float is_blade = step(0.22 + 0.25 * bare, gr_hash(vec2(ci, seg)));
	float tone = mix(0.84, mix(0.80, 1.16, smoothstep(0.15, 0.95, ft)), is_blade);
	float odd = gr_hash(vec2(ci, seg + 17.0));
	tone *= 0.97 + 0.06 * fract(odd * 7.0);
	float soft = 1.0 - 0.6 * smoothstep(0.03, 0.09, pxm);      // and calmer the smaller they are seen
	vec3 gpx = gr * mix(1.0, mix(0.97, tone, soft), detail);
	// a blade here and there that has gone straw or stays bright young green
	gpx = mix(gpx, mix(gr, vec3(0.70, 0.66, 0.40), 0.6) * (0.85 + 0.2 * ft), step(0.985 - dry * 0.05, odd) * is_blade * detail * soft);
	gpx = mix(gpx, vec3(0.55, 0.70, 0.30) * (0.85 + 0.25 * ft), step(odd, 0.03 + lush * 0.03) * is_blade * detail * soft * soft);
	// clumps: tufts that stand up out of the sward (lighter, longer) with a shadow at their foot, while they are big enough
	// to be seen as such (from 45 m up a painted blade is as wide as a clump, so they are left out: that is time saved too)
	if (g < 3.5) {
		vec2 cc = sv / vec2(0.9, 0.75);
		vec2 cid = floor(cc);
		float cr = mix(0.16, 0.34, gr_hash(cid + 13.0)) * (0.6 + 0.6 * tall);
		float has = step(gr_hash(cid + 21.0), 0.25 + 0.55 * tall) * (1.0 - bare) * detail * smoothstep(1.2, 2.4, cr / pxm);
		if (has > 0.0) {
			vec2 dq = (cc - cid - 0.5 - (vec2(gr_hash(cid + 5.0), gr_hash(cid + 9.0)) - 0.5) * 0.5) * vec2(0.9, 0.75);
			// each column of the clump is a blade of its own height: a spiky top, not an oval
			float xr = dq.x / cr;
			float top = cr * (0.35 + 0.75 * gr_hash(vec2(ci, cid.y * 7.0 + cid.x))) * max(0.0, 1.0 - xr * xr);
			float body = step(abs(xr), 1.0) * step(-cr * 0.45, dq.y) * step(dq.y, top);
			float foot = step(abs(xr), 1.1) * step(-cr * 0.8, dq.y) * step(dq.y, -cr * 0.45) * (1.0 - body);
			float up_t = clamp((dq.y + cr * 0.45) / max(top + cr * 0.45, 0.01), 0.0, 1.0);
			float alt = 0.93 + 0.1 * step(0.5, fract(ci * 0.5));       // neighbouring blades a shade apart
			gpx = mix(gpx, gpx * 0.76, foot * has * smoothstep(0.9, 2.0, cr * 0.35 / pxm));      // (thinner than a dot it drew dark dashes)
			gpx = mix(gpx, gr * mix(0.82, 1.26, up_t) * alt, body * has);
		}
	}
	// bare scuffs: dry loam with a few stalks
	if (bare > 0.0) {
		vec3 loam = (planet ? mix(vec3(0.47, 0.39, 0.27), own * vec3(0.95, 0.80, 0.72), 0.5) : vec3(0.47, 0.39, 0.27)) * (0.92 + 0.12 * gr_hash(floor(sv / colw)));
		gpx = mix(gpx, loam, bare * (1.0 - is_blade * 0.6) * detail);
	}
	// clover in the lush, damp parts: little round leaves a shade bluer, a light pixel on each
	float clv = smoothstep(0.62, 0.8, px_noise(mq / 2.6 + 131.0)) * lush * (1.0 - tall);
	if (clv > 0.0) {
		float kh = gr_hash(floor(sv / (vec2(0.06, 0.07) * g)) + 41.0);
		gpx = mix(gpx, (planet ? own * vec3(0.70, 0.98, 0.66) : vec3(0.34, 0.50, 0.24)) * (0.9 + 0.2 * step(0.85, kh)), step(kh, clv * 0.7) * detail * sqrt(soft));
	}
	// flowers in clusters, one colour to a cluster (white, yellow, violet, pink), a dark pixel of stem under each
	float fm = smoothstep(0.6, 0.8, px_noise(mq / 4.5 + 91.0));
	if (fm > 0.0) {
		vec2 fcell = vec2(0.24, 0.22) * g;
		vec2 fcid = floor(sv / fcell);
		vec2 foff = vec2(gr_hash(fcid + 71.0), gr_hash(fcid + 77.0)) * (fcell - vec2(0.07, 0.12) * g);
		vec2 fl_ = (sv - fcid * fcell - foff) / g;          // 0..: the flower's own little box
		float fon = step(gr_hash(fcid + 57.0), fm * 0.5) * step(0.0, fl_.x) * step(fl_.x, 0.06) * step(0.0, fl_.y);
		float hue = gr_hash(floor(mq / 6.0) + 3.0);
		vec3 fcol = hue < 0.3 ? vec3(0.95, 0.94, 0.86) : (hue < 0.6 ? vec3(0.97, 0.82, 0.30) : (hue < 0.85 ? vec3(0.70, 0.52, 0.86) : vec3(0.93, 0.60, 0.70)));
		gpx = mix(gpx, gpx * 0.6, fon * step(fl_.y, 0.06) * detail);
		gpx = mix(gpx, fcol * (0.9 + 0.15 * gr_hash(fcid + 3.0)), fon * step(0.06, fl_.y) * step(fl_.y, 0.12) * detail);
	}
	return gpx;
}

// how dirty the water is, 0..1 (WaterKind.at in pixel/library/water_kind.gd: change both), and y how still it stands.
// lv = the water's level
vec2 water_murk(vec2 xz, vec4 riv, float swamp, float sight, float lv) {
	if (land_planet(xz) < 0.5) {
		float pool = 1.0 - smoothstep(44.0, 56.0, length(xz - vec2(-560.0, 250.0)));
		return vec2(max(pool, smoothstep(0.35, 0.65, mud_soak)), pool);
	}
	if (sight > 0.5 || lv <= PL_SEA + 0.05) {
		return vec2(0.0, 1.0);                // (the sea is salt, not brown; a fall's water is clear)
	}
	float still = 1.0 - (1.0 - smoothstep(riv.y * 1.2 + 1.5, riv.y * 1.2 + 4.0, abs(riv.x))) * step(0.5, riv.y);
	return vec2(max(still, smoothstep(0.55, 0.75, swamp)), still);
}

// how each ground takes a boot (01-01, Grigor: "I want the footprints, the effect of footprints ... to be more distinguishable
// between biomes and especially between different surfaces"). b: trail_prints_at (x pressed in, y pushed up, zw slope), who: its
// kind, load, the stirred patch and age. A print is 30 cm: from where he is mostly seen only its colour and the patch round it
// tell, so each kind has its own.
void step_look(inout vec3 c, inout vec3 n, vec4 b, vec4 who, vec2 xz, float wet, float mudk) {
	int kd = int(who.x + 0.5);
	vec2 hq = floor(xz / 0.06);
	float gr = px_hash(hq - floor(hq / 512.0) * 512.0);
	float lean = 0.017;                  // how much the print's walls catch the sun
	float dry = 1.0 - wet;
	if (kd == 3) {
		// ash: a deep soft hole down to the black clinker, and the pale dust it blew out lying round it
		c = mix(c, vec3(0.50, 0.47, 0.475) * (0.88 + 0.24 * gr), who.z * (1.0 - b.x) * 0.62 * step(0.16, gr));
		c = mix(c, vec3(0.135, 0.115, 0.125) * (0.9 + 0.3 * gr), b.x * 0.86);
		c *= 1.0 + b.y * 0.22;
		lean = 0.030;
	} else if (kd == 2) {
		// salt: the white crust broken through to damp grey, its plates standing up round the hole, cracks running off
		float split = step(abs(fract(atan(b.z + 1e-4, b.w + 2e-4) * 1.6) - 0.5), 0.07) * step(0.001, abs(b.z) + abs(b.w));
		c = mix(c, c * vec3(0.72, 0.71, 0.72), who.z * max(split, step(0.80, gr)) * 0.7);
		c = mix(c, vec3(0.50, 0.45, 0.41) * (0.92 + 0.16 * gr), b.x * 0.80);
		c = mix(c, vec3(0.99, 0.975, 0.95), b.y * step(0.35, gr) * 0.75);
		lean = 0.026;
	} else if (kd == 4) {
		// leaves and needles: kicked aside, the dark damp soil bare in a ragged patch, a few leaves thrown on the edge
		float bare = smoothstep(0.25, 0.65, who.z + (gr - 0.5) * 0.35);
		c = mix(c, vec3(0.205, 0.150, 0.100) * (0.85 + 0.35 * gr), bare * 0.88);
		c = mix(c, c * 0.72, b.x * 0.6);
		c = mix(c, vec3(0.62, 0.42, 0.20) * (0.8 + 0.5 * gr), step(0.88, gr) * step(0.05, who.z) * (1.0 - bare) * 0.9);
		lean = 0.006;
	} else if (kd == 5) {
		// grass: no hole, the blades lie flat the way he went, paler in the middle, a dark edge where the others stand
		float laid = smoothstep(0.22, 0.5, who.z);
		c *= 1.0 - smoothstep(0.02, 0.15, who.z) * (1.0 - laid) * 0.42;
		c = mix(c, c * mix(vec3(1.22, 1.18, 1.00), vec3(1.58, 1.48, 1.16), step(0.45, gr)) + vec3(0.018, 0.016, 0.0), laid * 0.9);
		c *= 1.0 - b.x * 0.30 * step(gr, 0.35);
		lean = 0.0;
	} else if (kd == 6) {
		// mud: deep and clean-edged, a ridge squeezed up all round
		c *= 1.0 - b.x * vec3(0.46, 0.45, 0.42);
		c *= 1.0 + b.y * 0.34;
		lean = 0.044;
	} else if (kd == 7) {
		// snow: packed down, blue in the hole
		c = mix(c, c * vec3(0.66, 0.77, 0.94), b.x * 0.85);
		c *= 1.0 + b.y * 0.05;
		lean = 0.030;
	} else if (kd == 8) {
		// concrete, paving, rock: no print, only what was on the soles, thinner with each step
		int w = int(who.y + 0.5);
		float st = b.x * step(0.18, gr + b.x * 0.3);
		if (w == 6) {
			c *= 1.0 - st * 0.42;
		} else {
			vec3 dirt = w == 1 ? vec3(0.80, 0.585, 0.395) : (w == 2 ? vec3(0.66, 0.35, 0.23) : (w == 3 ? vec3(0.93, 0.91, 0.87)
					: (w == 4 ? vec3(0.30, 0.285, 0.29) : (w == 5 ? vec3(0.33, 0.24, 0.165) : vec3(0.25, 0.19, 0.13)))));
			c = mix(c, dirt * (0.92 + 0.16 * gr), st * 0.95);
		}
		lean = 0.0;
	} else if (kd == 9) {
		// red sand, a thin skin over stone: a clean dark sole, hardly any edge
		c *= 1.0 - b.x * vec3(0.30, 0.36, 0.38);
		c *= 1.0 + b.y * 0.06;
		lean = 0.014;
	} else if (kd == 1) {
		// trodden earth: a faint clean sole, a little of its dust scuffed off
		c *= 1.0 - b.x * mix(vec3(0.17, 0.17, 0.15), vec3(0.30), wet);
		c *= 1.0 + who.z * (1.0 - b.x) * 0.05 * step(0.5, gr);
		lean = 0.008;
	} else {
		// loose sand: a slumped dish, its rim dry and pale
		c *= 1.0 - b.x * (vec3(0.29, 0.31, 0.28) * dry + vec3(0.32, 0.32, 0.30) * wet);
		c *= 1.0 + b.y * 0.15 * dry;
		lean = 0.021;
	}
	if (mudk > 0.0 && kd != 6) {
		c *= 1.0 - b.x * 0.20 * mudk;
	}
	n = normalize(n - vec3(b.z, 0.0, b.w) * lean);
}

// The tall grass hides the ground it stands on (01-01, Grigor's Grassland: 14 pictures a second). Painting that ground in
// full took a third of the ground's time out there, so it isn't: only where the tufts stand close and high (thick in
// grass.gdshader over 0.3), nothing has trodden them down, they are not kept clear there, and no lamp shines in.
uniform float tuft_on = 0.0;         // 1: the long grass is drawn at its full height, all over the picture (LongGrass.follow)
uniform vec4 clear_at[4];            // where it is kept clear (as grass.gdshader has it)
bool tuft_hides(vec2 xz, vec4 feel, vec2 gro, float over, vec2 wob, vec4 k) {
	if (feel.x < 0.3 || over > -0.6 || k.g > 0.01) {
		return false;
	}
	float tall = land_long(feel.x, gro);
	if (tall < 0.62 || land_mud(feel.y, over, gro.y) > 0.01 || land_snow_w(xz, wob) > 0.02) {
		return false;
	}
	for (int i = 0; i < 4; i++) {
		if (clear_at[i].z > 0.0 && distance(xz, clear_at[i].xy) < clear_at[i].z + 2.5) {
			return false;
		}
	}
	for (int i = 0; i < 16; i++) {
		if (i >= glow_n) break;
		if (distance(xz, glow_p[i].xz) < glow_p[i].w) {
			return false;
		}
	}
	return lamp_on.x < 0.5 && trail_trample(xz) < 0.02;
}
vec3 tuft_foot(vec2 xz, vec2 wob, vec2 nz, float pxm) {
	float lush = px_noise(nz / 7.0 + 11.0);
	float vis = 1.0;
	vec2 muv = (xz - hf_mask_rect.xy) / hf_mask_rect.z;
	if (hf_mask_on.x > 0.5 && muv.x > 0.002 && muv.y > 0.002 && muv.x < 0.998 && muv.y < 0.998) {
		vis = textureLod(hf_mask, mask_uv(shade_at(muv)), 0.0).r;
	}
	vis *= cloud_shade(xz);
	vec3 amb = mix(bounce_color.rgb, sky_color.rgb, 0.92) * 0.54;
	return land_paint_w(xz, wob).rgb * mix(vec3(0.76, 0.76, 0.60), vec3(0.55, 0.66, 0.46), lush) * mix(0.45, 0.72, smoothstep(0.03, 0.09, pxm))      // (from afar no black dots between the tufts)
			* (sun_color.rgb + amb) * mix(vec3(0.40, 0.44, 0.66), vec3(1.0), vis);
}

void fragment() {
	vec2 xz = wpos.xz;
	if (xz.x > hole.x && xz.x < hole.z && xz.y > hole.y && xz.y < hole.w) {
		discard;
	}
	if (heat.x > 0.0) {
		vec2 rx = normalize(INV_VIEW_MATRIX[0].xz);
		vec2 to = xz - heat_at;
		float dn = dot(to, vec2(-rx.y, rx.x)) / heat.y;         // art pixels up or down the picture, about
		float ac = dot(to, rx) / heat.y;
		float o = sin(dn * 0.16 + heat.z * 5.0 + sin(ac * 0.025) * 1.3) + 0.5 * sin(dn * 0.37 - heat.z * 7.0 + ac * 0.03);
		o *= heat.x * smoothstep(0.05, 0.40, length(to) / heat.w);
		xz += rx * floor(o + 0.5) * heat.y;                     // whole art pixels, like everything else
	}
	float px_m = length(dFdx(xz));       // metres in one pixel, and how far the land climbs in it (asked out here: not every
	float px_y = fwidth(wpos.y);         // phone knows inside a branch)
	// painted grain grows with the picture's dots: twice as big each time a dot would cover more than half of it (sward)
	float dot_l = log2(max(px_m * 3.0 / 0.06, 1.0));
	float dot_g = exp2(floor(dot_l));
	float dot_k = smoothstep(0.82, 1.0, fract(dot_l));
	vec4 k;
	vec3 n;
	float over;                          // out on the planet: metres of water here, under 0 how far above it
	vec2 gro;                            // and its groves and patches
	vec2 wob = v_wob;                    // how far the lands' borders wander here (pl_wob)
	vec4 shp = v_shape;
	vec4 riv = v_riv;
	vec4 ink;                            // the sight that stands here (sights.gdshaderinc), its colours, where on it
	vec4 ink1;
	vec4 ink2;
	vec2 inkt;
	land_kn(xz, corner, shp, wob, riv, k, n, over, gro, ink, ink1, ink2, inkt);
	// out on the planet the ground's patterns repeat with the game's jumps (Planet.STEP), so a jump cannot be seen
	float away = planet_on > 0.0 ? step(12288.0, max(abs(xz.x), abs(xz.y))) : 0.0;
	vec2 nz = away > 0.5 ? mod(xz, 65536.0) : xz;
	float slope = 1.0 - n.y;
	// the lands of the planet close up (PlanetRecipe.LANDS "feel"): grass, mud, cinder, leaf litter; the beach along the sea
	float plw = land_planet(xz);
	vec4 feel = vec4(0.0);
	float beach = 0.0;
	if (plw > 0.0) {
		feel = land_feel_w(xz, wob);
		if (plw < 1.0) {
			gro = pl_grove(xz);
		} else if (over < 0.0 && wpos.y + sink + over < PL_SEA + 0.3) {
			beach = (1.0 - smoothstep(2.0, 3.4, -over + (gro.y - 0.5) * 1.2)) * (1.0 - smoothstep(0.2, 0.6, max(feel.y, feel.z)));
			k.r *= 1.0 - beach;
			feel *= 1.0 - beach;
		}
	}
	// what fills the hollows here: 1 lava, 2 a hot spring (PlanetSights.LIQUIDS); the lava land's rivers run with lava, and
	// thin streams of it between them (lava.gdshaderinc)
	vec4 lav = vec4(-99.0, 0.0, 99.0, 0.0);
	vec3 own_light = vec3(0.0);          // what lava gives off: laid over the picture after the hour has coloured it
	float own_w = 0.0;
	float cold = 0.0;                    // crust over it: a bridge, and the bed it has left
	float liq = ink.w > 0.5 ? ink.z : 0.0;
	if (plw >= 1.0 && (feel.z > 0.08 || liq == 1.0) && wpos.y + sink > PL_SEA + 0.6) {
		lav = lv_at(xz, feel.z, over, riv, ink);
		liq = ink.w > 0.5 ? liq : (lav.x > 0.0 ? 1.0 : 0.0);
		if (lav.x <= 0.0) {
			// (its edge is ragged: plates of it lie out over the ash)
			float rag = (px_noise(nz / 1.9 + 3.0) - 0.36) * 4.2 + (px_noise(nz / 0.6) - 0.5) * 1.3;
			float in_bed = liq > 0.5 ? (liq < 1.5 ? ink.x : -9.0) : riv.y > 0.5 ? riv.y - abs(riv.x) : -9.0;
			cold = max(over > 0.0 ? max(step(0.5, liq), step(LV_CINDER, feel.z)) : 0.0,
					smoothstep(0.08, 0.30, feel.z) * smoothstep(0.0, 0.12, in_bed + max(rag, 0.0)));
			cold *= step(liq, 1.5);
		}
	}
	if (liq > 0.5 && over > 0.0 || cold > 0.5) {
		k.g = 0.0;                       // (none of the water's looks)
	}
	vec3 o;
	if (tuft_on > 0.5 && plw > 0.99 && ink.w < 0.01 && length(shp.xy) < 0.35 && tuft_hides(xz, feel, gro, over, wob, k)) {
		// under the tall grass only slivers of the ground show between the roots: the dark foot of the tufts, in their light
		o = tuft_foot(xz, wob, nz, px_m);
	} else {
	// world-pinned stipple at 0.25 m and 1 m (pixel art speckle), soft blotches at 9 m and 40 m
	vec2 q = floor(nz * 4.0);
	float s1 = px_hash(q);
	float s2 = px_hash(floor(nz));
	if (plw > 0.5) {
		// (on plain painted ground those two drew a grid of diamonds: grain in the picture's own cells, and soft spots)
		vec2 wq = nz - floor(nz / 512.0) * 512.0;
		s1 = gr_hash(floor(vec2(dot(wq, normalize(INV_VIEW_MATRIX[0].xz)), dot(wq, -normalize(INV_VIEW_MATRIX[2].xz))) / (vec2(0.07, 0.10) * dot_g)));
		s2 = px_noise(nz / 1.7 + 13.0);
	}
	float b1 = px_noise(nz / 9.0);
	float b2 = px_noise(nz / 40.0 + 3.0);
	float detail = 1.0 - smoothstep(60.0, 260.0, view_m);
	// dry ground palette (style guide: ochre sand, pale wash, cracked clay), display space
	vec3 sand = mix(vec3(0.84, 0.62, 0.41), vec3(0.89, 0.69, 0.47), b1);
	sand = mix(sand, vec3(0.80, 0.56, 0.37), smoothstep(0.55, 0.8, b2) * 0.7);
	// wind ripples: long soft dune lines across the wind, bent by the blotches
	float rip = sin(dot(nz, vec2(0.36, 0.93)) * 1.15 + b1 * 7.0 + b2 * 11.0);
	sand *= 1.0 + (smoothstep(0.55, 0.95, rip) * 0.045 - smoothstep(-0.2, -0.75, rip) * 0.035) * detail;
	sand *= 1.0 + (s1 - 0.5) * 0.05 * detail + (s2 - 0.5) * 0.03;
	// sparse grit and pale grains
	sand = mix(sand, vec3(0.70, 0.50, 0.34), step(0.988, s1) * detail * (1.0 - sand_v2));
	sand = mix(sand, vec3(0.94, 0.80, 0.60), step(0.992, px_hash(q + 17.0)) * detail * (1.0 - sand_v2));
	float s_grav = 0.0;
	float s_crust = 0.0;
	float rk = max(k.b, smoothstep(0.35, 0.6, slope));
	// 12-24 speed over the forest: the sand's fine detail is only worked out where some sand shows (not under
	// moss or rock, which cover it fully)
	// (the wide land keeps its clearings just under where trees and the canopy begin: green there, not sand)
	float green = mix(smoothstep(0.25, 0.75, k.r), smoothstep(0.26, 0.45, k.r), smoothstep(0.0, 1.0, land_wide(xz)));
	float sand_w = (1.0 - rk) * (1.0 - green);
	// 12-29: nor under mud, nor on the river bed where the water over it is too deep to see it: that pays for the mud
	float mudk = 0.0;
	if (mud_on > 0.5 && (abs(crk) < 17.0 || length(xz - vec2(-560.0, 250.0)) < 56.0)) {
		mudk = mud_k(xz) * (1.0 - rk) * (1.0 - smoothstep(0.35, 0.6, k.g));
		sand_w *= 1.0 - step(0.55, mudk);
	} else if (feel.y > 0.05 && over > -90.0) {
		mudk = land_mud(feel.y, over, gro.y) * (1.0 - rk);
		sand_w *= 1.0 - step(0.55, mudk);
	}
	sand_w *= 1.0 - step(0.30, k.g);
	if (away > 0.5 && land_snow_w(xz, wob) > 0.9) {
		sand_w = 0.0;                    // nor under snow
	}
	// 12-30: nor under the pad's concrete, which covers it all but for its last metres
	float sq = max(abs(xz.x), abs(xz.y));
	sand_w *= step(31.4, sq);
	if (sand_v2 > 0.5 && detail > 0.0 && sand_w > 0.004) {
		sand = sand_detail(sand, nz, b1, b2, detail, normalize(INV_VIEW_MATRIX[0].xz), -normalize(INV_VIEW_MATRIX[2].xz), max(px_m, 0.01), dot_g, s_grav, s_crust);
	}
	// far country has its own ground: white salt, red canyon sand (land.gdshaderinc)
	float tint = land_tint_w(xz, wob);
	if (tint != 0.0) {
		sand = mix(sand, mix(vec3(0.88, 0.85, 0.78), sand * vec3(0.98, 1.10, 1.32), 0.35), max(tint, 0.0) * 0.9);
		sand = mix(sand, sand * vec3(0.78, 0.60, 0.56), max(-tint, 0.0));
		// 12-31: a dried lake: plates of white crust 3 m across, pushed up into pale ridges where they meet, a thin shade
		// along each ridge, some plates still damp and grey-rose. Only worked out where there is salt
		if (tint > 0.25 && sand_w > 0.004) {
			float sk = smoothstep(0.25, 0.8, tint);
			vec2 pq = nz / 3.1 + vec2(b1, b2) * 0.45;
			vec2 pc = floor(pq);
			vec2 pf = pq - pc;
			float d1 = 9.0, d2 = 9.0;
			vec2 pid = vec2(0.0);
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 o = vec2(float(i), float(j));
					vec2 h = mod(pc + o, 61.0);
					vec2 r = o + 0.12 + 0.76 * vec2(px_hash(h), px_hash(h + 37.0)) - pf;
					float dd = dot(r, r);
					if (dd < d1) { d2 = d1; d1 = dd; pid = h; } else if (dd < d2) { d2 = dd; }
				}
			}
			float gap = sqrt(d2) - sqrt(d1);          // 0 on the line between two plates
			float one = px_hash(pid + 11.0);
			vec3 crust = mix(vec3(0.70, 0.73, 0.77), vec3(0.755, 0.775, 0.80), one);
			crust = mix(crust, vec3(0.64, 0.60, 0.62), step(0.88, one) * 0.45);      // a damp one
			crust *= 0.97 + 0.05 * s1 * detail;
			float pxw = max(px_m, 0.02) / 3.1;
			float line = 1.0 - smoothstep(0.05, 0.05 + max(0.05, pxw), gap);
			float shade = (1.0 - smoothstep(0.12, 0.24, gap)) * (1.0 - line);
			float fine = 1.0 - smoothstep(0.07, 0.20, pxw);      // from high up the lines melt into the white
			fine *= 0.25 + 0.75 * smoothstep(0.32, 0.62, px_noise(nz / 9.0 + 5.0));      // and here and there the crust lies smooth
			crust = mix(crust, vec3(0.93, 0.94, 0.94), line * 0.8 * fine);
			crust *= 1.0 - shade * 0.16 * fine;
			sand = mix(sand, crust, sk * mix(0.80, 0.94, smoothstep(0.2, 0.6, b2)));
		}
	}
	// high country is bare grey stone and grit
	float high = smoothstep(150.0, 235.0, wpos.y + (b1 - 0.5) * 50.0) * land_wide(xz);
	sand = mix(sand, vec3(dot(sand, vec3(0.34))) * vec3(0.98, 0.95, 0.90), high * 0.8);
	// 12-31: and between the stones a thin moor holds on: bleached bent grass, darker heath where it is damp, brown peat
	// in the lowest places, with grit showing through. Never on salt or red land, and only worked out up here
	if (high > 0.1 && sand_w > 0.004) {
		float m1 = px_noise(nz / 17.0 + vec2(b2, b1) * 0.9 + 7.0);
		float m2 = px_noise(nz / 2.3 + 29.0);
		float moor = smoothstep(0.30, 0.52, m1 + (m2 - 0.5) * 0.45 + (s2 - 0.5) * 0.10);
		moor *= smoothstep(0.1, 0.55, high) * (1.0 - smoothstep(0.06, 0.20, slope)) * (1.0 - abs(tint));
		vec3 bent = mix(vec3(0.62, 0.58, 0.39), vec3(0.54, 0.53, 0.34), m2);
		vec3 heath = mix(vec3(0.45, 0.47, 0.30), vec3(0.38, 0.41, 0.27), b1);
		vec3 mo = mix(bent, heath, smoothstep(0.50, 0.68, m1 + (m2 - 0.5) * 0.3));
		mo = mix(mo, vec3(0.37, 0.31, 0.25), smoothstep(0.66, 0.80, b2 + (m2 - 0.5) * 0.25) * 0.7);
		mo *= 1.0 + (s1 - 0.5) * 0.16 * detail + (s2 - 0.5) * 0.06;
		mo = mix(mo, vec3(0.71, 0.66, 0.46), step(0.95, s1) * detail * 0.7);      // a dry stalk in the light
		sand = mix(sand, mo, moor * 0.92);
	}
	// out on the planet every land has its own plain ground (PlanetRecipe.LANDS), laid over the sand and what lies in it
	vec4 paint = away > 0.0 || planet_on > 0.0 ? land_paint_w(xz, wob) : vec4(0.0);
	if (paint.a > 0.0) {
		paint = mix(paint, vec4(0.80, 0.69, 0.51, 0.7), beach);
		float lum = dot(sand, vec3(0.42, 0.40, 0.18)) / 0.655;
		vec3 pc = paint.rgb * mix(1.0, lum, 0.8) * (0.93 + 0.14 * smoothstep(0.25, 0.75, b2)) * (1.0 + (s2 - 0.5) * 0.05);
		sand = mix(sand, pc, paint.a);
	}
	vec3 c = sand;
	// rock and steep ground: banded cliff rock
	// (bands finer than a few art pixels, on long far slopes, turned into swimming stripes: there they melt together.
	// The wide land's gentle slopes get broad, broken beds instead of a line every 3 m)
	float band_h = mix(3.2, 11.0, land_wide(xz));
	float band = step(0.5, fract(wpos.y / band_h + b1 * mix(0.4, 0.8, land_wide(xz))));
	band = mix(band, 0.5, smoothstep(0.12, 0.3, px_y / band_h));
	vec3 rockc = mix(vec3(0.66, 0.43, 0.31), vec3(0.78, 0.56, 0.39), band);
	rockc *= 0.92 + 0.14 * s2;
	rockc = mix(rockc, rockc * vec3(0.92, 0.70, 0.60), max(-tint, 0.0));
	rockc = mix(rockc, vec3(dot(rockc, vec3(0.36))) * vec3(0.97, 0.96, 0.95), high * 0.85);
	if (paint.a > 0.0) {      // each land's rock leans to its own ground: grey under snow and moor, near black in the lava
		vec3 pr = vec3(dot(rockc, vec3(0.36))) * mix(vec3(0.98, 0.97, 0.96), paint.rgb * 1.5, 0.45);
		rockc = mix(rockc, pr, paint.a);
	}
	if (plw > 0.5 && max(length(shp.xy), 0.0) > 0.35) {
		// out on the planet what is steep is real rock, bed on bed
		float up = length(shp.xy);
		float sandy = ink.w * step(13.5, ink1.a * 255.0);      // (a dune is sand to its steepest side)
		float st = smoothstep(0.62, 1.15, up + (b1 - 0.5) * 0.25 + (s2 - 0.5) * 0.12) * (1.0 - sandy);
		rk = max(k.b, st);
		vec3 rc = mix(vec3(0.70, 0.49, 0.345), vec3(0.72, 0.40, 0.27), max(-tint, 0.0));
		rc = mix(rc, vec3(dot(rc, vec3(0.36))) * mix(vec3(0.98, 0.97, 0.96), paint.rgb * 1.5, 0.45), paint.a * (1.0 - max(-tint, 0.0) * 0.8));
		vec2 rx = normalize(INV_VIEW_MATRIX[0].xz);
		float ru = dot(nz - floor(nz / 512.0) * 512.0, rx);
		float ikd = floor(ink1.a * 255.0 + 0.5);
		if (ink.w > 0.5 && ikd > 1.5 && ikd < 2.5) {
			// cinder: loose black and rust, in the layers it fell in; only the crater's own walls stand as rock
			st = smoothstep(1.0, 1.4, up);
			float lay = px_noise(vec2((wpos.y + sink) / 1.9 + px_noise(nz / 17.0) * 1.6, 4.0));
			vec3 cc = mix(ink1.rgb * 1.25, ink2.rgb * 1.35, smoothstep(0.42, 0.60, lay));
			cc = mix(cc, vec3(0.50, 0.34, 0.24), smoothstep(0.70, 0.78, lay) * 0.6);
			rockc = mix(rockc, cc * mix(0.80, 1.16, gr_hash(floor(vec2(ru, (wpos.y + sink) * 1.2) / 0.30))), st);
			rk = max(k.b * 0.3, st);
		} else if (ink.w > 0.5 && ikd > 7.5 && ikd < 13.5) {
			rockc = mix(rockc, sp_own_rock(ikd, rc, ink1.rgb, ink2.rgb, nz, ru, wpos.y + sink, max(px_m, 0.01)), smoothstep(0.45, 0.75, up));
			rk = max(rk, smoothstep(0.45, 0.75, up));
		} else {
			rockc = mix(rockc, sp_cliff(rc, nz, ru, wpos.y + sink, smoothstep(0.7, 1.6, up), max(px_m, 0.01), 1.0), st);
		}
		// loose stones on what is too steep for soil and not steep enough for rock
		float scree = smoothstep(0.38, 0.62, up) * (1.0 - st) * (1.0 - sandy);
		float ch = gr_hash(floor(vec2(dot(nz - floor(nz / 512.0) * 512.0, rx), (wpos.y + sink) * 1.4) / 0.55));
		c = mix(c, rc * mix(0.74, 1.12, ch), scree * 0.55 * step(0.45, ch + scree * 0.3));
	}
	c = mix(c, rockc, rk);
	if (plw > 0.5) {
		green *= 1.0 - rk;               // (no moss over a bare wall)
	}
	// forest floor: moss, needles, dark loam
	vec3 moss = mix(vec3(0.30, 0.40, 0.21), vec3(0.40, 0.50, 0.26), b1);
	moss = mix(moss, vec3(0.36, 0.31, 0.21), smoothstep(0.6, 0.85, b2) * 0.6);
	moss *= 1.0 + (s1 - 0.5) * 0.12 * detail;
	moss = mix(moss, vec3(0.52, 0.52, 0.30), step(0.975, s1) * detail);
	moss = mix(moss, paint.rgb * (0.85 + 0.35 * dot(moss, vec3(0.9))), paint.a * 0.75);
	c = mix(c, moss, green);
	if (plw > 0.0 && detail > 0.0 && k.g < 0.02 && (feel.w > 0.05 || feel.z > 0.05)) {
		vec2 wq = nz - floor(nz / 512.0) * 512.0;
		c = land_floor(c, wq, vec2(dot(wq, normalize(INV_VIEW_MATRIX[0].xz)), dot(wq, -normalize(INV_VIEW_MATRIX[2].xz))), feel, gro, paint.rgb, b1, b2, rk, detail, max(px_m, 0.01), dot_g);
	}
	// the clearing (Grigor 12-22 NOTE: "the grass seems repetitive and not really showing grass details"): a meadow
	// drawn the way pixel artists draw grass, in screen columns one art pixel wide: blades as short upright strokes,
	// lit at the tip and dark at the root, so the field reads as grass and not as noise. Over that: long-grass and
	// short-grass patches, lush and dry swathes, clumps that stand up with a shadow at their foot, a few bare scuffs,
	// clover, and flowers that grow in clusters of one colour. The 0.25 m world stipple is gone here (it drew a grid
	// of diamonds under the 45-degree camera).
	float md = length(xz - meadow.xy);
	float mk = smoothstep(meadow.z + 12.0, meadow.z - 14.0, md + (b1 - 0.5) * 16.0);
	// 12-31: and so does every grassy land of the planet, in its own greens and straw, thick and thin by its patches
	bool pgrass = plw > 0.0 && feel.x > 0.02;
	if (pgrass) {
		mk = land_grass(feel.x, gro) * (1.0 - rk) * (1.0 - step(0.3, mudk)) * step(k.g, 0.01);
		mk = smoothstep(0.12, 0.62, mk + (px_noise(nz / 1.1 + 3.0) - 0.5) * 0.35);
	}
	if (mk > 0.0) {
		vec2 mq = pgrass ? nz : xz - meadow.xy;                 // small numbers: the hashes hold on phone GPUs
		vec2 sr = normalize(INV_VIEW_MATRIX[0].xz);
		vec2 su = -normalize(INV_VIEW_MATRIX[2].xz);      // screen up, on the ground
		vec2 mw = pgrass ? nz - floor(nz / 512.0) * 512.0 : mq;
		vec2 sv = vec2(dot(mw, sr), dot(mw, su));
		float edge_t = pgrass ? smoothstep(0.55, 0.9, gro.y) * 0.6 : smoothstep(meadow.z - 16.0, meadow.z + 4.0, md);      // long grass towards the trees
		float lush = smoothstep(0.3, 0.75, px_noise(mq / 7.0 + 11.0 + b1 * 1.5));
		float dry = smoothstep(0.55, 0.85, px_noise(mq / 12.0 + 41.0 + b2)) * (1.0 - edge_t * 0.6);
		float tall = clamp(smoothstep(0.5, 0.78, px_noise(mq / 5.0 + 23.0 + b2 * 2.0)) + edge_t, 0.0, 1.0);
		float bare = smoothstep(0.8, 0.9, px_noise(mq / 3.2 + 71.0)) * (1.0 - tall) * (1.0 - edge_t);
		vec3 gr = mix(vec3(0.43, 0.56, 0.24), vec3(0.32, 0.48, 0.19), lush);
		gr = mix(gr, vec3(0.58, 0.58, 0.31), dry * 0.7);
		if (pgrass) {
			gr = mix(paint.rgb * 1.05, paint.rgb * vec3(0.76, 0.92, 0.68), lush);
			gr = mix(gr, paint.rgb * vec3(1.24, 1.12, 0.94) + 0.02, dry * 0.8);
		}
		gr = mix(gr, gr * vec3(0.90, 0.94, 0.88), tall * 0.5);      // long grass holds more shade
		vec3 gpx = sward(gr, paint.rgb, pgrass, sv, mq, dot_g, lush, dry, tall, bare, detail, px_m);
		if (dot_k > 0.0) {
			gpx = mix(gpx, sward(gr, paint.rgb, pgrass, sv, mq, dot_g * 2.0, lush, dry, tall, bare, detail, px_m), dot_k);
		}
		c = mix(c, gpx, mk);
	}
	// worn path
	c = mix(c, c * vec3(1.05, 0.99, 0.92) + vec3(0.03, 0.025, 0.01), k.a * 0.8);
	// Halden: tyre ruts and the foot paths from every door (Grigor 12-21: "it hasn't been walked or driven on")
	vec2 wear_v = vec2(0.0);
	if (wear_rect.z > 0.0) {
		vec2 wu = (xz - wear_rect.xy) / wear_rect.zw;
		if (wu.x > 0.0 && wu.y > 0.0 && wu.x < 1.0 && wu.y < 1.0) {
			wear_v = texture(wear, wu).rg;
		}
	}
	float way_rim = 0.0;
	float way_px = px_m;
	if (road_n > 0) {
		// a road nobody built: packed by wheels, two ruts that wander, a paler strip left between them
		float rd = 1e6;                 // metres from its edge
		float across = 0.0;
		float kind = 0.0;
		float worn = 1.0;
		for (int i = 0; i < road_n; i++) {
			vec2 ra = road_seg[i].xy;
			vec2 rb = road_seg[i].zw - ra;
			vec2 rp = xz - ra;
			float rl = max(dot(rb, rb), 0.01);
			vec2 off = rp - rb * clamp(dot(rp, rb) / rl, 0.0, 1.0);
			float d2 = dot(off, off);
			if (d2 > 81.0) {                // nowhere near this one
				continue;
			}
			float dd = sqrt(d2);
			float half_w = road_kind[i] < 0.5 ? 3.0 : (road_kind[i] < 1.5 ? 2.1 : (road_kind[i] < 2.5 ? 1.2 : 0.55));
			if (dd - half_w < rd) {
				rd = dd - half_w;
				kind = road_kind[i];
				worn = road_wear[i];
				across = sign(rb.x * rp.y - rb.y * rp.x) * dd;
			}
		}
		if (rd < 5.0) {
			float rough = (b2 - 0.5) * 1.6 + (s2 - 0.5) * 0.5;
			float soft = max(way_px - 0.25, 0.0);
			// less used, it is fainter and breaks up into bits of track with drifted ground between them
			float still = smoothstep(0.02, 0.55, worn);
			still *= mix(smoothstep(0.62 - worn * 0.75, 0.80 - worn * 0.75, px_noise(xz / 7.0 + 71.0) * 0.7 + px_noise(xz / 2.3 + 5.0) * 0.3), 1.0, smoothstep(0.6, 0.95, worn));
			vec2 wear_was = wear_v;
			if (kind < 0.5) {
				across += (px_noise(xz / 17.0 + 3.0) - 0.5) * 2.2;
				float pk = 1.0 - smoothstep(2.0, 3.7, abs(across) + rough);
				float lane = abs(abs(across) - 1.5);                  // two lanes, a pair of ruts in each
				float rut = 1.0 - smoothstep(0.16, 0.42, abs(lane - 0.95) + soft);
				rut *= smoothstep(0.25, 0.6, px_noise(xz / 5.0 + 31.0));
				wear_v = max(wear_v, vec2(rut * 0.55, pk * (0.72 - 0.25 * step(abs(across), 0.45))));
			} else if (kind < 1.5) {
				// a back road: one pair of wheel lines, what grew between them still there, sand blown over it in places
				across += (px_noise(xz / 13.0 + 7.0) - 0.5) * 1.8;
				float wl = abs(abs(across) - 1.15);
				float pk = 1.0 - smoothstep(0.35, 0.95, wl + rough * 0.45);
				float rut = 1.0 - smoothstep(0.14, 0.36, wl + soft);
				float blown = 0.45 + 0.55 * smoothstep(0.25, 0.55, px_noise(xz / 23.0 + 11.0));
				wear_v = max(wear_v, vec2(rut * 0.42, pk * 0.66) * blown);
			} else {
				// feet and hooves: a path is an uneven strip with a trodden middle, a walking path one line of steps wide
				float w = (kind < 2.5 ? 1.0 : 0.42) * mix(0.45, 1.0, worn);      // (up to a fifth wider where many go)
				across += (px_noise(xz / 9.0 + 19.0) - 0.5) * (kind < 2.5 ? 1.6 : 1.3);
				float side = abs(across) + rough * w * 0.42;
				float pk = 1.0 - smoothstep(w * 0.8, w * 1.3, side);
				float gone = (0.55 + 0.45 * smoothstep(0.2, 0.45, px_noise(xz / 19.0 + 43.0))) * (1.0 - smoothstep(w * 0.8, w * 1.5, way_px));      // gone from high up, before it breaks into dashes
				float mid = 1.0 - smoothstep(w * 0.2, w * 0.6, abs(across) + soft);      // the one line everybody steps in
				wear_v = max(wear_v, vec2(mid * (kind < 2.5 ? 0.16 : 0.10), pk * (kind < 2.5 ? 0.95 : 0.85)) * gone);
				way_rim = smoothstep(w * 1.05, w * 1.35, side) * (1.0 - smoothstep(w * 1.7, w * 2.3, side)) * gone * still;      // swept out to both sides
			}
			wear_v = max(wear_was, wear_v * still);
		}
	}
	// where moss grew, walking has worn it through to brown earth with needles pressed in
	c = mix(c, mix(vec3(0.50, 0.37, 0.25), vec3(0.42, 0.31, 0.21), b2) * (0.95 + 0.10 * s1), smoothstep(0.15, 0.7, wear_v.g + (s2 - 0.5) * 0.25) * smoothstep(0.12, 0.26, k.r) * smoothstep(0.0, 1.0, land_wide(xz)) * 0.92);
	c = mix(c, c * vec3(0.84, 0.79, 0.74), wear_v.g * 0.85);      // packed earth: darker, browner, dust swept off
	c *= 1.0 + 0.07 * way_rim;
	c = mix(c, vec3(0.62, 0.53, 0.45) * (0.75 + 0.5 * px_hash(floor(xz / 0.3) + 7.0)), step(0.955, px_hash(floor(xz / 0.3))) * step(0.35, way_rim));      // small stones kicked aside
	// pad: a square of pale concrete tiles (fits the 58 m Brask), a dotted landing circle, sand drifting over the edges
	float pd = length(xz);
	float padk = 0.0;                    // the pad's bare concrete
	if (sq < 36.0) {
		vec2 g = fract(xz / 4.0);
		float seam = max(step(g.x, 0.035), step(g.y, 0.035));
		vec3 conc = vec3(0.67, 0.66, 0.63) * (0.95 + 0.07 * px_hash(floor(xz / 4.0))) * (1.0 - seam * 0.12);
		conc *= 1.0 + (s1 - 0.5) * 0.04;
		// stains under the ship and tyre-dark arcs
		conc *= 1.0 - smoothstep(0.55, 0.9, px_noise(xz / 7.0)) * 0.12 * (1.0 - smoothstep(10.0, 24.0, pd));
		float ang = atan(xz.y, xz.x);
		float dots = step(abs(pd - 24.0), 0.55) * step(0.6, fract(ang * 48.0 / 6.2832));
		float line = step(abs(pd - 22.6), 0.18);
		conc = mix(conc, vec3(0.88, 0.62, 0.20), dots);
		conc = mix(conc, conc * 0.78, line);
		// edge kerb + drifting sand
		float drift = px_noise(xz / 3.0) * 2.4 + px_noise(xz / 11.0) * 2.5;
		float edge = smoothstep(33.5 + drift * 0.4, 31.5 + drift * 0.2, sq);
		conc = mix(conc, conc * 0.82, step(31.8, sq) * step(sq, 32.4));
		c = mix(c, conc, edge);
		padk = edge;
	}
	// pad edge lights: flush fixtures set into the kerb every 8 m (a landing pad's own lights, not street lamps)
	float lens = 0.0;
	if (sq > 30.5 && sq < 33.5) {
		vec2 along = abs(xz.x) > abs(xz.y) ? vec2(xz.y, abs(xz.x)) : vec2(xz.x, abs(xz.y));
		float cell = abs(fract((along.x + 4.0) / 8.0) - 0.5) * 8.0;      // distance to the nearest fixture along the edge
		float box = max(cell, abs(along.y - 32.1));
		c = mix(c, vec3(0.24, 0.23, 0.22), step(box, 0.34));
		lens = step(box, 0.2);
		c = mix(c, vec3(0.95, 0.72, 0.40), lens * 0.6);
	}
	float pool_sky = liq > 1.5 && liq < 2.5 && ink.x > 0.4 ? 0.35 : 0.0;
	// a sight's own ground: cinder, sinter, dust thrown out (ink1: its colour)
	if (ink.w > 0.01) {
		float sm_ = ink.y * (1.0 - rk * 0.6);
		if (liq > 1.5 && liq < 2.5) {
			c = sp_spring(ink.x, ink.y, ink1.rgb, ink2.rgb, nz, c);
		} else if (liq > 2.5 && liq < 6.5 && ink.x > 0.0) {
			c = sp_pool(liq, ink.x, ink.y, nz - floor(nz / 512.0) * 512.0, ink1.rgb, TIME * time_k, max(px_m, 0.01), pool_sky);
		} else if (sm_ > 0.02) {
			float gr = gr_hash(floor(vec2(dot(nz - floor(nz / 512.0) * 512.0, normalize(INV_VIEW_MATRIX[0].xz)), dot(nz - floor(nz / 512.0) * 512.0, -normalize(INV_VIEW_MATRIX[2].xz))) / vec2(0.16, 0.20)));
			float two = px_noise(nz / 13.0 + 3.0) * 0.6 + b1 * 0.4;
			vec3 mc = mix(ink1.rgb, ink2.rgb, abs(ink1.a * 255.0 - 2.0) < 0.5 ? smoothstep(0.70, 0.95, ink.y + (two - 0.5) * 0.35) : smoothstep(0.50, 0.78, two));
			mc *= mix(0.86, 1.14, gr) * (0.92 + 0.16 * b2);
			// in the lava land the crust, the ash and the clinker go on through it, stained with its colour
			float cin = smoothstep(0.1, 0.6, feel.z) * detail;
			mc *= mix(1.0, clamp(dot(c, vec3(0.3, 0.55, 0.15)) / 0.30, 0.35, 1.75), cin * 0.85);
			c = mix(c, mc, smoothstep(0.15, 0.65, sm_ + (s2 - 0.5) * 0.3) * mix(1.0, 0.80, cin));
		}
	}
	if (cold > 0.0) {
		c = mix(c, sp_crust(nz, max(px_m, 0.01)), cold);
	} else if (lav.w < 0.5 && lav.z < 0.7 && lav.x < 0.0 && ink.w < 0.5) {
		c *= 1.0 - 0.55 * (1.0 - smoothstep(0.10, 0.18 + max(px_m * 0.5, 0.05), lav.z + (px_noise(nz / 0.8) - 0.5) * 0.25)) * detail;      // where such a stream has run dry: a black crack
	}
	// wet ground darkens near water
	float wet = smoothstep(0.0, 0.08, k.g);
	if (over < 0.0 && over > -1.0) {      // sand and soil stay dark where the water has just been
		wet = max(wet, (1.0 - smoothstep(0.12, 0.42, -over + (b1 - 0.5) * 0.3)) * 0.8 * (1.0 - ink.w * step(2.5, liq)));
	}
	c = mix(c, c * vec3(0.62, 0.6, 0.6), wet * 0.7);
	// mud (Grigor 12-29: "near bodies of water there should be muddy sections"): dark silt in stepped tones, wet and shiny
	// by the water, stiffening to a paler cracked skin at its dry edge; small clods; prints go deep in it and hold water
	float mud_wet = 0.0;
	if (mudk > 0.0) {
		if (mudk > 0.02) {
			float m1 = px_noise(nz / 0.9 + 3.0);
			float m2 = px_noise(nz / 0.34 + 21.0);
			float body_m = step(0.34, mudk + (m2 - 0.5) * 0.25);            // a hard, ragged edge
			mud_wet = smoothstep(0.45, 0.85, mudk + (m1 - 0.5) * 0.3);
			vec3 mc = mix(vec3(0.47, 0.35, 0.25), vec3(0.29, 0.205, 0.145), floor(mud_wet * 3.0 + m2 * 0.9) / 3.0);
			mc = mix(mc, mc * vec3(0.82, 0.90, 0.82), green * 0.7);      // forest mud: blacker, greener
			if (plw > 0.5) {
				mc = mix(mc, vec3(dot(mc, vec3(0.36))) * vec3(1.0, 0.94, 0.80), 0.55);      // a swamp's: grey-brown peat
			}
			// clods: one chance in each cell, a lit top and its own shadow at the foot (screen-aligned, like the pebbles)
			vec2 wq = nz - floor(nz / 512.0) * 512.0;
			vec2 sv = vec2(dot(wq, normalize(INV_VIEW_MATRIX[0].xz)), dot(wq, -normalize(INV_VIEW_MATRIX[2].xz)));
			vec2 pc = floor(sv / 0.30);
			float ph = gr_hash(pc + 3.0);
			if (ph < (0.20 + 0.22 * m1) * detail) {
				float cr = mix(0.035, 0.10, gr_hash(pc + 11.0) * gr_hash(pc + 12.0));
				float cs = smoothstep(1.0, 2.0, 2.0 * cr / max(px_m, 0.01));      // (not when thinner than a dot)
				vec2 dq = sv - (pc + 0.3 + vec2(gr_hash(pc + 5.0), gr_hash(pc + 8.0)) * 0.4) * 0.30;
				vec2 er = vec2(cr * mix(1.0, 1.7, gr_hash(pc + 15.0)), cr * 0.75);
				float bd = step(length(dq / er), 1.0);
				float sh = step(length((dq + vec2(-0.2 * cr, 0.6 * cr)) / (er * 1.15)), 1.0) * (1.0 - bd);
				mc *= 1.0 - sh * 0.30 * cs;
				mc *= 1.0 + bd * mix(-0.06, 0.34, step(0.1 * er.y, dq.y)) * cs;
			}
			// the dry edge cracks into plates
			vec2 cq = (nz - floor(nz / 512.0) * 512.0) / 0.55;
			float ck = min(abs(fract(cq.x + px_noise(cq) * 1.6) - 0.5), abs(fract(cq.y + px_noise(cq + 9.0) * 1.6) - 0.5));
			mc *= 1.0 - (1.0 - step(0.06, ck)) * (1.0 - mud_wet) * 0.28 * detail * smoothstep(0.12, 0.05, px_m);
			c = mix(c, mc, body_m * 0.94);
			mudk *= body_m;
			mud_wet *= body_m;
			wet = max(wet, mudk);
		} else {
			mudk = 0.0;
		}
	}
	vec3 base = c;
	// the snow land (12-31, snow_ground.gdshaderinc)
	float snk = 0.0;
	float pit = 1.0;
	float glint = 0.0;
	float sn = paint.a > 0.0 ? land_snow_w(xz, wob) : 0.0;
	if (ink.w > 0.5 && liq > 1.5) {          // warm ground and open pools keep no snow
		sn *= 1.0 - max(step(0.0, ink.x), liq > 2.5 && liq < 3.5 ? 0.0 : smoothstep(0.10, 0.35, ink.y));
	}
	if (sn > 0.01) {
		vec2 rise = -n.xz / max(n.y, 0.05);
		snk = snow_ground(xz, nz, sn, vec3(plw >= 1.0 && over > 0.0 ? PL_SEA : wpos.y + sink, rise), rk, normalize(INV_VIEW_MATRIX[2].xyz), detail, max(px_m, 0.01), base, n, pit, glint);
	}
	// tracks (tyres, boots): pressed sand reads darker and a little cooler; faint on rock, gone in water
	float in_water = smoothstep(0.02, 0.2, k.g);
	// boot prints (12-23): how the ground takes them: dry sand slumps soft, packed paths and crust hold an edge,
	// the wet bank keeps a crisp dark print, grass is pressed flat (no rim), rock barely shows one
	float own = 0.0;
	vec4 bp = vec4(0.0);
	vec4 pw = vec4(0.0);             // what the nearest print is pressed into (trail_prints_at: who)
	float b_grass = green;
	if (mk > 0.0) {
		b_grass = max(b_grass, mk);
	}
	bool tracked = trail_near(xz);
	if (sand_v2 > 0.5 && tracked) {
		bp = trail_prints_at(xz, max(wet, smoothstep(0.25, 0.7, mud_soak) * 0.8), own, pw) * (1.0 - in_water);
		pw.z *= 1.0 - in_water;
	}
	// Grigor 12-24 ("footprints hard to see zoomed out"): zoomed out, the pressed texel under each print darkens too,
	// so a walked line still reads when a print is smaller than an art pixel
	float zf = smoothstep(48.0, 95.0, px_lod.y) * ruts;
	float trk = !tracked ? 0.0 : trail_track(xz) * (1.0 - rk * 0.75) * (1.0 - in_water) * (1.0 - own * (1.0 - zf * (pw.x > 7.5 && pw.x < 8.5 ? 0.0 : (pw.x > 4.5 && pw.x < 5.5 ? 0.3 : 0.75)))) * (1.0 - padk);
	float rut_water = 0.0;
	vec4 ty;
	vec3 ld;
	vec2 fw;
	if (tracked && ruts > 0.5 && sand_v2 > 0.5 && tyre_at(xz, ty, ld, fw)) {
		// a tyre's track, by what it rolled over (Grigor 12-30: "Tracks should be adapting to the terrain and surface"):
		//   loose sand   a wide, slumped rut with a pushed-up rim          packed earth, salt  shallow, a crisp tread
		//   grass        blades laid flat: paler stripes, no hole          forest floor        dark soil torn up
		//   mud, wet     deep, crisp, squeezed-up sides, water in it       gravel              stones pushed aside
		//   the pad and bare rock don't give: only the sand, mud or water on the tyres comes off, and rubber in a skid
		trk = 0.0;
		float hard = max(padk, rk * 0.9);
		float soaked = smoothstep(0.25, 0.7, mud_soak) * (1.0 - hard);
		float wetg = max(max(wet, mudk), soaked);
		float salt = max(tint, 0.0);
		float firm = clamp(max(max(wear_v.g, k.a * 0.9), max(s_crust * 0.7, salt)), 0.0, 1.0) * (1.0 - wetg);
		float grass = max(b_grass, mk) * (1.0 - hard);
		float lawn = mk * (1.0 - hard);
		float give = ty.x * (1.0 - hard) * (1.0 - in_water);
		float w = max(mix(0.235, 0.175, max(max(firm, hard), wetg)), min(px_lod.z * 0.7, 0.32));
		float soft = mix(0.42, 0.10, max(max(firm, hard), wetg));
		float au = abs(ty.y);
		float e = clamp((au - w * (1.0 - soft)) / (w * soft * 1.4), 0.0, 1.0);
		float pin = 1.0 - e * e * (3.0 - 2.0 * e);
		float dpin = -6.0 * e * (1.0 - e) * sign(ty.y);
		float near = 1.0 - zf;
		float lug = step(ty.z, 0.46);
		vec2 lq = xz - floor(xz / 16.0) * 16.0;
		vec2 cell = vec2(floor(ty.y / 0.07), floor(dot(lq, fw) / 0.07));
		float gh = px_hash(floor(xz / 0.09));
		if (give > 0.0) {
			float depth = clamp(ty.w * 1.1, 0.0, 1.0) * mix(1.0, 0.5, firm) * mix(1.0, 0.4, lawn) * (1.0 - s_grav * 0.35) * give;
			// the floor of the rut
			vec3 fl_ = vec3(0.30, 0.32, 0.30) * (1.0 + mudk * 0.7) * mix(vec3(1.0), vec3(1.25), soaked);
			base *= 1.0 - pin * depth * fl_ * (1.0 - grass);
			// the tread across it: slumps in dry sand, a clean cast in packed earth, mud and wet ground
			float cast = mix(mix(0.13, 0.24, firm), 0.30, wetg) * (1.0 - s_grav * 0.7) * (1.0 - grass * 0.75);
			base *= 1.0 - pin * lug * cast * give * near;
			base *= 1.0 + pin * (1.0 - lug) * cast * 0.35 * give * near;
			// the ground it pushed aside, along both sides: loose sand paler, mud squeezed up, gravel in stones
			float rim = smoothstep(w * (1.0 + soft * 0.3), w * (1.0 + soft * 0.3) + 0.04, au) * (1.0 - smoothstep(w + 0.07, w + 0.13, au));
			base *= 1.0 + rim * give * (0.10 * (1.0 - firm) * (1.0 - wetg) * (1.0 - grass) + 0.30 * mudk);
			base *= 1.0 + rim * give * s_grav * mix(-0.25, 0.30, step(0.5, gh)) * near;
			// salt: the white crust is broken through to the damp grey under it, flakes along the edge
			base = mix(base, vec3(0.62, 0.55, 0.47) * (0.94 + 0.12 * gh), pin * give * salt * (1.0 - wetg) * 0.55);
			base = mix(base, vec3(0.97, 0.95, 0.90), rim * give * salt * step(0.62, gh) * near * 0.8);
			// grass: the blades lie the way she drove, and catch the light; a scuff of soil here and there
			if (grass > 0.0) {
				float st = px_hash(vec2(floor(ty.y / 0.05), floor((dot(lq, fw) + ty.y * 3.0) / 0.45)));
				vec3 laid = base * mix(vec3(1.10, 1.08, 0.98), vec3(1.30, 1.24, 1.06), st);
				float soil = step(mix(0.36, 0.86, lawn), px_noise(xz / 0.45 + 13.0));
				vec3 dirt = vec3(0.27, 0.21, 0.145) * (0.88 + 0.24 * gh) * (1.0 - lug * 0.22 * near);
				base = mix(base, mix(laid, dirt, soil * mix(0.85, 0.6, lawn)), pin * grass * give);
				base *= 1.0 - rim * grass * give * 0.16;      // the standing blades' shade beside it
			}
			// walls that take the sun
			vec2 acr = vec2(-fw.y, fw.x);
			n = normalize(n - vec3(acr.x, 0.0, acr.y) * dpin * -0.16 * depth * (1.0 - grass * 0.7) * (1.0 + mudk * 0.8));
			rut_water = pin * depth * max(mud_wet, soaked * step(0.55, px_noise(xz / 1.3 + 5.0)));
		}
		if (hard > 0.0) {
			// what came off the tyres, in the shape of the tread: thinner and more broken the less is left on them
			float on = pin * ty.x * hard * (1.0 - in_water);
			float hsh = gr_hash(cell + 7.0);
			float pat = mix(mix(0.30, 1.0, lug), 0.62, zf);
			float thin = 1.0 - smoothstep(0.0, 0.25, hsh - ld.x * 1.15);
			float thinm = 1.0 - smoothstep(0.0, 0.25, hsh - ld.y * 1.15);
			base *= 1.0 - on * ld.z * 0.26 * (1.0 - smoothstep(20.0, 60.0, trail_age(texture(trail_map, (xz - trail_rect.xy) / trail_rect.z).r)));
			base = mix(base, vec3(0.80, 0.585, 0.395) * (0.94 + 0.10 * gh), on * pat * thin * min(ld.x * 1.3, 0.85));
			base = mix(base, vec3(0.36, 0.265, 0.185) * (0.9 + 0.2 * gh), on * pat * thinm * min(ld.y * 1.4, 0.92));
			// rubber: braking hard, or sliding round a corner
			base *= 1.0 - on * smoothstep(0.93, 1.0, ty.w) * 0.34 * mix(0.75, 1.0, lug) * padk;
		}
	}
	trk = max(trk, wear_v.r * 1.1 * (1.0 - in_water));
	if (trk > 0.0) {
		base *= 1.0 - trk * vec3(0.30, 0.32, 0.30) * (1.0 + mudk * 0.7);
	}
	if (bp.x + bp.y + pw.z > 0.0) {
		step_look(base, n, bp, pw, xz, wet, mudk);
	}
	// out on the planet a slope shows which way it leans: hills, cones and banks read as shapes, not as flat colour
	if (plw > 0.5) {
		base *= 1.0 + clamp((dot(n, sun_dir) - sun_dir.y) * 0.95, -0.34, 0.24);
	}
	// V3 drama: the wind ripples are real relief, so a low sun rakes them into light and shadow lines (sand only)
	float sandk = (1.0 - rk) * (1.0 - green) * smoothstep(31.0, 35.0, sq) * (1.0 - wet) * detail;
	if (mk > 0.0) {
		sandk *= 1.0 - mk;
	}
	sandk *= 1.0 - snk;
	sandk *= 1.0 - max(wear_v.g, wear_v.r);        // packed ground has no wind ripples
	if (sandk > 0.0) {
		vec2 rdir = vec2(0.36, 0.93);
		float rph = dot(xz, rdir) * 1.15 + b1 * 7.0 + b2 * 11.0;
		n = normalize(n - vec3(rdir.x, 0.0, rdir.y) * cos(rph) * 0.20 * sandk);
	}
	vec3 lp = wpos + vec3(0.0, sink, 0.0);      // the far ring is drawn a little low: light it at the land's real height
	// a cliff on the planet is steeper than the height picture is fine: its shade comes from which way it faces, and the
	// shadows that fall on it are looked up a little way out from the wall (else it shades itself in stripes)
	float stp = plw > 0.5 ? smoothstep(0.28, 0.75, length(shp.xy)) : 0.0;
	float vis = px_sun(lp + normalize(vec3(-shp.x, 1.0, -shp.y)) * max(5.0, view_m * 0.045) * stp + vec3(0.0, 1.6 * stp, 0.0), n, FRAGCOORD.xy) * cloud_shade(xz) * pit;
	vis = mix(vis, 1.0, stp * smoothstep(260.0, 420.0, view_m));      // (from high up the height picture is far too coarse for walls)
	vis *= mix(1.0, smoothstep(-0.02, 0.22, dot(n, sun_dir)), stp);
	if (ink.w > 0.5 && ink1.a * 255.0 > 11.5) {      // white sinter lets light through; a dune's own back is all one soft shade
		float soft = ink1.a * 255.0 > 13.5 ? 0.35 : (ink1.a * 255.0 < 12.5 ? 0.9 : 0.0);
		vis = mix(vis, smoothstep(-0.15, 0.45, dot(n, sun_dir)), soft * max(stp, 0.6));
	}
	// Grigor 12-23 NOTE (dunes at dawn "way too harsh and has too much contrast"): a low sun comes through a thick,
	// bright sky, so long shadows on the land are filled in more than midday ones
	float low_fill = 0.5 * (1.0 - smoothstep(0.12, 0.5, sun_dir.y));
	vis = mix(vis, 1.0, low_fill);
	// 12-29 speed: under deep water the creek's own colour covers the bed fully, so the bed's light is not worked out
	o = vec3(0.0);
	if (k.g * 2.0 < 0.16) {
	float cao = px_contact_ao(lp);
	if (plw > 0.5) {
		cao = mix(cao, 1.0, max(stp, ink.w * 0.75));
	}
	o = paint_light_dir(base, n, vis, sun_dir) * cao   // the land takes the true low sun: ripples and slopes rake
		 + base * (lamp_light(lp + n * 0.05, n) + glow_light_sh(lp, n, TIME)) * mix(1.0, cao, 0.4);
	// (and the slopes turned from a low sun are filled in the same way: dune backs no longer go near black)
	if (low_fill > 0.0) o = mix(o, paint_light_dir(base, normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.7)), vis, normalize(sun_dir + vec3(0.0, 0.35, 0.0))) * cao, low_fill);
	}
	if (plw > 0.5) {      // the sky and the sunlit side across light a wall in the shade: it is never a black hole
		o += base * (sky_color.rgb * 0.46 + sun_color.rgb * 0.34 * max(sun_dir.y, 0.0)) * (1.0 - vis) * max(stp, ink.w * 0.45);
	}
	o += sun_color.rgb * glint * vis * 0.55;
	o += vec3(1.0, 0.70, 0.36) * lens * pad_lit * 1.4;
	// wet mud shines: flat patches of sky in it, and water standing in the prints
	if (mud_wet > 0.0) {
		// small puddles: a dark wet rim, brown water, a stepped patch of sky in the middle
		float pn = px_noise(xz / 0.75 + 71.0) * 0.7 + px_noise(xz / 0.28 + 11.0) * 0.3;
		float pd2 = smoothstep(0.60, 0.72, pn) * step(0.5, mud_wet);
		float prt = smoothstep(0.55, 0.8, bp.x) * mud_wet;
		o *= 1.0 - 0.22 * step(0.04, pd2) * (1.0 - step(0.3, pd2));
		vec3 skm = mix(sky_color.rgb, sun_color.rgb, 0.35) * vec3(0.66, 0.64, 0.58);
		float shine = max(step(0.3, pd2) * 0.30 + step(0.75, pd2) * 0.26, max(prt * 0.34, step(0.55, rut_water) * step(0.5, px_noise(xz / 0.9 + 33.0)) * 0.34)) * (0.55 + 0.45 * vis);
		o = mix(o, skm, shine);
	}
	// water (phase 2 round 4): a creek you can see into and that mirrors its banks.
	//  depth bands  - the bed shows through the shallows (tinted teal), deeper water darkens in a few stepped bands
	//                 with dithered edges, like painted pixel water
	//  reflections  - the camera's ray bounces off the water and marches the height buffer and the land: banks,
	//                 rocks, trees, people and the ship show upside down in it, wobbling with the ripples
	//  flow         - light streaks drift downstream along the creek, the shoreline laps, sun glitter sparkles,
	//                 caustic light nets the sunny shallows, lamps and the sun glint in it
	if (lav.x > 0.0) {
		// lava gives its own light
		float dn = length(shp.xy);      // (it runs the way its own surface leans)
		vec2 v = ink.w > 0.5 ? -shp.xy / max(dn, 0.02) * min(dn * 7.0, 2.0) : lav.y <= LV_THIN ? vec2(0.35, 0.2) : vec2(riv.w, -riv.z) * 0.9 * (1.0 - smoothstep(0.3, 1.0, abs(riv.x) / max(riv.y, 0.1)));
		vec4 lv = sp_lava(nz, v, lav.x, lav.y, TIME * time_k, max(px_m, 0.01));
		o = mix(vec3(0.30, 0.035, 0.03), lv.rgb, smoothstep(0.0, 0.16, lav.x));
		own_light = o;
		own_w = 0.85;
	} else if (lav.x > -24.0) {
		// and lights the ground beside it, far out at night; by day the sun is the stronger only some steps away
		float wide = lav.y <= LV_THIN ? 0.50 : 1.0;
		float dark = 1.0 - smoothstep(0.0, 0.45, sun_dir.y);
		float gl = exp(lav.x / (1.6 + 1.6 * wide)) * 1.35 * mix(0.75, 1.0, wide) + (exp(lav.x / 9.0) - 0.07) * (0.20 + 1.15 * dark) * wide;
		own_light = (base * 0.95 + 0.045) * vec3(1.0, 0.32, 0.07) * max(gl, 0.0) * (0.94 + 0.06 * sin(TIME * time_k * 1.3 + px_noise(nz / 17.0) * 6.0));
		if (cold > 0.0) {
			own_light += sp_crust_glow(nz, -lav.x, TIME * time_k, max(px_m, 0.01)) * cold;
		}
		o += own_light * (1.0 - dark);
		own_light *= dark;
	}
	if (pool_sky > 0.0) {
		// still water in a pool: the sky lies in it, broken by small ripples
		vec2 sq = nz - floor(nz / 512.0) * 512.0;
		float rp = sp_drift(sq / 1.6, vec2(0.35, 0.2), TIME * time_k, 5.0) * 0.6 + sp_drift(sq / 0.6, vec2(-0.3, 0.4), TIME * time_k, 3.0) * 0.4;
		vec3 sk = (sky_color.rgb * 0.7 + sun_color.rgb * 0.45 * vis) * vec3(0.92, 0.98, 1.0);
		o = mix(o, sk, (step(0.56, rp) * 0.20 + step(0.68, rp) * 0.35) * pool_sky * 2.0);
	}
	float wd = k.g * 2.0;
	if (wd > 0.04) {
		float t = TIME * time_k;
		// downstream (the creek runs from the forest down to the pool: towards -x) along its own curve
		float dzx = 70.0 / 340.0 * cos(xz.x / 340.0 + 0.6) + 28.0 / 97.0 * cos(xz.x / 97.0 + 2.0);
		vec2 fl = -normalize(vec2(1.0, dzx));
		// along, across the creek. Grigor 12-29 NOTE ("The white lines in the river should move with the river
		// direction"): this was dot(xz, fl) with fl turning along the creek, so far from the origin (x ~ 1000 m) the
		// "across" lines swung round with it and the streaks ran across the water. Now the creek's own frame: along =
		// down the valley (-x), across = the distance from its centre line (same curve as ValleyMap.creek_z)
		float cz = 205.0 + 70.0 * sin(xz.x / 340.0 + 0.6) + 28.0 * sin(xz.x / 97.0 + 2.0);
		vec2 fs = vec2(-xz.x * length(vec2(1.0, dzx)), (xz.y - cz) * inversesqrt(1.0 + dzx * dzx));
		fs = mod(fs, vec2(256.0 / 0.22, 256.0 / 2.2));      // (keeps the noise's hash small)
		vec2 rp = mod(fs * vec2(0.9, 1.6) - vec2(t * 0.8, 0.0), vec2(256.0));
		float fall_k = 0.0;
		float rip = px_noise(rp) * 0.6 + px_noise(rp * 2.3 - vec2(t * 1.1, t * 0.2)) * 0.4;
		vec2 slope2 = vec2(px_noise(rp + 7.0) - 0.5, rip - 0.5) * 0.5;
		float white = 0.0;
		if (plw > 0.5) {
			// out on the planet a river runs along its own line (land_corner), a pool stands still
			float mid = 1.0 - smoothstep(0.2, 1.05, abs(riv.x) / max(riv.y, 0.1));
			float dn = length(shp.xy);
			vec2 pf = ink.w > 0.5 ? -shp.xy / max(dn, 0.03) * min(dn * 14.0, 2.4) : vec2(riv.w, -riv.z) * mix(0.25, 1.5, mid) * step(0.5, riv.y);
			fl = length(pf) > 0.1 ? normalize(pf) : vec2(0.0, 1.0);
			vec2 sq = nz - floor(nz / 512.0) * 512.0;
			rip = sp_drift(sq / 1.1, pf / 1.1 + 0.25, t, 4.0) * 0.6 + sp_drift(sq / 0.45, pf / 0.45 + 0.3, t, 3.0) * 0.4;
			slope2 = vec2(px_noise(sq / 1.3 + t * 0.3) - 0.5, rip - 0.5) * 0.5;
			fs = vec2(rip * 9.0, riv.x);
			// falling: white water where the surface itself is steep, and where it lands
			float fall = ink.w > 0.5 ? smoothstep(0.30, 0.75, length(shp.xy)) : 0.0;
			float foam = ink.w > 0.5 ? ink.y * step(0.05, ink.y) : 0.0;
			if (fall > 0.0 || foam > 0.05) {
				vec2 rx = normalize(INV_VIEW_MATRIX[0].xz);
				float su = dot(sq, rx);
				float sy = wpos.y + sink;
				float far_k = pow(2.0, max(ceil(log2(max(px_m, 0.01) / 0.26)), 0.0));      // (coarser from high up, never a grey noise)
				float strand = px_noise(vec2(su * 2.6 / far_k, (sy + t * 7.5) * 0.22 / sqrt(far_k))) * 0.55 + px_noise(vec2(su * 6.5 / far_k, (sy + t * 9.0) * 0.5 / sqrt(far_k))) * 0.45;
				float boil = sp_drift(sq / (1.1 * far_k), vec2(0.9, -1.2) / far_k, t, 1.6) * 0.7 + 0.3 * px_noise(sq / (5.0 * far_k) + t * 0.15);
				white = max(fall * smoothstep(0.40, 0.66, strand), max(step(0.62 - foam * 0.55, boil), 0.62 * smoothstep(0.35, 0.7, foam)) * min(foam * 1.6, 1.0));
				white = floor(white * 3.0 + 0.5) / 3.0;
				fall_k = fall * (0.55 + 0.45 * strand);
			}
			float line = px_noise(vec2(riv.x * 1.5 + px_noise(sq / 7.0) * 1.2, 3.0));
			white = max(white, step(0.80, line) * step(0.60, sp_drift(sq / 4.5, pf / 4.5, t, 5.0)) * mid * 0.34 * step(0.5, riv.y) * (1.0 - ink.w));
		}
		vec3 wn = normalize(vec3(fl.x * slope2.x - fl.y * slope2.y, 1.0, fl.y * slope2.x + fl.x * slope2.y));
		// depth: stepped bands with an ordered dither between them
		float depth = clamp((wd - 0.04) / 0.9, 0.0, 1.0);
		float by = px_bayer(FRAGCOORD.xy);
		float band = floor(depth * 4.0 + by * 0.85) / 4.0;
		vec3 bed = base * vec3(0.78, 0.92, 0.94);
		if (plw > 0.5) {
			bed = mix(bed, vec3(0.34, 0.32, 0.25) * (0.85 + 0.3 * b1), smoothstep(0.02, 0.22, wd) * 0.85);      // silt and stones, no meadow under water
		}
		// caustics: a moving light net on the sunny bed, strongest in the shallows
		float cn = abs(px_noise(xz * 1.4 + vec2(t * 0.35, t * 0.2)) - px_noise(xz * 1.9 - vec2(t * 0.25, -t * 0.3)));
		bed *= 1.0 + (1.0 - smoothstep(0.0, 0.07, cn)) * 0.55 * vis * (1.0 - band) * detail;      // (none in murky water: it is covered below)
		vec3 teal = vec3(0.17, 0.42, 0.40);
		vec3 deep = vec3(0.06, 0.18, 0.22);
		vec3 body = mix(mix(bed, teal, 0.22 + 0.5 * band), deep, band * band);
		// 01-01 (Grigor: "clear water, yes, but if it is dirty water or things like that, I shouldn't be able to drink it"):
		// running water is clear to the bed, standing water is brown, thick and has a scum on it (WaterKind.at: the same rule)
		vec2 mk2 = water_murk(xz, riv, feel.y, ink.w, wpos.y + sink);
		float murk = mk2.x;
		float scum = 0.0;
		if (murk > 0.0) {
			vec2 mq = nz - floor(nz / 512.0) * 512.0;
			float cl = px_noise(mq / 2.3 + vec2(t * 0.02, 0.0)) * 0.65 + px_noise(mq / 0.7 + 5.0) * 0.35;
			vec3 silt = mix(vec3(0.34, 0.27, 0.14), vec3(0.17, 0.145, 0.075), band) * (0.86 + 0.28 * px_noise(mq / 5.0 + 9.0));
			body = mix(body, silt, murk * smoothstep(0.03, 0.14, wd) * 0.94);
			// rafts of it, thickest along the bank, with ragged edges; a bubble here and there
			scum = murk * mk2.y * step(0.60 + 0.16 * smoothstep(0.2, 1.1, wd), cl + 0.10 * px_hash(floor(mq / 0.16))) * step(0.05, wd);
			body = mix(body, vec3(0.43, 0.45, 0.17) * (0.80 + 0.35 * px_hash(floor(mq / 0.16) + 3.0)), scum * 0.85);
		}
		vec3 lit_body = body * (sun_color.rgb * mix(0.35, 1.0, vis) * max(sun_dir.y, 0.15) * 1.3 + sky_color.rgb * 0.45);
		// the mirror: march the bounced view ray up the bank
		vec3 fwd = -normalize(INV_VIEW_MATRIX[2].xyz);
		vec3 R = normalize(vec3(fwd.x, -fwd.y, fwd.z));
		vec3 o0 = vec3(xz.x + wn.x * 1.2, wpos.y + sink + 0.05, xz.y + wn.z * 1.2);
		float hit = 0.0;
		float hit_obj = 0.0;
		float hit_d = 0.0;
		float tt = 0.6;
		bool wild = plw > 0.5;           // (the quick land there knows nothing of rivers and sights: only the buffer counts, and only close by)
		for (int i = 0; i < 14; i++) {
			if (wild && view_m > 170.0) {
				break;
			}
			vec3 q = o0 + R * tt;
			float top = -1000.0;          // (the buffer holds the land too: the height picture is only read where it is empty)
			if (hf_mode > 0.5) {
				vec2 uv = (q.xz - hf_rect.xy) / hf_rect.z;
				if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
					// (a texel, never a blend: the height sits in two bytes, and blending them at the square's edge drew a
					// dark line across the lake)
					ivec2 mts = textureSize(hf_top, 0);
					vec2 tr = texelFetch(hf_top, clamp(ivec2(uv * vec2(mts)), ivec2(0), mts - 1), 0).rg;
					if (tr.r + tr.g > 0.0) {
						top = hf_dec(tr);
					}
				}
			}
			if (top < -999.0 && !wild) {
				top = land_h_quick(q.xz);
			}
			if (top > q.y + (wild ? 0.6 : 0.0)) {
				hit = wild ? 1.0 - smoothstep(110.0, 170.0, view_m) : 1.0;
				hit_obj = wild ? 0.5 : step(land_h_quick(q.xz) + 0.5, top);
				hit_d = tt;
				break;
			}
			tt *= 1.32;
		}
		float low_sun = 1.0 - smoothstep(0.1, 0.5, sun_dir.y);
		vec3 skyr = mix(sky_color.rgb * vec3(0.82, 1.0, 1.18), sun_color.rgb, 0.18 + 0.45 * low_sun) * (0.95 + 0.45 * low_sun);
		vec3 bank = mix(base * 0.85, vec3(0.30, 0.36, 0.26) * (0.6 + 0.4 * max(sun_dir.y, 0.0)), hit_obj);
		bank *= mix(sun_color.rgb * 0.8 + sky_color.rgb * 0.3, vec3(1.0), 0.4);
		vec3 refl = mix(skyr, bank * 0.75, hit * (1.0 - smoothstep(14.0, 24.0, hit_d)));
		float fres = (mix(0.14, 0.5, band) + 0.2 * low_sun) * (1.0 - murk * (0.55 + 0.4 * scum));
		vec3 wc = mix(lit_body, refl, fres);
		// streaks drifting downstream (sky-bright), broken up so they read as moving water, not stripes
		float st = px_noise(mod(vec2(fs.x * 0.22 - t * 0.9, fs.y * 2.2), vec2(256.0)));
		if (plw < 0.5) {
			wc = mix(wc, skyr * 1.15 + vec3(0.04), step(0.885, st) * step(0.3, depth) * 0.42 * detail * (1.0 - mk2.y));
		} else {
			vec3 wh = (sun_color.rgb * mix(0.25, 0.62, mix(vis, 0.72, ink.w)) * max(sun_dir.y + 0.35, 0.3) + sky_color.rgb * 0.62) * vec3(0.93, 0.98, 1.0);
			wc = mix(wc, wh * vec3(0.56, 0.74, 0.80), fall_k * 0.85);
			wc = mix(wc, wh * 1.06, white);
		}
		// sun glitter: single pixels that flash where the rippled surface mirrors the sun
		vec3 v = -fwd;
		vec3 r = reflect(-v, wn);
		float sg = pow(max(0.0, dot(r, sun_dir)), 10.0) * vis;
		float gl = step(0.955, px_hash(floor(xz * 5.0) + floor(t * 7.0) * 13.1));
		wc += sun_color.rgb * sg * gl * 1.6 + sun_color.rgb * pow(max(0.0, dot(r, sun_dir)), 60.0) * vis * 0.6;
		// rings where someone wades or swims: short broken arcs that spread, ride down with the current and go
		for (int i = 0; i < 8; i++) {
			if (i >= ring_n) break;
			vec4 rg = ring_p[i];
			vec2 rq = xz - rg.xy - fl * rg.z * 0.35 * step(k.g * 2.0, 1.0);
			float rd = length(rq);
			float rr = 0.28 + rg.z * 0.62;
			if (abs(rd - rr) < 0.16) {
				float an = atan(rq.y, rq.x) * 2.55;
				float seg = px_hash(vec2(floor(an) + 7.0, floor(rg.x * 3.0) + floor(rg.y * 5.0)));
				float keep = step(0.18 + rg.z * 0.28, seg * (0.55 + 0.45 * rg.w)) * step(0.14, fract(an)) * step(fract(an), 0.86);
				rr += (seg - 0.5) * 0.10;
				wc = mix(wc, skyr * 1.12 + vec3(0.07), step(abs(rd - rr), 0.035) * keep * 0.55);
				wc *= 1.0 - step(abs(rd - rr + 0.075), 0.035) * keep * 0.20;
			}
		}
		for (int i = 0; i < 16; i++) {
			if (i >= glow_n) break;
			vec3 tl = glow_p[i].xyz - wpos;
			float dl = length(tl);
			if (dl < glow_p[i].w * 2.5) {
				float g = pow(max(0.0, dot(r, tl / dl)), 24.0);
				wc += glow_c[i].rgb * g * 0.7 * (1.0 - dl / (glow_p[i].w * 2.5));
			}
		}
		wc += base * lamp_light(wpos, vec3(0.0, 1.0, 0.0)) * 0.5;
		float a = smoothstep(0.04, 0.16, wd);
		o = mix(o, wc, a);
		// the shoreline laps: a broken pale line that creeps up the bank and back
		float lap = 0.075 + 0.025 * sin(t * 1.3 + fs.x * 0.45);
		float foam = (plw > 0.5 && liq > 1.5 ? 0.0 : 1.0) * (1.0 - smoothstep(0.0, 0.018, abs(wd - lap))) * step(0.35, px_hash(floor(xz * 4.0)));
		o = mix(o, mix(skyr, vec3(0.92, 0.90, 0.84), 0.6) * max(mix(0.45, 1.0, vis) * max(sun_dir.y + 0.3, 0.2), 0.25), foam * 0.7 * detail);
	}
	// Grigor 12-24 (flight over the forest: lag, "hard to tell apart ... the pixels just mix up together"; then "levels
	// of detail ... in flight a smarter and less intense way to show a good looking forest"): seen from the air the
	// trees are drawn here, as one canopy, from their own top-down heights in the height buffer (real places, real
	// crown shapes, and their real shadows between them), each crown in two big tones, lit and shaded, instead of
	// thousands of tiny pictures. The view ray is walked back up from the ground through the crowns.
	if (px_lod.x > 0.0 && hf_mode > 0.5) {
		vec3 bk = normalize(INV_VIEW_MATRIX[2].xyz);       // towards the camera
		ivec2 hts = textureSize(hf_top, 0);
		float cell = hf_rect.z / float(hts.x);
		vec3 cp = vec3(0.0);
		float ch = -1.0;
		bool pl_wood = plw > 0.5;          // (the planet's trees are drawn as pictures much longer: only the far canopy after them)
		for (int i = 0; i < 9; i++) {
			if (pl_wood) {
				break;
			}
			float up = 26.0 - float(i) * 2.9;
			vec3 p = wpos + bk * (up / bk.y);
			vec2 uv = (p.xz - hf_rect.xy) / hf_rect.z;
			if (uv.x <= 0.0 || uv.y <= 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
				continue;
			}
			vec2 tr = texelFetch(hf_top, ivec2(uv * vec2(hts)), 0).rg;
			float top = tr.r + tr.g > 0.0 ? hf_dec(tr) : -100.0;
			if (top >= p.y) {
				cp = vec3(p.x, top, p.z);
				ch = top - land_h_quick(p.xz);
				break;
			}
		}
		float fk = ch > 3.5 ? smoothstep(0.3, 0.45, land_k(cp.xz).r) : 0.0;
		if (fk > 0.0) {
			vec2 uvc = (cp.xz - hf_rect.xy) / hf_rect.z;
			ivec2 ti = ivec2(uvc * vec2(hts));
			float hl = hf_dec(texelFetch(hf_top, clamp(ti - ivec2(2, 0), ivec2(0), hts - 1), 0).rg);
			float hr = hf_dec(texelFetch(hf_top, clamp(ti + ivec2(2, 0), ivec2(0), hts - 1), 0).rg);
			float hd = hf_dec(texelFetch(hf_top, clamp(ti - ivec2(0, 2), ivec2(0), hts - 1), 0).rg);
			float hu = hf_dec(texelFetch(hf_top, clamp(ti + ivec2(0, 2), ivec2(0), hts - 1), 0).rg);
			vec3 cn = normalize(vec3(clamp(hl - hr, -8.0, 8.0), 4.0 * cell * 1.2, clamp(hd - hu, -8.0, 8.0)));
			float cv = px_sun(cp + vec3(0.0, 0.4, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
			float lit = smoothstep(0.05, 0.3, dot(cn, sun_dir)) * cv;
			// each crown its own green (the block of buffer cells it stands in), spruce dark, birch and pine lighter
			float tv = px_hash(floor(cp.xz / 3.2)) ;
			vec3 leaf = mix(vec3(0.14, 0.20, 0.12), vec3(0.24, 0.29, 0.15), tv);
			leaf = mix(leaf, vec3(0.30, 0.33, 0.20), step(0.86, tv) * 0.7);
			leaf *= 0.94 + 0.12 * px_hash(floor(cp.xz * 1.6));     // a little needle texture, at most one art pixel
			vec3 shade_t = leaf * 0.5 * (shade_color.rgb * 0.6 + sky_color.rgb * 0.5);
			vec3 sun_t = leaf * (sun_color.rgb * 0.88 + sky_color.rgb * 0.22);
			vec3 crown = mix(shade_t, sun_t, lit) * cave_dim();
			crown += leaf * lamp_light(cp, cn) * 0.6;
			// 12-25: near the buffer's edge the real crowns hand over to the far canopy (a soft band, not a diamond), and
			// from high up the far canopy takes over everywhere (below)
			float ce = min(min(uvc.x, uvc.y), min(1.0 - uvc.x, 1.0 - uvc.y));
			o = mix(o, crown, fk * px_lod.x * (px_lod.w > 0.0 ? smoothstep(0.0, 0.12, ce) * (1.0 - smoothstep(700.0, 1000.0, px_lod.y)) : 1.0));
		}
		// Grigor 12-24 flight video: past the height buffer's square there were no crowns (and the tree pictures give
		// way to the canopy up there), so the forest showed as a diamond of trees round the ship on bare green ground.
		// Out there the canopy is drawn from the forest map alone: one crown per 4.6 m cell where the map says forest,
		// lit on its sun side, in the same two tones and greens (no cast shadows that far out; the gaps are shade).
		vec3 q = wpos + bk * (11.0 / bk.y);
		vec2 quv = (q.xz - hf_rect.xy) / hf_rect.z;
		float edge = min(min(quv.x, quv.y), min(1.0 - quv.x, 1.0 - quv.y));
		// 12-25: over the same band round the focus as the tree pictures give way (px_lod.w = the dressed reach), in
		// full past it
		// and past the buffer's square when the forest is drawn as canopy anyway, over a soft band; and everywhere from
		// high up (view 700..1000 m, ~250 m up and more): trees can't be dressed as fast as she flies up there
		float out_k = px_lod.w > 0.0 ? max(max(smoothstep(0.72 * px_lod.w, 0.97 * px_lod.w, distance(q.xz, px_focus.xz)),
				(1.0 - smoothstep(0.0, 0.12, edge)) * px_lod.x), smoothstep(700.0, 1000.0, px_lod.y)) * far_canopy
				: (1.0 - smoothstep(0.0, 0.05, edge)) * (fk > 0.0 ? 0.0 : 1.0) * far_canopy * px_lod.x;
		if (pl_wood) {
			out_k = max(smoothstep(0.72 * px_lod.w, 0.97 * px_lod.w, distance(q.xz, px_focus.xz)), smoothstep(300.0, 480.0, px_lod.y));
		}
		vec4 kq = out_k > 0.0 ? land_k(q.xz) : vec4(0.0);
		float fr = kq.r;
		// (no crowns on wet ground by the creek: no trees are placed there either, so none vanish as he comes near)
		float fq = smoothstep(0.45, 0.62, fr) * (px_lod.w > 0.0 ? 1.0 - smoothstep(0.02, 0.05, kq.g) : 1.0);
		float gk = 1.0;
		vec4 cpt = fq > 0.0 && planet_on > 0.0 ? land_paint(q.xz) : vec4(0.0);      // the crowns of each land's own trees
		if (fq > 0.0 && grove_thin > 0.0 && cpt.a <= 0.0) {
			// the same groves and glades the trees were placed by (valley_scatter._grove_keeps)
			float fe = 1.0 - smoothstep(0.55, 0.8, fr);
			float gv = textureLod(smap, vec3(clamp(land_grove_uv(q.xz), 0.002, 0.998), 2.0), 0.0).b;
			gk = mix(1.0, mix(gv, 1.0, fe * 0.6) * mix(0.72, 1.0, fe), grove_thin);
		}
		if (fq > 0.0) {
			vec2 g = (pl_wood ? mod(q.xz, 65536.0) : q.xz) / (pl_wood ? 8.0 : 4.6);
			vec2 gid = floor(g);
			float best = 9.0;
			vec2 bv = vec2(0.0);
			vec2 bid = gid;
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 id = gid + vec2(float(i), float(j));
					vec2 c = id + 0.5 + (vec2(px_hash(id), px_hash(id + 17.3)) - 0.5) * 0.7;
					float r = 0.42 + 0.2 * px_hash(id + 5.1);
					vec2 dv = (g - c) / r;
					float dd = px_hash(id + 9.7) < (pl_wood ? 0.86 : 0.72) * gk ? dot(dv, dv) : 9.0;      // some cells open (clearings)
					if (dd < best) {
						best = dd;
						bv = dv;
						bid = id;
					}
				}
			}
			vec3 gap = o * (pl_wood ? mix(0.50, 1.0, smoothstep(1.0, 2.4, best)) : 0.72);
			vec3 res = gap;
			if (best < 1.0) {
				vec3 cn2 = normalize(vec3(bv.x, sqrt(1.0 - best) * 1.1, bv.y));
				float lit2 = (pl_wood ? floor(smoothstep(-0.1, 0.75, dot(cn2, sun_dir)) * 3.9) / 3.0 : smoothstep(0.05, 0.3, dot(cn2, sun_dir))) * smoothstep(-0.05, 0.2, sun_dir.y);
				float tv = px_hash(bid * 0.7 + 3.0);
				vec3 leaf = mix(vec3(0.14, 0.20, 0.12), vec3(0.24, 0.29, 0.15), tv);
				leaf = mix(leaf, vec3(0.30, 0.33, 0.20), step(0.86, tv) * 0.7);
				if (cpt.a > 0.0) {
					vec3 pl_leaf = cpt.rgb * mix(vec3(0.50, 0.58, 0.44), vec3(0.86, 0.96, 0.66), tv);
					pl_leaf = mix(pl_leaf, cpt.rgb * vec3(1.45, 0.92, 0.55), step(0.86, tv) * land_feel(q.xz).x);      // rust, where the woods have their autumn trees
					leaf = mix(leaf, pl_leaf, cpt.a);
				}
				leaf *= 0.94 + 0.12 * px_hash(floor(q.xz * 1.6));
				vec3 shade_t = leaf * 0.5 * (shade_color.rgb * 0.6 + sky_color.rgb * 0.5);
				vec3 sun_t = leaf * (sun_color.rgb * 0.88 + sky_color.rgb * 0.22);
				res = mix(shade_t, sun_t, lit2) * cave_dim();
			}
			o = mix(o, res, fq * out_k);
		}
	}
	// height lines: thin every 10 m, darker every 50 m, fading as the view widens
	float lk = lines * (1.0 - smoothstep(110.0, 320.0, view_m)) * (1.0 - smoothstep(0.02, 0.3, k.g));
	// flat ground has no contour to draw (a level floor at exactly 10 m would otherwise be all line)
	lk *= smoothstep(0.0004, 0.004, slope);
	if (lk > 0.0 && sq > 36.0) {
		float y = wpos.y + sink;
		float fw = px_y * 1.2 + 0.01;
		float l10 = 1.0 - smoothstep(0.0, fw, abs(fract(y / 10.0 + 0.5) - 0.5) * 10.0);
		float l50 = 1.0 - smoothstep(0.0, fw * 1.4, abs(fract(y / 50.0 + 0.5) - 0.5) * 50.0);
		o *= 1.0 - (l10 * 0.10 + l50 * 0.12) * lk;
	}
	}
	o *= 1.0 - 0.985 * wi_t.y;              // in the cave: the valley outside goes dark
	o *= 1.0 - 0.9 * clamp(wi_t.w - 1.0, 0.0, 1.0);
	ALBEDO = own_w > 0.0 ? mix(px_grade(o, far), own_light, own_w) : px_grade(o, far) + own_light;
}
