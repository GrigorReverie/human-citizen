// The captain's flashlight beam seen in the night air (V3): a soft additive cone from the lamp, brightest near the hand,
// fading along its length and towards its sides; drawn after the world, never writes depth, so the ground pool and the
// height-buffer shadows do the real lighting. ALPHA-free additive: costs one small mesh.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 tint = vec3(1.0, 0.88, 0.70);
uniform float strength = 0.4;
varying float along;

void vertex() {
	along = clamp(-VERTEX.y / 1.0 + 0.5, 0.0, 1.0);   // CylinderMesh height 1: top (lamp) y +0.5 -> 0, far end -0.5 -> 1
}

void fragment() {
	float side = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float k = pow(1.0 - along, 1.6) * smoothstep(0.0, 0.08, along) * pow(side, 1.5);
	ALBEDO = tint * k * strength;
}
