// Shared lighting for every lit surface in the game (ship, props, ground, people).
// Painted look: soft two-band sun light, cool shadow side, warm sun.
// Live shadows come from the GLOBAL HEIGHT BUFFER (project rule, heightmap-shadows):
//   hf_top = highest surface per ground cell, hf_bot = lowest surface (the back-face layer),
//   both 16-bit packed in R (high byte) + G (low byte), z = HF_Z0 + v * (HF_Z1 - HF_Z0), 0 = empty.
// Each pixel ray-marches towards the sun through that buffer. Small moving things (people) are not
// in the buffer: they are shadowed analytically as capsules (cap0..cap3).

global uniform sampler2D hf_top;
global uniform sampler2D hf_bot;
global uniform vec4 hf_rect;          // x0, z0 (world), size (m), steps
global uniform float hf_mode;         // 0 off, 1 height buffer
global uniform vec4 pole0;             // thin poles near the view (street lamp shafts): x, z, radius, top y; radius 0 =
global uniform vec4 pole1;             // unused. Lamp rays test them exactly (a 0.3 m pole is only 2-3 texels of the
global uniform vec4 pole2;             // height buffer, so the marched rays stepped over it: Grigor 12-21 NOTE "the
global uniform vec4 pole3;             // shadow ... from the street light isn't accurate to a pole and is chopped")
global uniform vec4 px_clean;         // V3 clean look (link clean=1): x crisp one-tone sun shadows, y lighter contact shade, z smaller lamp halos
global uniform vec4 px_rich;          // richer light (link rich=0 = off): x on, y night 0..1, z fine art pixels
global uniform vec3 sun_dir;          // unit vector TOWARDS the sun
global uniform vec4 sun_color;
global uniform vec4 sky_color;     // fill from above (cool)
global uniform vec4 shade_color;   // shadow side tint (cool violet)
global uniform vec4 bounce_color;  // warm bounce from the ground
global uniform vec4 cap0;             // captain capsule: foot x, y, z, radius (1.75 m tall; see cap_shadow for kneel / crawl)
global uniform vec4 cap1;
global uniform vec4 cap2;
global uniform vec4 cap3;
global uniform vec4 cap4;
global uniform vec4 cap5;
global uniform vec4 cap6;
global uniform vec4 cap7;
// PEOPLE'S SHADOWS THAT BEND (Grigor 12-23: "a person's shadow is going flat in the floor but then goes up a wall if it
// crosses on top of it"). The nearest people (PeopleShadows, up to 8) stand as their own shown picture in a vertical
// plane facing the sun; every lit point (ground, walls, crates, the rover, other people) sends its sun ray to that
// plane and reads the picture there, so a shadow lies on the ground, climbs the wall it meets, lands on a crate.
// pp_tex = their frames side by side (8 slots); ppN = foot x y z, 1 = in use; pqN = foot column / width, foot row /
// height, frame width (m), frame height (picture m); pp_side = the plane's across axis x z, cos of the camera's tilt.
global uniform sampler2D pp_tex;
global uniform vec4 pp0;
global uniform vec4 pp1;
global uniform vec4 pp2;
global uniform vec4 pp3;
global uniform vec4 pp4;
global uniform vec4 pp5;
global uniform vec4 pp6;
global uniform vec4 pp7;
global uniform vec4 pq0;
global uniform vec4 pq1;
global uniform vec4 pq2;
global uniform vec4 pq3;
global uniform vec4 pq4;
global uniform vec4 pq5;
global uniform vec4 pq6;
global uniform vec4 pq7;
global uniform vec4 pp_side;
global uniform vec4 hf_z;             // z0, z1 of the height buffer (metres), march cap (m), unused
// Still shadows (performance round 1, 2026-12-13): when nothing big has moved, height_field.gd bakes the march once
// per ground cell into hf_mask (sun visibility of the highest surface in each cell). Any point that IS that surface
// (open ground, roofs, crowns) reads it with one lookup; anything under or beside something (walls, the ground under
// the hull) still marches live. Movers (people) stay analytic capsules on top.
global uniform sampler2D hf_mask;
global uniform sampler2D hf_mask_prev;  // the mask before the sun's last step; hf_mask_on.z = its weight (fading out)
global uniform vec4 hf_mask_on;       // x 1 = mask valid, y receiver tolerance (m), z the old mask's weight, w 1 = the sun's is the left half, the lamps' the right, 2 = no lamps in it, all of it the sun's
global uniform sampler2D hf_ground;   // the place's ground height (m), raw float
global uniform vec4 hf_ground_rect;   // x0, z0, size (m), 1 = present (else ground is y 0)
global uniform vec4 hf_mask_rect;     // x0, z0, size (m) of the square the still mask was baked for; w above 0 = the walls' shade is in it (gba), its zero height + 1000
// Ship shadow LOD (round 17): a flying ship casts from its own sun-view map (ship_shadow.gd), blurred more the
// higher it is. L0 = sharp (heights R+G, coverage B); ss_a / ss_b = the two blur levels in use.
global uniform vec4 ss_on;            // x strength (0 = off), y blend a -> b, z self-shadow bias (m), w L0 size
global uniform vec4 ss_c;             // map centre (world), size (m)
global uniform vec4 ss_r;             // map right axis, level a size (texels)
global uniform vec4 ss_u;             // map up axis, level b size (texels)
global uniform vec4 ss_z;             // L0 height range y0, y1; ship bottom, top (m)
global uniform vec4 ss_ship;          // pixel valley: flying ship x, z, radius (m), 1 = its own pixels skip the live march
global uniform sampler2D ss_l0;
global uniform sampler2D ss_a;
global uniform sampler2D ss_b;
// Moving lights (shadow tier 3 for lamps): the nearest few lamps that move (flashlight, landing lights, headlights),
// picked each frame by MovingLights (scripts/moving_lights.gd). Each lamp traces the same height buffer as the sun,
// but only inside its own beam, so it costs nothing where it does not shine. Still lamps get baked with the world.
global uniform vec4 lamp_on;          // x number of lamps in use (0..8; 4..7 never trace shadows)
global uniform vec4 lp0;              // lamp position (world), range (m)
global uniform vec4 lp1;
global uniform vec4 lp2;
global uniform vec4 lp3;
global uniform vec4 ld0;              // beam direction (unit), w: cos of the outer edge (-1 = all round)
global uniform vec4 ld1;
global uniform vec4 ld2;
global uniform vec4 ld3;
global uniform vec4 lc0;              // colour x power, w: cos of the inner edge (full light inside)
global uniform vec4 lc1;
global uniform vec4 lc2;
global uniform vec4 lc3;
// 12-24 (Grigor NOTE "not all my crew has their flashlight visible"): 4 more places for lamps that cast no shadow
// (the squad's flashlights, or a lamp past the shadow budget), so every torch on screen lights
global uniform vec4 lp4;
global uniform vec4 lp5;
global uniform vec4 lp6;
global uniform vec4 lp7;
global uniform vec4 ld4;
global uniform vec4 ld5;
global uniform vec4 ld6;
global uniform vec4 ld7;
global uniform vec4 lc4;
global uniform vec4 lc5;
global uniform vec4 lc6;
global uniform vec4 lc7;


