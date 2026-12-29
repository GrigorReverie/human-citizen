// Rover dust as specks (Grigor 12-25 NOTE: the clumps were "big blobs", not the game's pixel art; he wants "speckles
// of pixels" lifting behind the tyres, floating in the air and drifting with the wind). Each particle is one grain one
// or two art pixels across, solid, in one of three tones of the ground's dust colour. The kick off the tyre is the
// particle's own velocity (damped quickly); after that it floats and drifts downwind, a little faster as it ages,
// with a small flutter of its own. It fades by whole grains going out one by one, never by see-through.
// CPUParticles3D quads: COLOR = dust colour, its alpha the fade; INSTANCE_CUSTOM.y = the grain's age 0..1.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

global uniform vec4 sun_color;
global uniform vec4 sky_color;
global uniform vec4 px_lod;          // y = view (m), z = metres per art pixel (0 when the cull is off)
uniform vec4 wind = vec4(1.0, 0.0, 0.4, 0.0);   // x, z = where it blows to, z = strength (the valley's wind)
uniform float life = 2.4;
// 12-25 15:38Z (Grigor: "seems to kind of glow and remain in the air a bit too much. It could use a bit of 2D shapes of
// small things behind the tires"): grit = 1 draws the clods and pebbles flung off the tyres (2-3 art px lumps, two
// tones, no drift: the particle's own arc and gravity carry them); the dust no longer lifts, only drifts a little
uniform float grit = 0.0;
// 12-29 (Grigor: the spray "looks like mud. Large and heavy ... more and finer sand"): fine = 1 makes the dust grains
// single art pixels (a few 1.5), quick to settle, so many small grains read as sand thrown up by the tyres
uniform float fine = 0.0;
uniform float heavy = 0.0;          // mud: the clods half as big again and wet (V3Surface's mud, 12-29)

varying float seed;
varying float fade;

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }

void vertex() {
	seed = float(INSTANCE_ID) * 1.618 + 0.37;
	float age = INSTANCE_CUSTOM.y;
	fade = COLOR.a;
	float art = px_lod.z > 0.0 ? px_lod.z : max(px_lod.y, 30.0) / 420.0;
	float sz = grit > 0.5 ? art * (h1(seed) < 0.5 ? 2.2 : 3.2) : art * (h1(seed) < 0.6 ? 1.25 : 2.1);   // dust: 1-2 art px; grit: 2-3
	if (grit > 0.5) {
		sz *= 1.0 + (0.5 + 1.9 * h1(seed * 5.3)) * heavy;
	}
	if (fine > 0.5 && grit < 0.5) {
		sz = art * (h1(seed) < 0.75 ? 1.0 : 1.5);
	}
	vec3 c = MODEL_MATRIX[3].xyz;
	float t = age * life;
	vec2 wd = normalize(wind.xy + vec2(1e-4, 0.0));
	float ws = 0.6 + 2.2 * wind.z;
	// downwind drift that grows as the kick dies, a lift while the air under it is warm, then a slow settle
	if (grit < 0.5) {
		c.xz += wd * ws * t * t * 0.22;
		c += vec3(sin(t * 3.1 + seed * 5.0), 0.4 * sin(t * 2.3 + seed * 3.0), cos(t * 2.7 + seed * 4.0)) * 0.08 * t;
	}
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), vec4(c, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(sz, 0.0, 0.0, 0.0), vec4(0.0, sz, 0.0, 0.0), vec4(0.0, 0.0, sz, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (grit > 0.5) {
		// a lump, its own per clod: a corner or two bitten off (at 2-3 art pixels that reads as an odd little shape)
		if ((p.x > 0.2 && p.y > 0.2 && h1(seed * 2.1) < 0.6) || (p.x < -0.2 && p.y > 0.2 && h1(seed * 4.3) < 0.5)
				|| (p.x > 0.2 && p.y < -0.2 && h1(seed * 6.7) < 0.4) || (p.x < -0.2 && p.y < -0.2 && h1(seed * 8.9) < 0.3)) {
			discard;
		}
	} else if (h1(seed * 3.7) > fade * 1.9) {      // whole grains go out one by one (the dust colour carries alpha ~0.5)
		discard;
	}
	float tone = h1(seed * 9.1);
	vec3 c;
	if (grit > 0.5) {
		// clods: the ground's own darker crumbs, lit on top
		c = COLOR.rgb * (tone < 0.5 ? 0.62 : 0.78) * (UV.y < 0.4 ? 1.22 : 1.0);
	} else {
		// dust: the dust colour, a little paler or darker grit, nothing near white (it glowed at night)
		c = COLOR.rgb * (tone < 0.35 ? 1.12 : (tone < 0.75 ? 0.95 : 0.7));
	}
	// lit like the ground round it: by day the sun, by night only the dim sky (the grains behind her are outside the
	// headlights)
	float day = clamp(dot(sun_color.rgb, vec3(0.3, 0.59, 0.11)) * 1.4, 0.0, 1.0);
	ALBEDO = c * (day + (1.0 - day) * sky_color.rgb * 0.45);
}
