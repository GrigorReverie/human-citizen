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
global uniform vec4 hf_z;             // z0, z1 of the height buffer (metres), march cap (m), unused
// Still shadows (performance round 1, 2026-12-13): when nothing big has moved, height_field.gd bakes the march once
// per ground cell into hf_mask (sun visibility of the highest surface in each cell). Any point that IS that surface
// (open ground, roofs, crowns) reads it with one lookup; anything under or beside something (walls, the ground under
// the hull) still marches live. Movers (people) stay analytic capsules on top.
global uniform sampler2D hf_mask;
global uniform vec4 hf_mask_on;       // x 1 = mask valid, y receiver tolerance (m)
global uniform sampler2D hf_ground;   // the place's ground height (m), raw float
global uniform vec4 hf_ground_rect;   // x0, z0, size (m), 1 = present (else ground is y 0)
// Shadow tier 3 (2026-12-14): a moving ship has her own small height buffer, in her own frame (see height_field.gd).
global uniform sampler2D hfm_top;
global uniform sampler2D hfm_bot;
global uniform vec4 hfm_frame;        // centre x, z (world), cos yaw, sin yaw
global uniform vec4 hfm_z;            // base y, z0 rel, z1 rel, on
global uniform vec4 hfm_ext;          // size (m), band lo rel, band hi rel


float hf_dec(vec2 rg) {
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

float cap_shadow(vec3 p, vec4 c) {
	if (c.w <= 0.0) {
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
	vec2 tr = texelFetch(hf_top, clamp(ivec2(uv * vec2(ts)), ivec2(0), ts - 1), 0).rg;
	if (tr.r + tr.g <= 0.0) {
		return 0.0;
	}
	float top = hf_dec(tr) - bias;
	if (y0 > top) {
		return 0.5;              // passed over something: a side ray may still clip it
	}
	ivec2 bs = textureSize(hf_bot, 0);
	// the bottom pass looks up, so its image is upside down in z
	vec2 bt = texelFetch(hf_bot, clamp(ivec2(vec2(uv.x, 1.0 - uv.y) * vec2(bs)), ivec2(0), bs - 1), 0).rg;
	float bot = (bt.r + bt.g > 0.0) ? hf_dec(bt) : -1.0;
	return y1 > bot - 0.05 ? 1.0 : 0.5;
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
		float r = hf_block(q, p.y + L.y * e0, p.y + L.y * e1, 0.12 + 0.02 * e0);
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
		if (span.y > 0.0) {
			// soft rim: two side rays (the sun as a disc about 0.5 degrees across), only where the main ray met
			// something; open ground away from the ship costs one ray as before
			float s1 = hf_ray(p, normalize(L + (side + up) * 0.0045), steps, sp2);
			float s2 = hf_ray(p, normalize(L - (side + up) * 0.0045), steps, sp2);
			occ = smoothstep(0.0, 1.0, occ * 0.5 + (s1 + s2) * 0.25);
		}
	}
	return occ;
}

float hfm_dec(vec2 rg) {
	return hfm_z.x + hfm_z.y + (rg.r * 255.0 * 256.0 + rg.g * 255.0) / 65535.0 * (hfm_z.z - hfm_z.y);
}

// the mover's own buffer: same answers as hf_block (0 empty, 0.5 passed over / under, 1 blocked)
float hfm_block(vec3 q, float y0, float y1, float bias) {
	vec2 d = q.xz - hfm_frame.xy;
	vec2 l = vec2(d.x * hfm_frame.z - d.y * hfm_frame.w, d.x * hfm_frame.w + d.y * hfm_frame.z);
	vec2 uv = l / hfm_ext.x + 0.5;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 0.0;
	}
	ivec2 ts = textureSize(hfm_top, 0);
	vec2 tr = texelFetch(hfm_top, clamp(ivec2(uv * vec2(ts)), ivec2(0), ts - 1), 0).rg;
	if (tr.r + tr.g <= 0.0) {
		return 0.0;
	}
	float top = hfm_dec(tr) - bias;
	if (y0 > top) {
		return 0.5;
	}
	vec2 bt = texelFetch(hfm_bot, clamp(ivec2(vec2(uv.x, 1.0 - uv.y) * vec2(ts)), ivec2(0), ts - 1), 0).rg;
	float bot = (bt.r + bt.g > 0.0) ? hfm_dec(bt) : -1e6;
	return y1 > bot - 0.05 ? 1.0 : 0.5;
}

