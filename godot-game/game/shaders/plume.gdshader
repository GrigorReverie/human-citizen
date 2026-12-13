shader_type spatial;
// Engine plume: a hot core that fades and cools along the jet, faint shock bands, a fast throb.
// Grigor 2026-12-13 07:38Z: the engine fire looked better in this glowing style than painted 2D: light and fire stay soft and glowing.
// Additive, no depth write (the ink outline pass ignores it). Mesh: cylinder, y -0.5 = nozzle, +0.5 = tip.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float power = 0.0;
uniform float seed = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.93, 0.78);
uniform vec3 warm : source_color = vec3(1.0, 0.46, 0.13);
varying float along;

void vertex() {
	along = clamp(VERTEX.y + 0.5, 0.0, 1.0);
}

void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(edge, 1.6);
	float t = TIME * 29.0 + seed;
	float flick = 0.8 + 0.12 * sin(t) + 0.08 * sin(t * 2.7 + along * 13.0);
	float fade = pow(1.0 - along, 0.85);
	float bands = 0.35 * pow(max(0.0, sin(along * 24.0 - TIME * 2.5 + seed)), 8.0) * (1.0 - along) * core;
	vec3 c = mix(hot, warm, smoothstep(0.0, 0.75, along + (1.0 - core) * 0.45));
	ALBEDO = c * (core * 2.3 + 0.3 + bands) * fade * flick * power;
}
