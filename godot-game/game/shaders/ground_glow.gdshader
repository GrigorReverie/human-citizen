shader_type spatial;
// Burner light on the ground under a pod: a soft warm pool, brighter the closer the nozzle (night lifts it).
// Grigor 2026-12-13 07:38Z: the engine fire looked better in this glowing style than painted 2D: light and fire stay soft and glowing.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float glow = 0.0;
uniform vec3 col : source_color = vec3(1.0, 0.5, 0.18);

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = pow(clamp(1.0 - r, 0.0, 1.0), 2.0);
	float hotspot = pow(clamp(1.0 - r * 2.5, 0.0, 1.0), 2.0) * 0.6;
	ALBEDO = col * (k + hotspot) * glow;
}
