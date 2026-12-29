// 12-29 speed: for each of the 64 x 64 blocks, the tallest thing a sun ray starting anywhere in it can meet on its way
// (the blocks along the ray and those beside them). A ray above that height is in the open: the bake stops there.
shader_type canvas_item;
render_mode blend_disabled;
global uniform vec4 hf_rect;
global uniform vec4 hf_z;
global uniform vec3 sun_dir;
uniform sampler2D blocks : filter_nearest, repeat_disable;

void fragment() {
	float cell = hf_rect.z / 64.0;
	vec2 dir = sun_dir.xz;
	float reach = hf_z.z * length(dir) / cell + 1.0;       // blocks the longest ray crosses
	vec2 d = length(dir) > 1.0e-4 ? normalize(dir) : vec2(0.0);
	vec2 c = floor(UV * 64.0) + 0.5;
	float best = 0.0;
	for (int i = 0; i < 128; i++) {
		float s = float(i) * 0.75;
		if (s > reach + 0.75) {
			break;
		}
		ivec2 q = ivec2(floor(c + d * s));
		if (q.x < -1 || q.y < -1 || q.x > 64 || q.y > 64) {
			break;
		}
		for (int k = 0; k < 9; k++) {
			ivec2 w = q + ivec2(k % 3 - 1, k / 3 - 1);
			if (w.x >= 0 && w.y >= 0 && w.x < 64 && w.y < 64) {
				vec2 t = texelFetch(blocks, w, 0).rg;
				best = max(best, floor(t.r * 255.0 + 0.5) * 256.0 + floor(t.g * 255.0 + 0.5));
			}
		}
	}
	float hi = floor(best / 256.0);
	COLOR = vec4(hi / 255.0, (best - hi * 256.0) / 255.0, 0.0, 1.0);
}
