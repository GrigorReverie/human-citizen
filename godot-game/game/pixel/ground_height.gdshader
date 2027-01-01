// Pixel pivot: the land's copy in the global height buffer (render layer 2), so cliffs and ridges cast shadows on
// the valley and on the pieces. Same 16-bit encoding as shaders/height_pass.gdshader.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

#include "res://pixel/land.gdshaderinc"
uniform float out_srgb = 0.0;
global uniform vec4 hf_z;
varying float h;

float height(vec2 xz) {
	return land_h(xz);              // the valley, or the wide land round it (land.gdshaderinc)
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.y = height(w.xz) - 0.05;
	h = w.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

vec3 to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void fragment() {
	float v = clamp((h - hf_z.x) / (hf_z.y - hf_z.x), 0.0, 1.0) * 65535.0;
	v = max(v, 1.0);
	float hi = floor(v / 256.0);
	float lo = v - hi * 256.0;
	vec3 c = vec3(hi / 255.0, lo / 255.0, 0.0);
	ALBEDO = out_srgb > 0.5 ? to_lin(c) : c;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// (Metal draws these into numbers that lose nothing; the shadows are tuned to what the browser's 8 bits make of them)
	c = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
	ALBEDO = floor(max(1.055 * pow(c, vec3(0.416666667)) - 0.055, vec3(0.0)) * 255.0 + 0.49) / 255.0;      // (.49: 55.508 becomes 55 there, or a thin line of shade follows the land)
#endif
}
