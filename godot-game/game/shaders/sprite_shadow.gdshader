// Grigor 12-22 NOTE ("my character has a very basic shadow ... other NPCs and my squad don't have shadow. All should
// have like me. Fauna animals too"): a person's real shadow. The frame they are showing, laid on the ground away from
// the light (CaptainSprite places the card: the picture's height run out along the light, tilted with the ground). By
// day the sun casts it and it fades where something else already shades the ground; at night the brightest lamp near
// them does. Multiplies what is under it by the game's cast-shadow colour, so it reads like every other shadow.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"

uniform sampler2D col : filter_nearest, repeat_disable;
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);
uniform float k = 0.0;           // strength 0..1
uniform float sunlit = 1.0;      // 1 = cast by the sun (fades inside other shade), 0 = by a lamp
uniform float fade_len = 1.0;    // long low-sun shadows fade towards their tip (0..1 of the card from the feet)

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(col, frame.xy + UV * frame.zw);
	if (c.a < 0.5) {
		discard;
	}
	float kk = k * mix(1.0, 0.55, smoothstep(0.0, 1.0, 1.0 - UV.y) * (1.0 - fade_len));
	if (sunlit > 0.5) {
		kk *= sun_visibility(wp + vec3(0.0, 0.05, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	}
	ALBEDO = mix(vec3(1.0), CAST_SHADOW, kk);
}