float hf_dec(vec2 rg) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	rg = floor(rg * 255.0 + 0.5) / 255.0;      // (Metal keeps them in half numbers, 2 cm off: whole steps again)
#endif
	return hf_z.x + (rg.r * 255.0 * 256.0 + rg.g * 255.0) / 65535.0 * (hf_z.y - hf_z.x);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// distance between the ray o + d t (t >= 0) and the segment a..b
float ray_seg(vec3 o, vec3 d, vec3 a, vec3 b) {
	vec3 ba = b - a;
	vec3 oa = a - o;
	float dd = dot(d, ba);
	float bb = dot(ba, ba);
	float den = bb - dd * dd;
	float s = den > 1e-5 ? clamp((dot(d, ba) * dot(d, oa) - dot(oa, ba)) / den, 0.0, 1.0) : 0.0;
	vec3 q = a + ba * s;
	float t = max(dot(q - o, d), 0.0);
	return length(o + d * t - q);
}

// 12-29 start time: a browser copies every function into the place that calls it, so eight written-out calls (times the
// ray march inside each) made the ground's shader so large that preparing it took minutes on the test computer.
// The lists below are walked in one loop instead: the code is there once, the picture is the same.
vec4 pick4(int i, vec4 a, vec4 b, vec4 c, vec4 d) {
	return i < 2 ? (i < 1 ? a : b) : (i < 3 ? c : d);
}

float cap_shadow(vec3 p, vec4 c) {
	if (c.w <= 0.0) {
		return 0.0;
	}
	// quick reject: a person's shadow reaches at most ~2 m / tan(sun height) from their feet (and only away from the sun)
	vec2 dxz = p.xz - c.xz;
	float reach = 2.2 / max(sun_dir.y, 0.2) + 0.8;
	if (dot(dxz, dxz) > reach * reach || dot(dxz, sun_dir.xz) > 0.8) {
		return 0.0;
	}
	// w < 1: radius of a 1.75 m standing person; w >= 1: height in decimetres + radius (kneel 11.24, crawl 6.30)
	float r = c.w;
	float h = 1.75;
	if (c.w >= 1.0) {
		r = fract(c.w);
		h = max(floor(c.w) / 10.0, 2.0 * r + 0.02);
	}
	vec3 a = c.xyz + vec3(0.0, r, 0.0);
	vec3 b = c.xyz + vec3(0.0, h - r, 0.0);
	if (distance(p.xz, c.xz) < r * 0.9 && p.y > c.y + 0.05) {
		return 0.0;     // on the person themselves
	}
	float dist = ray_seg(p, sun_dir, a, b);
	return 1.0 - smoothstep(r * 0.75, r * 1.25, dist);
}

