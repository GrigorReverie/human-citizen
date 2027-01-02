// The dark in Lowhollow (cave round 9): what he cannot see from where he stands is black. One full-screen pass over the
// finished picture, like the storm's tint: each art pixel's place is worked out, and a small sight map
// (pixel/play/v3_cave_dark.gd, 0.35 m a cell) says how much of it shows. Only drawn while he is in the cave.
// Grigor 12-30 on his iPhone ("I don't see anything inside the cave"): the place came from the depth picture, which
// arrives empty there. The cave is one picture that knows its own heights, so the place comes from that instead, the
// same on every machine (and the renderer no longer copies the depth picture for this).
shader_type spatial;
render_mode blend_mul, unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D sight_a : filter_linear, repeat_disable;     // the sight map before
uniform sampler2D sight_b : filter_linear, repeat_disable;     // ... and now
uniform float mixk = 1.0;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);      // x0, z0, width, depth (m)
uniform float amt = 0.0;                           // the walk-in fade
uniform float floor_y = 0.0;                       // the cave's base floor
uniform vec3 him_at = vec3(0.0, -999.0, 0.0);      // where he stands
uniform sampler2D cut_col : filter_nearest, repeat_disable;     // the cave's cutaway picture (alpha) ...
uniform sampler2D cut_nh : filter_nearest, repeat_disable;      // ... and its heights (b)
uniform vec4 cut_rect = vec4(0.0);                 // its place in the atlas (0..1)
uniform vec3 cut_at = vec3(0.0);                   // the world point its anchor stands on
uniform vec4 cut_size = vec4(1.0, 1.0, 0.5, 0.5);  // width, height (m), anchor across (from the left), anchor up (from the foot)
uniform float cut_hgt = 1.0;                       // metres that b = 1 stands for
const int FOLK_N = 14;                             // as in scene_point.gdshaderinc (V3Storm.phone_view fills it)
uniform vec4 folk[14];

vec3 cave_point(vec2 uv, mat4 ip, mat4 iv) {
	vec4 e = ip * vec4(uv * 2.0 - 1.0, 0.0, 1.0);
	vec3 back = normalize(iv[2].xyz);
	vec3 o = (iv * vec4(e.xy / e.w, 0.0, 1.0)).xyz;
	vec3 r = o - cut_at;
	vec2 q = vec2(dot(r, normalize(iv[0].xyz)) / cut_size.x + cut_size.z, 1.0 - dot(r, normalize(iv[1].xyz)) / cut_size.y - cut_size.w);
	float y = floor_y;
	if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
		vec2 at = cut_rect.xy + q * cut_rect.zw;
		if (textureLod(cut_col, at, 0.0).a > 0.5) {
			y = cut_at.y + textureLod(cut_nh, at, 0.0).b * cut_hgt;
		}
	}
	vec3 p = o + back * ((y - o.y) / back.y);      // flat-on view: the ray to that height
	// somebody standing there: his picture is a card, so the point is over his feet
	for (int i = 0; i < FOLK_N; i++) {
		vec4 f = folk[i];
		if (f.w <= 0.0) {
			break;
		}
		vec3 d = p - f.xyz;
		float front = dot(d, back);
		d -= back * front;
		float up = d.y / max(1.0 - back.y * back.y, 0.05);
		float side = length(d - vec3(0.0, 1.0, 0.0) * up + back * back.y * up);
		// (01-01: rock in front of one of the crew is what shows there, not them: a pale upright box stood round each one
		// behind a wall. He himself always shows)
		bool hid = front - up * back.y > 0.2 && distance(f.xyz, him_at) > 0.5;
		if (f.w < 10.0 && up > 0.12 && up < f.w && side < 0.30 && !hid) {
			return f.xyz + vec3(0.0, up, 0.0);
		}
	}
	return p;
}

float bayer(vec2 p) {
	ivec2 i = ivec2(p) & ivec2(3);
	int v = i.x ^ i.y;
	return (float(((v & 1) << 3) | ((i.y & 1) << 2) | (v & 2) | ((i.y & 2) >> 1)) + 0.5) / 16.0;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	vec3 p = cave_point(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec2 uv = (p.xz - area.xy) / area.zw;
	float s = 0.0;
	if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		s = mix(textureLod(sight_a, uv, 0.0).r, textureLod(sight_b, uv, 0.0).r, mixk);
	}
	// stepped and dithered like the rest of the picture, never a smooth grey ramp
	s = clamp(floor(s * 7.0 + bayer(floor(FRAGCOORD.xy))) / 7.0, 0.0, 1.0);
	ALBEDO = vec3(mix(1.0, s, amt));
}
