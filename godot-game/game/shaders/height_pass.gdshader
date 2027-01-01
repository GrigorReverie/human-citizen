// Writes world height into the global height buffer (top pass and bottom pass use the same shader).
// 16-bit: high byte in R, low byte in G. out_srgb = 1 would undo the renderer's linear->sRGB step so the
// bytes land exactly (set by height_field.gd after its readback check).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform float out_srgb = 0.0;
global uniform vec4 hf_z;
global uniform vec4 ss_z;     // ship shadow map (ship_shadow.gd): height range of its L0 map
varying float h;
varying flat float sun_view;

void vertex() {
	h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	// the ground buffer cameras look straight down / up; the ship shadow camera looks along the sun
	sun_view = abs(INV_VIEW_MATRIX[2].y) < 0.9995 ? 1.0 : 0.0;
}

vec3 to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void fragment() {
	vec2 zr = sun_view > 0.5 ? ss_z.xy : hf_z.xy;
	float v = clamp((h - zr.x) / (zr.y - zr.x), 0.0, 1.0) * 65535.0;
	v = max(v, 1.0);
	float hi = floor(v / 256.0);
	float lo = v - hi * 256.0;
	vec3 c = vec3(hi / 255.0, lo / 255.0, sun_view);     // B = coverage in the ship shadow map
	ALBEDO = out_srgb > 0.5 ? to_lin(c) : c;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// (Metal draws these into numbers that lose nothing; the shadows are tuned to what the browser's 8 bits make of them)
	c = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
	ALBEDO = floor(max(1.055 * pow(c, vec3(0.416666667)) - 0.055, vec3(0.0)) * 255.0 + 0.49) / 255.0;      // (.49: 55.508 becomes 55 there, or a thin line of shade follows the land)
#endif
}