// 1 = this point is in person a's shadow (see pp_tex above)
float pp_one(vec3 p, vec4 a, vec4 b, float slot) {
	if (a.w <= 0.0) {
		return 0.0;
	}
	vec2 d = p.xz - a.xz;
	float sl = length(sun_dir.xz);
	if (sl < 0.02) {
		return 0.0;
	}
	vec2 lh = sun_dir.xz / sl;
	float reach = 2.3 / max(sun_dir.y, 0.15) + 1.0;
	if (dot(d, d) > reach * reach || dot(d, lh) > 0.5) {
		return 0.0;
	}
	if (dot(d, d) < 0.12 && p.y > a.y + 0.05) {
		return 0.0;     // on the person themselves
	}
	float t = -dot(d, lh) / sl;      // the sun ray from p meets the plane through the feet
	if (t <= 0.0) {
		return 0.0;
	}
	vec3 q = p + sun_dir * t;
	float u = dot(q.xz - a.xz, pp_side.xy);
	float v = (q.y - a.y) * pp_side.z;
	vec2 f = vec2(b.x + u / b.z, b.y - v / b.w);
	if (f.x < 0.0 || f.x > 1.0 || f.y < 0.0 || f.y > 1.0) {
		return 0.0;
	}
	// a smooth read of the outline (four texels blended, then a narrow edge): clean contours where the shadow is
	// stretched over a wall, no pixel stairs
	ivec2 ps = textureSize(pp_tex, 0);
	vec2 tp = vec2((slot + f.x) / 8.0, f.y) * vec2(ps) - 0.5;
	ivec2 i0 = ivec2(floor(tp));
	vec2 fr = tp - floor(tp);
	ivec2 hi = ps - 1;
	float a00 = texelFetch(pp_tex, clamp(i0, ivec2(0), hi), 0).a;
	float a10 = texelFetch(pp_tex, clamp(i0 + ivec2(1, 0), ivec2(0), hi), 0).a;
	float a01 = texelFetch(pp_tex, clamp(i0 + ivec2(0, 1), ivec2(0), hi), 0).a;
	float a11 = texelFetch(pp_tex, clamp(i0 + ivec2(1, 1), ivec2(0), hi), 0).a;
	float al = mix(mix(a00, a10, fr.x), mix(a01, a11, fr.x), fr.y);
	return smoothstep(0.38, 0.62, al);
}

float pp_shadow(vec3 p) {
	if (pp_side.w < 0.5) {
		return 0.0;
	}
	float o = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 a = i < 4 ? pick4(i, pp0, pp1, pp2, pp3) : pick4(i - 4, pp4, pp5, pp6, pp7);
		if (a.w > 0.0) {
			o = max(o, pp_one(p, a, i < 4 ? pick4(i, pq0, pq1, pq2, pq3) : pick4(i - 4, pq4, pq5, pq6, pq7), float(i)));
		}
	}
	return o;
}

float hf_ground_y(vec2 xz) {
	if (hf_ground_rect.w < 0.5) {
		return 0.0;
	}
	return texture(hf_ground, (xz - hf_ground_rect.xy) / hf_ground_rect.z).r;
}

// the highest surface in this point's ground cell (or the ground, where the buffer is empty)
float hf_receiver(vec2 uv, vec2 xz) {
	ivec2 ts = textureSize(hf_top, 0);
	vec2 tr = texelFetch(hf_top, clamp(ivec2(uv * vec2(ts)), ivec2(0), ts - 1), 0).rg;
	float g = hf_ground_y(xz);
	return (tr.r + tr.g > 0.0) ? max(hf_dec(tr), g) : g;
}

// One step of the march: is the column at q blocked anywhere between heights y0 and y1?
// The ray is treated as a thick segment (y0..y1 = the heights it passes through over this step), so thin slabs
// such as a wing can never slip between two samples.
float hf_block(vec3 q, float y0, float y1, float bias) {
	vec2 uv = (q.xz - hf_rect.xy) / hf_rect.z;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return -1.0;
	}
	ivec2 ts = textureSize(hf_top, 0);
	ivec2 tpx = clamp(ivec2(uv * vec2(ts)), ivec2(0), ts - 1);
	vec2 tr = texelFetch(hf_top, tpx, 0).rg;
	if (tr.r + tr.g <= 0.0) {
		return 0.0;
	}
	float top = hf_dec(tr) - bias;
	if (y0 > top) {
		return 0.5;              // passed over something: a side ray may still clip it
	}
	ivec2 bs = textureSize(hf_bot, 0);
	// the bottom pass looks up, so its image is upside down in z: the exact mirrored texel of the top one (12-23: a
	// rounded 1 - uv picked the neighbour row at cell edges, which punched holes in awning shadows once they had an
	// underside)
	vec2 bt = texelFetch(hf_bot, clamp(ivec2(tpx.x, bs.y - 1 - tpx.y), ivec2(0), bs - 1), 0).rg;
	float bot = (bt.r + bt.g > 0.0) ? hf_dec(bt) : -1.0;
	return y1 > bot - 0.05 ? 1.0 : 0.5;
}

// does the column at cell c (its top already read, tr) stand in a ray that is y0..y1 high there? What hangs free (an awning, a
// solar table, a dish) is often only a hand thick: it counts as a quarter of a metre and takes no slack at its top, or the
// ray slips through it (01-01)
bool hf_stands(vec2 tr, ivec2 c, int n, float y0, float y1, float bias) {
	if (tr.r + tr.g <= 0.0) {
		return false;
	}
	float top = hf_dec(tr);
	if (y0 > top) {
		return false;
	}
	vec2 bt = texelFetch(hf_bot, ivec2(c.x, n - 1 - c.y), 0).rg;
	return bt.r + bt.g > 0.0 ? y1 > min(hf_dec(bt) - 0.05, top - 0.25) : y0 < top - bias;
}

