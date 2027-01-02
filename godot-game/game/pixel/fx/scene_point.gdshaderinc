// Which point of the world an art pixel shows, WITHOUT the depth picture (12-30, Grigor's weather notes from the phone).
// On his iPhone Godot's depth picture arrives empty, and worse, never wiped: single pixels of an old picture stay in it
// where he and others once stood, so fog, rain and dust drew those walked paths as lines stuck to the screen ("tracks
// stuck on the screen", note r1798644598707). No check can tell an old value from a true one, so no pass may read
// hint_depth_texture (tests/v3_weather_depth_test.gd); it also saves copying that picture every frame. The point is
// worked out from the land and the height buffer (the one the live shadows use); people, who are not in that buffer,
// stand where `folk` says. The same on a computer and on the phone.
// The includer defines SCENE_LAND(xz) = the ground's height there, and declares hf_top, hf_rect, hf_z.
#ifndef SCENE_STEPS
#define SCENE_STEPS 4
#endif
const int FOLK_N = 14;
uniform vec4 folk[14];                     // feet x, y, z; w = height (m, under 10) + 100 x half the width where that is not a body's 0.3; 0 = nobody

float hf_top_at(vec2 xz) {
	vec2 uv = (xz - hf_rect.xy) / hf_rect.z;
	if (uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) {
		return -1000.0;
	}
	vec2 tr = texelFetch(hf_top, ivec2(uv * vec2(textureSize(hf_top, 0))), 0).rg;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	tr = floor(tr * 255.0 + 0.5) / 255.0;
#endif
	return hf_z.x + (tr.r * 255.0 * 256.0 + tr.g * 255.0) / 65535.0 * (hf_z.y - hf_z.x);
}

// (stood: it is something that stands there or the height buffer's ground, not the bare land worked out by SCENE_LAND)
vec3 scene_point_on(vec2 uv, mat4 ip, mat4 iv, out vec3 pv, out bool stood) {
	stood = false;
	vec4 e = ip * vec4(uv * 2.0 - 1.0, 0.0, 1.0);
	vec3 back = normalize(iv[2].xyz);
	vec3 o = (iv * vec4(e.xy / e.w, 0.0, 1.0)).xyz;
	// down the view ray to the ground
	vec3 p = o - back * (o.y / back.y);
	for (int i = 0; i < SCENE_STEPS; i++) {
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
			stood = true;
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
#ifndef FOLK_SOFT
	// somebody standing there: his picture is a card, so the point is over his feet
	for (int i = 0; i < FOLK_N; i++) {
		vec4 f = folk[i];
		if (f.w <= 0.0) {
			break;
		}
		vec3 r = p - f.xyz;
		r -= back * dot(r, back);                                    // across the picture
		float up = r.y / max(1.0 - back.y * back.y, 0.05);           // metres up his body
		vec3 across = r - vec3(0.0, 1.0, 0.0) * up + back * back.y * up;
		float side = length(across);
		float hw = floor(f.w / 10.0) * 0.1;
		if (up > 0.12 && up < f.w - hw * 100.0 && side < (hw > 0.0 ? hw : 0.30)) {
			// (with its place across him: without it one raindrop's column filled his whole width, a pale bar that blinked on
			// everybody and on the ships in the rain, Grigor 01-01)
			p = f.xyz + across + vec3(0.0, up, 0.0);
			break;
		}
	}
#endif
	pv = (inverse(iv) * vec4(p, 1.0)).xyz;
	return p;
}

#ifdef OVER_GROUND
// A ship in the air stands in none of that, and a pass that took her for the ground under her painted puddles and wet sand
// over her hull (Grigor 01-01: "some sort of repetitive layer on top of the ship too ... the puddles layer"). Her own
// pixels are told apart by depth, without reading it: round her, such a pass stands halfway between the ground and her
// belly, so the depth test itself keeps it off her (or, with OVER_SHIP, on nothing but her). Same on every renderer.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define GATE_K 0.5
#else
#define GATE_K 1.0
#endif
uniform vec4 ship_up = vec4(0.0);          // the ship in the air: middle x, y of her belly, z; w = how far round her (m), 0 = none
const float GATE_Z = -40.0;                // where the quad itself stands before the camera

vec4 gate_quad(vec2 corner, mat4 pm) {
	vec4 c = pm * vec4(0.0, 0.0, GATE_Z, 1.0);
	return vec4(corner * c.w, c.z, c.w);
}

// what to write into DEPTH for the picture's dot that shows ground point p
float gate_depth(vec3 p, float fz, mat4 vm, mat4 iv, mat4 pm) {
	vec3 back = normalize(iv[2].xyz);
	float up = ship_up.y - p.y;
	float z = -0.5;                                                  // in front of everything
	if (ship_up.w > 0.0 && up > 1.0) {
		vec3 at = p + back * (up / back.y);                          // over p, at the height she flies at
		if (distance(at.xz, ship_up.xz) < ship_up.w) {
			z = (vm * vec4(mix(p, at, 0.5), 1.0)).z;
		}
	}
	return clamp(fz + (z - GATE_Z) * pm[2][2] * GATE_K, 0.0, 1.0);
}
#endif

vec3 scene_point(vec2 uv, mat4 ip, mat4 iv, out vec3 pv) {
	bool stood;
	return scene_point_on(uv, ip, iv, pv, stood);
}

#ifdef FOLK_SOFT
// For thick dust (01-01, Grigor's picture had a pale box round him): a point moved over somebody's feet has less dust before
// it than the land behind him, and as nobody fills his box, its edges showed. So the dust takes no notice of people, they
// are as deep in it as what is behind them, and only the sand on the ground asks how near this is to somebody: 1 on him,
// fading to 0 round him.
float folk_soft(vec3 p, vec3 back) {
	float k = 0.0;
	for (int i = 0; i < FOLK_N; i++) {
		vec4 f = folk[i];
		if (f.w <= 0.0) {
			break;
		}
		vec3 r = p - f.xyz;
		r -= back * dot(r, back);
		float up = r.y / max(1.0 - back.y * back.y, 0.05);
		float side = length(r - vec3(0.0, 1.0, 0.0) * up + back * back.y * up);
		float hw = floor(f.w / 10.0) * 0.1;
		float tall = f.w - hw * 100.0;
		k = max(k, 1.0 - smoothstep(0.55, 1.0, length(vec2(side / (hw > 0.0 ? hw * 1.5 : 0.75), (up / tall - 0.5) * 1.35))));
	}
	return k;
}
#endif
