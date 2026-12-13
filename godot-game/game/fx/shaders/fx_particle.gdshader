// One shader for every small flying thing (dust puffs, grains, droplets, breath, blast dust).
// Nothing is simulated on the CPU: each instance stores where and when it was born and the shader
// works out where it is now. In air it slows down and drifts with the wind; in vacuum it flies a
// clean arc and lands (Pell). Instance data (the transform is used as 12 plain numbers):
//   origin = birth position      column x = birth velocity
//   column y = (birth time, life, start size)      column z = (end size, air drag, kind)
//   COLOR = colour + opacity     CUSTOM = (gravity, ground height, wind share, seed)
// kind 0 soft puff, 1 grain (lands and lies), 2 droplet (teardrop stretched along its flight),
//      3 jet streak (blast: a sharp dash stretched along its flight), 4 clod (lumpy chunk of snow
//      or mud, lands and lies), 5 billow (blast cloud: irregular, crisp, lit and shaded halves)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;

#include "res://shaders/light_common.gdshaderinc"
#include "res://shaders/wx_common.gdshaderinc"   // fx_style: 0 soft, 1 brush, 2 flat + thin line

uniform float now = 0.0;
uniform vec3 wind = vec3(0.0);
uniform float mpp = 0.02;       // metres per screen pixel (so tiny grains never vanish)

varying vec4 v_col;
varying float v_kind;
varying float v_seed;
varying float v_aspect;         // stretched length / width
varying vec2 v_sun;             // sun direction on screen (for the lit half of a billow)
varying float v_u;              // age 0..1

void vertex() {
	vec3 p0 = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 a = MODEL_MATRIX[1].xyz;
	vec3 b = MODEL_MATRIX[2].xyz;
	float life = max(a.y, 0.001);
	float t = now - a.x;
	float u = clamp(t / life, 0.0, 1.0);
	float k = b.y;
	float kind = b.z;
	float g = INSTANCE_CUSTOM.x;
	float gy = INSTANCE_CUSTOM.y;
	float seed = INSTANCE_CUSTOM.w;
	float size = mix(a.z, b.x, kind > 4.5 ? pow(u, 0.35) : sqrt(u));
	v_u = u;
	float alpha = COLOR.a;
	vec3 pos;
	vec3 vel;
	bool lies = kind > 0.5 && kind < 1.5 || kind > 3.5 && kind < 4.5;
	if (k > 0.001) {
		vec3 term = wind * INSTANCE_CUSTOM.z + vec3(0.0, -g / k, 0.0);
		float ek = exp(-k * t);
		float e = (1.0 - ek) / k;
		pos = p0 + term * t + (v0 - term) * e;
		vel = term + (v0 - term) * ek;
		if (kind < 0.5 || kind > 4.5) {
			if (kind > 5.5 || (fx_style > 0.5 && !(kind > 0.2 && kind < 0.5))) {
				alpha *= smoothstep(0.0, 0.03, u);          // painted: it tears apart (fragment), no flat fade
			} else if (kind > 4.5) {
				alpha *= smoothstep(0.0, 0.04, u) * (1.0 - u * u);
			} else {
				alpha *= smoothstep(0.0, 0.1, u) * (1.0 - u);
			}
			pos.y = max(pos.y, gy + size * 0.3);
		} else {
			alpha *= 1.0 - smoothstep(lies ? 0.75 : 0.6, 1.0, u);
			if (pos.y <= gy + 0.01) {
				vel = vec3(0.0);
			}
			pos.y = max(pos.y, gy + 0.01);
		}
	} else {
		// vacuum: a clean arc, then the grain lies where it fell and fades
		float h0 = max(p0.y - gy, 0.0);
		float tl = (v0.y + sqrt(v0.y * v0.y + 2.0 * g * h0)) / max(g, 0.01);
		float tt = min(t, tl);
		pos = p0 + v0 * tt + vec3(0.0, -0.5 * g * tt * tt, 0.0);
		vel = t < tl ? v0 + vec3(0.0, -g * tt, 0.0) : vec3(0.0);
		pos.y = max(pos.y, gy + 0.01);
		alpha *= 1.0 - smoothstep(tl, life, t);
		if (kind < 0.5 || kind > 4.5) {
			alpha *= smoothstep(0.0, 0.1, u);
		}
	}
	float min_px = (kind < 0.5 || kind > 4.5) ? 3.0 : 1.6;
	if (kind > 5.5 && k > 0.001) {
		pos.y = max(pos.y, gy + size * 0.25);
	}
	size = max(size, mpp * min_px);
	if (t < 0.0 || t > life) {
		size = 0.0;
	}
	vec3 vp = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	vec2 sv = (VIEW_MATRIX * vec4(vel, 0.0)).xy;
	float spd = length(sv);
	vec2 ax = spd > 1e-3 ? sv / spd : vec2(0.0, 1.0);
	float len = size;
	if (kind > 1.5 && kind < 3.5) {
		// motion streak: a droplet 0.035 s of flight long, a blast dash 0.05 s
		len = size + spd * (kind < 2.5 ? 0.035 : 0.075);
	}
	if (kind > 5.5) {
		// wisps lie along the ground on screen, a little tilted; smears are long, curls round
		float r = (seed - 0.5) * 0.7 + t * 0.25 * (seed - 0.5);
		ax = vec2(cos(r), sin(r));
		float v4 = fract(seed * 7.13);
		len = size * (v4 < 0.35 ? 1.0 : (v4 < 0.65 ? 2.2 + seed : 1.25));
	} else if (kind > 3.5) {
		// clods and billows turn a little as they fly; every one sits at its own angle
		float r = seed * 6.2832 + (kind < 4.5 ? t * 6.0 * (seed - 0.5) : t * 0.4 * (seed - 0.5));
		ax = vec2(cos(r), sin(r));
	}
	vec2 side = vec2(-ax.y, ax.x);
	vp.xy += side * VERTEX.x * size + ax * VERTEX.y * len;
	VERTEX = vp;
	NORMAL = vec3(0.0, 0.0, 1.0);
	v_col = vec4(paint_light(COLOR.rgb, vec3(0.0, 1.0, 0.0), 1.0), alpha);
	v_kind = kind;
	v_seed = seed;
	v_aspect = len / max(size, 1e-4);
	vec2 sun_s = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xy;
	// into the particle's own frame (x = side, y = along)
	v_sun = normalize(vec2(dot(sun_s, side), dot(sun_s, ax)) + vec2(1e-4));
}

