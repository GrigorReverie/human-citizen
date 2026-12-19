// V3 light beauty (Grigor's lighting study): the soft warm glow round every lamp, fire and lit doorway at dusk and night,
// the "air" lit around the light (a halo that faces the camera). One MultiMesh, drawn additively, about 16 quads.
// COLOR rgb = light colour x power (already dimmed by daylight), a = flicker amount. Instance scale = halo size (m).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

varying vec4 c;
varying float seed;

void vertex() {
	c = COLOR;
	seed = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.71;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 R = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 U = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 B = normalize(INV_VIEW_MATRIX[2].xyz);
	// sits a little towards the camera so walls right behind a lamp don't cut its glow in half
	vec3 wp = MODEL_MATRIX[3].xyz + (R * VERTEX.x + U * VERTEX.y) * s + B * s * 0.35;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp, 1.0));
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	if (r >= 1.0) {
		discard;
	}
	float fl = 1.0 - c.a * (0.5 + 0.5 * sin(TIME * 11.0 + seed) * sin(TIME * 6.7 + seed * 2.0));
	// a bright small core and a wide soft skirt
	float k = pow(1.0 - r, 2.6) * 0.55 + pow(1.0 - r, 8.0) * 0.9;
	ALBEDO = c.rgb * k * fl;
}
