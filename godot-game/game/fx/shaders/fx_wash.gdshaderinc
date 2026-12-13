// Engine blast on plants (Grigor 2026-12-13): small plants are blown flat and away from the pods, bigger
// plants shake hard close by, less and less with distance. Fx writes one global per pod each frame:
// x, z = where the blast hits the ground, w = reach (m), y = power 0..1 (0 = off).
global uniform vec4 fx_wash0;
global uniform vec4 fx_wash1;
global uniform vec4 fx_wash2;
global uniform vec4 fx_wash3;
// per pod: x, y = which way the jet runs along the ground (unit), z = how slanted it is (0 straight down .. 1 grazing)
global uniform vec4 fx_washd0;
global uniform vec4 fx_washd1;
global uniform vec4 fx_washd2;
global uniform vec4 fx_washd3;

// w = world vertex, base = plant base, h = height of this vertex above the base,
// give = how much the plant bends flat (grass 1, bush ~0.3, tree 0)
vec3 fx_wash_one(vec4 b, vec4 bd, vec3 w, vec3 base, float h, float give) {
	if (b.y <= 0.001) {
		return vec3(0.0);
	}
	vec2 d = base.xz - b.xz;
	float dist = length(d) + 1e-3;
	float R = max(b.w, 1.0);
	float near = 1.0 - smoothstep(0.08 * R, R, dist);
	if (near <= 0.0) {
		return vec3(0.0);
	}
	vec2 dir = d / dist;
	// a slanted jet blows downstream: plants behind it (upstream) hardly feel it, and they all bend along it
	float sl = clamp(bd.z, 0.0, 1.0);
	near *= mix(1.0, smoothstep(-0.35, 0.6, dot(dir, bd.xy)), sl);
	dir = normalize(mix(dir, bd.xy, sl * 0.6) + vec2(1e-4));
	float ph = fract(sin(dot(base.xz, vec2(12.9898, 78.233))) * 43758.5453) * 6.28;
	// the blast comes in surges that run outward across the ground
	float surge = 0.62 + 0.38 * sin(TIME * 17.0 - dist * 1.9 + ph * 0.3) * sin(TIME * 5.3 - dist * 0.7);
	float P = b.y * near * near * (3.0 - 2.0 * near);
	vec3 o = vec3(0.0);
	// bend away from the pod: grass lies nearly flat, stiffer plants only lean
	float hw = pow(h, 1.2);
	float lean = P * surge * mix(0.12, 1.25, give);
	o.xz += dir * hw * lean;
	o.y -= hw * lean * lean * mix(0.15, 0.55, give);
	// shaking: hard and fast near the pod, fading with distance, more for big plants than for grass
	float sh = P * mix(1.0, 0.45, give) * (0.6 + 0.4 * surge);
	o.xz += vec2(sin(TIME * 29.0 + ph + w.y * 5.0), cos(TIME * 33.0 + ph * 1.3 + w.x * 4.0)) * sh * 0.07 * min(h, 1.5);
	o.xz += dir * sin(TIME * 13.0 + ph) * sh * 0.05 * min(h, 1.5);
	return o;
}

vec3 fx_wash_move(vec3 w, vec3 base, float h, float give) {
	return w + fx_wash_one(fx_wash0, fx_washd0, w, base, h, give) + fx_wash_one(fx_wash1, fx_washd1, w, base, h, give)
		+ fx_wash_one(fx_wash2, fx_washd2, w, base, h, give) + fx_wash_one(fx_wash3, fx_washd3, w, base, h, give);
}
