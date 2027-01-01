// The air over lava (01-01, Grigor: "I want more heat to distortion to come where it is ... It should feel dangerous", and of
// the screen effects: "a little less and ... more tied to the surface"). One pass over the small picture, only while lava is
// near (LavaAir): what lies behind the hot air swims in whole art pixels, strongest over the lava itself and gone a few
// steps beside it, and the melt glows into the air. Drawn first of all see-through things, so those, and he, stay sharp.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D scr : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D field : filter_linear, repeat_enable;      // LavaAir: r how hot the air is, g the ground's height, b lava itself, a known
uniform float across = 256.0;        // metres the field covers, then it repeats
uniform vec3 him = vec3(0.0);
uniform vec2 pin = vec2(0.0);        // waves are counted from here, so their sums stay small
uniform float clock = 0.0;
uniform float night = 0.0;
uniform float might = 1.0;
varying vec3 eye;
varying vec3 back;
varying vec3 rt;
varying vec2 off_him;
varying flat float px;               // metres an art pixel shows

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
	vec4 e = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0.0, 1.0);
	px = 2.0 / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;
	eye = (INV_VIEW_MATRIX * vec4(e.xy / e.w, 0.0, 1.0)).xyz;
	back = normalize(INV_VIEW_MATRIX[2].xyz);
	rt = normalize(INV_VIEW_MATRIX[0].xyz);
	off_him = e.xy / e.w - (VIEW_MATRIX * vec4(him, 1.0)).xy;
}

vec3 hot(vec2 uv) {
	vec3 c = textureLod(scr, uv, 0.0).rgb;
	return c * smoothstep(0.42, 0.80, c.r - c.b) * smoothstep(0.55, 0.90, c.r);
}

void fragment() {
	// the ground under this pixel: down the line of sight to the height the field has there
	float h = him.y;
	vec2 g = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		g = (eye - back * ((eye.y - h) / back.y)).xz;
		vec4 f = textureLod(field, g / across, 0.0);
		h = mix(h, f.g, step(0.98, f.a));
	}
	g = (eye - back * ((eye.y - h) / back.y)).xz;
	// hot air stands over its lava: a pixel also sees through what rises from the ground nearer to the eye
	vec2 near_ = normalize(back.xz);
	vec2 a0 = textureLod(field, g / across, 0.0).rb;
	float k = max(a0.x, max(textureLod(field, (g + near_ * 1.8) / across, 0.0).r * 0.85, textureLod(field, (g + near_ * 4.2) / across, 0.0).r * 0.5));
	k *= might * mix(0.10, 1.0, smoothstep(0.6, 1.7, length(off_him * vec2(1.0, 0.75) - vec2(0.0, 0.5))));
	if (k < 0.02) {
		discard;
	}
	float u = dot(g - pin, rt.xz);
	float y = -dot(g - pin, near_) * 0.7071;
	float t = clock;
	float slow = sin(u * 0.9 + t * 0.7) + sin(u * 2.3 - t * 1.1 + y * 0.8) * 0.6;
	// (never a wave shorter than a dozen art pixels, or the picture tears instead of swimming)
	float f1 = min(4.3, 0.42 / px);
	float f2 = min(8.7, 0.80 / px);
	float w = sin(y * f1 - t * 5.2 + slow * 1.3) + 0.45 * sin(y * f2 - t * 8.0 + u * min(1.9, 0.25 / px) + slow);
	float w2 = sin(y * f1 * 0.7 - t * 4.1 + u * min(1.2, 0.2 / px));
	float amp = k * clamp(0.22 / px, 0.9, 3.0);
	vec2 one = vec2(1.0) / vec2(textureSize(scr, 0));
	vec2 at = SCREEN_UV + vec2(floor(w * amp + 0.5), floor(w2 * amp * 0.45 + 0.5)) * one;
	vec3 c = textureLod(scr, at, 0.0).rgb;
	// its light in the air round it
	vec3 s = vec3(0.0);
	float r = clamp(0.5 / px, 1.5, 5.0);
	vec2 d = vec2(0.9239, 0.3827);
	for (int i = 0; i < 4; i++) {
		s += hot(at + d * one * r) + hot(at - d * one * r) + (hot(at + d.yx * one * r * 2.6) + hot(at - d.yx * one * r * 2.6)) * 0.6;
		d = vec2(d.x - d.y, d.x + d.y) * 0.7071;
	}
	s *= 1.0 / 12.8;
	c += s * mix(0.34, 0.62, night) * smoothstep(0.0, 0.3, k) * mix(1.0, 0.22, smoothstep(0.55, 0.95, c.r));
	c = mix(c, vec3(1.0, 0.42, 0.13), k * mix(0.05, 0.08, night));
	ALBEDO = c;
	ALPHA = smoothstep(0.02, 0.12, k);
}
