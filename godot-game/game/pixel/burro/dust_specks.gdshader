// Rover dust as specks (Grigor 12-25 NOTE: the clumps were "big blobs", not the game's pixel art; he wants "speckles
// of pixels" lifting behind the tyres, floating in the air and drifting with the wind). Each particle is one grain one
// or two art pixels across, solid, in one of three tones of the ground's dust colour. The kick off the tyre is the
// particle's own velocity (damped quickly); after that it floats and drifts downwind, a little faster as it ages,
// with a small flutter of its own. It fades by whole grains going out one by one, never by see-through.
// CPUParticles3D quads: COLOR = dust colour, its alpha the fade; INSTANCE_CUSTOM.y = the grain's age 0..1.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

global uniform vec4 sun_color;
global uniform vec4 px_lod;          // y = view (m), z = metres per art pixel (0 when the cull is off)
uniform vec4 wind = vec4(1.0, 0.0, 0.4, 0.0);   // x, z = where it blows to, z = strength (the valley's wind)
uniform float life = 2.4;

varying float seed;
varying float fade;

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }

void vertex() {
	seed = float(INSTANCE_ID) * 1.618 + 0.37;
	float age = INSTANCE_CUSTOM.y;
	fade = COLOR.a;
	float art = px_lod.z > 0.0 ? px_lod.z : max(px_lod.y, 30.0) / 420.0;
	float sz = art * (h1(seed) < 0.6 ? 1.25 : 2.1);           // most grains one art pixel, some two
	vec3 c = MODEL_MATRIX[3].xyz;
	float t = age * life;
	vec2 wd = normalize(wind.xy + vec2(1e-4, 0.0));
	float ws = 0.6 + 2.2 * wind.z;
	// downwind drift that grows as the kick dies, a lift while the air under it is warm, then a slow settle
	c.xz += wd * ws * t * t * 0.35;
	c.y += 0.25 * t - 0.06 * t * t;
	c += vec3(sin(t * 3.1 + seed * 5.0), 0.6 * sin(t * 2.3 + seed * 3.0), cos(t * 2.7 + seed * 4.0)) * 0.12 * t;
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), vec4(c, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(sz, 0.0, 0.0, 0.0), vec4(0.0, sz, 0.0, 0.0), vec4(0.0, 0.0, sz, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	// whole grains go out one by one as the cloud thins
	if (h1(seed * 3.7) > fade * 2.3) {      // (the dust colour carries alpha ~0.5)
		discard;
	}
	float tone = h1(seed * 9.1);
	// three tones against the sand: pale sunlit grains, the dust's own colour, dark grit (the dust colour alone sat too
	// close to the sand to read)
	vec3 c = tone < 0.4 ? mix(COLOR.rgb * 1.3, vec3(1.0, 0.93, 0.8), 0.3) : (tone < 0.75 ? COLOR.rgb : COLOR.rgb * 0.66);
	float day = clamp(dot(sun_color.rgb, vec3(0.3, 0.59, 0.11)) * 1.4, 0.0, 1.0);
	ALBEDO = c * mix(0.45, 1.0, day);
}
