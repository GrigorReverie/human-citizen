// The first wave's old marks in Lowhollow and the small lights of the things that live there (cave round 9): flat quads
// drawn on top of the floor under them (pulled 0.6 m to the eye in depth only, the picture is flat-on so they don't
// move). Colour a = how bright. The marks drink torchlight and give it back in the dark: the script works out how much.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;

uniform float lift = 0.6;
varying float a;

float bayer(vec2 p) {
	ivec2 i = ivec2(p) & ivec2(3);
	int v = i.x ^ i.y;
	return (float(((v & 1) << 3) | ((i.y & 1) << 2) | (v & 2) | ((i.y & 2) >> 1)) + 0.5) / 16.0;
}

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.z += lift;
	POSITION = PROJECTION_MATRIX * v;
	a = COLOR.a;
}

void fragment() {
	float k = floor(a * 8.0 + bayer(floor(FRAGCOORD.xy))) / 8.0;
	ALBEDO = COLOR.rgb * clamp(k, 0.0, 1.0);
}