// one ray cell by cell for the spots the still picture does not hold (the ground under an awning, a shed's floor)
float hf_ray_fine(vec3 p) {
	float lh = max(length(sun_dir.xz), 1.0e-3);
	vec2 d = sun_dir.xz / lh;
	float tn = max(sun_dir.y, 0.02) / lh;
	int n = textureSize(hf_top, 0).x;
	float tx = hf_rect.z / float(n);
	float st = tx * 0.9;
	float s = 0.12 + tx;
	p.y += 0.05;
	for (int i = 0; i < 96; i++) {
		if (s * tn > 26.0 || s > hf_z.z) {
			break;
		}
		ivec2 c = ivec2(floor((p.xz + d * s - hf_rect.xy) / tx));
		if (c.x < 0 || c.y < 0 || c.x >= n || c.y >= n) {
			break;
		}
		float y0 = p.y + tn * s;
		if (hf_stands(texelFetch(hf_top, c, 0).rg, c, n, y0, y0 + tn * st, 0.10 + 0.012 * s + hf_z.w)) {
			return 1.0;
		}
		s += st;
		if (i > 44) {
			st = min(st * 1.08, 1.0);
		}
	}
	return 0.0;
}

// 1 = in sun, 0 = in shadow. Solid shadows: a clean yes / no per ray (no per-pixel noise), and the edge is
// softened by two more rays a little to each side of the sun, so the shadow has one even darkness and a soft rim
// that is sharp where the shadow touches its caster and softer further away (like a real sun).
float hf_ray(vec3 p, vec3 L, float steps, out vec2 span) {
	span = vec2(1e9, -1e9);       // t range where this ray met columns with something in them
	float t_end = max((hf_z.y - 4.0 - p.y) / max(L.y, 0.26), 1.0);
	t_end = min(t_end, hf_z.z);
	float e0 = 0.0;
	for (int i = 0; i < 64; i++) {
		if (float(i) >= steps) {
			break;
		}
		// steps bunch up near the surface (contact shadows stay crisp)
		float e1 = t_end * pow((float(i) + 1.0) / steps, 1.6);
		vec3 q = p + L * (0.5 * (e0 + e1));
		float r = hf_block(q, p.y + L.y * e0, p.y + L.y * e1, 0.12 + 0.02 * e0 + hf_z.w);
		if (r < -0.5) {
			return 0.0;
		}
		if (r > 0.25) {
			span = vec2(min(span.x, e0), max(span.y, e1));
		}
		if (r > 0.5) {
			return 1.0;
		}
		e0 = e1;
	}
	return 0.0;
}


// smooth read of a coverage map: cubic B-spline from 4 bilinear taps (no stair steps, no diamond blobs)
// where a spot of the still mask's square lies in its picture
#include "res://shaders/tree_sway.gdshaderinc"

vec2 mask_uv(vec2 muv) {
	return abs(hf_mask_on.w - 1.0) < 0.5 ? vec2(muv.x * 0.5, muv.y) : muv;
}

