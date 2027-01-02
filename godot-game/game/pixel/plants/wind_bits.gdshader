// What the wind carries (01-01, Grigor: "I don't see leaves flying around ... There needs to be a bit more things going around
// if it is because of the wind"): leaves, straw, seeds, snow, and sand running over the ground. One draw, at most
// WindBits.MOST of them; each was told once where it starts, where the land lies under its way and when (pixel/plants/
// wind_bits.gd), and the rest happens here. Drawn in whole dots of the picture, two or more long, so none blinks.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_always;

uniform vec4 wind = vec4(1.0, 0.0, 0.4, 0.0);
uniform vec4 grade = vec4(1.0);
uniform vec3 haze_col = vec3(0.8, 0.72, 0.6);
global uniform vec4 sun_color;
global uniform vec4 sky_color;
global uniform vec4 bounce_color;
global uniform vec4 tree_wind;
global uniform sampler2D hf_mask;
global uniform vec4 hf_mask_on;
global uniform vec4 hf_mask_rect;
global uniform vec4 wi_box;
global uniform vec4 wi_t;

varying vec3 tint;
varying vec4 shape;          // dots across, half its length and half its width (dots), what it is
varying vec3 turn;           // cos, sin, seed

void vertex() {
	// its numbers ride in the instance's three axes: born, lives, seed / starts so high (m), speed, size (m) / the land half way
	// along and at the end against its start (m), what it is (0 leaf, 1 running over the ground, 2 floating)
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 c = MODEL_MATRIX[2].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	float age = tree_wind.w - a.x;
	float k = age / max(a.y, 0.1);
	float seed = a.z;
	POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	tint = vec3(0.0);
	shape = vec4(1.0);
	turn = vec3(0.0);
	if (a.y > 0.05 && k > 0.0 && k < 1.0) {
		vec2 dir = tree_wind.xy;
		vec2 over = vec2(-dir.y, dir.x);
		float t = tree_wind.w;
		float go = b.y * (age - (c.z > 0.5 && c.z < 1.5 ? 0.0 : (1.0 - exp(-age * 1.4)) / 1.4));      // (a leaf lets go and picks up speed)
		float lie = c.z < 0.5 ? smoothstep(0.80, 0.92, k) : 0.0;                 // down on the ground it skips, then lies still
		float side = sin(age * 1.7 + seed * 40.0) * 0.6 + sin(age * 0.8 + seed * 17.0) * 0.9 - sin(seed * 40.0) * 0.6 - sin(seed * 17.0) * 0.9;
		float h = 0.0;
		if (c.z < 0.5) {
			h = b.x * (1.0 - smoothstep(0.0, 0.86, k)) + (0.5 + 0.5 * sin(age * 2.3 + seed * 30.0)) * 0.55 * smoothstep(0.0, 0.15, k) * (1.0 - lie);
		} else if (c.z < 1.5) {
			h = b.x;
			side *= 0.25;
		} else {
			h = b.x + sin(age * 0.9 + seed * 20.0) * 0.5 + k * 1.2;
		}
		float land = k < 0.5 ? mix(0.0, c.x, k * 2.0) : mix(c.x, c.y, k * 2.0 - 1.0);
		vec3 wp = at + vec3(dir.x * go + over.x * side, land + max(h, 0.06), dir.y * go + over.y * side);
		bool in_room = wi_t.x > 0.3 && wp.x > wi_box.x && wp.x < wi_box.z && wp.z > wi_box.y && wp.z < wi_box.w;
		if (!in_room) {
			vec4 vp = VIEW_MATRIX * vec4(wp, 1.0);
			float px = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);          // metres a dot
			float len = clamp(b.z / px, c.z < 0.5 ? 2.2 : 1.9, 40.0);
			float wide = 1.0;
			if (c.z < 0.5) {
				float roll = t * (4.0 + 3.0 * fract(seed * 7.0)) * (1.0 - lie) + seed * 50.0;
				wide = max(len * 0.55 * abs(cos(roll)), 1.0);                          // it tumbles: broad, then edge on
				float an = seed * 6.28 + sin(t * 1.9 + seed * 60.0) * 1.1 * (1.0 - lie);
				turn = vec3(cos(an), sin(an), seed);
				tint = COLOR.rgb * (0.82 + 0.42 * smoothstep(-0.4, 0.9, sin(roll)));        // one side paler than the other
			} else if (c.z < 1.5) {
				vec3 d = (VIEW_MATRIX * vec4(dir.x, 0.0, dir.y, 0.0)).xyz;
				len *= length(d.xy);
				turn = vec3(normalize(d.xy), seed);
				tint = COLOR.rgb;
			} else {
				len = clamp(b.z / px, 1.0, 3.0);
				wide = len;
				turn = vec3(1.0, 0.0, seed);
				tint = COLOR.rgb;
			}
			float gone = smoothstep(0.0, 0.06, k) * (1.0 - smoothstep(0.93, 1.0, k));
			len = c.z > 0.5 && c.z < 1.5 ? len * gone : len;
			float n = c.z > 1.5 ? floor(len + 0.5) : ceil(len) + 1.0;
			shape = vec4(n, len * 0.5, wide * 0.5, c.z);
			vp.xy = (floor(vp.xy / px) + VERTEX.xy * n) * px;
			if (gone > 0.15) {
				POSITION = PROJECTION_MATRIX * vp;
			}
			float far = clamp((-vp.z - 40.0) / 900.0, 0.0, 1.0);
			float vis = 1.0;                                   // in a tree's or a house's shade it is as dark as what lies there
			vec2 muv = (wp.xz - hf_mask_rect.xy) / hf_mask_rect.z;
			if (hf_mask_on.x > 0.5 && min(min(muv.x, muv.y), min(1.0 - muv.x, 1.0 - muv.y)) > 0.003) {
				vis = mix(0.45, 1.0, textureLod(hf_mask, abs(hf_mask_on.w - 1.0) < 0.5 ? vec2(muv.x * 0.5, muv.y) : muv, 0.0).r);
			}
			vec3 o = tint * (sun_color.rgb * 0.92 * vis + mix(bounce_color.rgb, sky_color.rgb, 0.92) * 0.54);
			o *= grade.rgb;
			float g = dot(o, vec3(0.3, 0.59, 0.11));
			float gs = g * g * (3.0 - 2.0 * clamp(g, 0.0, 1.0));
			o *= mix(1.0, gs / max(g, 0.001), 0.45);
			tint = mix(o, haze_col, clamp(far * grade.w, 0.0, 0.85));
		}
	}
}

void fragment() {
	vec2 p = floor(UV * shape.x) + 0.5 - 0.5 * shape.x;          // the dot, counted from its middle
	p.y = -p.y;
	vec2 q = vec2(dot(p, turn.xy), dot(p, vec2(-turn.y, turn.x)));
	if (shape.w < 0.5) {
		vec2 e = q / vec2(max(shape.y, 0.8), max(shape.z, 0.55));
		if (dot(e, e) > 1.0) {
			discard;
		}
	} else if (shape.w < 1.5) {
		// a thread of sand: torn, and thin at both ends
		float torn = fract(sin(floor(q.x / 2.0) * 12.99 + turn.z * 78.2) * 437.5);
		if (abs(q.y) > 0.5 || abs(q.x) > shape.y || torn < 0.25 + 0.5 * abs(q.x) / max(shape.y, 1.0)) {
			discard;
		}
	}
	ALBEDO = tint;
	ALPHA = 1.0;
}
