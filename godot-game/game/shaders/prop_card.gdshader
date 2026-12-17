// A painted prop (the interior kit's pieces, rendered at the game's own 45 degree corner view, 35 degrees down) on a card that
// faces the fixed camera, exactly as it was rendered. The picture carries its own painted light, so the card only follows the
// day: its colour is scaled by how bright the sun + sky are right now (paint_light on an upward-leaning surface), never
// brighter than the picture. Opaque pixels write depth (prepass), the soft contact shadow blends.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_prepass_alpha;
#include "res://shaders/light_common.gdshaderinc"

uniform sampler2D col : source_color, filter_linear_mipmap, repeat_disable;
uniform float flip = 0.0;          // 1 = mirrored (the same piece against the other wall)
uniform float lit = 1.0;           // 0 = lamp-lit / indoor: the picture as painted

void fragment() {
	vec2 uv = UV;
	if (flip > 0.5) uv.x = 1.0 - uv.x;
	vec4 c = texture(col, uv);
	vec3 day = paint_light(vec3(1.0), normalize(vec3(0.0, 0.6, 0.8)), 1.0);
	float k = clamp(dot(day, vec3(0.333)) * 0.95, 0.28, 1.0);
	ALBEDO = mix(c.rgb, c.rgb * k, lit);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.55;
}
