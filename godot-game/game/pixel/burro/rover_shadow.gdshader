// Shadow audit 12-22 (Grigor: "Most if not all things should cast a shadow"): the rover's sun shadow. Its pixel
// turns are not in the height buffer (a moving caster would redraw it every frame), so the shadow is the body's box
// swept along the sun over the land (burro_rover._sun_shadow). Multiplies what is under it by the game's cast-shadow
// colour, like every other shadow, and fades where something else already shades the ground.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/light_common.gdshaderinc"

uniform float k = 0.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float kk = k * sun_visibility(wp + vec3(0.0, 0.05, 0.0), vec3(0.0, 1.0, 0.0), FRAGCOORD.xy);
	ALBEDO = mix(vec3(1.0), CAST_SHADOW, kk);
}