float tex_bspline_x(sampler2D t, vec2 uv, float n, int ch, float kx) {
	vec2 st = uv * n - 0.5;
	vec2 i = floor(st);
	vec2 f = st - i;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w2 = (1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 p0 = (i - 0.5 + w1 / g0) / n;
	vec2 p1 = (i + 1.5 + w3 / g1) / n;
	vec4 a = texture(t, vec2(p0.x * kx, p0.y));
	vec4 b = texture(t, vec2(p1.x * kx, p0.y));
	vec4 c = texture(t, vec2(p0.x * kx, p1.y));
	vec4 d = texture(t, vec2(p1.x * kx, p1.y));
	vec4 r = g0.y * (g0.x * a + g1.x * b) + g1.y * (g0.x * c + g1.x * d);
	return ch == 0 ? r.r : r.b;
}

float tex_bspline(sampler2D t, vec2 uv, float n, int ch) {
	return tex_bspline_x(t, uv, n, ch, 1.0);
}

// the flying ship's shadow: 1 = shaded by the ship. Below the ship = the blurred silhouette (softer the higher it
// flies); on the ship itself = a sharp test against its own map (wings shade the hull).
float ss_shadow(vec3 wp, vec3 n) {
	if (ss_on.x <= 0.0) {
		return 0.0;
	}
	vec3 q = wp + n * 0.15 - ss_c.xyz;
	vec2 uv = vec2(0.5 + dot(q, ss_r.xyz) / ss_c.w, 0.5 - dot(q, ss_u.xyz) / ss_c.w);
	if (uv.x <= 0.0 || uv.y <= 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return 0.0;
	}
	float ray_i = smoothstep(ss_z.z - 1.5, ss_z.z - 0.3, wp.y);
	float cov = 0.0;
	if (ray_i < 1.0) {
		cov = mix(tex_bspline(ss_a, uv, ss_r.w, 1), tex_bspline(ss_b, uv, ss_u.w, 1), ss_on.y);
		cov = smoothstep(0.0, 1.0, cov);
	}
	float self_sh = 0.0;
	if (ray_i > 0.0) {
		// bilinear-weighted 2 x 2 compare (soft-edged, no stair steps on the hull)
		float py = wp.y + n.y * 0.15;
		vec2 st = uv * ss_on.w - 0.5;
		ivec2 i0 = ivec2(floor(st));
		vec2 f = fract(st);
		int nn = int(ss_on.w);
		float s4[4];
		for (int j = 0; j < 4; j++) {
			ivec2 ij = clamp(i0 + ivec2(j & 1, j >> 1), ivec2(0), ivec2(nn - 1));
			vec4 t = texelFetch(ss_l0, ij, 0);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
			t.rg = floor(t.rg * 255.0 + 0.5) / 255.0;
#endif
			float ym = ss_z.x + (t.r * 255.0 * 256.0 + t.g * 255.0) / 65535.0 * (ss_z.y - ss_z.x);
			s4[j] = (t.b > 0.5 && py < ym - ss_on.z) ? 1.0 : 0.0;
		}
		self_sh = mix(mix(s4[0], s4[1], f.x), mix(s4[2], s4[3], f.x), f.y);
	}
	return ss_on.x * mix(cov, self_sh, ray_i);
}

// the live march through the height buffer: 0 = open sky towards the sun, 1 = blocked
float hf_march(vec3 wp, vec3 n, vec2 frag) {
	float occ = 0.0;
	{
		vec3 L = sun_dir;
		float steps = hf_rect.w;
		// start just off the surface (roof fix: ignore blockers within 0.4 m)
		vec3 p = wp + n * 0.12 + L * 0.4;
		vec3 side = normalize(cross(L, vec3(0.0, 1.0, 0.0)));
		vec3 up = cross(side, L);
		vec2 span;
		vec2 sp2;
		occ = hf_ray(p, L, steps, span);
		if (span.y > 0.0 && (px_clean.x < 0.5 || px_rich.x > 0.5)) {
			// soft rim: two side rays (the sun as a disc about 0.5 degrees across), only where the main ray met
			// something; open ground away from the ship costs one ray as before
			// the rim is at least about one buffer texel wide, so the texel stair never shows as a jagged edge
			// V3 (round 3): a wider light source, about 3 degrees (a soft desert sun through haze): the penumbra grows
			// with the distance to the blocker, so contact shadows stay crisp and long shadows go soft at their tips
			float ang = max(px_rich.x > 0.5 ? 0.034 : 0.026, 1.1 * (hf_rect.z / float(textureSize(hf_top, 0).x)) / max(span.x, 1.5));
			// the two diagonal rays; in the penumbra (they differ) the other diagonal, then an inner ring at half the
			// angle, nine even steps
			float h = ang * 0.5;
			float s1 = 0.0;
			float sum = occ;
			float got = 1.0;
			for (int ray_i = 0; ray_i < 8; ray_i++) {
				vec3 o = ray_i < 4 ? (ray_i < 2 ? side + up : side - up) * ang : (ray_i < 6 ? side : up) * h;
				float r = hf_ray(p, normalize(ray_i % 2 == 0 ? L + o : L - o), steps, sp2);
				sum += r;
				got += 1.0;
				if (ray_i == 0) {
					s1 = r;
				} else if (ray_i == 1 && r == s1 && s1 == occ) {
					break;
				}
			}
			occ = smoothstep(0.0, 1.0, got > 4.0 ? sum / 9.0 : occ * 0.5 + (sum - occ) * 0.25);
		}
	}
	return occ;
}

// one ray, no soft rim: for points that are not the top of their cell (walls, the parked ship's sides). Speed pass
// 12-21 (Grigor "is there a performance review?"): the walls of the parked Brask marched up to nine rays a pixel
// (their first ray starts inside their own cell, so every one went to the penumbra path): the pad view cost twice
// the town's. A wall's own light/dark side comes from its normal anyway; a cast shadow on it keeps a crisp edge.
float hf_march_hard(vec3 wp, vec3 n) {
	vec3 L = sun_dir;
	vec3 p = wp + n * 0.12 + L * 0.4;
	vec2 span;
	return hf_ray(p, L, hf_rect.w, span);
}

// 1 = in sun, 0 = in shadow. people = 0 leaves out the people's shadows (a building's light point stands out in front
// of its walls, so they are read at the wall's true point instead: piece_body)
// Grigor 12-23 ("shadows even for the small things"): a street lamp's shaft is two or three texels of the height
// buffer, so the sun's march stepped over it and the lamp cast nothing. The 4 poles nearest the view (pole0..3, the
// ones lamp rays already test) cast their sun shadow exactly: a thin, straight band from the foot, ending at the top
float pole_sun(vec3 p, vec4 c) {
	if (c.z <= 0.0) {
		return 0.0;
	}
	vec2 lx = sun_dir.xz;
	float l2 = dot(lx, lx);
	if (l2 < 1.0e-5) {
		return 0.0;
	}
	float s = dot(c.xy - p.xz, lx) / l2;
	if (s < 0.0) {
		return 0.0;
	}
	float y = p.y + sun_dir.y * s;
	float d = distance(p.xz + lx * s, c.xy);
	return (1.0 - smoothstep(c.z * 0.6, c.z * 1.25, d)) * (1.0 - smoothstep(c.w - 0.12, c.w + 0.08, y));
}

// a spot right beside something that stands above it: the still picture's smooth read would mix that roof's or awning's
// sun into it, a bright line along every eave
bool hf_beside(vec3 p) {
	int n = textureSize(hf_top, 0).x;
	vec2 q = (p.xz - hf_rect.xy) / hf_rect.z * float(n);
	for (int ray_i = 0; ray_i < 4; ray_i++) {
		vec2 o = vec2(ray_i < 2 ? 1.1 : -1.1, ray_i % 2 == 0 ? 1.1 : -1.1);
		vec2 tr = texelFetch(hf_top, clamp(ivec2(q + o), ivec2(0), ivec2(n - 1)), 0).rg;
		if (tr.r + tr.g > 0.0 && hf_dec(tr) > p.y + 0.4) {
			return true;
		}
	}
	return false;
}

float sun_vis_core(vec3 wp, vec3 n, vec2 frag, float people) {
	float occ = 0.0;
	if (hf_mode > 0.5) {
		bool done = false;
		bool wall = false;
		// pixel valley: the flying ship is not in the height buffer, so a live march over her pixels finds nothing
		// but costs the most (she fills the view); her own paint shading does the work
		if (ss_ship.w > 0.5 && wp.y > ss_z.z - 0.5 && distance(wp.xz, ss_ship.xy) < ss_ship.z) {
			done = true;
		}
		if (hf_mask_on.x > 0.5) {
			vec2 uv = (wp.xz - hf_rect.xy) / hf_rect.z;
			vec2 muv = (wp.xz - hf_mask_rect.xy) / hf_mask_rect.z;
			float m = 1.5 / 1024.0;
			if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0 && muv.x > m && muv.y > m && muv.x < 1.0 - m && muv.y < 1.0 - m) {
				float rcv = hf_receiver(uv, wp.xz);
				// only points that ARE the cell's top surface (a flying ship over a bush is not). 2026-12-14: the 3 m
				// cap only applies to the flying ship's own surfaces; plants read their shade a few metres up (crown
				// lift) and must keep the one-lookup mask, or every plant pixel marches live (doubled on-foot frames)
				vec3 sq = wp - ss_c.xyz;
				bool on_ship = ss_on.x > 0.0 && wp.y > ss_z.z - 0.5 && wp.y < ss_z.w + 0.5
					&& abs(dot(sq, ss_r.xyz)) < ss_c.w * 0.5 && abs(dot(sq, ss_u.xyz)) < ss_c.w * 0.5;
				if (wp.y > rcv - hf_mask_on.y && (!on_ship || wp.y < rcv + 3.0) && !(px_rich.x > 0.5 && hf_beside(wp))) {
					// smooth read: the still mask's cell stair becomes a clean, slightly soft edge
#ifndef SHADE_STILL
					muv = shade_at(muv);           // (a tree's shade bends with the tree)
#endif
#ifdef MASK_ONE_TAP
					occ = 1.0 - texture(hf_mask, mask_uv(muv)).r;     // ground: one smooth tap (speed round 3)
					if (hf_mask_on.z > 0.001) {
						occ = mix(occ, 1.0 - texture(hf_mask_prev, muv).r, hf_mask_on.z);
					}
#else
					occ = 1.0 - tex_bspline_x(hf_mask, muv, float(textureSize(hf_mask, 0).y), 0, abs(hf_mask_on.w - 1.0) < 0.5 ? 0.5 : 1.0);
					if (hf_mask_on.z > 0.001) {
						occ = mix(occ, 1.0 - tex_bspline(hf_mask_prev, muv, float(textureSize(hf_mask_prev, 0).x), 0), hf_mask_on.z);
					}
#endif
					done = true;
				} else {
					wall = true;
				}
			}
		}
		if (!done) {
			occ = wall ? (px_rich.x > 0.5 ? hf_ray_fine(wp + n * 0.1) : hf_march_hard(wp, n)) : hf_march(wp, n, frag);
		}
	}
	// Grigor 12-26: up high her shadow is a soft oval; ss_ship.w 2 = add it after the clean look's crisp step so its
	// blurred edge and lighter strength survive (link shfade=0 = old, crisped with the rest)
	float ssv = ss_shadow(wp, n);
	if (ss_ship.w < 1.5) {
		occ = max(occ, ssv);
	}
	bool caps = max(max(max(cap0.w, cap1.w), max(cap2.w, cap3.w)), max(max(cap4.w, cap5.w), max(cap6.w, cap7.w))) > 0.0;
	for (int i = 0; caps && i < 8; i++) {
		occ = max(occ, cap_shadow(wp, i < 4 ? pick4(i, cap0, cap1, cap2, cap3) : pick4(i - 4, cap4, cap5, cap6, cap7)));
	}
	if (people > 0.5) {
		occ = max(occ, pp_shadow(wp));
	}
	bool poles = max(max(pole0.z, pole1.z), max(pole2.z, pole3.z)) > 0.0;
	for (int i = 0; poles && i < 4; i++) {
		occ = max(occ, pole_sun(wp, pick4(i, pole0, pole1, pole2, pole3)));
	}
	if (px_clean.x > 0.5) {
		occ = px_rich.x > 0.5 ? smoothstep(0.10, 0.90, occ) : smoothstep(0.3, 0.7, occ);       // rich: crisp where the shadow touches its caster, soft at its far end
		// clean look: one crisp shadow tone, like the reference art
	}
	if (ss_ship.w > 1.5) {
		// near the ground her shadow keeps the crisp edge; it blurs as she climbs (ss_ship.w - 2 = 0 .. 1)
		float s0 = max(ss_on.x, 0.001);
		float crisp = smoothstep(0.3, 0.7, ssv / s0) * s0;
		occ = max(occ, mix(crisp, ssv, clamp(ss_ship.w - 2.0, 0.0, 1.0)));
	}
	return 1.0 - occ;
}

