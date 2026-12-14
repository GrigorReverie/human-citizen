// Ship shadow LOD: one blur level = the level below it at half the size (each texel averages 2 x 2), so the
// silhouette gets softer level by level. Coverage lives in B (L0 keeps the ship's heights in R + G).
shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D src : filter_linear, repeat_disable;

void fragment() {
	COLOR = vec4(0.0, 0.0, texture(src, UV).b, 1.0);
}
