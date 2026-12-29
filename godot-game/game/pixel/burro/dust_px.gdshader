// Rover dust as pixel art (Grigor 12-24: the dust was "a bit too 3D" next to the pixel art). The old puffs were soft
// round see-through gradients. Each puff is now a hard-edged lumpy clump in two tones (sun side, shade side) that
// thins out by an ordered dither, like the rest of the pixel look: no smooth transparency, no blur.
// CPUParticles3D quads; COLOR = the ground's dust colour, its alpha the fade over the puff's life.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

global uniform vec3 sun_dir;
global uniform vec4 sun_color;
global uniform vec4 sky_color;

varying float seed;
varying vec3 sun_v;

void vertex() {
	// face the camera (particle billboard), keep the particle's own scale
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	seed = float(INSTANCE_ID) * 1.618;
	sun_v = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
}

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float a = atan(p.y, p.x);
	// a clump of three or four lobes, its own per puff, growing rounder as it spreads and thins
	float lobes = 0.16 * sin(a * 3.0 + seed * 6.0) + 0.10 * sin(a * 5.0 - seed * 3.7) + 0.06 * sin(a * 7.0 + seed);
	float r = length(p);
	// the puff shrinks and breaks up as it thins: a solid core, a ragged dithered rim (not a see-through veil)
	float edge = (0.82 + lobes * (0.5 + 0.5 * COLOR.a)) * (0.55 + 0.45 * sqrt(COLOR.a));
	if (r > edge) {
		discard;
	}
	const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	float bay = (BAYER[(int(FRAGCOORD.y) % 4) * 4 + int(FRAGCOORD.x) % 4] + 0.5) / 16.0;
	float core = 0.45 + 0.35 * COLOR.a;
	float dens = 1.0 - smoothstep(core, 1.0, r / edge) * (1.2 - COLOR.a);
	if (bay > dens) {
		discard;
	}
	// a round clump's two tones: the sun side and the shade side, split hard (no gradient)
	vec3 nrm = normalize(vec3(p, sqrt(max(0.0, 1.0 - min(r / edge, 1.0) * min(r / edge, 1.0)))));
	float lit = dot(nrm, sun_v);
	float day = clamp(dot(sun_color.rgb, vec3(0.3, 0.59, 0.11)) * 1.4, 0.0, 1.0);
	vec3 c = COLOR.rgb;
	vec3 sun_t = c * (1.25 + 0.10 * day);
	vec3 shade_t = c * mix(vec3(0.86), sky_color.rgb * 0.9, 0.25);
	ALBEDO = mix(shade_t, sun_t, step(0.12, lit)) * mix(0.45, 1.0, day);
}
