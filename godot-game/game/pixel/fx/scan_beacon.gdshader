// Kaia's scan beacon (Grigor 12-25 15:53Z NOTE: she plants a beacon, it pings, she reports). Drawn as pixel art on a
// quad that stands upright and turns to the camera: a tripod of three thin legs, a short mast, a small housing and a
// lamp on top that blinks teal. Two tones in the sun (lit side / shade side); at night it is as dim as the ground
// round it but the lamp keeps its own light, so it still reads. Size: 0.5 m wide, 1.0 m tall (UV y 0 = top).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

global uniform vec4 sun_color;
global uniform vec4 sky_color;
uniform float up = 1.0;          // 0..1: the legs fold out and the mast rises when planted, back in when lifted
uniform float blink = 0.0;       // 0..1 lamp brightness (the script pulses it; brighter while the ping runs)

void vertex() {
	// stand upright, face the camera around the vertical only (the foot stays on the ground)
	vec3 r = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 wv = base + r * VERTEX.x + vec3(0.0, 1.0, 0.0) * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wv, 1.0);
}

void fragment() {
	// a 10 x 20 art grid over the quad (0.05 m cells)
	vec2 g = vec2(UV.x * 10.0, (1.0 - UV.y) * 20.0);      // y up from the foot
	vec2 c = floor(g);
	float x = c.x - 4.5;                                   // -4.5 .. 4.5 across
	float top = 3.0 + 14.0 * up;                           // the mast's top cell
	bool mast = abs(x) < 0.6 && c.y >= 2.0 && c.y <= top;
	// three legs splayed from the mast foot (one each side, one towards the camera, shorter)
	float spread = 4.0 * up;
	bool legL = c.y <= 4.0 && abs(x + (4.0 - c.y) * spread / 4.0) < 0.6;
	bool legR = c.y <= 4.0 && abs(x - (4.0 - c.y) * spread / 4.0) < 0.6;
	bool legF = c.y <= 3.0 && abs(x - 0.0) < 0.6 && c.y >= 0.0;
	bool box = abs(x) < 1.6 && c.y >= top - 3.0 && c.y <= top - 1.0;
	bool lamp = abs(x) < 0.6 && c.y >= top && c.y <= top + 1.0;
	if (!(mast || legL || legR || legF || box || lamp)) {
		discard;
	}
	float day = clamp(dot(sun_color.rgb, vec3(0.3, 0.59, 0.11)) * 1.4, 0.0, 1.0);
	vec3 light = vec3(day) + (1.0 - day) * sky_color.rgb * 0.45;
	vec3 col;
	if (lamp) {
		// teal like the scan ring; dark glass when off
		col = mix(vec3(0.10, 0.16, 0.18) * light, vec3(0.55, 1.0, 1.0), blink);
	} else if (box) {
		// olive housing, lit on the left (sun side), a dark seam, a tiny amber status pixel
		col = vec3(0.36, 0.38, 0.27) * (x < 0.0 ? 1.15 : 0.8);
		if (c.y == top - 2.0) col *= 0.6;
		if (x > 0.5 && c.y == top - 1.0) col = vec3(0.95, 0.6, 0.2) * max(blink, 0.35) / max(light, vec3(0.05));
		col *= light;
	} else {
		// dark steel legs and mast, a pale band on the mast
		col = vec3(0.22, 0.23, 0.24) * (x < 0.0 ? 1.2 : 0.9);
		if (mast && c.y == 7.0) col = vec3(0.62, 0.6, 0.55);
		col *= light;
	}
	ALBEDO = col;
}
