// The floor outline of the room you are in, drawn through whatever stands in front (faint), so you always know
// where its walls and doorways are, even when the captain is only a ghost behind a wall (project rule).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, blend_mix;

uniform vec4 color : source_color = vec4(0.95, 0.88, 0.72, 0.24);
uniform float fade = 1.0;

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a * fade * COLOR.a;
}
