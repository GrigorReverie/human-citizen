// Weather + wind globals shared by the terrain, the kit (plants, rocks) and the weather pass.
// Set every frame by world/weather.gd and world/foliage.gd.
global uniform vec4 wind_vec;   // x, z = unit direction the wind blows TOWARDS, z = strength 0..1 (25 m/s = 1), w = phase
global uniform vec4 wx_a;       // rain, dust, fog, storm (all 0..1)
global uniform vec4 wx_b;       // wetness, lightning flash, cloud cover, snowfall (rain that falls as snow)
global uniform vec4 wx_front;   // sandstorm wall: dir x, dir z, front position along dir (m), strength
global uniform vec4 wx_focus;   // camera focus x, y, z (the air clears a little around the captain)
global uniform vec4 mov0;       // movers that part the plants: x, y, z, radius (0 = off)
global uniform vec4 mov1;
global uniform vec4 mov2;
global uniform vec4 mov3;
global uniform float fx_style;  // effects look: 0 old soft, 1 brush strokes, 2 flat shapes + thin outline (default)

float wx_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float wx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wx_hash(i), wx_hash(i + vec2(1.0, 0.0)), f.x), mix(wx_hash(i + vec2(0.0, 1.0)), wx_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float wx_fbm(vec2 p) {
	return wx_noise(p) * 0.55 + wx_noise(p * 2.1 + 17.0) * 0.3 + wx_noise(p * 4.3 + 41.0) * 0.15;
}

// anti-aliased hard edge: 0 below edge, 1 above (one pixel wide whatever the zoom)
float wx_step(float edge, float v) {
	float w = max(fwidth(v), 1e-5);
	return smoothstep(edge - w, edge + w, v);
}

// thin line (about 1.5 px) where v crosses edge
float wx_line(float edge, float v, float px) {
	float w = max(fwidth(v), 1e-5);
	return 1.0 - smoothstep(w * px * 0.5, w * px, abs(v - edge));
}
