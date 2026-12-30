// 12-29 speed: the height buffer's tallest surface in each block of cells (64 x 64 blocks), for shadow_far.gdshader.
// Kept in the buffer's own 16-bit code (R high byte, G low byte), 0 = empty.
shader_type canvas_item;
render_mode blend_disabled;
global uniform sampler2D hf_top;

void fragment() {
	ivec2 ts = textureSize(hf_top, 0);
	int n = ts.x / 64;
	ivec2 b = clamp(ivec2(UV * 64.0), ivec2(0), ivec2(63)) * n;
	float best = 0.0;
	for (int j = 0; j < n; j++) {
		for (int i = 0; i < n; i++) {
			vec2 t = texelFetch(hf_top, b + ivec2(i, j), 0).rg;
			best = max(best, floor(t.r * 255.0 + 0.5) * 256.0 + floor(t.g * 255.0 + 0.5));
		}
	}
	float hi = floor(best / 256.0);
	COLOR = vec4(hi / 255.0, (best - hi * 256.0) / 255.0, 0.0, 1.0);
}
