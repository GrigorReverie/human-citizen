// Ghost of a sprite person: wherever ANYTHING hides them (hull, walls, rocks, trees, bushes and other leaf cards),
// a faint cream silhouette shows through (project rule: nothing hides the captain).
// Grigor 2026-12-18: ghost only, a bit fainter again, no ring or dot, and it must work behind everything.
// How: the ghost draws last (render_priority set by the sprite script) with an INVERTED depth test, so it only lands
// where the depth buffer already holds something nearer than him. That buffer has opaque things AND the leaf cards
// (they draw with depth_draw_always), which the old screen-depth-texture check could not see.
shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D col : source_color, filter_linear, repeat_disable;
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 cells = vec4(0.0);   // a live body: where its slope picture lies beside the colour
uniform vec4 ghost : source_color = vec4(0.94, 0.9, 0.82, 1.0);
uniform float strength = 0.2;    // Grigor 2026-12-18: slightly less visible again (0.5 -> 0.28 on 12-14 -> 0.2)
uniform float push = 0.7;        // the sprite's own push toward the camera, so his own body never ghosts itself
uniform float slack = 0.08;      // things less than this in front of him (the ground at his feet) do not count
uniform sampler2D nrm : filter_linear, repeat_disable;   // b = height on him: what is sunk (water, snow) shows no ghost
uniform float sink = 0.0;
// Grigor 01-01, a picture of the crew behind the rock in a dark cave: pale grey shapes, brighter than anything there.
uniform float cave_keep = 0.25;  // how much of the ghost is left in a cave's dark (the captain keeps more: cs._gmat)
global uniform vec4 wi_t;        // y = the cave's dark, 0..1 (walk_in.gd)

void vertex() {
	vec3 to_cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	VERTEX += (vec4(to_cam * (push + slack), 0.0) * MODEL_MATRIX).xyz;
}

void fragment() {
	float a = texture(col, frame.xy + UV * frame.zw).a;
	if (sink > 0.001 && -0.5 + texture(nrm, frame.xy + UV * frame.zw + cells.xy).b * 3.0 < sink) {
		discard;
	}
	if (a < 0.5) {
		discard;
	}
	ALBEDO = ghost.rgb;
	ALPHA = strength * mix(1.0, cave_keep, clamp(wi_t.y, 0.0, 1.0));
}