float pc_step(float e, float v) {
	float w = max(fwidth(v), 1e-4);
	return smoothstep(e - w, e + w, v);
}

// Grigor 2026-12-13: no soft blobs anywhere. A puff or blast cloud is a flat painted shape: lumpy outline,
// a lit side and a violet-shifted shade side, and it never fades: holes open in it and it tears apart.
// fx_style 1 = loose brush strokes, 2 = flat with a thin dark line (same look as shaders/paint_puff).
vec4 paint_cloud(vec2 q, vec3 col, bool billow) {
	vec2 c = q * 2.0;
	float s6 = v_seed * 6.2832;
	float ang = atan(c.y, c.x);
	float e = 0.7 + 0.12 * sin(3.0 * ang + s6) + 0.07 * sin(5.0 * ang + s6 * 2.3) + (billow ? 0.03 : 0.02) * sin(7.0 * ang + s6 * 3.1);
	e *= 1.0 - 0.12 * v_u;
	bool brush = fx_style < 1.5;
	if (brush) {
		vec2 sd = normalize(vec2(0.85, 0.5 + v_seed * 0.4));
		e += (wx_noise(vec2(dot(c, sd) * 2.5 + v_seed * 13.0, dot(c, vec2(-sd.y, sd.x)) * 11.0)) - 0.5) * 0.3;
	}
	float d = length(c) - e;
	float inside = 1.0 - smoothstep(-0.07, 0.03, d);     // a soft painted edge, no rim
	// tearing: holes that grow with age
	float hn = wx_noise(c * 2.6 + v_seed * 31.0) * 0.65 + wx_noise(c * 5.2 + v_seed * 17.0) * 0.35;
	float tear = smoothstep(0.35, 1.0, v_u);
	float keep = smoothstep(tear * 0.95 - 0.04, tear * 0.95 + 0.04, hn + 0.05);
	// sun side light and warm, the far side violet-shifted
	float lit = 1.0 - smoothstep(e * 0.55, e * 1.05, length(c - v_sun * 0.35));
	vec3 lc = mix(col, vec3(1.0, 0.97, 0.9), 0.18);
	vec3 sc = mix(col, shade_color.rgb, 0.22) * 0.93;
	vec3 cc = mix(sc, lc, lit);
	if (brush) {
		vec2 sd = normalize(vec2(0.85, 0.5 + v_seed * 0.4));
		cc *= 0.9 + 0.2 * wx_noise(vec2(dot(c, sd) * 3.0 + v_seed * 7.0, dot(c, vec2(-sd.y, sd.x)) * 15.0));
	}
	// (Grigor 2026-12-13: the thin outline read as a pale rim on dark clouds: no outline, edges stay soft)
	return vec4(cc, inside * keep);
}