float sun_visibility(vec3 wp, vec3 n, vec2 frag) {
	return sun_vis_core(wp, n, frag, 1.0);
}

// 1 = the lamp sees this point, 0 = something in the height buffer stands between (the last metre by the lamp is
// skipped, so a lamp fixed under a hull is not blocked by its own ship)
// 1 = the segment p .. p + L t passes a pole below its top
float pole_hit(vec3 p, vec3 L, float t, vec4 c) {
	if (c.z <= 0.0) {
		return 0.0;
	}
	vec2 dd = L.xz * t;
	float l2 = dot(dd, dd);
	float s = l2 > 1.0e-6 ? clamp(dot(c.xy - p.xz, dd) / l2, 0.0, 1.0) : 0.0;
	if (distance(p.xz + dd * s, c.xy) > c.z) {
		return 0.0;
	}
	return p.y + L.y * t * s < c.w ? 1.0 : 0.0;
}

// skip_r > 0: the part of the ray within skip_r metres (across the ground) of the lamp is not tested, so a lamp
// hung on an arm is not shadowed by its own pole, nor a door lamp by its own wall
float lamp_ray_n(vec3 p, vec3 to, float d, int steps, float skip_r) {
	if (hf_mode < 0.5) {
		return 1.0;
	}
	vec3 L = to / d;
	float t_end = max(d - 1.2, 0.0);
	if (skip_r > 0.0) {
		t_end = min(t_end, max(d * (1.0 - skip_r / max(length(to.xz), 0.001)), 0.0));
	}
	bool poles = max(max(pole0.z, pole1.z), max(pole2.z, pole3.z)) > 0.0;
	for (int i = 0; poles && i < 4; i++) {
		if (pole_hit(p, L, t_end, pick4(i, pole0, pole1, pole2, pole3)) > 0.5) {
			return 0.0;
		}
	}
	float e0 = 0.15;
	float fs = float(steps);
	for (int i = 0; i < 32; i++) {
		if (i >= steps) {
			break;
		}
		float e1 = t_end * pow((float(i) + 1.0) / fs, 1.15);
		if (e1 <= e0) {
			continue;
		}
		vec3 q = p + L * (0.5 * (e0 + e1));
		float y0 = p.y + L.y * e0;
		float y1 = p.y + L.y * e1;
		if (hf_block(q, min(y0, y1), max(y0, y1), 0.12) > 0.75) {
			return 0.0;
		}
		e0 = e1;
	}
	return 1.0;
}

