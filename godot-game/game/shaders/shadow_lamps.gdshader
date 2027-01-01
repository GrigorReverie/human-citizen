// The still lamps' shadows (01-01): which street and door lamps each spot sees, four pictures in one (r g b a = the lamp's
// channel, HeightField.set_lamps deals them so that lamps whose pools touch never share one). Worked out once with the sun's
// still shadows, so a wall, a crate, a pole or a stall throws a whole shadow away from every lamp for one look-up a pixel.
shader_type canvas_item;
render_mode blend_disabled;

global uniform sampler2D hf_top;
global uniform sampler2D hf_bot;
global uniform vec4 hf_rect;
global uniform vec4 hf_z;
global uniform sampler2D hf_ground;
global uniform vec4 hf_ground_rect;
uniform vec2 slice = vec2(0.0, 1.0);
uniform vec4 lamp_at[32];        // x y z, reach
uniform float lamp_ch[32];
uniform int lamp_n = 0;

float dec(vec2 rg) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	rg = floor(rg * 255.0 + 0.5) / 255.0;
#endif
	return hf_z.x + (rg.r * 255.0 * 256.0 + rg.g * 255.0) / 65535.0 * (hf_z.y - hf_z.x);
}

float sees(vec3 p, vec3 l, float own, int ti, float tx) {
	vec2 v = l.xz - p.xz;
	float len = length(v);
	float far = len - own;                 // (its own arm, pole head or wall is not in its way)
	if (far <= 0.0) {
		return 1.0;
	}
	vec2 d = v / len;
	float tn = (l.y - p.y) / len;
	float s = tx * 1.3;
	for (int i = 0; i < 150; i++) {
		if (s > far) {
			break;
		}
		ivec2 c = ivec2((p.xz + d * s - hf_rect.xy) / tx);
		if (c.x < 0 || c.y < 0 || c.x >= ti || c.y >= ti) {
			break;
		}
		vec2 tr = texelFetch(hf_top, c, 0).rg;
		float y = p.y + tn * s;
		if (tr.r + tr.g > 0.0 && y < dec(tr)) {
			vec2 bt = texelFetch(hf_bot, ivec2(c.x, ti - 1 - c.y), 0).rg;
			if (bt.r + bt.g > 0.0 ? y > min(dec(bt) - 0.05, dec(tr) - 0.25) : y < dec(tr) - 0.10) {
				return 0.0;
			}
		}
		s += tx * (i < 40 ? 0.95 : 1.6);
	}
	return 1.0;
}

void fragment() {
	vec2 uv = vec2(UV.x, mix(slice.x, slice.y, UV.y));
	vec2 xz = hf_rect.xy + uv * hf_rect.z;
	int ti = textureSize(hf_top, 0).x;
	float tx = hf_rect.z / float(ti);
	vec2 tr = texelFetch(hf_top, clamp(ivec2(uv * float(ti)), ivec2(0), ivec2(ti - 1)), 0).rg;
	float y = hf_ground_rect.w > 0.5 ? texture(hf_ground, (xz - hf_ground_rect.xy) / hf_ground_rect.z).r : 0.0;
	if (tr.r + tr.g > 0.0) {
		y = max(y, dec(tr));
	}
	vec3 p = vec3(xz.x, y + 0.08, xz.y);
	vec4 see = vec4(1.0);
	vec4 best = vec4(-1.0);
	for (int i = 0; i < 32; i++) {
		if (i >= lamp_n) {
			break;
		}
		vec4 l = lamp_at[i];
		float dist = distance(l.xyz, p);
		vec4 ch = vec4(lessThan(abs(vec4(lamp_ch[i]) - vec4(1.0, 2.0, 3.0, 4.0)), vec4(0.5)));
		float w = 1.0 - dist / l.w;
		if (w <= 0.0 || w < dot(best, ch)) {
			continue;                    // out of its reach, or a stronger lamp already has this channel here
		}
		best = mix(best, vec4(w), ch);
		// three spots of a small lamp head, so a shadow is crisp at its foot and a little softer far out
		vec2 a = normalize(vec2(-(l.z - p.z), l.x - p.x) + vec2(1.0e-4)) * 0.08;
		float own = l.w > 10.0 ? 1.6 : 0.7;      // (a street lamp hangs off its post: the post would throw a wedge over the whole pool)
		float v = (sees(p, l.xyz, own, ti, tx) + sees(p, l.xyz + vec3(a.x, 0.0, a.y), own, ti, tx) + sees(p, l.xyz - vec3(a.x, 0.0, a.y), own, ti, tx)) / 3.0;
		see = mix(see, vec4(v), ch);
	}
	COLOR = see;
}
