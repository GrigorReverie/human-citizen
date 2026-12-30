// Which point of the world an art pixel shows (12-30, Grigor's storm notes from the phone).
// On a computer that comes from the depth picture. On his iPhone the depth picture arrives EMPTY (all 0): every pixel
// then counted as the far end of the view, so the storm lay flat over the ship and its cabin, was there at once
// instead of rolling in, and stray pixels with a real value stood out as white lines. So: an empty value is worked
// out again from the land and the height buffer (the one the live shadows use), and people, who are not in that
// buffer, stand where `folk` says. Link nodepth=1 shows the phone's way on a computer: check every new pass with it.
// The includer defines SCENE_LAND(xz) = the ground's height there, and declares hf_top, hf_rect, hf_z.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float no_depth = 0.0;
const int FOLK_N = 14;
uniform vec4 folk[14];                     // feet x, y, z; w = height (m, under 10) + 100 x half the width where that is not a body's 0.3; 0 = nobody

float hf_top_at(vec2 xz) {
	vec2 uv = (xz - hf_rect.xy) / hf_rect.z;
	if (uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) {
		return -1000.0;
	}
	vec2 tr = texelFetch(hf_top, ivec2(uv * vec2(textureSize(hf_top, 0))), 0).rg;
	return hf_z.x + (tr.r * 255.0 * 256.0 + tr.g * 255.0) / 65535.0 * (hf_z.y - hf_z.x);
}

vec3 scene_point(vec2 uv, mat4 ip, mat4 iv, out vec3 pv) {
	float d = no_depth > 0.5 ? 0.0 : textureLod(depth_tex, uv, 0.0).r;
	if (d > 0.0) {
		vec4 v = ip * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
		pv = v.xyz / v.w;
		return (iv * vec4(pv, 1.0)).xyz;
	}
	vec4 e = ip * vec4(uv * 2.0 - 1.0, 0.0, 1.0);
	vec3 back = normalize(iv[2].xyz);
	vec3 o = (iv * vec4(e.xy / e.w, 0.0, 1.0)).xyz;
	// down the view ray to the ground
	vec3 p = o - back * (o.y / back.y);
	for (int i = 0; i < 4; i++) {
		p += back * ((SCENE_LAND(p.xz) - p.y) / back.y);
	}
	// anything standing between that and the eye (walls, the ship, rocks): the first thing the ray meets from above
	float lo = 0.0;
	float hi = -1.0;
	const int N = 10;
	for (int i = N; i > 0; i--) {
		float h = float(i) * float(i) * 0.147;                      // 14.7 m .. 0.15 m, finer near the ground
		vec3 q = p + back * (h / back.y);
		if (hf_top_at(q.xz) >= q.y) {
			lo = h;
			hi = float(i + 1) * float(i + 1) * 0.147;
			break;
		}
	}
	if (hi > 0.0) {
		for (int i = 0; i < 4; i++) {
			float m = (lo + hi) * 0.5;
			vec3 q = p + back * (m / back.y);
			if (hf_top_at(q.xz) >= q.y) {
				lo = m;
			} else {
				hi = m;
			}
		}
		p += back * (lo / back.y);
	}
	// somebody standing there: his picture is a card, so the point is over his feet
	for (int i = 0; i < FOLK_N; i++) {
		vec4 f = folk[i];
		if (f.w <= 0.0) {
			break;
		}
		vec3 r = p - f.xyz;
		r -= back * dot(r, back);                                    // across the picture
		float up = r.y / max(1.0 - back.y * back.y, 0.05);           // metres up his body
		float side = length(r - vec3(0.0, 1.0, 0.0) * up + back * back.y * up);
		float hw = floor(f.w / 10.0) * 0.1;
		if (up > 0.12 && up < f.w - hw * 100.0 && side < (hw > 0.0 ? hw : 0.30)) {
			p = f.xyz + vec3(0.0, up, 0.0);
			break;
		}
	}
	pv = (inverse(iv) * vec4(p, 1.0)).xyz;
	return p;
}