// 1 = the lamp sees this point, 0 = something in the height buffer (or a pole) stands between (the last metre by
// the lamp is skipped, so a lamp fixed under a hull is not blocked by its own ship).
// Grigor 12-21 NOTE: long torch shadows "break in pieces". 16 steps spread wider and wider skipped thin blockers
// on long rays: 24 steadier steps
// the same for a light that moves (torch, headlights) as sharp as the sun's: cell by cell near the spot, longer steps further out
float lamp_ray_fine(vec3 p, vec3 to, float d) {
	float t_end = max(d - 1.2, 0.0);
	for (int i = 0; i < 4; i++) {
		vec4 o = pick4(i, pole0, pole1, pole2, pole3);
		if (o.z > 0.0 && pole_hit(p, to / d, t_end, o) > 0.5) {
			return 0.0;
		}
	}
	float len = max(length(to.xz), 0.01);
	vec2 v = to.xz / len;
	float tn = to.y / len;
	int n = textureSize(hf_top, 0).x;
	float tx = hf_rect.z / float(n);
	float st = tx * 0.95;
	float s = tx * 0.5;
	float end = len * t_end / d;
	for (int i = 0; i < 64; i++) {
		if (s > end) {
			break;
		}
		ivec2 c = ivec2(floor((p.xz + v * s - hf_rect.xy) / tx));
		if (c.x < 0 || c.y < 0 || c.x >= n || c.y >= n) {
			break;
		}
		float y0 = p.y + tn * s;
		float y1 = y0 + tn * st;
		if (hf_stands(texelFetch(hf_top, c, 0).rg, c, n, min(y0, y1), max(y0, y1), 0.12)) {
			return 0.0;
		}
		s += st;
		if (i > 24) {
			st = min(st * 1.07, 0.9);
		}
	}
	return 1.0;
}

float lamp_ray(vec3 p, vec3 to, float d) {
	if (hf_mode > 0.5 && hf_mask_on.w > 0.5) {
		return lamp_ray_fine(p, to, d);
	}
	return lamp_ray_n(p, to, d, 24, 0.0);
}

vec3 lamp_one(vec3 wp, vec3 n, vec4 p, vec4 d, vec4 c) {
	vec3 to = p.xyz - wp;
	float R = abs(p.w);           // a negative range = a shadowless fill lamp (the cave spill)
	float dist = length(to);
	if (dist > R || dist < 0.01) {
		return vec3(0.0);
	}
	vec3 L = to / dist;
	float cone = d.w < -0.99 ? 1.0 : smoothstep(d.w, c.w, dot(-L, d.xyz));
	if (cone <= 0.0) {
		return vec3(0.0);
	}
	cone *= cone;      // a spot's edge eases in (V3 12-20: the torch pool had a hard near arc on the ground)
	// falloff 1 / (1 + d^2 / k) with k from the range (17 m -> 30, the cave lamp), faded to nothing at the range;
	// the first metre is held back so the pool next to the lamp does not burn out
	float fall = 1.0 / (1.0 + max(dist * dist, 1.0) * 9.6 / (R * R)) * (1.0 - smoothstep(R * 0.7, R, dist));
	float ndl = smoothstep(-0.1, 0.5, dot(n, L)) * 0.8 + 0.2;
	// the ray leaves a little off the surface (towards the lamp and out along the normal) so a lit face does not
	// shadow itself in its own column of the buffer
	vec3 o = wp + n * 0.25 + L * 0.35;
	return c.rgb * cone * fall * ndl * (p.w < 0.0 ? 1.0 : lamp_ray(o, p.xyz - o, max(dist - 0.35, 0.01)));
}

