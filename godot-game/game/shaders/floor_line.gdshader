// Thin floor lines of the ship interior (Grigor 2026-12-14: "a thin line in the corners so I know where it is"):
// a soft cream trim where floor meets wall, an amber bar across each doorway. Depth-tested and lifted a little,
// so walls and lockers in front still hide them; the "through" copy (your own room) shows behind them faintly.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, blend_mix;

uniform vec4 color : source_color = vec4(0.95, 0.88, 0.72, 0.6);
uniform float lift = 0.06;
uniform float fade = 1.0;

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a * fade * COLOR.a;
	vec4 c = PROJECTION_MATRIX * vec4(VERTEX + vec3(0.0, 0.0, lift), 1.0);
	float z = c.z / c.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	DEPTH = z * 0.5 + 0.5;
#else
	DEPTH = z;
#endif
}
