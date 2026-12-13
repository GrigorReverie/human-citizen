#include "res://shaders/light_common.gdshaderinc"
#include "res://shaders/wx_common.gdshaderinc"
#include "res://fx/shaders/fx_wash.gdshaderinc"

uniform float sway = 0.0;        // metres of lean per metre of height^1.5 at full wind (0 = rigid: rocks)
uniform float flutter = 0.0;     // leaf flutter amount
uniform float part = 0.0;        // how far it parts around a mover (bushes 1, trees 0)
uniform float wet_dark = 0.3;
uniform float lift = 0.0;
uniform float give = 0.3;       // engine blast: how far it bends flat (grass 1, bush 0.3, tree 0)        // plants: sun shadows are tested from above the plant's own crown (m)

varying vec3 wp;
varying vec3 wn;
varying vec3 vc;
varying float leafy;

vec2 push_from(vec4 m, vec3 w, float h) {
	if (m.w <= 0.0) {
		return vec2(0.0);
	}
	vec2 dv = w.xz - m.xz;
	float l = length(dv) + 1e-4;
	float k = 1.0 - smoothstep(m.w * 0.35, m.w * 1.6, l);
	// only the part of the plant at the mover's own height moves aside
	k *= smoothstep(-0.2, 0.15, w.y - m.y) * (1.0 - smoothstep(1.9, 2.4, w.y - m.y));
	return dv / l * k * 0.38 * min(h, 1.2);
}

void vertex() {
	vec3 w = VERTEX;
	vec3 base = MODEL_MATRIX[3].xyz;
	float h = max(w.y - base.y, 0.0);
	if (sway > 0.0) {
		vec2 d = wind_vec.xy;
		float s = wind_vec.z;
		float ph = base.x * 0.37 + base.z * 0.53;
		// gusts travel across the land as waves, so neighbouring plants bow one after the other
		float gust = 0.5 + 0.5 * sin(dot(base.xz, d) * 0.07 - wind_vec.w * 1.4 + sin(ph) * 0.7);
		float amt = s * (0.4 + 0.6 * gust);
		float osc = sin(wind_vec.w * 2.3 + ph) * 0.6 + sin(wind_vec.w * 3.9 + ph * 1.7) * 0.4;
		float hw = pow(h, 1.5);
		float lean = (amt * amt * 1.0 + amt * 0.42 * osc + 0.012 * sin(TIME * 0.9 + ph)) * sway * hw;
		w.xz += d * lean;
		w.xz += vec2(-d.y, d.x) * amt * 0.22 * sway * hw * sin(wind_vec.w * 1.7 + ph * 2.3);
		w.y -= lean * lean / max(h, 0.3) * 0.5;
		// leaves flutter on their own
		float leaf = COLOR.a;
		vec3 fl = vec3(sin(wind_vec.w * 9.0 + w.x * 5.0 + w.y * 3.0), sin(wind_vec.w * 11.0 + w.z * 6.0), sin(wind_vec.w * 10.0 + w.x * 4.0 - w.z * 5.0));
		w += fl * flutter * leaf * (0.004 + 0.035 * amt);
		if (part > 0.0) {
			// (Grigor 2026-12-12: no parting around the walker, the bush only shakes)
			// rustle left behind: x, z = where you pushed through (relative to the plant's base), b = shake 0..1,
			// a = radius (m) of leaves that move: small when slow, kneeling or crawling (Grigor 2026-12-12)
			vec4 c = INSTANCE_CUSTOM;
			float sh = c.b;
			if (sh > 0.0) {
				vec2 rel = w.xz - (base.xz + c.xy);
				float fall = 1.0 - smoothstep(c.a * 0.35, c.a, length(rel));
				float ph = fract(sin(dot(base.xz, vec2(12.9898, 78.233))) * 43758.5453) * 6.28;
				float amp = sh * fall * min(h, 1.2) * part;
				w.xz += normalize(rel + vec2(1e-4)) * amp * 0.08;
				w.xz += vec2(sin(TIME * 13.0 + ph + w.y * 4.0), cos(TIME * 15.0 + ph + w.x * 3.0)) * amp * 0.05;
			}
		}
		w = fx_wash_move(w, base, h, give);
	}
	VERTEX = w;
	wp = w;
	wn = NORMAL;
	vc = COLOR.rgb;
	leafy = COLOR.a;
}

void fragment() {
	vec3 a = pow(vc, vec3(2.2));
#ifdef KIT_PLANT
	// paint, not photo: a little more colour than the raw palette
	a = clamp(mix(vec3(dot(a, vec3(0.3, 0.55, 0.15))), a, 1.3) * 1.2, 0.0, 1.0);
#endif
	// painted grain: broad soft blotches, no fine speckle
	float g = wx_noise(wp.xz * 2.1 + wp.y * 1.3) * 0.6 + wx_noise(wp.xz * 6.5 + wp.y * 3.7) * 0.4;
	a *= 0.93 + 0.14 * g;
	vec3 n = normalize(wn);
	if (sway <= 0.0 && !FRONT_FACING) {
		n = -n;
	}
	// rain: stone and wood darken, tops first
	float wet = wx_b.x * (0.55 + 0.45 * clamp(n.y, 0.0, 1.0));
	a *= 1.0 - wet_dark * wet;
	// a plant is a loose volume in the height buffer: testing from inside it would shade every leaf, so the test
	// starts above its own crown (other things still shade it) and the form comes from the foliage normals
	float vis = sun_visibility(wp + vec3(0.0, lift, 0.0), lift > 0.0 ? vec3(0.0, 1.0, 0.0) : n, FRAGCOORD.xy);
	vec3 lit = paint_light(a, n, vis);
#ifdef KIT_PLANT
	// plants are drawn after the thin-line pass (leaf cards would turn into a scribble of lines), so they get
	// a painted edge instead: the clump darkens and warms where it turns away from the camera
	vec3 vdir = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	float rim = 1.0 - smoothstep(-0.2, 0.35, dot(n, vdir));
	lit = mix(lit, lit * vec3(0.55, 0.45, 0.45), rim * 0.45);
	// sun coming through the leaves on the shadow side
	lit += a * sun_color.rgb * vis * 0.3 * leafy * (1.0 - smoothstep(-0.1, 0.4, dot(n, sun_dir)));
	// never lose the captain: leaves between the camera and the captain thin out to a see-through window
	// Grigor 2026-12-12: no see-through window, bushes simply hide the captain
	ALPHA = 1.0;
#endif
	ALBEDO = lit;
}