// extra light from the moving lamps (add albedo x this after paint_light)
vec3 lamp_light(vec3 wp, vec3 n) {
	if (lamp_on.x < 0.5) {
		return vec3(0.0);
	}
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (lamp_on.x < float(i) + 0.5) {
			break;
		}
		bool a = i < 4;
		int ray_i = a ? i : i - 4;
		vec4 p = a ? pick4(ray_i, lp0, lp1, lp2, lp3) : pick4(ray_i, lp4, lp5, lp6, lp7);
		if (dot(p.xyz - wp, p.xyz - wp) > p.w * p.w) {
			continue;
		}
		sum += lamp_one(wp, n, p,
			a ? pick4(ray_i, ld0, ld1, ld2, ld3) : pick4(ray_i, ld4, ld5, ld6, ld7),
			a ? pick4(ray_i, lc0, lc1, lc2, lc3) : pick4(ray_i, lc4, lc5, lc6, lc7));
	}
	return sum;
}

const vec3 CAST_SHADOW = vec3(0.40, 0.44, 0.66);   // sunlit colour x this inside a cast shadow (V3 drama: deep and cool, about 60%)

// V3 walk-in rooms and the cave (pixel/walk_in.gd): the room's box, the swap fade (x) and the cave's darkness (y)
global uniform vec4 wi_box;
global uniform vec4 wi_t;

// in the cave the sun and sky stop reaching: what is left is the lamps, the torch and the glow of the rock
float cave_dim() {
	return 1.0 - 0.9 * wi_t.y;
}

// rim light (V3 drama): edges that turn away from the camera catch the sun as a warm sliver, strongest when the sun is
// behind the subject (low sun: morning, golden hour). v = towards the camera. vis = sun visibility at that point.
vec3 px_rim(vec3 albedo, vec3 n, vec3 v, float vis) {
	float edge = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.2);
	float facing = clamp(dot(n, sun_dir) + 0.15, 0.0, 1.0);
	vec2 sf = normalize(sun_dir.xz + vec2(1e-4));
	vec2 vf = normalize(v.xz + vec2(1e-4));
	float back = 0.45 + 0.55 * smoothstep(-0.2, 0.7, -dot(sf, vf));
	float low = 1.0 - smoothstep(0.35, 0.95, sun_dir.y);
	return (albedo * 0.6 + vec3(0.25)) * sun_color.rgb * vec3(1.0, 0.86, 0.66) * edge * facing * back * (0.55 + 0.75 * low) * vis * 0.9;
}

// painted light: soft two-band sun, cool sky fill, warm bounce from below
// V3 drama (2D trick): shadows are cast by the true low sun (long), but surfaces are shaded by a key light a little
// higher up, so roofs and hull tops stay lit in the morning and evening instead of going flat dark
vec3 key_dir() {
	return normalize(sun_dir + vec3(0.0, 0.45, 0.0));
}

vec3 paint_light_dir(vec3 albedo, vec3 n, float vis, vec3 ld) {
	float ndl = dot(n, ld);
	float lit_k = smoothstep(-0.04, 0.14, ndl);
	float band = mix(0.74, 1.0, smoothstep(0.12, 0.45, ndl));   // V3 drama: a low sun still lights roofs and hull tops
	vec3 direct = sun_color.rgb * lit_k * band;
	float up = n.y * 0.5 + 0.5;
	vec3 amb = mix(bounce_color.rgb, sky_color.rgb, up) * 0.54;
	// the side turned away from the sun leans violet (painted shadow colour)
	amb = mix(amb, shade_color.rgb, (1.0 - lit_k) * 0.5);
	// a cast shadow is one even, see-through cool layer over the sunlit colour (no extra shading inside it)
	if (px_rich.x > 0.5) {
		// the sky fills a shadow with blue, and the half-lit rim round it glows warm (the last of the sun through the dust)
		float day = clamp(sun_dir.y * 4.0, 0.0, 1.0) * (1.0 - px_rich.y);
		vec3 sh = mix(vec3(1.0), mix(CAST_SHADOW, vec3(0.36, 0.43, 0.72), day), (1.0 - vis) * lit_k);
		float rim = 4.0 * vis * (1.0 - vis) * lit_k * day;
		return albedo * (direct + amb) * sh * (vec3(1.0) + rim * vec3(0.20, 0.03, -0.08));
	}
	return albedo * (direct + amb) * mix(vec3(1.0), CAST_SHADOW, (1.0 - vis) * lit_k);
}

vec3 paint_light(vec3 albedo, vec3 n, float vis) {
	return paint_light_dir(albedo, n, vis, key_dir());
}
