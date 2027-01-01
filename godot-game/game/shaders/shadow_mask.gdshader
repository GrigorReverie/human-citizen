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
// a street's walls (HeightField.walls): beside each cell's own sun, how high up a wall standing there the shade reaches (g),
// and the shade under something hung in the air, an awning or a balcony (b its lower edge, a its upper; heights above
// wall_y0, over 24 m). A wall then reads one texel (piece_body, px_wall_sun) instead of marching twice per pixel
uniform float walls_on = 0.0;
uniform float wall_y0 = 0.0;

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
	if (px_clean.x < 0.5 || far_on < 0.5 || px_rich.x > 0.5) {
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
	COLOR = walls_on > 0.5 ? vec4(1.0 - occ, wall_shade(xz)) : vec4(vec3(1.0 - occ), 1.0);
}
