// Flat colour, optional screen-door fade (opaque, so it hides the thin lines of what is below).
// Used for the "outside goes dark" sheet under the flying ship and for greybox markers.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float fade = 1.0;

void fragment() {
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (n >= fade) {
		discard;
	}
	ALBEDO = color.rgb;
}
