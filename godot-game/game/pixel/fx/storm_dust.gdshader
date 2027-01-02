// The dust itself, laid over the picture (storm_common has the story): the wall and its billows, sand running along
// the ground, no clear circle, line or veil of his own (Grigor 12-30:
// "That way it impacts me too"; link halo=1 = the old circle).
shader_type spatial;
render_mode blend_premul_alpha;
// (the way down to the ground goes by the rough land, 13 looks at it instead of 49 or more; the true one is asked once, below)
#define SCENE_LAND(xz) land_h_quick(xz)
#define SCENE_STEPS 3
#include "res://pixel/fx/storm_common.gdshaderinc"

uniform vec3 him = vec3(0.0);        // the middle of the clear circle (his chest, the rover, the ship)
uniform float see = 12.5;            // m: the clear circle
uniform float clear_k = 1.0;
uniform float view_m = 50.0;         // m of picture height: the running sand calms down from high up

float edge(vec2 q) {
	vec2 a = vec2(q.x, q.y - st * 4.0) / 150.0;
	return front - q.y + (nz(a) - 0.5) * 22.0 + (nz(a * 3.3) - 0.5) * 8.0;
}

// q.y = height over the land
float dust(vec3 p) {
	float h = p.y;
	if (front - p.z < -32.0 || h > topm * 1.35) {
		return 0.0;
	}
	if (front - p.z > 110.0) {
		// 12-30: well behind the wall only the low blowing dust is left, and the wall's own shape no longer matters: the
		// same numbers for 4 reads instead of 13, and none at all above the dust
		if (h > topm * 0.56) {
			return 0.0;
		}
		float b0 = n3(vec3(p.x, p.y - st * 1.1, p.z - st * 7.0) / 70.0);
		float top0 = topm * 0.42 * (0.72 + 0.6 * b0);
		float gust0 = smoothstep(0.28, 0.74, nz(vec2(p.x / 38.0, (p.z - st * 15.0) / 120.0) + p.y * 0.01));
		return smoothstep(top0, top0 * 0.55, h) * (0.012 + 0.034 * gust0);
	}
	float s = edge(p.xz);
	vec3 q = vec3(p.x, p.y - st * 1.1, p.z - st * 7.0) / 70.0;
	float b = n3(q);
	float c = n3(q * 2.3 + 0.3);
	s += (b - 0.5) * 24.0 + (abs(c - 0.5) * 2.0 - 0.4) * 13.0 + h * 0.06;
	if (s <= 0.0) {
		return 0.0;
	}
	float wall = 1.0 - smoothstep(26.0, 60.0, s);
	float top = mix(topm * 0.42, topm, wall) * (1.0 - exp(-s / 5.0)) * (0.72 + 0.6 * b);
	float bd = smoothstep(top, top * 0.55, h) * smoothstep(0.0, 3.5, s);
	float gust = smoothstep(0.28, 0.74, nz(vec2(p.x / 38.0, (p.z - st * 15.0) / 120.0) + p.y * 0.01));
	return bd * mix(0.012 + 0.034 * gust, 0.26, wall);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void over(inout vec3 c, inout float a, vec3 lc, float la) {
	c = c * (1.0 - la) + lc * la;
	a = a * (1.0 - la) + la;
}

void fragment() {
	// (01-01: smooth. In steps with a mesh of dots between them the mesh stood still on the screen while the land moved)
	vec3 pv;
	bool stood;
	vec3 p = scene_point_on(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, pv, stood);
	vec3 back = normalize(INV_VIEW_MATRIX[2].xyz);
	float al = allowed(p) * sandy(p.xz);
	float g;
	float dry_k = 1.0;                                     // no sand runs over water
	if (land_planet(p.xz) >= 1.0) {
		vec4 pg = pl_ground(p.xz);
		g = pg.x;
		dry_k = 1.0 - smoothstep(-0.15, 0.05, pg.w);
	} else {
		g = land(p.xz);
	}
	if (!stood) {
		vec3 fix = back * ((g - p.y) / back.y);
		p += fix;
		pv += (VIEW_MATRIX * vec4(fix, 0.0)).xyz;
		g = p.y;
	}
	float h0 = max(p.y - g, 0.0);
	float ground = 1.0 - smoothstep(0.25, 0.7, h0);
	float s = front - p.z;
	float am = amt * al;
	float sh = min(smoothstep(-34.0, 16.0, s) * am * clamp(ext * 0.9 + 0.1, 0.0, 1.1), 1.0);
	float lee = am > 0.01 && h0 < 6.0 ? lee_at(p.xz, g) : 0.0;
	vec3 c = vec3(0.0);
	float a = 0.0;
	// thin dust hanging everywhere, in the clear circle too: without it the circle was a dark patch, much darker than
	// in the mock-up Grigor tuned (12-30 "the halo around the character doesn't feel right"; tones measured on both)
	over(c, a, vec3(0.84, 0.59, 0.43), (0.15 * sh + 0.10 * pre * al * (1.0 - sh)) * (1.0 - smoothstep(topm * 0.4, topm, h0)));
	// fresh sand lying in drifts once it has passed
	if (laid > 0.01) {
		float ly = laid * al * ground * dry_k * smoothstep(0.42, 0.74, nz(p.xz / 23.0) + 0.12);
		over(c, a, vec3(0.90, 0.63, 0.40) * mix(1.0, 0.7, sh), ly * 0.45);
	}
	// sand running along the ground
	if (ground > 0.0 && windk > 0.0) {
		vec2 w = vec2(p.x + (nz(p.xz / 60.0) - 0.5) * 4.0, p.z);
		float r = textureLod(noise_tex, vec2(w.x / 7.0, (w.y - st * 13.0) / 120.0), 0.0).g;
		float k = smoothstep(0.56 - 0.10 * windk, 0.80, r) * windk * mix(1.0, 0.25, smoothstep(50.0, 170.0, view_m)) * (1.0 - lee * 0.85) * al;
		// (in gusts that come and go, not one comb of lines over the whole land)
		k *= 0.25 + 0.75 * smoothstep(0.42, 0.70, nz(vec2(p.x, p.z - st * 9.0) / 96.0));
		k *= k > 0.03 ? 1.0 - 0.9 * folk_soft(p, back) : 0.0;
		over(c, a, mix(vec3(1.0, 0.80, 0.52), vec3(0.66, 0.44, 0.27), sh), clamp(k * 0.34 * ground * dry_k, 0.0, 1.0));
	}
	vec2 q2 = pv.xy - (VIEW_MATRIX * vec4(him, 1.0)).xy;      // metres across the picture
	// the wall, marched from what is seen up towards the eye
	// well behind the wall there is only the low blowing dust: six even steps through it do, and its light is its own
	float len = max(0.0, (topm * 1.35 - h0) / back.y);
	bool thin = front - max(p.z, p.z + back.z * len) > 110.0;
	int steps = 16;
	if (thin) {
		len = max(0.0, (topm * 0.56 - h0) / back.y);
		steps = 6;
	}
	if (am > 0.01 && len > 0.0 && edge(p.xz) > -75.0) {
		float bub = mix(1.0, smoothstep(see * 0.3375, see * 0.7875, length(q2)) * 0.95 + 0.05, clear_k);
		vec3 col = vec3(0.0);
		float keep = 1.0;
		float dt = len / float(steps);
		// (the steep wall needs its steps hidden by a mesh of dots; the low dust behind it does not, and there the mesh showed)
		float j = 0.5 + (bayer(floor(FRAGCOORD.xy)) - 0.5) * (1.0 - smoothstep(70.0, 125.0, front - max(p.z, p.z + back.z * len)));
		vec3 o = vec3(p.x, h0, p.z);
		for (int i = 0; i < steps; i++) {
			vec3 q = o + back * (float(i) + j) * dt;
			if (keep < 0.004 || q.y > topm * 0.56 && front - q.z > 110.0 && front - (o.z + back.z * len) > 110.0) {
				break;                        // nothing more to see: solid already, or above the low dust
			}
			float d = dust(q);
			if (d > 0.0) {
				float lk = 1.0 - 0.75 * lee * smoothstep(7.0, 1.5, q.y - h0) * smoothstep(6.0, 2.0, h0);
				float ka = 1.0 - exp(-d * ext * am * lk * bub * dt);
				float oc = thin ? d * 0.8 : dust(q + vec3(-2.4, 5.0, 3.8));       // (one look towards the sun, was two: a third of the march)
				float lit = exp(-oc * 11.0);
				vec3 cc = mix(vec3(0.36, 0.20, 0.125), vec3(1.0, 0.74, 0.46), clamp(lit * 0.80 + clamp(q.y / topm, 0.0, 1.0) * 0.22, 0.0, 1.0));
				col = mix(col, cc, ka);
				keep *= 1.0 - ka;
			}
		}
		float ma = clamp(1.0 - keep, 0.0, 1.0);
		vec3 mc = keep < 0.999 ? col / max(1.0 - keep, 0.02) : vec3(0.6, 0.4, 0.25);
		mc *= 1.0 - 0.26 * smoothstep(1.0, 1.7, ext);
		over(c, a, min(mc, vec3(1.0)), ma);
	}
	// grit flying past, a few art pixels long (one lane every 9 px across the wind, each with its own pace)
	float gk = windk * am * (1.0 - smoothstep(70.0, 110.0, view_m)) * smoothstep(-20.0, 8.0, s);
	if (gk > 0.05) {
		float px = view_m / VIEWPORT_SIZE.y;
		vec2 gq = (pv.xy - (VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy) / px;
		vec2 w2 = vec2(dot(gq, vec2(0.867, -0.498)), dot(gq, vec2(-0.498, -0.867)));
		float lane = floor(w2.y / 9.0);
		float r1 = fract(sin(mod(lane, 977.0) * 12.9898) * 437.585);
		float r2 = fract(r1 * 37.31 + 0.17);
		float al2 = mod(w2.x - st * (170.0 + 130.0 * r1) + r2 * 900.0, 210.0 + 90.0 * r2);
		if (al2 < 4.0 + 5.0 * r1 && abs(w2.y - lane * 9.0 - 1.0 - 7.0 * r2) < 0.62 && r1 < gk) {
			over(c, a, r2 > 0.3 ? vec3(1.0, 0.86, 0.62) : vec3(0.34, 0.20, 0.13), 0.62);
		}
	}
	ALBEDO = c * day_k;
	ALPHA = a;
}
