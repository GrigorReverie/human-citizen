// The beacon's foot on the ground: a small dithered contact shadow under the tripod (so it never floats), and at night
// a faint teal pool where the lamp lights the sand when it blinks. A flat quad 3 m across centred on the beacon.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform vec4 sun_color;
uniform float up = 1.0;
uniform float blink = 0.0;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.5;                  // metres from the beacon
	const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	float bay = (BAYER[(int(FRAGCOORD.y) % 4) * 4 + int(FRAGCOORD.x) % 4] + 0.5) / 16.0;
	float day = clamp(dot(sun_color.rgb, vec3(0.3, 0.59, 0.11)) * 1.4, 0.0, 1.0);
	float sh = (1.0 - smoothstep(0.12, 0.32 * max(up, 0.3), length(p * vec2(1.0, 1.6)))) * 0.55 * up;
	float glow = (1.0 - smoothstep(0.2, 1.4, length(p))) * blink * (1.0 - day) * 0.45 * up;
	if (glow > sh && bay < glow) {
		ALBEDO = vec3(0.30, 0.62, 0.66);
	} else if (bay < sh) {
		ALBEDO = vec3(0.08, 0.07, 0.09);
	} else {
		discard;
	}
}
