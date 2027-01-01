// The air of the land he is in (12-31, V3Mood): haze over the far part of the picture, banks of mist, sparks over the lava
// and frost creeping in from the picture's edges. One pass over the picture, four looks at the noise and nothing worked out from
// the height buffer: it is always on, so it has to stay far cheaper than rain. Per art pixel. Round him the air is clear.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 haze = vec3(1.0);
uniform vec4 k = vec4(0.0);          // veil, mist, ember, frost
uniform vec3 him = vec3(0.0);
uniform vec3 light = vec3(1.0);      // the light there is for the air to catch
uniform float st = 0.0;
uniform float px = 0.06;             // metres an art pixel shows
uniform vec2 pin = vec2(0.0);         // art pixels he has moved: the sparks stay in the world
varying vec2 at;                     // where the level of his feet lies under this pixel
varying vec2 off_him;                // metres across the picture from him

float nz(vec2 p) {
	return textureLod(noise_tex, p, 0.0).r;
}

float bayer(vec2 p) {
	ivec2 i = ivec2(p) & ivec2(3);
	int v = i.x ^ i.y;
	return (float(((v & 1) << 3) | ((i.y & 1) << 2) | (v & 2) | ((i.y & 2) >> 1)) + 0.5) / 16.0;
}

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
	vec4 e = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0.0, 1.0);
	vec3 o = (INV_VIEW_MATRIX * vec4(e.xy / e.w, 0.0, 1.0)).xyz;
	vec3 back = normalize(INV_VIEW_MATRIX[2].xyz);
	at = (o - back * ((o.y - him.y) / back.y)).xz;
	off_him = e.xy / e.w - (VIEW_MATRIX * vec4(him, 1.0)).xy;
}

void over_(inout vec3 c, inout float a, vec3 lc, float la) {
	c = c * (1.0 - la) + lc * la;
	a = a * (1.0 - la) + la;
}

void fragment() {
	vec2 fc = floor(FRAGCOORD.xy);
	float b = bayer(fc);
	float up = clamp(1.0 - SCREEN_UV.y, 0.0, 1.0);               // 1 at the top of the picture: the farther land
	float clear = smoothstep(0.03, 0.17, length(off_him) / (px * VIEWPORT_SIZE.y));
	vec3 c = vec3(0.0);
	float a = 0.0;
	// (sizes that go evenly into the planet's jumps of 65,536 m, so the banks stay where they are)
	vec2 w = at + vec2(st * 0.9, -st * 0.45);
	float big = nz(w / 128.0);
	float n = big * 0.55 + nz(vec2(w.x + w.y, (w.y - w.x) * 2.0) / 64.0 + 0.31) * 0.45;
	float veil = k.x * (0.22 + 0.78 * pow(up, 1.2)) * (0.75 + 0.5 * big);
	float bank = smoothstep(0.42, 0.66, n) * k.y * (0.65 + 0.45 * up);
	float am = clamp(veil + bank, 0.0, 0.8) * mix(0.50, 1.0, clear);
	// (01-01: smooth, not in 28 steps with a mesh of dots between them. The mesh stood still on the screen while the land moved
	// under it, so every step of his made the whole ground shimmer.)
	over_(c, a, haze * light, am);
	if (k.z > 0.01) {
		vec2 g = floor(off_him / px + 0.5) + pin;
		for (int i = 0; i < 2; i++) {
			float fi = float(i);
			float cell = 34.0 + 21.0 * fi;
			vec2 q = g - vec2(6.0 + 5.0 * fi, 13.0 + 9.0 * fi) * st;
			q.x += sin(q.y * 0.05 + st * 1.3 + fi) * 5.0;
			vec2 id = floor(q / cell);
			vec2 f = q - id * cell;
			float r = h21(mod(id, 251.0) + fi * 17.0);
			vec2 mid = 3.0 + (cell - 7.0) * vec2(h21(mod(id, 241.0) + 3.0), h21(mod(id, 239.0) + 9.0));
			vec2 d = abs(floor(f - mid + 0.5));
			float live = step(r, 0.45) * (0.55 + 0.45 * sin(st * (3.0 + 4.0 * r) + r * 40.0)) * k.z;
			float on = step(max(d.x, d.y), 0.5);
			float glow = step(max(d.x, d.y), 2.5) * step(d.x + d.y, 3.5) * 0.22;
			over_(c, a, mix(vec3(1.0, 0.36, 0.08), vec3(1.0, 0.80, 0.42), on), max(on, glow) * live);
		}
	}
	if (k.w > 0.01) {
		vec2 e = min(fc, VIEWPORT_SIZE - fc) / VIEWPORT_SIZE.y;
		float edge = min(e.x, e.y * 0.9);
		if (edge < 0.16) {
			// feathers of ice: a thick rim, thin needles running in from it
			vec2 u = fc / 256.0;
			float f1 = nz(u * 1.9) * 0.6 + nz(u * 5.3 + 0.4) * 0.4;
			float reach = k.w * (0.015 + 0.135 * f1 * f1 * 1.8);
			float ice = smoothstep(reach, reach * 0.25, edge);
			float vein = smoothstep(0.10, 0.02, abs(nz(vec2(u.x + u.y, u.x - u.y) * 3.1) - 0.5)) * smoothstep(0.15 * k.w, 0.03 * k.w, edge);
			ice = clamp(ice * 0.66 + vein * 0.34, 0.0, 0.80);
			ice = floor(ice * 12.0 + b) / 12.0;
			over_(c, a, mix(vec3(0.80, 0.90, 1.0), vec3(0.96, 0.99, 1.0), f1) * max(light, vec3(0.38, 0.40, 0.46)), ice);
		}
	}
	ALBEDO = c;
	ALPHA = a;
}
