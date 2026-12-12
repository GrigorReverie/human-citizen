// Writes world height into the global height buffer (top pass and bottom pass use the same shader).
// 16-bit: high byte in R, low byte in G. out_srgb = 1 would undo the renderer's linear->sRGB step so the
// bytes land exactly (set by height_field.gd after its readback check).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform float out_srgb = 0.0;
global uniform vec4 hf_z;
varying float h;

void vertex() {
	h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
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