// one ray through the mover's buffer, only across the height band she fills (cheap reject when it can't meet her)
float hfm_ray(vec3 p, vec3 L, out vec2 span) {
	span = vec2(1e9, -1e9);
	float ly = max(L.y, 0.05);
	float t0 = max((hfm_z.x + hfm_ext.y - p.y) / ly, 0.0);
	float t1 = (hfm_z.x + hfm_ext.z - p.y) / ly;
	if (t1 <= 0.0) {
		return 0.0;
	}
	// does the ray's ground track pass within her radius between t0 and t1?
	vec2 a = p.xz + L.xz * t0 - hfm_frame.xy;
	vec2 b = p.xz + L.xz * t1 - hfm_frame.xy;
	vec2 ab = b - a;
	float k = clamp(-dot(a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
	if (length(a + ab * k) > hfm_ext.x * 0.72) {
		return 0.0;
	}
	float n = 28.0;
	for (int i = 0; i < 28; i++) {
		float e0 = mix(t0, t1, float(i) / n);
		float e1 = mix(t0, t1, float(i + 1) / n);
		vec3 q = p + L * (0.5 * (e0 + e1));
		float r = hfm_block(q, p.y + L.y * e0, p.y + L.y * e1, 0.12 + 0.02 * e0);
		if (r > 0.25) {
			span = vec2(min(span.x, e0), max(span.y, e1));
		}
		if (r > 0.5) {
			return 1.0;
		}
	}
	return 0.0;
}

// the moving ship's shadow on this point (0 = none, 1 = full), soft rim like the world march
float hfm_shadow(vec3 wp, vec3 n) {
	if (hfm_z.w < 0.5) {
		return 0.0;
	}
	vec3 L = sun_dir;
	vec3 p = wp + n * 0.12 + L * 0.4;
	vec2 span;
	vec2 sp2;
	float occ = hfm_ray(p, L, span);
	if (span.y > 0.0) {
		vec3 side = normalize(cross(L, vec3(0.0, 1.0, 0.0)));
		vec3 up = cross(side, L);
		float s1 = hfm_ray(p, normalize(L + (side + up) * 0.0045), sp2);
		float s2 = hfm_ray(p, normalize(L - (side + up) * 0.0045), sp2);
		occ = smoothstep(0.0, 1.0, occ * 0.5 + (s1 + s2) * 0.25);
	}
	return occ;
}

// 1 = in sun, 0 = in shadow
float sun_visibility(vec3 wp, vec3 n, vec2 frag) {
	float occ = 0.0;
	if (hf_mode > 0.5) {
		bool done = false;
		if (hf_mask_on.x > 0.5) {
			vec2 uv = (wp.xz - hf_rect.xy) / hf_rect.z;
			if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0 && wp.y > hf_receiver(uv, wp.xz) - hf_mask_on.y) {
				occ = 1.0 - texture(hf_mask, uv).r;
				done = true;
			}
		}
		if (!done) {
			occ = hf_march(wp, n, frag);
		}
		occ = max(occ, hfm_shadow(wp, n));
	}
	occ = max(occ, cap_shadow(wp, cap0));
	occ = max(occ, cap_shadow(wp, cap1));
	occ = max(occ, cap_shadow(wp, cap2));
	occ = max(occ, cap_shadow(wp, cap3));
	occ = max(occ, cap_shadow(wp, cap4));
	occ = max(occ, cap_shadow(wp, cap5));
	occ = max(occ, cap_shadow(wp, cap6));
	occ = max(occ, cap_shadow(wp, cap7));
	return 1.0 - occ;
}

const vec3 CAST_SHADOW = vec3(0.56, 0.57, 0.68);   // sunlit colour x this inside a cast shadow (about 40% opacity, cool)

// painted light: soft two-band sun, cool sky fill, warm bounce from below
vec3 paint_light(vec3 albedo, vec3 n, float vis) {
	float ndl = dot(n, sun_dir);
	float lit = smoothstep(-0.02, 0.22, ndl);
	float band = mix(0.78, 1.0, smoothstep(0.30, 0.62, ndl));
	vec3 direct = sun_color.rgb * lit * band;
	float up = n.y * 0.5 + 0.5;
	vec3 amb = mix(bounce_color.rgb, sky_color.rgb, up) * 0.62;
	// the side turned away from the sun leans violet (painted shadow colour)
	amb = mix(amb, shade_color.rgb, (1.0 - lit) * 0.35);
	// a cast shadow is one even, see-through cool layer over the sunlit colour (no extra shading inside it)
	return albedo * (direct + amb) * mix(vec3(1.0), CAST_SHADOW, (1.0 - vis) * lit);
}
