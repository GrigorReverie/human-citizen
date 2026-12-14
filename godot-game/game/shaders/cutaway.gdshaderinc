// The ship's cutaway interior: one pre-rendered picture (PC render, parked camera, heading 0) projected
// along the fixed camera onto the deck surface, so live people standing on the decks draw in front of it
// and the ground stays behind it. Positions are ship-local; the ship sits at the interior heading while
// this is shown, so the camera axes are the world ones.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 target = vec3(-1.5, 7.6, 0.0);   // where the picture's centre sits on the ship (glb coords)
uniform vec2 size_m = vec2(78.0, 55.0875);    // the full picture in metres
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0); // this texture's rectangle inside the full picture (x, y, w, h)
uniform vec3 cam_right = vec3(0.7071, 0.0, 0.7071);
uniform vec3 cam_up = vec3(0.4056, 0.8192, -0.4056);
uniform float fade = 1.0;
// how far the painted surface stands in front of the deck floor along the view line (deck_height.py on the PC:
// 16 bits over r (high) + g (low), times hmax metres; sampled linear, which keeps walls smooth for the ink lines). Written into the depth buffer, so knee walls, lockers and bunks hide people behind them
// (and their ghost shows through). Aft of h_xmin the picture lies on the ramp slope, not the floor: no lift there.
uniform sampler2D htex : filter_linear, repeat_disable;
uniform bool has_h = false;
uniform float hmax = 8.0;
uniform float h_xmin = -22.0;
uniform float h_bias = 0.0;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

vec2 cut_full() {
	vec3 d = lp - target;
	return vec2(0.5 + dot(d, cam_right) / size_m.x, 0.5 - dot(d, cam_up) / size_m.y);
}

// metres toward the camera to lift this fragment to the painted surface
float cut_lift(vec2 full) {
	if (!has_h || lp.x < h_xmin) {
		return h_bias;
	}
	vec2 c = texture(htex, full).rg;
	return (c.r * 65280.0 + c.g * 255.0) / 65535.0 * hmax + h_bias;
}

// window depth of a view-space point (both renderers)
float cut_depth(vec3 v, mat4 proj) {
	vec4 c = proj * vec4(v, 1.0);
	float z = c.z / c.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return z * 0.5 + 0.5;
#else
	return z;
#endif
}

vec4 cut_sample() {
	vec2 full = cut_full();
	vec2 uv = (full - crop.xy) / crop.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec4(0.0);
	}
	return texture(tex, uv);
}
