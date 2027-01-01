// Still shadows (performance round 1): one pass over the height buffer's square, one texel per ground cell. Each
// texel marches from the highest surface in its cell towards the sun, once, and keeps the answer (1 = sunlit).
// height_field.gd only runs it after the buffer settles; light_common reads it instead of marching per pixel.
// 12-29 speed: a 2D pass now (no 3D buffers), drawn in slices over a few frames, and each ray stops where nothing ahead
// of it is tall enough to reach it any more (shadow_far.gdshader): the same shadows for a fraction of the work.
shader_type canvas_item;
render_mode blend_disabled;

#include "res://shaders/light_common.gdshaderinc"

uniform vec2 slice = vec2(0.0, 1.0);     // the part of the square (v0, v1) this rectangle covers

uniform sampler2D far_top : filter_nearest, repeat_disable;     // the tallest thing the rays from this block can meet
uniform float far_on = 1.0;
uniform sampler2D blocks : filter_nearest, repeat_disable;      // the tallest thing in each of 64 x 64 blocks (shadow_blocks)
uniform float exact = 0.0;       // 01-01: every cell on the ray's way is looked at, so a pole, a rail or a mast keeps its whole shadow
// a street's walls (HeightField.walls): beside each cell's own sun, how high up a wall standing there the shade reaches (g),
// and the shade under something hung in the air, an awning or a balcony (b its lower edge, a its upper; heights above
// wall_y0, over 24 m). A wall then reads one texel (piece_body, px_wall_sun) instead of marching twice per pixel
uniform float walls_on = 0.0;
uniform float wall_y0 = 0.0;

// 01-01 (Grigor: "better more accurate and dynamic shadows"): the ray goes cell by cell. The old one took 40 steps that grow
// to metres, so whatever is thinner than a step was there or not by chance. Blocks whose tallest thing lies under the ray are
// crossed in one step, so it costs about as much.
float ray_exact(vec3 p, vec3 L, float top, inout float tree) {
	float lh = max(length(L.xz), 1.0e-3);
	vec2 d = L.xz / lh;
	d += vec2(abs(d.x) < 1.0e-4 ? 1.0e-4 : 0.0, abs(d.y) < 1.0e-4 ? 1.0e-4 : 0.0);
	float tn = max(L.y, 0.01) / lh;
	ivec2 ts = textureSize(hf_top, 0);
	float tx = hf_rect.z / float(ts.x);
	float bl = hf_rect.z / 64.0;
	float st = tx * 0.9;
	float s = 0.0;
	float far = min(hf_z.z, (top - p.y) / tn);
	for (int i = 0; i < 260; i++) {
		if (s > far) {
			break;
		}
		vec2 q = p.xz + d * s - hf_rect.xy;
		if (q.x < 0.0 || q.y < 0.0 || q.x >= hf_rect.z || q.y >= hf_rect.z) {
			break;
		}
		float y0 = p.y + tn * s;
		ivec2 b = ivec2(q / bl);
		if (y0 > hf_dec(texelFetch(blocks, clamp(b, ivec2(0), ivec2(63)), 0).rg) + 0.05) {
			vec2 out_at = ((vec2(b) + step(vec2(0.0), d)) * bl - q) / d;
			s += max(min(out_at.x, out_at.y), 0.0) + tx * 0.05;
			continue;
		}
		ivec2 c = clamp(ivec2(q / tx), ivec2(0), ts - 1);
		vec3 tb = texelFetch(hf_top, c, 0).rgb;
		vec2 tr = tb.rg;
		if (hf_stands(tr, c, ts.y, y0, y0 + tn * st, 0.10 + 0.012 * s + hf_z.w)) {
			if (tb.b > 0.5) {
				tree = max(tree, y0 - p.y);      // (how high up the tree: that far its shade goes with the wind)
			}
			return 1.0;
		}
		s += st;
	}
	return 0.0;
}

