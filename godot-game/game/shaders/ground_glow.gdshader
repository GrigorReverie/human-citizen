shader_type spatial;
// Burner light on the ground under a pod (Grigor liked it; he does not want a bright outer circle).
// fx_style 0 = the old soft pool; 1 and 2 = painted: a lumpy pool in three flat tones, the dimmest outside,
// its rim broken into splotches so it never reads as a ring. Additive light, brighter at night.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/wx_common.gdshaderinc"

uniform float glow = 0.0;
uniform vec3 col : source_color = vec3(1.0, 0.5, 0.18);

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float r = length(c);
	if (fx_style < 0.5) {
		float k = pow(clamp(1.0 - r, 0.0, 1.0), 2.0);
		float hotspot = pow(clamp(1.0 - r * 2.5, 0.0, 1.0), 2.0) * 0.6;
		ALBEDO = col * (k + hotspot) * glow;
	} else {
		float tq = floor(TIME * 8.0) / 8.0;
		float ang = atan(c.y, c.x);
		float lump = 0.1 * sin(3.0 * ang + tq * 1.3) + 0.06 * sin(5.0 * ang - tq * 2.1) + 0.05 * sin(8.0 * ang + 1.7);
		float e = 0.78 + lump;
		// the rim breaks into splotches (no ring)
		float sp = wx_noise(c * 5.0 + tq * 0.7);
		float rr = r + (sp - 0.5) * 0.22 * smoothstep(0.35, 0.8, r);
		float outer = (1.0 - smoothstep(e - 0.05, e + 0.05, rr));
		float inner = 1.0 - wx_step(e * 0.52, rr);
		float hot = 1.0 - wx_step(e * 0.24, r + (sp - 0.5) * 0.05);
		float k = outer * 0.3 + inner * 0.38 + hot * 0.5;
		if (fx_style < 1.5) {
			k *= 0.85 + 0.3 * wx_noise(vec2(dot(c, vec2(0.8, 0.6)) * 3.0, dot(c, vec2(-0.6, 0.8)) * 14.0));
		}
		ALBEDO = mix(col, col * vec3(1.0, 1.15, 1.25), hot) * k * glow;
	}
}
