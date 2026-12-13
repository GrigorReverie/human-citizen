// Dust devil: a leaning, spinning column of sand. Drawn as a soft, see-through cone with spiral streaks.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/wx_common.gdshaderinc"

uniform float strength = 1.0;
uniform float seed = 0.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
	float h = clamp((VERTEX.y + 11.0) / 22.0, 0.0, 1.0);
	// the column wobbles and leans with the wind
	VERTEX.x += sin(TIME * 1.3 + seed + h * 3.0) * 1.2 * h + wind_vec.x * 3.0 * h * h;
	VERTEX.z += cos(TIME * 1.1 + seed * 1.7 + h * 2.5) * 1.2 * h + wind_vec.y * 3.0 * h * h;
}

void fragment() {
	float h = clamp((lp.y + 11.0) / 22.0, 0.0, 1.0);
	float ang = atan(lp.z, lp.x);
	float sp = wx_noise(vec2(ang * 2.2 + h * 9.0 - TIME * 5.0 + seed, h * 7.0 - TIME * 1.6));
	float sp2 = wx_noise(vec2(ang * 5.0 - TIME * 8.0, h * 16.0 - TIME * 2.5 + seed));
	float fade = (1.0 - smoothstep(0.55, 1.0, h)) * smoothstep(0.0, 0.04, h);
	float rimk = abs(dot(normalize(NORMAL), vec3(0.0, 0.0, 1.0)));
	if (true) {                // Grigor 2026-12-13: the soft devils looked better; painted ribbons kept below, unused
		float body = 0.3 + 0.7 * smoothstep(0.25, 0.8, sp * 0.65 + sp2 * 0.35);
		ALBEDO = mix(vec3(0.60, 0.43, 0.28), vec3(0.86, 0.70, 0.50), sp);
		ALPHA = body * fade * smoothstep(0.05, 0.6, rimk) * 0.72 * strength;
	} else {
		// painted: two broad ribbon strokes of sand wound round the column (front side only, so they never
		// cross into a net), two tones, crisp edges, thinning to nothing at the top
		if (!FRONT_FACING) {
			discard;
		}
		float sv = fract(ang / 6.2832 * 3.0 + h * 6.0 - TIME * 1.6 + seed);
		float wob = (sp - 0.5) * 0.35 + (sp2 - 0.5) * 0.15;
		if (fx_style < 1.5) wob += (wx_noise(vec2(ang * 9.0, h * 40.0 - TIME * 3.0)) - 0.5) * 0.3;
		float wid = 0.4 + wob * 0.8 - (1.0 - fade) * 0.35;
		float dv = abs(sv - 0.5) * 2.0;                          // 0 = middle of a ribbon
		float rib = 1.0 - wx_step(wid, dv);
		float core = 1.0 - wx_step(wid * 0.45, dv);
		float lightside = wx_step(0.0, cos(ang - 2.4));          // the sunlit side of the column
		vec3 cc = mix(vec3(0.62, 0.44, 0.30), vec3(0.90, 0.75, 0.54), lightside);
		cc = mix(cc, cc * 1.12 + vec3(0.03, 0.02, 0.0), core * lightside);
		float sil = wx_step(0.12, rimk);                         // crisp silhouette, no soft fade
		float a = rib * sil * fade * 0.9;
		if (fx_style > 1.5) {
			float ln = wx_line(wid, dv, 1.5) * sil * fade;
			cc = mix(cc, vec3(0.42, 0.27, 0.17), ln * rib + ln * (1.0 - rib));
			a = max(a, ln * 0.8);
		}
		a = max(a, sil * fade * 0.22);                           // a flat veil of dust between the ribbons
		if (fx_style > 1.5) {                                    // thin line round the column's outline
			float edge = wx_line(0.12, rimk, 1.6) * fade;
			cc = mix(cc, vec3(0.42, 0.27, 0.17), edge);
			a = max(a, edge * 0.7);
		}
		ALBEDO = cc;
		ALPHA = a * strength;
	}
}
