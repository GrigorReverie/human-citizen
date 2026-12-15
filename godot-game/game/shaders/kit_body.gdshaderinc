#include "res://shaders/kit_shade.gdshaderinc"
#include "res://fx/shaders/fx_wash.gdshaderinc"

uniform float rock_paint_on = 0.0;   // 1 = rocks and cliffs: cave-test sandstone paint (kit_shade rock_paint)
uniform float sway = 0.0;        // metres of lean per metre of height^1.5 at full wind (0 = rigid: rocks)
uniform float flutter = 0.0;     // leaf flutter amount
uniform float part = 0.0;        // how far it parts around a mover (bushes 1, trees 0)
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
	ALBEDO = kit_light(vc, normalize(wn), wp, leafy, lift, sway <= 0.0, FRONT_FACING, FRAGCOORD.xy, INV_VIEW_MATRIX, rock_paint_on);
#ifdef KIT_PLANT
	// never lose the captain: leaves between the camera and the captain thin out to a see-through window
	// Grigor 2026-12-12: no see-through window, bushes simply hide the captain
	ALPHA = 1.0;
#endif
}
