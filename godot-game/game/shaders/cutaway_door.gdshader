// One door of the cutaway interior: a strip of painted frames (0 shut .. n-1 open) projected like the deck picture
// it sits on, drawn over it (doors on the captain's path open as people come near).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, blend_mix;
#include "res://shaders/cutaway.gdshaderinc"
uniform float frames = 5.0;
uniform float frame = 0.0;

void fragment() {
	vec3 d = lp - target;
	vec2 full = vec2(0.5 + dot(d, cam_right) / size_m.x, 0.5 - dot(d, cam_up) / size_m.y);
	vec2 uv = (full - crop.xy) / crop.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		discard;
	}
	vec4 c = texture(tex, vec2((uv.x + frame) / frames, uv.y));
	if (c.a < 0.02) {
		discard;
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
