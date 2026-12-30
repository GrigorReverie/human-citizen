// The first wave's old marks in Lowhollow (cave round 9; reworked 12-30, Grigor: "too simplistic ... it just sits like
// glowing lights"). They are cut into the floor: worn, uneven grooves, dark on the near lip and pale on the far one
// under a lamp, chipped away in places, packed with a violet mineral that has crept out along the floor's hairline
// cracks. Light he gives them seeps outward from the ring, runs down the long cut, and drains back patch by patch.
//   UV   metres from the mark's middle (x east, y north)       UV2  x the long cut's angle, y 0..1 how far the light seeped
//   COLOR r charge, g lamp light on it now, b dots / 8, a kind: 0 a plain glowing quad (CUSTOM colour in uv), 1 a mark
// Premultiplied blend: alpha darkens the stone, colour adds light.
shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;

uniform float lift = 0.6;
uniform vec3 step_at = vec3(1e6, 0.0, 0.0);     // his feet: world x, z, and how hard he moves
varying vec3 wp;

float h2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// how deep the stone is cut here, 0..1 (q in the mark's own frame, the long cut along +x; o = the same point unturned)
float carved(vec2 q, vec2 o, float seed, float dots) {
	vec2 w = q + (vec2(noise(q * 7.0 + seed), noise(q * 7.0 + seed + 9.0)) - 0.5) * 0.07;
	float r = length(w);
	float a = atan(w.y, w.x);
	float n = floor(a / 0.523599 + 0.5);
	float d = 1.0;
	if (abs(n) > 0.5) {
		float ln = 0.60 + 0.10 * h2(vec2(n, seed));
		vec2 e = vec2(cos(n * 0.523599), sin(n * 0.523599));
		d = seg(w, e * 0.44, e * ln) - 0.028 - 0.014 * h2(vec2(seed, n));
	} else {
		// the long one: broad at the ring, thinning to a point
		d = seg(w, vec2(0.40, 0.0), vec2(1.48, 0.0)) - mix(0.062, 0.018, clamp((w.x - 0.4) / 1.08, 0.0, 1.0));
	}
	// the shallow circle that ties them, worn through in places
	float ring = abs(r - 0.39) - 0.012;
	float worn = smoothstep(0.42, 0.55, noise(vec2(a * 1.6 + seed, seed)));
	float k = smoothstep(0.03, -0.01, d);
	k = max(k, smoothstep(0.025, 0.0, ring) * 0.55 * worn);
	// its number: drilled pits
	float c = clamp(floor(o.x / 0.15 + dots * 0.5), 0.0, dots - 1.0);
	k = max(k, smoothstep(0.02, -0.01, length(o - vec2((c - (dots - 1.0) * 0.5) * 0.15, 0.0)) - 0.042));
	// chipped away: a flake here and there never took the mineral
	return k * mix(1.0, 0.25, smoothstep(0.70, 0.78, noise(q * 5.0 + seed * 3.0)));
}

// hairline cracks the mineral has crept along: they start at the cuts and thin out
float veins(vec2 q, float seed) {
	float r = length(q - vec2(clamp(q.x, 0.0, 1.1), 0.0));
	vec2 w = q * 1.55 + seed * 5.0;
	w += (vec2(noise(w * 2.3), noise(w * 2.3 + 7.0)) - 0.5) * 0.7;
	float a = abs(noise(w) - 0.5);
	float b = abs(noise(w * 1.9 + 31.0) - 0.5);
	float k = max(smoothstep(0.030, 0.004, a), smoothstep(0.034, 0.006, b) * 0.7);
	return k * smoothstep(1.55, 0.45, r) * smoothstep(0.35, 0.6, noise(q * 2.2 + seed));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.z += lift;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	if (COLOR.a < 0.5) {
		// the stones' answer, the shaft's light: soft at the edges, uneven like the rest
		vec2 g = floor(wp.xz / 0.05) * 0.05;
		float e = (1.0 - pow(abs(UV.x), 3.0)) * (1.0 - pow(abs(UV.y), 2.0));
		ALBEDO = COLOR.rgb * UV2.x * e * (0.45 + 0.75 * noise(g * 6.0));
		ALPHA = 0.0;
	} else {
		vec2 o = (floor(UV / 0.05) + 0.5) * 0.05;       // the art's own pixels
		float ca = cos(UV2.x);
		float sa = sin(UV2.x);
		vec2 q = vec2(o.x * ca + o.y * sa, -o.x * sa + o.y * ca);
		float dots = floor(COLOR.b * 8.0 + 0.5);
		float seed = dots * 3.7;
		float c = carved(q, o, seed, dots);
		float v = veins(q, seed) * (1.0 - c);
		float far = carved(q + vec2(sa, ca) * -0.05, o + vec2(0.0, -0.05), seed, dots);   // the lip to the south
		float near = carved(q + vec2(sa, ca) * 0.05, o + vec2(0.0, 0.05), seed, dots);
		float lamp = COLOR.g;
		float reach = length(q - vec2(clamp(q.x, 0.0, 0.5), 0.0));
		// the light in it: seeped out this far, and drained patch by patch as it runs low
		float patch_k = noise(q * 3.1 + seed) * 0.7 + noise(q * 9.0 + seed) * 0.3;
		float in_it = smoothstep(UV2.y * 2.1 + 0.12, UV2.y * 2.1 - 0.22, reach);
		float held = in_it * smoothstep(patch_k * 0.75 - 0.12, patch_k * 0.75 + 0.30, COLOR.r);
		// a slow pulse down the long cut, the way it points
		float run = fract(TIME * 0.16 + seed * 0.13) * 3.4 - 0.3;
		float pulse = exp(-pow((q.x - run) / 0.20, 2.0)) * smoothstep(0.35, 0.1, abs(q.y)) * step(0.2, q.x);
		// his step presses light out of it
		float sd = length(wp.xz - step_at.xy);
		float tread = exp(-pow((sd - 0.35) / 0.35, 2.0)) * step_at.z;
		float br = 0.72 + 0.5 * patch_k + 0.10 * sin(TIME * 0.9 + q.x * 2.0 + seed) + 0.9 * pulse + 0.8 * tread;
		vec3 deep = vec3(0.30, 0.17, 0.92);
		vec3 hot = vec3(0.70, 0.56, 1.0);
		float in_dark = 1.0 - 0.82 * lamp;
		vec3 em = mix(deep, hot, clamp(held * c * br * 0.8, 0.0, 1.0)) * c * held * br * 0.95 * in_dark;
		em += deep * v * held * br * 0.62 * in_dark;
		// what it throws on the stone right beside it
		float soft = smoothstep(0.75, 0.0, abs(length(q) - 0.5)) * 0.10 + smoothstep(0.45, 0.0, seg(q, vec2(0.4, 0.0), vec2(1.4, 0.0))) * 0.10;
		em += deep * soft * held * in_dark * (0.5 + noise(q * 8.0));
		// under a lamp: a cut with a lit far lip, the mineral grey-violet and dull in it
		em += vec3(0.30, 0.26, 0.30) * clamp(near - c, 0.0, 1.0) * lamp * 0.55;
		em += vec3(0.24, 0.20, 0.34) * c * lamp * (0.25 + 0.30 * patch_k);
		em += vec3(0.16, 0.13, 0.24) * v * lamp * 0.35;
		ALBEDO = em;
		ALPHA = clamp(c * 0.62 + clamp(far - c, 0.0, 1.0) * 0.45 + v * 0.22, 0.0, 0.8);
	}
}
