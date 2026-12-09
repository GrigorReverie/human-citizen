// Halden Flats ground: 66 m landing ring in a ~105 m paved apron, dusty plain beyond.
shader_type spatial;
render_mode specular_disabled;

uniform vec4 paving : source_color = vec4(0.66, 0.62, 0.55, 1.0);
uniform vec4 pad : source_color = vec4(0.56, 0.54, 0.50, 1.0);
uniform vec4 ring_dark : source_color = vec4(0.27, 0.27, 0.27, 1.0);
uniform vec4 hazard : source_color = vec4(0.80, 0.58, 0.16, 1.0);
uniform vec4 dust : source_color = vec4(0.60, 0.55, 0.46, 1.0);
uniform vec4 dust2 : source_color = vec4(0.50, 0.46, 0.39, 1.0);
uniform float ring_radius = 33.0;
uniform float apron_half = 52.5;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

float line(float v, float w) {
	float fw = fwidth(v);
	return 1.0 - smoothstep(w - fw, w + fw, abs(v));
}

void fragment() {
	vec2 p = wp.xz;
	float r = length(p);
	float big = noise(p * 0.02) * 0.6 + noise(p * 0.11) * 0.3 + noise(p * 0.6) * 0.1;
	vec3 col = mix(dust2.rgb, dust.rgb, big);
	// paved apron: 3 m slabs with thin joints and per-slab tone
	float in_apron = step(max(abs(p.x), abs(p.y)), apron_half);
	if (in_apron > 0.5) {
		vec2 cell = floor(p / 3.0);
		vec2 f = fract(p / 3.0);
		vec3 slab = paving.rgb * (0.975 + 0.035 * hash2(cell)) * (0.95 + 0.08 * big);
		float joint = max(line(f.x, 0.012), line(f.y, 0.012));
		slab = mix(slab, slab * 0.78, joint);
		// worn tyre/skid patches
		slab *= 1.0 - 0.10 * smoothstep(0.55, 0.8, noise(p * 0.08 + 7.0));
		col = slab;
		// apron edge kerb
		float edge = apron_half - max(abs(p.x), abs(p.y));
		col = mix(col, ring_dark.rgb * 1.4, step(edge, 0.5));
	}
	// landing ring
	if (r < ring_radius + 2.5) {
		vec3 inner = pad.rgb * (0.95 + 0.06 * big);
		inner = mix(inner, inner * 0.82, line(r - (ring_radius - 6.0), 0.12));
		inner = mix(inner, inner * 0.82, line(r - 6.0, 0.12));
		col = r < ring_radius ? inner : col;
		// dark band with hazard stripes
		float band = step(ring_radius, r) * step(r, ring_radius + 2.5);
		float ang = atan(p.y, p.x) * ring_radius;           // metres around the ring
		float stripe = step(0.5, fract(ang / 2.4));
		float hz = step(ring_radius + 0.7, r) * step(r, ring_radius + 1.6);
		vec3 bandc = mix(ring_dark.rgb, mix(ring_dark.rgb * 0.6, hazard.rgb, stripe), hz);
		col = mix(col, bandc, band);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float shadow = smoothstep(0.3, 0.7, ATTENUATION);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR / PI * smoothstep(0.0, 0.06, ndl) * mix(0.35, 1.0, shadow);
}
