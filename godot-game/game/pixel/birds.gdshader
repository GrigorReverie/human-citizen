// Pixel pivot: carrion birds circling high over a point of interest (a world trail: look up, find the wreck).
// Each bird is one camera-facing quad; the V of its wings is drawn in the fragment shader and flaps / glides on its
// own phase. INSTANCE_CUSTOM: x = circle radius (m), y = height (m), z = phase, w = speed (rad/s). Centre = MODEL origin.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 ink : source_color = vec4(0.16, 0.13, 0.12, 1.0);
uniform float span = 3.0;              // wingspan (m), a touch large so they read from flying height
varying float flap;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float a = c.z + TIME * c.w;
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 p = centre + vec3(cos(a) * c.x, c.y + sin(a * 0.7 + c.z) * 2.0, sin(a) * c.x);
	vec3 R = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 U = normalize(INV_VIEW_MATRIX[1].xyz);
	// glide most of the time, a few flaps now and then
	float g = sin(TIME * 0.6 + c.z * 3.0);
	flap = g > 0.55 ? sin(TIME * 11.0 + c.z) : 0.25;
	vec3 wv = p + R * (VERTEX.x * span) + U * (VERTEX.y * span * 0.5);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wv, 1.0);
}

void fragment() {
	// the V: two thin wings meeting at the body, tips up or down with the flap
	vec2 q = UV * 2.0 - 1.0;
	float wing = abs(q.y + 0.1 - abs(q.x) * flap * 0.9);
	float d = wing - 0.16 * (1.0 - abs(q.x) * 0.7);
	if (d > 0.0 || abs(q.x) > 0.95) {
		discard;
	}
	ALBEDO = ink.rgb;
}