void fragment() {
	vec2 q = UV - 0.5;                       // x across, y along the streak (-0.5 tail .. 0.5 head)
	q.y = -q.y;
	float m;
	vec3 col = v_col.rgb;
	if (fx_style > 0.5 && (v_kind < 0.2 || (v_kind > 4.5 && v_kind < 5.5))) {   // matter is painted; steam (0.25) stays soft
		vec4 pcol = paint_cloud(q, col, v_kind > 4.5);
		col = pcol.rgb;
		m = pcol.a * min(0.92, v_col.a * 1.35) / max(v_col.a, 0.01);   // painted shapes are solid, not see-through
	} else if (v_kind < 0.5) {
		float d = length(q) * 2.0;
		m = smoothstep(1.0, 0.15, d);
	} else if (v_kind < 1.5) {
		m = smoothstep(1.0, 0.55, length(q) * 2.0);
	} else if (v_kind < 3.5) {
		// stretched teardrop / dash: round head, tapering tail
		float L = v_aspect;
		vec2 p = vec2(q.x, q.y * L);             // in units of the width
		float head = L * 0.5 - 0.5;
		float y = clamp(p.y, -L * 0.5 + 0.1, head);
		float r = mix(0.12, 0.5, smoothstep(-L * 0.5, head, y));
		float d = length(vec2(p.x, p.y - y)) - r;
		float aa = fwidth(d) * 1.2;
		m = 1.0 - smoothstep(-aa, aa, d);
		if (v_kind > 2.5) {
			m *= 0.55 + 0.45 * smoothstep(-L * 0.5, head, p.y);     // dash fades into its tail
		} else {
			col = mix(col, vec3(1.0), smoothstep(0.1, 0.3, p.y - head + 0.3) * 0.35);   // a glint at the head
		}
	} else if (v_kind > 5.5) {
		// step puff, painted flat: four looks picked by the seed, a lit and a shaded side, crisp edge,
		// and it breaks up from the edge inward as it dies instead of going see-through
		float s = v_seed * 6.2832;
		float v4 = fract(v_seed * 7.13);
		vec2 p = vec2(q.x, q.y * v_aspect) * 2.6;           // width units, with room so no shape touches the quad edge
		float L = v_aspect * 1.3;
		float d;
		if (v4 < 0.35) {
			// curl: a lumpy round puff
			float ang = atan(p.y, p.x);
			float lump = 1.0 + 0.16 * sin(3.0 * ang + s) + 0.1 * sin(5.0 * ang + s * 2.7) + 0.06 * sin(9.0 * ang + s * 4.3);
			d = length(p) / lump - 0.8;
		} else if (v4 < 0.65) {
			// smear: a low drift along the ground, thick at one end, thinning to a tail
			float y = clamp(p.y, -L + 0.9, L - 0.9);
			float r = mix(0.25, 0.75, smoothstep(-L, L, y)) * (1.0 + 0.12 * sin(y * 3.0 + s));
			d = length(vec2(p.x, p.y - y)) - r;
		} else if (v4 < 0.85) {
			// cluster: three or four small blobs kicked together
			d = 1e3;
			for (int i = 0; i < 4; i++) {
				float fi = float(i);
				vec2 c = vec2(sin(s + fi * 2.1), cos(s * 1.3 + fi * 2.7)) * 0.45;
				float r = 0.28 + 0.14 * fract(v_seed * (3.7 + fi));
				d = min(d, length(p - c) - r);
			}
		} else {
			// swirl: a crescent thrown off the heel
			float r0 = length(p);
			float ang = atan(p.y, p.x) - s;
			float arc = abs(fract(ang / 6.2832 + 0.5) - 0.5) * 6.2832;   // 0 at the arc's middle
			d = max(abs(r0 - 0.6) - 0.22 * (1.0 - arc / 2.4), arc - 2.2);
		}
		// dissolve: the edge eats in and breaks up as the puff ages
		float br = (sin(p.x * 7.0 + s * 3.0) * sin(p.y * 6.0 - s) * 0.5 + 0.5);
		float eat = smoothstep(0.35, 1.0, v_u) * (0.75 + 0.6 * br);
		float aa = fwidth(d) * 1.2 + 0.02;
		m = 1.0 - smoothstep(-eat - aa, -eat + aa, d);
		// painted two-tone: sun side warm and light, the other side cool
		float lit = dot(normalize(p + vec2(1e-4)), v_sun) + 0.35 * (sin(p.x * 3.0 + s) * 0.5);
		col = lit > -0.1 ? col * 1.07 : mix(col, shade_color.rgb, 0.3) * 0.86;
	} else {
		// lumpy outline: three lobes and a few bumps, different for every particle
		float ang = atan(q.y, q.x);
		float s = v_seed * 6.2832;
		float lump = 1.0 + 0.13 * sin(3.0 * ang + s) + 0.08 * sin(5.0 * ang + s * 2.7) + 0.05 * sin(8.0 * ang + s * 5.1);
		float d = length(q) * 2.0 / lump;
		float aa = fwidth(d) * 1.3;
		if (v_kind < 4.5) {
			m = 1.0 - smoothstep(0.82 - aa, 0.82 + aa, d);
			float lit = dot(normalize(q + 1e-4), v_sun);
			col *= lit > 0.1 ? 1.08 : 0.78;
		} else {
			// billow: crisp outer edge, a shaded half away from the sun, a soft core
			m = (1.0 - smoothstep(0.78 - aa * 2.0, 0.86 + aa, d)) * (0.85 + 0.15 * (1.0 - d));
			float lit = dot(q * 2.0, v_sun) + 0.25 * sin(4.0 * ang + s * 1.7) * d;
			col *= lit > -0.05 ? 1.06 : 0.84;
		}
	}
	ALBEDO = col;
	ALPHA = v_col.a * m;
}
