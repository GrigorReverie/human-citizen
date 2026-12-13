shader_type spatial;
// Engine plume. Mesh: cylinder, y -0.5 = nozzle, +0.5 = tip. No depth write (the ink outline pass ignores it).
// Grigor 2026-12-13: effects are 2D and artistic, never soft blobs. fx_style (shared with paint_puff):
//   0 = old soft glow, 1 = brush strokes (ragged dry-brush flame), 2 = flat bands + thin warm-dark line (default).
// The flat flame is three flat tones (pale core, yellow, orange) in a tongue that narrows to ragged tips,
// boiling on twos (12 steps a second) like hand-drawn animation, with flat shock dashes in the core.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/wx_common.gdshaderinc"

uniform float power = 0.0;
uniform float seed = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.93, 0.78);
uniform vec3 warm : source_color = vec3(1.0, 0.46, 0.13);
varying float along;
varying vec3 axis_v;      // the jet's axis in view space

void vertex() {
	along = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	axis_v = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	// how far across the jet this pixel is, as seen: view and normal both taken square to the jet's axis,
	// so a jet pointing at the ground still reads full width from the 35 degree camera
	vec3 ax = normalize(axis_v);
	vec3 vp = VIEW - ax * dot(VIEW, ax);
	vec3 np = NORMAL - ax * dot(NORMAL, ax);
	float edge = clamp(abs(dot(normalize(np), normalize(vp + vec3(1e-5)))), 0.0, 1.0);
	float a = along;
	if (fx_style < 0.5) {                        // the old soft glow
		float core = pow(edge, 1.6);
		float t = TIME * 29.0 + seed;
		float flick = 0.8 + 0.12 * sin(t) + 0.08 * sin(t * 2.7 + a * 13.0);
		float fade = pow(1.0 - a, 0.85);
		vec3 c = mix(hot, warm, smoothstep(0.0, 0.75, a + (1.0 - core) * 0.45));
		vec3 v = c * (core * 2.3 + 0.3) * fade * flick * power;
		float m = max(v.r, max(v.g, v.b));
		ALBEDO = v / max(m, 1.0);
		ALPHA = clamp(m, 0.0, 1.0);
	} else {
		float u = sqrt(max(0.0, 1.0 - edge * edge));          // 0 down the middle of the jet, 1 at its silhouette
		float tq = floor(TIME * 12.0) / 12.0;                  // boil on twos
		float pw = clamp(power, 0.0, 1.0);
		// tongue: wide at the nozzle, narrowing, the tip split into ragged tongues round the jet
		float hw = 0.94 * pow(max(1.0 - pow(a, 1.7), 0.0), 0.75);
		hw += (wx_noise(vec2(a * 5.0 - tq * 14.0, seed * 3.0)) - 0.5) * 0.22 * a;
		float tip = (0.55 + 0.45 * pw) * (0.72 + 0.28 * wx_noise(vec2(UV.x * 9.0 + seed, tq * 7.0)));
		float d = max(u - hw, (a - tip) * 1.6);                // < 0 inside the flame
		if (fx_style < 1.5) {                                   // brush: dry-brush ragged edge
			d += (wx_noise(vec2(UV.x * 30.0 + seed * 9.0, a * 14.0 - tq * 9.0)) - 0.5) * 0.18;
		}
		float inside = 1.0 - wx_step(0.0, d);
		if (inside <= 0.0) {
			discard;
		}
		// three flat tones
		float mid = 1.0 - wx_step(0.0, max(u - hw * 0.8, (a - tip * 0.85) * 1.6));
		float core = 1.0 - wx_step(0.0, max(u - hw * 0.5, (a - tip * 0.6) * 1.6));
		vec3 yel = mix(hot, warm, 0.45);
		vec3 cc = mix(warm, yel, mid);
		cc = mix(cc, hot, core);
		// flat shock dashes travelling down the core
		float sh = wx_step(0.82, fract(a * 6.5 - tq * 1.8 + seed)) * core * (1.0 - wx_step(0.6, a));
		cc = mix(cc, vec3(1.0), sh * 0.7);
		if (fx_style < 1.5) {                                   // brush: streaks along the jet
			cc *= 0.88 + 0.24 * wx_noise(vec2(UV.x * 26.0 + seed, a * 3.0 - tq * 4.0));
		} else {                                                // flat: thin warm-dark line round the flame
			float fw = max(fwidth(d), 1e-5);
			float line = 1.0 - smoothstep(fw * 1.0, fw * 2.0, -d);
			cc = mix(cc, vec3(0.42, 0.12, 0.05), line * 0.85);
		}
		ALBEDO = cc * max(1.0, power);
		ALPHA = inside * 0.95;
	}
}
