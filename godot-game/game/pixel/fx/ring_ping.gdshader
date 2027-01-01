// The scan ping as pixel art (Grigor 12-25 NOTE: the beacon pings): a crisp teal ring two art pixels wide that sweeps
// out over the land, a faint dithered wake inside it, all fading by ordered dither (no soft see-through), drawn over
// the ground. A flat quad scaled to the ring's radius; radius in UV: 1 = the edge.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

global uniform vec4 px_lod;          // z = metres per art pixel (0: cull off)
uniform float radius = 10.0;         // m
uniform float fade = 1.0;            // 1 at the start .. 0 at the end
uniform vec3 tint = vec3(0.45, 0.95, 1.0);      // what it looks for (ScanKinds), teal when nobody says

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) * radius;
	float art = px_lod.z > 0.0 ? px_lod.z : max(px_lod.y, 30.0) / 420.0;
	float band = art * 3.0;
	const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	float bay = (BAYER[(int(FRAGCOORD.y) % 4) * 4 + int(FRAGCOORD.x) % 4] + 0.5) / 16.0;
	float a = 0.0;
	vec3 col = tint;
	if (r > radius - art && r <= radius) {
		a = fade * 1.2;                                    // the ring's bright leading edge
		col = mix(tint, vec3(1.0), 0.5);
	} else if (r > radius - band && r <= radius) {
		a = fade;                                          // the ring itself
	} else if (r > radius - band - art && r <= radius - band) {
		a = fade * 0.8;                                    // a dark edge inside it: yellow and white read on pale sand
		col = vec3(0.07, 0.08, 0.1);
	} else if (r <= radius - band - art) {
		float wake = smoothstep(radius * 0.8, radius - band, r);
		a = wake * 0.2 * fade;                            // the faint sweep behind it
		col *= 0.8;
	}
	if (bay >= a) {
		discard;
	}
	ALBEDO = col;
}