float occ_exact(vec3 p, vec2 uv, vec2 xz, inout float tree) {
	vec3 L = sun_dir;
	float tx = hf_rect.z / float(textureSize(hf_top, 0).x);
	bool low = p.y < hf_ground_y(xz) + 0.25;
	// the ground takes a shadow right at its caster's foot; on top of something the ray first has to clear its own edge
	p += vec3(0.0, low ? 0.05 : 0.12, 0.0) + L * (low ? 0.10 + 1.2 * tx : 0.4);
	float top = hf_dec(texture(far_top, uv).rg) + 0.05;
	float occ = ray_exact(p, L, top, tree);
	if (top < p.y) {
		return 0.0;
	}
	// the sun is a disc: two side rays, and where they disagree six more (soft far from the caster, crisp at its foot)
	vec3 side = normalize(cross(L, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, L);
	float a = 0.011;
	float s0 = ray_exact(p, normalize(L + (side + up) * a), top, tree);
	float s1 = ray_exact(p, normalize(L - (side + up) * a), top, tree);
	if (s0 == occ && s1 == occ) {
		return occ;
	}
	float sum = occ + s0 + s1;
	for (int k = 0; k < 6; k++) {
		vec3 o = k < 2 ? (side - up) * a : (k < 4 ? side * a * 0.55 : up * a * 0.55);
		sum += ray_exact(p, normalize(k % 2 == 0 ? L + o : L - o), top, tree);
	}
	return smoothstep(0.0, 1.0, sum / 9.0);
}

// is there a wall near this spot at all? (most of the square is open ground: no need to work out its walls' shade)
bool by_wall(vec2 xz, float y) {
	for (int k = 0; k < 8; k++) {
		vec2 o = vec2(k % 4 < 2 ? 1.0 : -1.0, k % 2 == 0 ? 1.0 : -1.0) * (k < 4 ? 0.55 : 1.1);
		vec3 tr3 = texture(hf_top, (xz + o - hf_rect.xy) / hf_rect.z).rgb;
		vec2 tr = tr3.rg;
		if (tr3.b < 0.5 && tr.r + tr.g > 0.0 && hf_dec(tr) > y + 0.7) {
			return true;
		}
	}
	return false;
}

vec3 wall_shade(vec2 xz) {
	float lh = length(sun_dir.xz);
	if (lh < 0.02) {
		return vec3(0.0);
	}
	vec2 d = sun_dir.xz / lh;
	float tn = max(sun_dir.y, 0.02) / lh;
	float tx = hf_rect.z / float(textureSize(hf_top, 0).x);
	float s = 0.0;
	float h = 0.0;
	vec2 band = vec2(0.0);
	for (int i = 0; i < 120; i++) {
		if (s * tn > 22.0) {
			break;
		}
		vec2 uv = (xz + d * s - hf_rect.xy) / hf_rect.z;
		if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
			break;
		}
		ivec2 ts = textureSize(hf_top, 0);
		ivec2 q = clamp(ivec2(uv * vec2(ts)), ivec2(0), ts - 1);
		vec2 tr = texelFetch(hf_top, q, 0).rg;
		if (tr.r + tr.g > 0.0) {
			float top = hf_dec(tr) - wall_y0 - s * tn;
			if (top > max(h, 0.1)) {
				vec2 bt = texelFetch(hf_bot, ivec2(q.x, ts.y - 1 - q.y), 0).rg;
				float bot = bt.r + bt.g > 0.0 ? hf_dec(bt) - wall_y0 : -1.0;
				if (bot < 1.3) {
					h = top;
				} else {
					bot -= s * tn;
					if (band.y <= 0.0) {
						band = vec2(max(bot, 0.0), top);
					} else if (bot < band.y && top > band.x) {
						band = vec2(max(min(band.x, bot), 0.0), max(band.y, top));
					}
				}
			}
		}
		s += tx * (i < 56 ? 1.0 : (i < 90 ? 2.0 : 5.0));
	}
	return clamp(vec3(h, band) / 24.0, vec3(0.0), vec3(1.0));
}

void fragment() {
	vec2 uv = vec2(UV.x, mix(slice.x, slice.y, UV.y));
	vec2 xz = hf_rect.xy + uv * hf_rect.z;
	vec3 p = vec3(xz.x, hf_receiver(uv, xz), xz.y);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float occ = 0.0;
	float tree = 0.0;
	if (exact > 0.5) {
		occ = occ_exact(p, uv, xz, tree);
	} else if (px_clean.x < 0.5 || far_on < 0.5 || px_rich.x > 0.5) {
		occ = hf_march(p, n, FRAGCOORD.xy);
	} else {
		// the clean look takes one ray a cell: hf_march_hard + hf_ray (light_common), step for step, with the early stop
		vec3 L = sun_dir;
		p += n * 0.12 + L * 0.4;
		float top = hf_dec(texture(far_top, uv).rg) + 0.05;
		float t_end = min(max((hf_z.y - 4.0 - p.y) / max(L.y, 0.26), 1.0), hf_z.z);
		float e0 = 0.0;
		for (int i = 0; i < 64; i++) {
			if (float(i) >= hf_rect.w || p.y + L.y * e0 > top) {
				break;
			}
			float e1 = t_end * pow((float(i) + 1.0) / hf_rect.w, 1.6);
			float r = hf_block(p + L * (0.5 * (e0 + e1)), p.y + L.y * e0, p.y + L.y * e1, 0.12 + 0.02 * e0);
			if (r < -0.5) {
				break;
			}
			if (r > 0.75) {
				occ = 1.0;
				break;
			}
			e0 = e1;
		}
	}
	COLOR = walls_on > 0.5 ? vec4(1.0 - occ, exact > 0.5 && !by_wall(xz, hf_receiver(uv, xz)) ? vec3(0.0, clamp(tree / 24.0, 0.0, 1.0), 0.0) : wall_shade(xz)) : vec4(vec3(1.0 - occ), 1.0);
}
