// Canopy glass: clear with a light tint and a soft diagonal reflection sweep.
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix;

uniform vec4 tint : source_color = vec4(0.56, 0.69, 0.75, 1.0);
uniform float strength = 0.8;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = wp.x * 0.55 + wp.y * 1.0 - wp.z * 0.25;
	float s = sin(d * 0.9);
	float band = smoothstep(0.0, 0.5, s) * smoothstep(1.0, 0.6, s);
	float band2 = smoothstep(0.93, 1.0, sin(d * 0.9 + 1.7));
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(band * 0.6 + band2, 0.0, 1.0));
	ALPHA = 0.18 + strength * (0.3 * band + 0.6 * band2);
}
