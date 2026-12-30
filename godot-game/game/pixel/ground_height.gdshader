// Pixel pivot: the land's copy in the global height buffer (render layer 2), so cliffs and ridges cast shadows on
// the valley and on the pieces. Same 16-bit encoding as shaders/height_pass.gdshader.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D hmap : filter_nearest, repeat_disable;
uniform vec4 rect = vec4(-768.0, -768.0, 3072.0, 1536.0);
uniform vec2 hrange = vec2(-20.0, 140.0);
uniform float out_srgb = 0.0;
global uniform vec4 hf_z;
varying float h;

float h_at(ivec2 p) {
	ivec2 s = textureSize(hmap, 0);
	vec4 c = texelFetch(hmap, clamp(p, ivec2(0), s - 1), 0);
	return hrange.x + (c.r * 255.0 * 256.0 + c.g * 255.0) / 65535.0 * (hrange.y - hrange.x);
}

float height(vec2 xz) {
	vec2 s = vec2(textureSize(hmap, 0));
	vec2 t = (xz - rect.xy) / rect.zw * s - 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = t - floor(t);
	return mix(mix(h_at(i), h_at(i + ivec2(1, 0)), f.x), mix(h_at(i + ivec2(0, 1)), h_at(i + ivec2(1, 1)), f.x), f.y);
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
}
