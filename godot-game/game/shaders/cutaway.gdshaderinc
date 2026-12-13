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

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

vec4 cut_sample() {
	vec3 d = lp - target;
	vec2 full = vec2(0.5 + dot(d, cam_right) / size_m.x, 0.5 - dot(d, cam_up) / size_m.y);
	vec2 uv = (full - crop.xy) / crop.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec4(0.0);
	}
	return texture(tex, uv);
}
