// What the rover's tyres throw up (12-30, Grigor: "The lift off of dust or whatever behind the tires should also be
// adaptive like that", as her tracks are). One draw for all of it: every grain is thrown once by rover_spray.gd with its
// own place, speed, weight, colour and kind, and flies here by itself, so a grain keeps the ground it came from when
// she rolls on to the next. Kinds: 0 grain (sand, soil, salt dust: one art pixel, drifts with the wind), 1 clod (a
// lump, 2 to 6 art pixels), 2 blade (torn grass, needles: a sliver that tumbles), 3 drop (water), 4 smoke (rubber: specks
// that climb and spread). Solid art pixels only: nothing see-through, nothing round, nothing glows.
// The instance's matrix carries numbers, not a shape: column 0 = velocity, 1 = (born, life, seconds to the ground),
// 2 = (pull down, air drag, size in art pixels), 3 = where from.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

global uniform vec4 sun_color;
global uniform vec4 sky_color;
global uniform vec4 shade_color;
global uniform vec3 sun_dir;
global uniform vec4 px_lod;          // y = view (m), z = metres per art pixel (0 when the cull is off)
uniform float now = 0.0;             // the spray's own clock (s)
uniform float grain_k = 1.0;         // how big a grain is drawn (boots throw finer stuff than tyres)
uniform vec2 wind = vec2(0.6, 0.3);  // m/s, where it blows to

varying flat float kind;
varying flat float seed;
varying flat float n;                // art pixels across
varying flat float turn;             // which way a blade lies, 0..3
varying flat vec3 col;

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 w = MODEL_MATRIX[2].xyz;
	kind = floor(INSTANCE_CUSTOM.x + 0.5);
	seed = INSTANCE_CUSTOM.y;
	col = COLOR.rgb;
	float age = now - b.x;
	float t = min(age, b.z);         // it stops where it lands
	float e = (1.0 - exp(-w.y * t)) / w.y;
	p += v * e;
	p.y -= w.x / w.y * (t - e);
	if (kind < 0.5 || kind > 3.5) {
		// light stuff: the wind takes it as the kick dies, with a small flutter of its own
		p.xz += wind * t * t / (t + 0.8);
		p += vec3(sin(t * 3.1 + seed * 31.0), 0.0, cos(t * 2.7 + seed * 23.0)) * 0.08 * t;
	}
	float art = max(px_lod.z > 0.0 ? px_lod.z : max(px_lod.y, 30.0) / 420.0, 0.055) * grain_k;     // up close no finer than her own drawing
	n = w.z;
	turn = kind > 1.5 && kind < 2.5 ? mod(floor(seed * 4.0 + (seed > 0.5 ? 9.0 : -9.0) * t) + 40.0, 4.0) : 0.0;
	if (kind > 3.5) {
		n = floor(n + age * 1.2);
	}
	float sz = age < 0.0 || age > b.y ? 0.0 : n * art;
	p += normalize(INV_VIEW_MATRIX[2].xyz) * (0.12 + sz * 0.5);       // off the ground it lies on
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), vec4(p, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(sz, 0.0, 0.0, 0.0), vec4(0.0, sz, 0.0, 0.0), vec4(0.0, 0.0, sz, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 q = floor(UV * n);              // which of its art pixels, x right, y down
	vec3 c = col;
	if (kind > 0.5 && kind < 1.5) {
		// a lump, its own shape: corners bitten off, lit on top, dark below
		vec2 m = abs(UV - 0.5) * 2.0;
		if (n > 1.6 && m.x + m.y > 1.25 && h1(seed * 7.0 + step(0.5, UV.x) * 3.1 + step(0.5, UV.y) * 5.7) < 0.75) {
			discard;
		}
		c *= UV.y < 0.4 ? 1.18 : (UV.y > 0.72 ? 0.68 : 0.86);
	} else if (kind > 1.5 && kind < 2.5) {
		float mid = floor(n * 0.5);
		bool on = turn < 0.5 ? q.y == mid : (turn < 1.5 ? q.x == q.y : (turn < 2.5 ? q.x == mid : q.x == n - 1.0 - q.y));
		if (!on) {
			discard;
		}
		c *= turn == 2.0 ? 1.12 : (turn == 0.0 ? 0.84 : 0.98);
	} else if (kind > 2.5 && kind < 3.5) {
		// a drop: a short upright streak, bright at the head
		if (n > 1.6 && q.x != floor(n * 0.5)) {
			discard;
		}
		c *= UV.y < 0.5 ? 1.0 : 0.86;
	}
	// lit as the leaves and the land round it are: the sun by day, the dim sky after it is down, then the
	// same curve (px_grade without the weather's tint)
	float up = smoothstep(-0.05, 0.2, sun_dir.y);
	vec3 o = c * mix(shade_color.rgb * 0.3 + sky_color.rgb * 0.5, sun_color.rgb * 0.88 + sky_color.rgb * 0.22, up);
	float l = dot(o, vec3(0.3, 0.59, 0.11));
	float ls = l * l * (3.0 - 2.0 * clamp(l, 0.0, 1.0));
	ALBEDO = o * mix(1.0, ls / max(l, 1e-3), 0.45);
}
