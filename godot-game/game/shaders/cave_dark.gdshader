// Walking into a cave: the outside fades to the cave's dark (approved walk-in, 2026-12-11), drawn over the world
// and under the cave plate, the prints and the captain. Rides on the camera like the line pass.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform float fade = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	ALBEDO = pow(vec3(0.043, 0.035, 0.031), vec3(2.2));
	ALPHA = fade;
}
