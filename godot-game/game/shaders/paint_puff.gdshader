// Painted particles for smoke, fire, vented air and leaks (CPUParticles3D billboards from main.gd _particles).
// Grigor 2026-12-13: effects must be 2D and artistic, not soft blobs. fx_style picks the look for the whole game:
//   0 = old soft blob, 1 = brush strokes (loose, painterly), 2 = flat shapes with a thin outline (default).
// Every puff is a lumpy flat shape with a lit side and a violet-shifted shade side. It never fades out:
// it breaks apart into holes as it ages, like a painted cloud tearing.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/wx_common.gdshaderinc"

uniform int kind = 0;                       // 0 smoke, 1 fire, 2 vented air, 3 drips
uniform vec4 base_col : source_color = vec4(0.2, 0.19, 0.18, 1.0);
uniform float base_a = 0.6;                 // the alpha the colour ramp starts at (age = 1 - COLOR.a / base_a)
varying float age;
varying float seed;

void vertex() {
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * mw;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	age = clamp(1.0 - COLOR.a / max(base_a, 0.01), 0.0, 1.0);
	seed = fract(float(INSTANCE_ID) * 0.6180339);
}

float aa_step(float edge, float v) {
	float w = max(fwidth(v), 1e-4);
	return smoothstep(edge - w, edge + w, v);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	c.y = -c.y;                                  // y up on screen
	float st = fx_style;
	vec3 col = base_col.rgb;
	// Grigor 2026-12-13 07:52Z (card): fire, smoke and vented steam keep the old soft glowing look in every style;
	// only matter (drips here; dust, sand, snow, water elsewhere) is painted 2D.
	if (st < 0.5 || kind != 3) {                 // the old soft blob
		float r = length(c);
		ALBEDO = col * (kind == 1 ? 1.6 : 1.0);
		ALPHA = (1.0 - smoothstep(0.0, 1.0, r)) * (1.0 - age) * base_a;
	} else if (kind == 3) {                      // drips: small hard drops
		float r = length(c * vec2(1.0, 0.75));
		float inside = 1.0 - aa_step(0.55, r);
		ALBEDO = mix(col * 0.55, col * 1.25, aa_step(0.0, -(c.x + c.y) * 0.7 + 0.15));
		ALPHA = inside;
	} else if (kind == 1) {                      // fire: flame tongues licking upwards
		float y01 = c.y * 0.5 + 0.5;
		float fl = sin(TIME * 13.0 + seed * 40.0 + y01 * 5.0) * 0.08;
		float wid = 0.62 * pow(max(1.0 - y01, 0.0), 0.75) * (1.0 - age * 0.55);
		float xo = c.x - fl * y01 * 2.0;
		float d = abs(xo) - wid;                // < 0 inside the tongue
		d = max(d, length(vec2(xo, min(c.y + 0.55, 0.0))) - 0.62);
		if (st < 1.5) {                          // brush: ragged dry-brush edge
			d += (wx_noise(vec2(xo * 9.0 + seed * 20.0, c.y * 3.0 - TIME * 6.0)) - 0.5) * 0.2;
		}
		float inside = 1.0 - aa_step(0.0, d);
		float core = 1.0 - aa_step(-0.2 - 0.15 * (1.0 - y01), d);
		vec3 outer = vec3(0.95, 0.42, 0.12);
		vec3 inner = vec3(1.0, 0.86, 0.42);
		vec3 cc = mix(outer, inner, core);
		if (st > 1.5) {
			float line = inside * (1.0 - aa_step(-0.07, d));      // thin warm-dark outline
			line *= 1.0 - core;
			cc = mix(cc, vec3(0.42, 0.10, 0.04), line * 0.85);
		}
		ALBEDO = cc;
		ALPHA = inside * (1.0 - smoothstep(0.75, 1.0, age));
	} else {                                     // smoke and vented air: lumpy flat puffs that tear apart
		float ang = atan(c.y, c.x);
		float s6 = seed * 6.283;
		float e = 0.66 + 0.11 * sin(3.0 * ang + s6) + 0.07 * sin(5.0 * ang + s6 * 2.3) + 0.04 * sin(9.0 * ang + s6 * 3.1);
		e *= 1.0 - 0.15 * age;
		float r = length(c);
		if (st < 1.5) {                          // brush: strokes along a slant
			vec2 sd = normalize(vec2(0.85, 0.5 + seed * 0.4));
			float along = dot(c, sd), across = dot(c, vec2(-sd.y, sd.x));
			float strk = wx_noise(vec2(along * 2.5 + seed * 13.0, across * 11.0));
			e += (strk - 0.5) * 0.28;
		}
		float d = r - e;
		float inside = 1.0 - aa_step(0.0, d);
		// tearing: holes that grow with age
		float hn = wx_noise(c * 2.6 + seed * 31.0) * 0.65 + wx_noise(c * 5.2 + seed * 17.0) * 0.35;
		float tear = smoothstep(0.25, 1.0, age);
		float keep = aa_step(tear * 0.95, hn + 0.05);
		// lit side up-left, shade side violet-shifted
		float lit = 1.0 - aa_step(e * 0.9, length(c - vec2(-0.22, 0.26)));
		vec3 lc, sc;
		if (kind == 2) {
			lc = vec3(0.97, 0.98, 1.0);
			sc = vec3(0.72, 0.76, 0.88);
		} else {
			lc = mix(col, vec3(0.66, 0.60, 0.53), 0.7);      // warm grey where the sun hits
			sc = col * 1.2 + vec3(0.03, 0.03, 0.09);         // violet-shifted shade
		}
		vec3 cc = mix(sc, lc, lit);
		if (st < 1.5) {                          // brush: streaky paint inside
			vec2 sd = normalize(vec2(0.85, 0.5 + seed * 0.4));
			float bands = wx_noise(vec2(dot(c, sd) * 3.0 + seed * 7.0, dot(c, vec2(-sd.y, sd.x)) * 15.0));
			cc *= 0.9 + 0.2 * bands;
		} else {                                 // flat: no outline (Grigor 2026-12-13), soft edges and soft tears
			inside = 1.0 - smoothstep(-0.14, 0.02, d);
			keep = smoothstep(tear * 0.95 - 0.06, tear * 0.95 + 0.08, hn + 0.05);
		}
		ALBEDO = cc;
		ALPHA = inside * keep * (kind == 2 ? 0.9 : 0.95);
	}
}
